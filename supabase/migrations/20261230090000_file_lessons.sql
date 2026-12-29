-- Phase 12: a lesson can be the creator's own video (MP4) or sound (MP3)
-- without YouTube (FR-66), and any color for intro pages (FR-65).

alter table public.lessons
  add column is_media boolean not null default false,
  add constraint lessons_media_has_no_video
    check (not is_media or (youtube_video_id is null and not is_book));
grant insert (is_media), update (is_media) on public.lessons to authenticated;

-- The type of a file on Google Drive is not in its address.
alter table public.lesson_files
  add column is_audio boolean not null default false;
update public.lesson_files set is_audio = true where path ~ '\.(mp3|m4a)$';
grant insert (is_audio) on public.lesson_files to authenticated;

create or replace function private.check_lesson_file()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_book boolean;
  v_is_quiz boolean;
  v_course_id uuid;
begin
  -- This runs before the policy, and must not tell anything about other courses.
  if auth.uid() is not null and not private.can_edit_lesson(new.lesson_id) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;

  -- The lock makes two files at the same moment wait for each other.
  select l.is_book, l.youtube_video_id is null and not l.is_book and not l.is_media,
    s.course_id
  into v_is_book, v_is_quiz, v_course_id
  from public.lessons l join public.sections s on s.id = l.section_id
  where l.id = new.lesson_id
  for update of l;
  if (new.kind = 'book') <> v_is_book or v_is_quiz
    or split_part(new.path, '/', 1) <> v_course_id::text
    or (
      select count(*) from public.lesson_files f
      where f.lesson_id = new.lesson_id
    ) >= 5
  then
    raise exception 'Invalid file' using errcode = '22023';
  end if;
  -- An upload shows its type.
  if new.path is not null then
    new.is_audio := new.path ~ '\.(mp3|m4a)$';
  end if;

  -- Another book has other pages. What is complete stays complete.
  if new.kind = 'book' then
    update public.lesson_progress lp
    set pages = '{}', page_count = null, last_page = null, watched_at = null
    where lp.lesson_id = new.lesson_id and lp.completed_at is null;
  end if;
  return new;
end;
$$;

create or replace function private.course_contents(p_course_id uuid)
returns table (lesson_count integer, quiz_count integer, cover_video_id text)
language sql
stable security definer rows 1
set search_path = ''
as $$
  select
    (count(*) filter (
      where l.youtube_video_id is not null or l.is_book or l.is_media))::int,
    (count(*) filter (
      where l.youtube_video_id is null and not l.is_book and not l.is_media))::int,
    case when min(c.opens_at) is null or min(c.opens_at) <= now() then
      (array_agg(l.youtube_video_id order by s.position, l.position)
        filter (where l.youtube_video_id is not null))[1]
    end
  from public.courses c
  join public.sections s on s.course_id = c.id
  join public.lessons l on l.section_id = s.id
  where c.id = p_course_id;
$$;

create or replace function private.complete_lesson_if_done(p_user_id uuid, p_lesson_id uuid)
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
        when lp.watched_at is not null
          or (l.youtube_video_id is null and not l.is_book and not l.is_media)
        then now()
      end
      when lp.watched_at is not null
        and (l.youtube_video_id is not null or l.is_book or l.is_media)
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

-- As before, and a lesson without YouTube needs a file.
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
        and not l.is_book and not l.is_media
        and not exists (
          select 1 from public.questions q where q.lesson_id = l.id)
    ) then 'empty_quiz' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_book and not exists (
        select 1 from public.lesson_files f
        where f.lesson_id = l.id and f.kind = 'book')
    ) then 'empty_book' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_media and not exists (
        select 1 from public.lesson_files f where f.lesson_id = l.id)
    ) then 'empty_lesson' end,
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
$$;

-- A color from the app's list, or any other one.
alter table public.course_intros
  drop constraint course_intros_color_check,
  add constraint course_intros_color_check check (
    color in ('teal', 'blue', 'plum', 'clay', 'olive', 'slate')
    or color ~ '^#[0-9A-F]{6}$'
  );
