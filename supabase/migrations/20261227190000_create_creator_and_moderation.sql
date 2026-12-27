-- Phase 4: creator permissions, course review, reports and blocking.

create type public.report_status as enum ('open', 'resolved', 'dismissed');

-- ----------------------------------------------------------------- tables

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses (id) on delete cascade,
  reporter_id uuid default auth.uid()
    references public.profiles (id) on delete set null,
  reason text not null
    check (reason in ('inappropriate', 'copyright', 'misleading', 'spam', 'other')),
  details text not null default '' check (char_length(details) <= 1000),
  status public.report_status not null default 'open',
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

create unique index reports_one_open_idx
  on public.reports (course_id, reporter_id) where status = 'open';
create index reports_open_idx on public.reports (created_at) where status = 'open';
create index reports_reporter_idx on public.reports (reporter_id);

create table public.blocked_creators (
  user_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  creator_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),

  primary key (user_id, creator_id),
  constraint blocked_creators_not_self check (user_id <> creator_id)
);

create index blocked_creators_creator_idx on public.blocked_creators (creator_id);

-- ------------------------------------------------------- permission helpers

-- True when the caller owns the course and may change it now.
--
-- It locks the course, so a change and a submission cannot overlap. Otherwise
-- a video could be swapped in the moment a course goes to review. The lock
-- needs a writing request, so use this only in write policies and functions.
create function private.can_edit_course(p_course_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_permanent_user() then
    return false;
  end if;
  perform 1 from public.courses c
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status in ('draft', 'rejected')
  for share;
  return found;
end;
$$;

create function private.can_edit_section(p_section_id uuid)
returns boolean
language sql
security definer
set search_path = ''
as $$
  select coalesce(
    (select private.can_edit_course(s.course_id)
     from public.sections s where s.id = p_section_id),
    false
  );
$$;

-- A creator is a registered user with a nickname.
create function private.can_create_courses()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_permanent_user() and exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and nickname is not null
  );
$$;

-- ----------------------------------------------------------- grants and RLS

alter table public.reports enable row level security;
alter table public.blocked_creators enable row level security;
revoke all on public.reports, public.blocked_creators
  from public, anon, authenticated;

grant select on public.reports, public.blocked_creators to authenticated;
grant insert (course_id, reason, details) on public.reports to authenticated;
grant insert (creator_id) on public.blocked_creators to authenticated;
grant delete on public.blocked_creators to authenticated;

-- Status, dates, owner and positions are never granted to app users.
grant insert (title, description, language), update (title, description, language),
  delete on public.courses to authenticated;
grant insert (course_id, title), update (title), delete
  on public.sections to authenticated;
grant insert (section_id, title, youtube_video_id, pass_percent),
  update (title, youtube_video_id, pass_percent), delete
  on public.lessons to authenticated;

-- Blocked creators.
create policy "Read own blocks"
on public.blocked_creators for select
to authenticated
using (user_id = (select auth.uid()));

create policy "Block a creator"
on public.blocked_creators for insert
to authenticated
with check (user_id = (select auth.uid()));

create policy "Unblock a creator"
on public.blocked_creators for delete
to authenticated
using (user_id = (select auth.uid()));

-- Courses. Replaces the Phase 2 policy: blocked creators are now hidden.
drop policy "Read published courses, own courses, or all as admin" on public.courses;
create policy "Read published courses, own courses, or all as admin"
on public.courses for select
to authenticated
using (
  creator_id = (select auth.uid())
  or (select private.is_admin())
  or (
    status = 'published'
    and creator_id not in (
      select b.creator_id from public.blocked_creators b
      where b.user_id = (select auth.uid())
    )
  )
);

create policy "Create own courses"
on public.courses for insert
to authenticated
with check (creator_id = (select auth.uid()));

-- Restrictive: it must hold even if another insert policy is added later.
create policy "Only registered users with a nickname create courses"
on public.courses as restrictive for insert
to authenticated
with check ((select private.can_create_courses()));

create policy "Edit own editable courses"
on public.courses for update
to authenticated
using (
  creator_id = (select auth.uid())
  and status in ('draft', 'rejected')
  and (select private.is_permanent_user())
)
with check (
  creator_id = (select auth.uid()) and status in ('draft', 'rejected')
);

create policy "Delete own editable courses"
on public.courses for delete
to authenticated
using (
  creator_id = (select auth.uid())
  and status in ('draft', 'rejected')
  and (select private.is_permanent_user())
);

