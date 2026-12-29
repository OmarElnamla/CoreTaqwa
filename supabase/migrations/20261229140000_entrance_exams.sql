-- Phase 10: an entrance exam for a course. The owner asked for it on
-- 2026-12-29: to enter the course you must pass it. Until then the lessons of
-- that course are not readable, and progress and quizzes are refused.
-- Known risk: YouTube's developer policies (III.F.3.b) forbid gating a video
-- behind an action other than pressing play. The owner decided to build it;
-- see docs/phase-10-checklist.md.
--
-- The exam has its own tables, so lesson counts, progress, certificates and
-- Trending stay exactly as they are. It has multiple choice and true/false
-- questions only, so that it is graded at once. Correct answers live only in
-- entrance_answer_keys, which learners cannot read.

alter table public.courses
  add column entrance_pass_percent int not null default 70
    check (entrance_pass_percent between 1 and 100);

create table public.entrance_questions (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses (id) on delete cascade,
  type public.question_type not null check (type in ('multiple_choice', 'true_false')),
  prompt text not null check (char_length(btrim(prompt)) between 1 and 500),
  position int not null check (position >= 0),
  constraint entrance_questions_position_unique unique (course_id, position)
);
create index entrance_questions_course_idx on public.entrance_questions (course_id);

create table public.entrance_choices (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.entrance_questions (id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 200),
  position int not null check (position >= 0),
  constraint entrance_choices_position_unique unique (question_id, position),
  constraint entrance_choices_question_unique unique (question_id, id)
);

create table public.entrance_answer_keys (
  question_id uuid primary key references public.entrance_questions (id) on delete cascade,
  choice_id uuid not null,
  constraint entrance_answer_keys_choice_fk foreign key (question_id, choice_id)
    references public.entrance_choices (question_id, id) on delete cascade
);

-- Who passed. A pass stays when the creator changes the exam later.
create table public.entrance_passes (
  user_id uuid not null references public.profiles (id) on delete cascade,
  course_id uuid not null references public.courses (id) on delete cascade,
  passed_at timestamptz not null default now(),
  primary key (user_id, course_id)
);
create index entrance_passes_course_idx on public.entrance_passes (course_id);

-- Only for the limit on attempts. No answers are kept.
create table public.entrance_attempts (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  course_id uuid not null references public.courses (id) on delete cascade,
  attempted_at timestamptz not null default now()
);
create index entrance_attempts_user_idx on public.entrance_attempts (user_id, attempted_at);

alter table public.entrance_questions enable row level security;
alter table public.entrance_choices enable row level security;
alter table public.entrance_answer_keys enable row level security;
alter table public.entrance_passes enable row level security;
alter table public.entrance_attempts enable row level security;
revoke all on public.entrance_questions, public.entrance_choices,
  public.entrance_answer_keys, public.entrance_passes, public.entrance_attempts
  from public, anon, authenticated;
grant select on public.entrance_questions, public.entrance_choices,
  public.entrance_answer_keys, public.entrance_passes to authenticated;

-- Readable with the course. The courses policy decides who sees the course.
create policy "Read entrance questions of readable courses"
on public.entrance_questions for select to authenticated
using (exists (select 1 from public.courses c where c.id = course_id));
create policy "Read entrance choices of readable courses"
on public.entrance_choices for select to authenticated
using (exists (select 1 from public.entrance_questions q where q.id = question_id));
create policy "Read entrance answers of own courses, or all as admin"
on public.entrance_answer_keys for select to authenticated
using (
  (select private.is_admin())
  or (
    (select private.is_permanent_user())
    and exists (
      select 1 from public.entrance_questions q
      join public.courses c on c.id = q.course_id
      where q.id = question_id and c.creator_id = (select auth.uid())
    )
  )
);
create policy "Read own entrance passes"
on public.entrance_passes for select to authenticated
using (user_id = (select auth.uid()));

-- ------------------------------------------------------------------ the gate
-- True when the caller may open the lessons of the course: the course has no
-- entrance exam, the caller passed it, owns the course or is an admin.
create function private.has_entered(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (select 1 from public.entrance_questions q where q.course_id = p_course_id)
    or exists (
      select 1 from public.entrance_passes p
      where p.course_id = p_course_id and p.user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.creator_id = (select auth.uid())
    )
    or private.is_admin();
$$;

drop policy "Read lessons of readable courses that have opened" on public.lessons;
create policy "Read lessons of readable courses that have opened and were entered"
on public.lessons for select to authenticated
using (exists (
  select 1 from public.sections s
  join public.courses c on c.id = s.course_id
  where s.id = section_id
    and (
      c.creator_id = (select auth.uid())
      or (select private.is_admin())
      or (
        (c.opens_at is null or c.opens_at <= now())
        and private.has_entered(c.id)
      )
    )
));

-- Progress and quizzes check this, so they are refused before the exam too.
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
      and private.has_entered(c.id)
  );
$$;

