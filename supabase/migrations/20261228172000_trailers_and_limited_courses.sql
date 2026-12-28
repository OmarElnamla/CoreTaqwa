-- Phase 6: a trailer on the course page, and courses that close after some days.

alter table public.courses
  -- Only the ID, like the video of a lesson.
  add column trailer_video_id text
    check (trailer_video_id ~ '^[A-Za-z0-9_-]{11}$'),
  -- How long the course stays open after approval. Null means always.
  add column open_days smallint check (open_days between 1 and 365),
  -- Set by the server when the course is approved or opened again.
  add column closes_at timestamptz;

-- closes_at is not granted: creators choose the days, not the moment.
grant insert (trailer_video_id, open_days), update (trailer_video_id, open_days)
  on public.courses to authenticated;

-- ------------------------------------------------------------- visibility

-- As in Phase 4, without courses that have closed. Sections, lessons and
-- quizzes follow the course.
drop policy "Read published courses, own courses, or all as admin" on public.courses;
create policy "Read open courses, own courses, or all as admin"
on public.courses for select
to authenticated
using (
  creator_id = (select auth.uid())
  or (select private.is_admin())
  or (
    status = 'published'
    and (closes_at is null or closes_at > now())
    and creator_id not in (
      select b.creator_id from public.blocked_creators b
      where b.user_id = (select auth.uid())
    )
  )
);

-- Used when progress is saved and a quiz is graded.
create or replace function private.is_published_lesson(p_lesson_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.lessons l
    join public.sections s on s.id = l.section_id
    join public.courses c on c.id = s.course_id
    where l.id = p_lesson_id
      and c.status = 'published'
      and (c.closes_at is null or c.closes_at > now())
  );
$$;

-- ------------------------------------------------------------------ lists

-- The trailer is the best picture of a course. Separate quizzes are counted on
-- their own.
create or replace view public.course_cards
with (security_invoker = true)
as
select
  c.id,
  c.title,
  c.language,
  c.published_at,
  p.nickname as creator_nickname,
  l.lesson_count,
  coalesce(c.trailer_video_id, l.cover_video_id) as cover_video_id,
  l.quiz_count,
  c.closes_at
from public.courses c
join public.profiles p on p.id = c.creator_id
cross join lateral (
  select
    count(l.youtube_video_id)::int as lesson_count,
    (array_agg(l.youtube_video_id order by s.position, l.position)
      filter (where l.youtube_video_id is not null))[1] as cover_video_id,
    (count(*) - count(l.youtube_video_id))::int as quiz_count
  from public.sections s
  join public.lessons l on l.section_id = s.id
  where s.course_id = c.id
) l
where c.status = 'published'
  and (c.closes_at is null or c.closes_at > now())
  and c.creator_id not in (
    select b.creator_id from public.blocked_creators b
    where b.user_id = (select auth.uid())
  );

-- As in Phase 4. A closed course keeps its title, because it was approved and
-- only its time is over. is_closed tells the app not to open it.
drop function public.get_my_learning();
drop function private.get_my_learning();

create function private.get_my_learning()
returns table (
  course_id uuid,
  title text,
  language text,
  cover_video_id text,
  lesson_count int,
  completed_count int,
  closes_at timestamptz,
  is_closed boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.id,
    case when c.status = 'published' then c.title end,
    case when c.status = 'published' then c.language end,
    case when c.status = 'published' then coalesce(
      c.trailer_video_id,
      (array_agg(l.youtube_video_id order by s.position, l.position)
        filter (where l.youtube_video_id is not null))[1])
    end,
    count(l.id)::int,
    count(lp.completed_at)::int,
    case when c.status = 'published' then c.closes_at end,
    c.status = 'published' and c.closes_at is not null and c.closes_at <= now()
  from public.courses c
  join public.sections s on s.course_id = c.id
  join public.lessons l on l.section_id = s.id
  left join public.lesson_progress lp
    on lp.lesson_id = l.id and lp.user_id = (select auth.uid())
  where c.creator_id not in (
    select b.creator_id from public.blocked_creators b
    where b.user_id = (select auth.uid())
  )
  group by c.id
  having count(lp.lesson_id) > 0
  order by max(lp.last_saved_at) desc;
$$;

create function public.get_my_learning()
returns table (
  course_id uuid,
  title text,
  language text,
  cover_video_id text,
  lesson_count int,
  completed_count int,
  closes_at timestamptz,
  is_closed boolean
)
language sql stable set search_path = ''
as $$ select * from private.get_my_learning(); $$;

-- ------------------------------------------------------ opening and closing

-- As in Phase 4, and an approval starts the clock of a limited course.
create or replace function private.review_course(
  p_course_id uuid,
  p_approve boolean,
  p_reason text,
  p_submitted_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  if p_approve is null
    or (not p_approve and btrim(coalesce(p_reason, '')) = '')
  then
    raise exception 'A rejection needs a reason' using errcode = '22023';
  end if;

  update public.courses c
  set status = case when p_approve
      then 'published' else 'rejected' end::public.course_status,
    rejection_reason = case when p_approve then null else btrim(p_reason) end,
    reviewed_at = now(),
    -- A course approved again keeps its place on Home.
    published_at = case when p_approve
      then coalesce(c.published_at, now()) else c.published_at end,
    -- Null days give a null date: the course never closes.
    closes_at = case when p_approve
      then now() + make_interval(days => c.open_days) else c.closes_at end
  where c.id = p_course_id
    and c.status = 'pending_review'
    and c.submitted_at = p_submitted_at;
  if not found then
    raise exception 'The course changed' using errcode = 'CT001';
  end if;

  if p_approve then
    -- The creator may have removed a quiz that watched lessons waited for.
    update public.lesson_progress lp
    set completed_at = now()
    from public.lessons l
    join public.sections s on s.id = l.section_id
    where l.id = lp.lesson_id
      and s.course_id = p_course_id
      and lp.watched_at is not null
      and lp.completed_at is null
      and not exists (select 1 from public.questions q where q.lesson_id = l.id);
  end if;
end;
$$;

-- Opens a closed course again, for some days or, with null, for good. It needs
-- no new approval, because nothing in it can have changed.
create function private.reopen_course(p_course_id uuid, p_days int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_days not between 1 and 365 then
    raise exception 'Invalid number of days' using errcode = '22023';
  end if;

  update public.courses c
  set open_days = p_days, closes_at = now() + make_interval(days => p_days)
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status = 'published'
    and c.closes_at <= now()
    and private.is_permanent_user();
  if not found then
    raise exception 'Course cannot be opened' using errcode = '42501';
  end if;
end;
$$;

create function public.reopen_course(p_course_id uuid, p_days int)
returns void language sql set search_path = ''
as $$ select private.reopen_course(p_course_id, p_days); $$;

revoke all on function
  private.get_my_learning(), public.get_my_learning(),
  private.reopen_course(uuid, int), public.reopen_course(uuid, int)
  from public, anon, authenticated;
grant execute on function
  private.get_my_learning(), public.get_my_learning(),
  private.reopen_course(uuid, int), public.reopen_course(uuid, int)
  to authenticated;
