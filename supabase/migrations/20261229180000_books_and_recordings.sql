-- Phase 11: books in courses (FR-62) and recordings to download (FR-63).
--
-- A book is a lesson without a video. Its file, or its link to Google Drive, is
-- in lesson_files. A lesson with a video can have recordings of its creator.

alter table public.lessons
  add column is_book boolean not null default false,
  add constraint lessons_book_has_no_video
    check (not is_book or youtube_video_id is null);
grant insert (is_book) on public.lessons to authenticated;

create table public.lesson_files (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons (id) on delete cascade,
  kind text not null check (kind in ('book', 'recording')),
  title text not null check (char_length(btrim(title)) between 1 and 100),
  -- Either a public file on Google Drive or an uploaded file.
  drive_id text check (drive_id ~ '^[A-Za-z0-9_-]{20,100}$'),
  path text unique,
  created_at timestamptz not null default now(),
  constraint lesson_files_one_place check (num_nonnulls(drive_id, path) = 1),
  constraint lesson_files_path_check check (
    path ~ case kind
      when 'book' then '^[0-9a-f-]{36}/[0-9a-f-]{36}\.pdf$'
      else '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(mp3|m4a|mp4)$'
    end
  )
);
create index lesson_files_lesson_idx on public.lesson_files (lesson_id);
create unique index lesson_files_one_book
  on public.lesson_files (lesson_id) where kind = 'book';
alter table public.lesson_files enable row level security;
revoke all on public.lesson_files from public, anon, authenticated;
grant select, delete on public.lesson_files to authenticated;
grant insert (lesson_id, kind, title, drive_id, path)
  on public.lesson_files to authenticated;

create function private.can_edit_lesson(p_lesson_id uuid)
returns boolean
language sql
security definer
set search_path = ''
as $$
  select coalesce(
    (select private.can_edit_section(l.section_id)
     from public.lessons l where l.id = p_lesson_id),
    false
  );
$$;

-- The same people as for the lesson itself: its own policy decides.
create policy "Read files of readable lessons"
on public.lesson_files for select to authenticated
using (exists (select 1 from public.lessons l where l.id = lesson_id));

create policy "Add files to own editable courses"
on public.lesson_files for insert to authenticated
with check (private.can_edit_lesson(lesson_id));

create policy "Remove files from own editable courses"
on public.lesson_files for delete to authenticated
using (private.can_edit_lesson(lesson_id));

-- The right kind for the lesson, in the folder of its own course, and not too
-- many.
create function private.check_lesson_file()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_book boolean;
  v_has_video boolean;
  v_course_id uuid;
begin
  -- This runs before the policy, and must not tell anything about other courses.
  if auth.uid() is not null and not private.can_edit_lesson(new.lesson_id) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;

  -- The lock makes two files at the same moment wait for each other.
  select l.is_book, l.youtube_video_id is not null, s.course_id
  into v_is_book, v_has_video, v_course_id
  from public.lessons l join public.sections s on s.id = l.section_id
  where l.id = new.lesson_id
  for update of l;
  if (new.kind = 'book' and not v_is_book)
    or (new.kind = 'recording' and not v_has_video)
    or split_part(new.path, '/', 1) <> v_course_id::text
    or (
      select count(*) from public.lesson_files f
      where f.lesson_id = new.lesson_id
    ) >= 5
  then
    raise exception 'Invalid file' using errcode = '22023';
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
create trigger lesson_files_check
before insert on public.lesson_files
for each row execute function private.check_lesson_file();

-- ------------------------------------------------------------------ storage

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('course-files', 'course-files', false, 52428800, array[
  'application/pdf', 'audio/mpeg', 'audio/mp4', 'video/mp4', 'image/jpeg'
]);

create function private.course_of_file(p_name text)
returns uuid
language sql
immutable
set search_path = ''
as $$
  select case
    when p_name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[0-9a-f-]{36}\.(pdf|mp3|m4a|mp4|jpg)$'
    then split_part(p_name, '/', 1)::uuid
  end;
$$;

create function private.owns_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.courses c
    where c.id = private.course_of_file(p_name) and c.creator_id = auth.uid()
  );
$$;

-- Everyone shares 1 GB on the free plan, so each creator gets 200 MB.
create function private.can_upload_file(p_name text)
returns boolean
language sql
security definer
set search_path = ''
as $$
  select coalesce(private.can_edit_course(private.course_of_file(p_name)), false)
    and private.can_create_courses()
    and (
      select coalesce(sum((o.metadata ->> 'size')::bigint), 0)
      from storage.objects o
      join public.courses c on c.id = private.course_of_file(o.name)
      where o.bucket_id = 'course-files' and c.creator_id = auth.uid()
    ) < 200 * 1024 * 1024;
$$;

create policy "Creators upload files for their editable courses"
on storage.objects for insert to authenticated
with check (bucket_id = 'course-files' and private.can_upload_file(name));