-- -------------------------------------------------------------- the creator
-- Replaces the exam. An empty list removes it.
create function private.save_entrance_exam(p_course_id uuid, p_exam jsonb, p_pass_percent int)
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
  if not private.can_edit_course(p_course_id) then
    raise exception 'Course cannot be edited' using errcode = '42501';
  end if;
  if p_exam is null or jsonb_typeof(p_exam) <> 'array'
    or jsonb_array_length(p_exam) > 50
    or p_pass_percent is null or p_pass_percent not between 1 and 100
  then
    raise exception 'Invalid exam' using errcode = '22023';
  end if;

  select c.language into v_language from public.courses c where c.id = p_course_id;
  update public.courses set entrance_pass_percent = p_pass_percent where id = p_course_id;
  delete from public.entrance_questions q where q.course_id = p_course_id;

  for v_question, v_index in
    select q.value, q.ordinality - 1 from jsonb_array_elements(p_exam) with ordinality q
  loop
    v_type := (v_question ->> 'type')::public.question_type;
    if v_type is null or v_type = 'typed' then
      raise exception 'Invalid question' using errcode = '22023';
    end if;
    v_choices := case v_type
      when 'true_false' then jsonb_build_array(
        private.true_false_label(v_language, true),
        private.true_false_label(v_language, false))
      else v_question -> 'choices'
    end;
    v_correct := (v_question ->> 'correct')::int;
    if v_choices is null or jsonb_typeof(v_choices) <> 'array'
      or jsonb_array_length(v_choices) not between 2 and 6
      or v_correct is null
      or v_correct not between 0 and jsonb_array_length(v_choices) - 1
    then
      raise exception 'Invalid question' using errcode = '22023';
    end if;
    insert into public.entrance_questions (course_id, type, prompt, position)
    values (p_course_id, v_type, v_question ->> 'prompt', v_index)
    returning id into v_question_id;
    insert into public.entrance_choices (question_id, label, position)
    select v_question_id, c.value, c.ordinality - 1
    from jsonb_array_elements_text(v_choices) with ordinality c;
    insert into public.entrance_answer_keys (question_id, choice_id)
    select v_question_id, a.id from public.entrance_choices a
    where a.question_id = v_question_id and a.position = v_correct;
  end loop;
end;
$$;

-- -------------------------------------------------------------- the learner
-- p_answers: {"<question id>": "<choice id>", ...}. Every question must be
-- answered. Returns only the score and whether it passed, never which answer
-- was right. At most 10 attempts an hour across all entrance exams.
create function private.submit_entrance_exam(p_course_id uuid, p_answers jsonb)
returns table (score int, passed boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_total int;
  v_right int;
  v_score int;
  v_pass int;
begin
  if v_user is null or not exists (
    select 1 from public.courses c
    where c.id = p_course_id
      and c.status = 'published'
      and (c.opens_at is null or c.opens_at <= now())
      and (c.closes_at is null or c.closes_at > now())
  ) then
    raise exception 'Course not available' using errcode = '42501';
  end if;
  if p_answers is null or jsonb_typeof(p_answers) <> 'object' then
    raise exception 'Invalid answers' using errcode = '22023';
  end if;
  select count(*) into v_total from public.entrance_questions q where q.course_id = p_course_id;
  if v_total = 0 then
    raise exception 'No entrance exam' using errcode = '22023';
  end if;
  if (select count(*) from public.entrance_questions q
      where q.course_id = p_course_id and p_answers ? q.id::text) <> v_total
    or (select count(*) from jsonb_object_keys(p_answers)) <> v_total
  then
    raise exception 'Answer every question' using errcode = '22023';
  end if;
  if (select count(*) from public.entrance_attempts a
      where a.user_id = v_user and a.attempted_at > now() - interval '1 hour') >= 10
  then
    raise exception 'Too many attempts' using errcode = 'CT002';
  end if;
  insert into public.entrance_attempts (user_id, course_id) values (v_user, p_course_id);

  select count(*) into v_right
  from public.entrance_questions q
  join public.entrance_answer_keys k on k.question_id = q.id
  where q.course_id = p_course_id and k.choice_id::text = p_answers ->> q.id::text;

  -- Rounded down, so 69.9% does not pass a 70% exam.
  v_score := floor(100.0 * v_right / v_total)::int;
  select c.entrance_pass_percent into v_pass from public.courses c where c.id = p_course_id;
  if v_score >= v_pass then
    insert into public.entrance_passes (user_id, course_id)
    values (v_user, p_course_id) on conflict do nothing;
  end if;
  return query select v_score, v_score >= v_pass;
end;
$$;

create function public.save_entrance_exam(p_course_id uuid, p_exam jsonb, p_pass_percent int)
returns void language sql set search_path = ''
as $$ select private.save_entrance_exam(p_course_id, p_exam, p_pass_percent); $$;
create function public.submit_entrance_exam(p_course_id uuid, p_answers jsonb)
returns table (score int, passed boolean) language sql set search_path = ''
as $$ select * from private.submit_entrance_exam(p_course_id, p_answers); $$;

revoke all on function private.has_entered(uuid),
  private.save_entrance_exam(uuid, jsonb, int), public.save_entrance_exam(uuid, jsonb, int),
  private.submit_entrance_exam(uuid, jsonb), public.submit_entrance_exam(uuid, jsonb)
  from public, anon, authenticated;
grant execute on function private.has_entered(uuid),
  private.save_entrance_exam(uuid, jsonb, int), public.save_entrance_exam(uuid, jsonb, int),
  private.submit_entrance_exam(uuid, jsonb), public.submit_entrance_exam(uuid, jsonb)
  to authenticated;