-- Sections and lessons.
create policy "Add sections to own editable courses"
on public.sections for insert
to authenticated
with check (private.can_edit_course(course_id));

create policy "Edit sections of own editable courses"
on public.sections for update
to authenticated
using (private.can_edit_course(course_id))
with check (private.can_edit_course(course_id));

create policy "Delete sections of own editable courses"
on public.sections for delete
to authenticated
using (private.can_edit_course(course_id));

create policy "Add lessons to own editable courses"
on public.lessons for insert
to authenticated
with check (private.can_edit_section(section_id));

create policy "Edit lessons of own editable courses"
on public.lessons for update
to authenticated
using (private.can_edit_section(section_id))
with check (private.can_edit_section(section_id));

create policy "Delete lessons of own editable courses"
on public.lessons for delete
to authenticated
using (private.can_edit_section(section_id));

-- Reports.
create policy "Read own reports, or all as admin"
on public.reports for select
to authenticated
using (reporter_id = (select auth.uid()) or (select private.is_admin()));

create policy "Report a published course of someone else"
on public.reports for insert
to authenticated
with check (
  reporter_id = (select auth.uid())
  and exists (
    select 1 from public.courses c
    where c.id = course_id
      and c.status = 'published'
      and c.creator_id <> (select auth.uid())
  )
);

-- ---------------------------------------------------------------- positions

-- New sections and lessons go to the end, unless a position is given.
create function private.set_section_position()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.position is null then
    select coalesce(max(s.position) + 1, 0) into new.position
    from public.sections s where s.course_id = new.course_id;
  end if;
  return new;
end;
$$;

create function private.set_lesson_position()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.position is null then
    select coalesce(max(l.position) + 1, 0) into new.position
    from public.lessons l where l.section_id = new.section_id;
  end if;
  return new;
end;
$$;

create trigger sections_set_position before insert on public.sections
for each row execute function private.set_section_position();
create trigger lessons_set_position before insert on public.lessons
for each row execute function private.set_lesson_position();

