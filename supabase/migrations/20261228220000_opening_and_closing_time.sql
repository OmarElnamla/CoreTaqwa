-- A limited course can open and close at a chosen day and time.

alter table public.courses
  -- Null means that the course opens as soon as it is approved.
  add column opens_at timestamptz,
  -- The closing time the creator chose, instead of open_days. closes_at stays
  -- the time that counts, and only the server sets it.
  add column chosen_close_at timestamptz,
  add constraint courses_one_way_to_close
    check (num_nonnulls(open_days, chosen_close_at) <= 1),
  add constraint courses_close_after_opening check (chosen_close_at > opens_at);

grant insert (opens_at, chosen_close_at), update (opens_at, chosen_close_at)
  on public.courses to authenticated;

-- ------------------------------------------------------------- visibility

-- Before the opening time learners see the course and its sections, but not its
-- lessons. Questions and choices follow the lessons.
drop policy "Read lessons of readable courses" on public.lessons;
create policy "Read lessons of readable courses that have opened"
on public.lessons for select to authenticated
using (exists (
  select 1 from public.sections s
  join public.courses c on c.id = s.course_id
  where s.id = section_id
    and (
      c.opens_at is null
      or c.opens_at <= now()
      or c.creator_id = (select auth.uid())
      or (select private.is_admin())
    )
));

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
      and (c.opens_at is null or c.opens_at <= now())
      and (c.closes_at is null or c.closes_at > now())
  );
$$;

-- What a course card shows about lessons that a learner cannot read yet: only
-- their number, never a video.
create function private.course_contents(p_course_id uuid)
returns table (lesson_count int, quiz_count int, cover_video_id text)
language sql
stable
security definer
set search_path = ''
rows 1
as $$
  select
    count(l.youtube_video_id)::int,
    (count(*) - count(l.youtube_video_id))::int,
    case when min(c.opens_at) is null or min(c.opens_at) <= now() then
      (array_agg(l.youtube_video_id order by s.position, l.position)
        filter (where l.youtube_video_id is not null))[1]
    end
  from public.courses c
  join public.sections s on s.course_id = c.id
  join public.lessons l on l.section_id = s.id
  where c.id = p_course_id;
$$;
revoke all on function private.course_contents(uuid) from public, anon, authenticated;
grant execute on function private.course_contents(uuid) to authenticated;

-- opens_at is only filled while the course is not open yet, so the app never
-- has to trust the clock of the phone.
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
  c.closes_at,
  c.estimated_minutes,
  case when c.opens_at > now() then c.opens_at end as opens_at
from public.courses c
join public.profiles p on p.id = c.creator_id
cross join lateral private.course_contents(c.id) l
where c.status = 'published'
  and (c.closes_at is null or c.closes_at > now())
  and c.creator_id not in (
    select b.creator_id from public.blocked_creators b
    where b.user_id = (select auth.uid())
  );

-- As in Phase 6, with the opening time of a course that was taken back and
-- opens again later.
drop function public.get_my_learning();
drop function private.get_my_learning();

create function private.get_my_learning()
returns table (
  course_id uuid, title text, language text, cover_video_id text,
  lesson_count int, completed_count int, closes_at timestamptz,
  is_closed boolean, opens_at timestamptz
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
      case when c.opens_at is null or c.opens_at <= now() then
        (array_agg(l.youtube_video_id order by s.position, l.position)
          filter (where l.youtube_video_id is not null))[1]
      end)
    end,
    count(l.id)::int,
    count(lp.completed_at)::int,
    case when c.status = 'published' then c.closes_at end,
    c.status = 'published' and c.closes_at is not null and c.closes_at <= now(),
    case when c.status = 'published' and c.opens_at > now() then c.opens_at end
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
  course_id uuid, title text, language text, cover_video_id text,
  lesson_count int, completed_count int, closes_at timestamptz,
  is_closed boolean, opens_at timestamptz
)
language sql stable set search_path = ''
as $$ select * from private.get_my_learning(); $$;

-- ------------------------------------------------------ opening and closing