create policy "Creators remove files of their editable courses"
on storage.objects for delete to authenticated
using (
  bucket_id = 'course-files'
  and coalesce(private.can_edit_course(private.course_of_file(name)), false)
);

create policy "Read files of readable lessons, and own files"
on storage.objects for select to authenticated
using (
  bucket_id = 'course-files'
  and (
    private.owns_file(name)
    or exists (select 1 from public.lesson_files f where f.path = name)
  )
);

-- ----------------------------------------------------------- pages of a book

alter table public.lesson_progress
  add column pages int4multirange not null default '{}',
  add column pages_read integer not null
    generated always as (private.range_seconds(pages)) stored,
  add column page_count integer check (page_count between 1 and 10000),
  add column last_page integer check (last_page between 1 and page_count);

-- Saves which pages were open. 90% of them finish the book, like a video.
create function private.save_book_progress(
  p_lesson_id uuid, p_pages int[], p_last_page integer, p_page_count integer
)
returns table (pages_read integer, completed boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_new int4multirange;
  v_read integer;
begin
  if v_user_id is null or not private.is_published_lesson(p_lesson_id)
    or not exists (
      select 1 from public.lessons l where l.id = p_lesson_id and l.is_book)
  then
    raise exception 'Book is not available' using errcode = '42501';
  end if;
  if p_page_count is null or p_page_count not between 1 and 10000
    or p_last_page is null or p_last_page not between 1 and p_page_count
    or p_pages is null or cardinality(p_pages) > 10000
  then
    raise exception 'Invalid progress' using errcode = '22023';
  end if;
  select range_agg(int4range(p, p + 1)) into v_new
  from unnest(p_pages) p where p between 1 and p_page_count;

  insert into public.lesson_progress (user_id, lesson_id)
  values (v_user_id, p_lesson_id)
  on conflict (user_id, lesson_id) do nothing;
  update public.lesson_progress lp
  set pages = (lp.pages + coalesce(v_new, '{}'))
      * int4multirange(int4range(1, p_page_count + 1)),
    page_count = p_page_count,
    last_page = p_last_page,
    last_saved_at = now()
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  returning lp.pages_read into v_read;
  if v_read * 10 >= p_page_count * 9 then
    update public.lesson_progress lp
    set watched_at = coalesce(lp.watched_at, now())
    where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id;
  end if;
  return query select v_read,
    private.complete_lesson_if_done(v_user_id, p_lesson_id);
end;
$$;

create function public.save_book_progress(
  p_lesson_id uuid, p_pages int[], p_last_page integer, p_page_count integer
)
returns table (pages_read integer, completed boolean)
language sql set search_path = ''
as $$
  select * from private.save_book_progress(
    p_lesson_id, p_pages, p_last_page, p_page_count);
$$;

-- --------------------------------------- what already knew videos and quizzes

-- A book counts as a lesson.
create or replace function private.course_contents(p_course_id uuid)
returns TABLE(lesson_count integer, quiz_count integer, cover_video_id text)
language sql
stable security definer rows 1
set search_path = ''
AS $$
  select
    (count(*) filter (where l.youtube_video_id is not null or l.is_book))::int,
    (count(*) filter (where l.youtube_video_id is null and not l.is_book))::int,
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
AS $$
  update public.lesson_progress lp
  set completed_at = coalesce(
    lp.completed_at,
    case
      when exists (
        select 1 from public.quiz_attempts a
        where a.user_id = p_user_id and a.lesson_id = p_lesson_id and a.passed
      ) then case
        when lp.watched_at is not null
          or (l.youtube_video_id is null and not l.is_book)
        then now()
      end
      when lp.watched_at is not null
        and (l.youtube_video_id is not null or l.is_book)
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

create or replace function private.submit_course(p_course_id uuid)
returns text[]
language plpgsql
security definer
set search_path = ''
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
      where s.course_id = p_course_id and l.youtube_video_id is null and not l.is_book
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

-- ---------------------------------------------------------- files left behind

-- Files that nothing uses for a day: their course or account was deleted. The
-- function clean-files removes them, because only the storage service can.
create function public.unused_course_files()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select o.name from storage.objects o
  where o.bucket_id = 'course-files'
    and o.created_at < now() - interval '1 day'
    and not exists (select 1 from public.lesson_files f where f.path = o.name)
  limit 500;
$$;

revoke all on function
  private.can_edit_lesson(uuid), private.check_lesson_file(),
  private.course_of_file(text), private.owns_file(text),
  private.can_upload_file(text),
  private.save_book_progress(uuid, int[], integer, integer),
  public.save_book_progress(uuid, int[], integer, integer),
  public.unused_course_files()
  from public, anon, authenticated;
grant execute on function
  private.can_edit_lesson(uuid), private.course_of_file(text),
  private.owns_file(text), private.can_upload_file(text),
  private.save_book_progress(uuid, int[], integer, integer),
  public.save_book_progress(uuid, int[], integer, integer)
  to authenticated;
grant execute on function public.unused_course_files() to service_role;