-- Refuses a list that does not name every item exactly once.
create function private.reorder_sections(p_course_id uuid, p_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.can_edit_course(p_course_id) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;
  if (select array_agg(s.id order by s.id) from public.sections s
      where s.course_id = p_course_id)
    is distinct from (select array_agg(i order by i) from unnest(p_ids) i)
  then
    raise exception 'Invalid order' using errcode = '22023';
  end if;

  set constraints public.sections_position_unique deferred;
  update public.sections s set position = o.position - 1
  from unnest(p_ids) with ordinality as o (id, position)
  where s.id = o.id;
end;
$$;

create function private.reorder_lessons(p_section_id uuid, p_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.can_edit_section(p_section_id) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;
  if (select array_agg(l.id order by l.id) from public.lessons l
      where l.section_id = p_section_id)
    is distinct from (select array_agg(i order by i) from unnest(p_ids) i)
  then
    raise exception 'Invalid order' using errcode = '22023';
  end if;

  set constraints public.lessons_position_unique deferred;
  update public.lessons l set position = o.position - 1
  from unnest(p_ids) with ordinality as o (id, position)
  where l.id = o.id;
end;
$$;

-- ------------------------------------------------------------------ quizzes

create function private.true_false_label(p_language text, p_is_true boolean)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_language = 'ar' then case when p_is_true then 'صحيح' else 'خطأ' end
    else case when p_is_true then 'True' else 'False' end
  end;
$$;

-- Replaces the whole quiz of a lesson. An empty list removes it.
-- Each question is one of:
--   {"type": "multiple_choice", "prompt": "...", "choices": ["...", "..."], "correct": 0}
--   {"type": "true_false", "prompt": "...", "correct": 0}   (0 = true, 1 = false)
create function private.save_quiz(p_lesson_id uuid, p_quiz jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_language text;
  v_question jsonb;
  v_index int;
  v_type public.question_type;
  v_choices jsonb;
  v_correct int;
  v_question_id uuid;
begin
  if not coalesce(
    (select private.can_edit_section(l.section_id)
     from public.lessons l where l.id = p_lesson_id),
    false
  ) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;
  if p_quiz is null or jsonb_typeof(p_quiz) <> 'array'
    or jsonb_array_length(p_quiz) > 50
  then
    raise exception 'Invalid quiz' using errcode = '22023';
  end if;

  select c.language into v_language
  from public.lessons l
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where l.id = p_lesson_id;

  delete from public.questions q where q.lesson_id = p_lesson_id;

  for v_question, v_index in
    select q.value, q.ordinality - 1
    from jsonb_array_elements(p_quiz) with ordinality q
  loop
    v_type := (v_question ->> 'type')::public.question_type;
    v_choices := case v_type
      when 'true_false' then jsonb_build_array(
        private.true_false_label(v_language, true),
        private.true_false_label(v_language, false))
      else v_question -> 'choices'
    end;
    v_correct := (v_question ->> 'correct')::int;
    if v_type is null or v_choices is null
      or jsonb_typeof(v_choices) <> 'array'
      or jsonb_array_length(v_choices) not between 2 and 6
      or v_correct is null
      or v_correct not between 0 and jsonb_array_length(v_choices) - 1
    then
      raise exception 'Invalid question' using errcode = '22023';
    end if;

    insert into public.questions (lesson_id, type, prompt, position)
    values (p_lesson_id, v_type, v_question ->> 'prompt', v_index)
    returning id into v_question_id;
    insert into public.answer_choices (question_id, label, position)
    select v_question_id, c.value, c.ordinality - 1
    from jsonb_array_elements_text(v_choices) with ordinality c;
    insert into public.answer_keys (question_id, choice_id)
    select v_question_id, a.id from public.answer_choices a
    where a.question_id = v_question_id and a.position = v_correct;
  end loop;
end;
$$;

-- "True" and "False" are stored in the course language, so they follow it.
create function private.translate_true_false()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.answer_choices a
  set label = private.true_false_label(new.language, a.position = 0)
  from public.questions q
  join public.lessons l on l.id = q.lesson_id
  join public.sections s on s.id = l.section_id
  where a.question_id = q.id and q.type = 'true_false' and s.course_id = new.id;
  return null;
end;
$$;

create trigger courses_translate_true_false
after update of language on public.courses
for each row when (old.language is distinct from new.language)
execute function private.translate_true_false();

-- --------------------------------------------------------------- submission

-- Returns what is missing. An empty list means the course was submitted.
create function private.submit_course(p_course_id uuid)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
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
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and not exists (
        select 1 from public.answer_keys k where k.question_id = q.id)
    ) then 'missing_answer' end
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
$$;

-- Withdraws a submission, or takes a published course back for editing.
create function private.return_course_to_draft(p_course_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.courses c set status = 'draft'
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status in ('pending_review', 'published')
    and private.is_permanent_user();
  if not found then
    raise exception 'Course cannot be returned' using errcode = '42501';
  end if;
end;
$$;

-- --------------------------------------------------------------- moderation

create function private.require_admin()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
end;
$$;

-- p_submitted_at is the submission the admin looked at. If the creator
-- resubmitted since then, or another admin was faster, it raises CT001.
-- Otherwise unseen content could be published.
create function private.review_course(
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
      then coalesce(c.published_at, now()) else c.published_at end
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

create function private.remove_course(p_course_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'A removal needs a reason' using errcode = '22023';
  end if;

  update public.courses c
  set status = 'rejected', rejection_reason = btrim(p_reason), reviewed_at = now()
  where c.id = p_course_id and c.status = 'published';
  if not found then
    raise exception 'The course changed' using errcode = 'CT001';
  end if;

  update public.reports r set status = 'resolved', resolved_at = now()
  where r.course_id = p_course_id and r.status = 'open';
end;
$$;

create function private.dismiss_report(p_report_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  -- Closing it twice is harmless.
  update public.reports r set status = 'dismissed', resolved_at = now()
  where r.id = p_report_id and r.status = 'open';
end;
$$;

-- Only for people who created a course, one at a time.
create function private.get_creator_email(p_user_id uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  return (
    select u.email from auth.users u
    where u.id = p_user_id
      and exists (select 1 from public.courses c where c.creator_id = u.id)
  );
end;
$$;

-- -------------------------------------------------------------- learner lists

-- Admins can read every course, so the block must also be checked here.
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
  l.cover_video_id
from public.courses c
join public.profiles p on p.id = c.creator_id
cross join lateral (
  select
    count(*)::int as lesson_count,
    (array_agg(l.youtube_video_id order by s.position, l.position))[1]
      as cover_video_id
  from public.sections s
  join public.lessons l on l.section_id = s.id
  where s.course_id = c.id
) l
where c.status = 'published'
  and c.creator_id not in (
    select b.creator_id from public.blocked_creators b
    where b.user_id = (select auth.uid())
  );

-- As in Phase 2, without courses of blocked creators.
create or replace function private.get_my_learning()
returns table (
  course_id uuid,
  title text,
  language text,
  cover_video_id text,
  lesson_count int,
  completed_count int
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
    case when c.status = 'published' then
      (array_agg(l.youtube_video_id order by s.position, l.position))[1]
    end,
    count(l.id)::int,
    count(lp.completed_at)::int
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

-- ----------------------------------------------------------------- wrappers

create function public.reorder_sections(p_course_id uuid, p_ids uuid[])
returns void language sql set search_path = ''
as $$ select private.reorder_sections(p_course_id, p_ids); $$;

create function public.reorder_lessons(p_section_id uuid, p_ids uuid[])
returns void language sql set search_path = ''
as $$ select private.reorder_lessons(p_section_id, p_ids); $$;

create function public.save_quiz(p_lesson_id uuid, p_quiz jsonb)
returns void language sql set search_path = ''
as $$ select private.save_quiz(p_lesson_id, p_quiz); $$;

create function public.submit_course(p_course_id uuid)
returns text[] language sql set search_path = ''
as $$ select private.submit_course(p_course_id); $$;

create function public.return_course_to_draft(p_course_id uuid)
returns void language sql set search_path = ''
as $$ select private.return_course_to_draft(p_course_id); $$;

create function public.review_course(
  p_course_id uuid,
  p_approve boolean,
  p_reason text,
  p_submitted_at timestamptz
)
returns void language sql set search_path = ''
as $$
  select private.review_course(p_course_id, p_approve, p_reason, p_submitted_at);
$$;

create function public.remove_course(p_course_id uuid, p_reason text)
returns void language sql set search_path = ''
as $$ select private.remove_course(p_course_id, p_reason); $$;

create function public.dismiss_report(p_report_id uuid)
returns void language sql set search_path = ''
as $$ select private.dismiss_report(p_report_id); $$;

create function public.get_creator_email(p_user_id uuid)
returns text language sql stable set search_path = ''
as $$ select private.get_creator_email(p_user_id); $$;

revoke all on function
  private.can_edit_course(uuid), private.can_edit_section(uuid),
  private.can_create_courses(), private.set_section_position(),
  private.set_lesson_position(), private.true_false_label(text, boolean),
  private.translate_true_false(), private.require_admin(),
  private.reorder_sections(uuid, uuid[]), public.reorder_sections(uuid, uuid[]),
  private.reorder_lessons(uuid, uuid[]), public.reorder_lessons(uuid, uuid[]),
  private.save_quiz(uuid, jsonb), public.save_quiz(uuid, jsonb),
  private.submit_course(uuid), public.submit_course(uuid),
  private.return_course_to_draft(uuid), public.return_course_to_draft(uuid),
  private.review_course(uuid, boolean, text, timestamptz),
  public.review_course(uuid, boolean, text, timestamptz),
  private.remove_course(uuid, text), public.remove_course(uuid, text),
  private.dismiss_report(uuid), public.dismiss_report(uuid),
  private.get_creator_email(uuid), public.get_creator_email(uuid)
  from public, anon, authenticated;
-- The three helpers are used by policies, which run as the caller.
grant execute on function
  private.can_edit_course(uuid), private.can_edit_section(uuid),
  private.can_create_courses(),
  private.reorder_sections(uuid, uuid[]), public.reorder_sections(uuid, uuid[]),
  private.reorder_lessons(uuid, uuid[]), public.reorder_lessons(uuid, uuid[]),
  private.save_quiz(uuid, jsonb), public.save_quiz(uuid, jsonb),
  private.submit_course(uuid), public.submit_course(uuid),
  private.return_course_to_draft(uuid), public.return_course_to_draft(uuid),
  private.review_course(uuid, boolean, text, timestamptz),
  public.review_course(uuid, boolean, text, timestamptz),
  private.remove_course(uuid, text), public.remove_course(uuid, text),
  private.dismiss_report(uuid), public.dismiss_report(uuid),
  private.get_creator_email(uuid), public.get_creator_email(uuid)
  to authenticated;
