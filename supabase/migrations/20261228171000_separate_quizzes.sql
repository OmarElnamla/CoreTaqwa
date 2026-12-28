-- Phase 6: a quiz can stand alone in a course, between the video lessons.
--
-- It is a lesson without a video, so order, progress, attempts and permissions
-- work the same way. It is complete when the quiz is passed.

alter table public.lessons alter column youtube_video_id drop not null;

create or replace function private.complete_lesson_if_done(
  p_user_id uuid,
  p_lesson_id uuid
)
returns boolean
language sql
security definer
set search_path = ''
as $$
  update public.lesson_progress lp
  set completed_at = coalesce(
    lp.completed_at,
    case
      when exists (
        select 1 from public.quiz_attempts a
        where a.user_id = p_user_id and a.lesson_id = p_lesson_id and a.passed
      ) then case
        when lp.watched_at is not null or l.youtube_video_id is null then now()
      end
      when lp.watched_at is not null
        and l.youtube_video_id is not null
        and not exists (
          select 1 from public.questions q where q.lesson_id = p_lesson_id
        )
      then now()
    end
  )
  from public.lessons l
  where l.id = p_lesson_id
    and lp.user_id = p_user_id and lp.lesson_id = p_lesson_id
  returning lp.completed_at is not null;
$$;

-- As in Phase 4, and a separate quiz needs at least one question.
create or replace function private.submit_course(p_course_id uuid)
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
