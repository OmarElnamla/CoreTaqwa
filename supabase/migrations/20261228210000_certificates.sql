-- Phase 7: certificates.
--
-- A learner gets one after passing every quiz of a course. It never depends on
-- watching, because YouTube forbids rewards for viewing videos.

-- One row per saved design. A design never changes: saving makes a new row.
-- So a certificate that was given keeps the design an admin approved, even
-- while the creator works on another one.
create table public.certificate_designs (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses (id) on delete cascade,
  is_current boolean not null default true,
  -- A design drawn by the app, or else an uploaded picture.
  template text check (template in ('classic', 'modern', 'night')),
  -- A PNG in base64, at most about 1.5 MB.
  picture text check (
    char_length(picture) <= 2100000 and picture ~ '^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$'
  ),
  font text not null check (font in ('plex', 'amiri', 'kufi', 'ruqaa')),
  -- Only for an uploaded picture. The middle of the name, and its size, as
  -- parts of the width and height of the picture.
  name_x real not null default 0.5 check (name_x between 0.05 and 0.95),
  name_y real not null default 0.5 check (name_y between 0.05 and 0.95),
  name_size real not null default 0.06 check (name_size between 0.02 and 0.15),
  name_color text not null default '#1B1B1B' check (name_color ~ '^#[0-9A-F]{6}$'),
  created_at timestamptz not null default now(),
  check (num_nonnulls(template, picture) = 1)
);
create unique index certificate_designs_current_key
  on public.certificate_designs (course_id) where is_current;
create index certificate_designs_course_id_idx on public.certificate_designs (course_id);

create table public.certificates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  course_id uuid not null references public.courses (id) on delete cascade,
  design_id uuid not null references public.certificate_designs (id) on delete cascade,
  -- As typed by the learner. Only the learner can read it.
  name text not null
    check (name = btrim(name) and char_length(name) between 2 and 60
      and name !~ '[[:cntrl:]]'),
  -- As they were on the day. A course can change later, or be closed.
  course_title text not null,
  course_language text not null check (course_language in ('ar', 'en')),
  creator_nickname text not null,
  created_at timestamptz not null default now(),
  unique (user_id, course_id)
);
create index certificates_course_id_idx on public.certificates (course_id);
create index certificates_design_id_idx on public.certificates (design_id);

alter table public.certificate_designs enable row level security;
alter table public.certificates enable row level security;
revoke all on public.certificate_designs, public.certificates from anon, authenticated;
-- Both are written by the functions below only.
grant select on public.certificate_designs, public.certificates to authenticated;

create policy "Read own certificates"
on public.certificates for select to authenticated
using (user_id = (select auth.uid()));

create policy "Creators, admins and holders read designs"
on public.certificate_designs for select to authenticated
using (
  (select private.is_admin())
  or exists (
    select 1 from public.courses c
    where c.id = course_id and c.creator_id = (select auth.uid())
  )
  or exists (
    select 1 from public.certificates ct
    where ct.design_id = certificate_designs.id
      and ct.user_id = (select auth.uid())
  )
);

-- ------------------------------------------------------------- for creators

-- Null turns the certificate off.
create function private.save_certificate(p_course_id uuid, p_design jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.can_edit_course(p_course_id) then
    raise exception 'Course cannot be changed' using errcode = '42501';
  end if;

  delete from public.certificate_designs d
  where d.course_id = p_course_id and not exists (
    select 1 from public.certificates ct where ct.design_id = d.id);
  update public.certificate_designs d set is_current = false
  where d.course_id = p_course_id and d.is_current;

  if p_design is null or jsonb_typeof(p_design) = 'null' then
    return;
  end if;
  insert into public.certificate_designs
    (course_id, template, picture, font, name_x, name_y, name_size, name_color)
  values (
    p_course_id, p_design ->> 'template', p_design ->> 'picture',
    p_design ->> 'font',
    coalesce((p_design ->> 'name_x')::real, 0.5),
    coalesce((p_design ->> 'name_y')::real, 0.5),
    coalesce((p_design ->> 'name_size')::real, 0.06),
    coalesce(p_design ->> 'name_color', '#1B1B1B')
  );
end;
$$;

-- ------------------------------------------------------------- for learners

-- How many quizzes an open course with a certificate has, and how many of
-- them the caller passed. No row when the course gives no certificate.
create function private.get_certificate_progress(p_course_id uuid)
returns table (quiz_count int, passed_count int)
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int, count(*) filter (where exists (
    select 1 from public.quiz_attempts a
    where a.lesson_id = l.id and a.user_id = (select auth.uid()) and a.passed
  ))::int
  from public.courses c
  join public.sections s on s.course_id = c.id
  join public.lessons l on l.section_id = s.id
  where c.id = p_course_id
    and (select auth.uid()) is not null
    and c.status = 'published'
    and (c.closes_at is null or c.closes_at > now())
    and exists (select 1 from public.certificate_designs d
      where d.course_id = c.id and d.is_current)
    and exists (select 1 from public.questions q where q.lesson_id = l.id)
  having count(*) > 0;
$$;

-- Gives the caller the certificate. The name cannot be changed later.
create function private.claim_certificate(p_course_id uuid, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_permanent_user() then
    raise exception 'An account is needed' using errcode = '42501';
  end if;
  if not exists (
    select 1 from private.get_certificate_progress(p_course_id) p
    where p.passed_count = p.quiz_count
  ) then
    raise exception 'Not every quiz is passed' using errcode = '42501';
  end if;
  insert into public.certificates (user_id, course_id, design_id, name,
    course_title, course_language, creator_nickname)
  select auth.uid(), c.id, d.id, btrim(p_name), c.title, c.language, p.nickname
  from public.courses c
  join public.profiles p on p.id = c.creator_id
  join public.certificate_designs d on d.course_id = c.id and d.is_current
  where c.id = p_course_id
  -- A second tap, or a second phone, keeps the first name.
  on conflict (user_id, course_id) do nothing;
end;
$$;

-- --------------------------------------- a certificate needs at least one quiz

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
    ) then 'certificate_without_quiz' end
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

create function public.save_certificate(p_course_id uuid, p_design jsonb)
returns void language sql set search_path = ''
as $$ select private.save_certificate(p_course_id, p_design); $$;

create function public.get_certificate_progress(p_course_id uuid)
returns table (quiz_count int, passed_count int)
language sql stable set search_path = ''
as $$ select * from private.get_certificate_progress(p_course_id); $$;

create function public.claim_certificate(p_course_id uuid, p_name text)
returns void language sql set search_path = ''
as $$ select private.claim_certificate(p_course_id, p_name); $$;

revoke all on function
  private.save_certificate(uuid, jsonb), public.save_certificate(uuid, jsonb),
  private.get_certificate_progress(uuid), public.get_certificate_progress(uuid),
  private.claim_certificate(uuid, text), public.claim_certificate(uuid, text)
  from public, anon, authenticated;
grant execute on function
  private.save_certificate(uuid, jsonb), public.save_certificate(uuid, jsonb),
  private.get_certificate_progress(uuid), public.get_certificate_progress(uuid),
  private.claim_certificate(uuid, text), public.claim_certificate(uuid, text)
  to authenticated;