CREATE OR REPLACE FUNCTION private.submit_course(p_course_id uuid)
 RETURNS text[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
declare
  v_problems text[];
begin
  -- Locks the course against edits until this is done.
  perform 1 from public.courses c
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status in ('draft', 'rejected')
  for update;
  if not found or not private.can_create_courses() then
    raise exception 'Course cannot be submitted' using errcode = '42501';
  end if;

  v_problems := array_remove(array[
    case when not exists (
      select 1 from public.sections s where s.course_id = p_course_id
    ) then 'no_sections' end,
    case when exists (
      select 1 from public.sections s
      where s.course_id = p_course_id and not exists (
        select 1 from public.lessons l where l.section_id = s.id)
    ) then 'empty_section' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.youtube_video_id is null
        and not exists (
          select 1 from public.questions q where q.lesson_id = l.id)
    ) then 'empty_quiz' end,
    case when exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and q.type <> 'typed' and not exists (
        select 1 from public.answer_keys k where k.question_id = q.id)
    ) then 'missing_answer' end,
    case when exists (
      select 1 from public.certificate_designs d
      where d.course_id = p_course_id and d.is_current
    ) and not exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id
    ) then 'certificate_without_quiz' end,
    case when exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.chosen_close_at <= now()
    ) then 'closing_passed' end
  ], null);

  if v_problems = '{}' then
    -- clock_timestamp: every submission gets its own time, see review_course.
    update public.courses
    set status = 'pending_review', submitted_at = clock_timestamp(),
      rejection_reason = null
    where id = p_course_id;
  end if;
  return v_problems;
end;
$$
;

CREATE OR REPLACE FUNCTION private.review_course(p_course_id uuid, p_approve boolean, p_reason text, p_submitted_at timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $$
begin
  perform private.require_admin();
  if p_approve is null
    or (not p_approve and btrim(coalesce(p_reason, '')) = '')
  then
    raise exception 'A rejection needs a reason' using errcode = '22023';
  end if;

  if p_approve and exists (
    select 1 from public.courses c
    where c.id = p_course_id and c.status = 'pending_review'
      and c.submitted_at = p_submitted_at and c.chosen_close_at <= now()
  ) then
    raise exception 'The closing time has passed' using errcode = 'CT005';
  end if;

  update public.courses c
  set status = case when p_approve
      then 'published' else 'rejected' end::public.course_status,
    rejection_reason = case when p_approve then null else btrim(p_reason) end,
    reviewed_at = now(),
    -- A course approved again keeps its place on Home.
    published_at = case when p_approve
      then coalesce(c.published_at, now()) else c.published_at end,
    -- The days start when the course opens. Null days give a null date: the
    -- course never closes.
    closes_at = case when p_approve
      then coalesce(c.chosen_close_at,
        greatest(now(), c.opens_at) + make_interval(days => c.open_days))
      else c.closes_at end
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
$$
;

-- As in Phase 6, or until a chosen time.
drop function public.reopen_course(uuid, int);
drop function private.reopen_course(uuid, int);

create function private.reopen_course(
  p_course_id uuid, p_days int, p_closes_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_days not between 1 and 365 or p_closes_at <= now()
    or num_nonnulls(p_days, p_closes_at) > 1
  then
    raise exception 'Invalid closing time' using errcode = '22023';
  end if;

  update public.courses c
  set open_days = p_days, chosen_close_at = p_closes_at,
    closes_at = coalesce(p_closes_at, now() + make_interval(days => p_days))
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

create function public.reopen_course(
  p_course_id uuid, p_days int, p_closes_at timestamptz default null
)
returns void language sql set search_path = ''
as $$ select private.reopen_course(p_course_id, p_days, p_closes_at); $$;

revoke all on function
  private.get_my_learning(), public.get_my_learning(),
  private.reopen_course(uuid, int, timestamptz),
  public.reopen_course(uuid, int, timestamptz)
  from public, anon, authenticated;
grant execute on function
  private.get_my_learning(), public.get_my_learning(),
  private.reopen_course(uuid, int, timestamptz),
  public.reopen_course(uuid, int, timestamptz)
  to authenticated;

-- A computed column for the course page: when the course opens, or null once it
-- is open.
create function public.upcoming_at(p_course public.courses)
returns timestamptz
language sql stable set search_path = ''
as $$ select case when p_course.opens_at > now() then p_course.opens_at end; $$;
revoke all on function public.upcoming_at(public.courses) from public, anon, authenticated;
grant execute on function public.upcoming_at(public.courses) to authenticated;
