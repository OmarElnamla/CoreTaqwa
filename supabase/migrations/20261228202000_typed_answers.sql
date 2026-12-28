-- Phase 7: typed answers, which the creator of the course marks.
--
-- An attempt with typed answers waits: it has no score and passes nothing
-- until the creator has marked all of them.

alter table public.quiz_attempts
  alter column score_percent drop not null,
  alter column passed drop not null,
  add constraint quiz_attempts_score_when_marked
    check ((score_percent is null) = (passed is null));

-- One waiting attempt per user and lesson.
create unique index quiz_attempts_waiting_idx
  on public.quiz_attempts (user_id, lesson_id) where passed is null;
-- What a creator still has to mark, oldest first.
create index quiz_attempts_to_mark_idx
  on public.quiz_attempts (lesson_id, created_at) where passed is null;

-- The answers of attempts that have a typed one. Question and answer are
-- copies, because the creator may change the quiz before marking.
create table public.attempt_answers (
  attempt_id uuid not null references public.quiz_attempts (id) on delete cascade,
  position int not null check (position >= 0),
  prompt text not null,
  answer text not null check (char_length(answer) between 1 and 1000),
  is_typed boolean not null,
  -- Null until a typed answer is marked.
  is_right boolean,
  primary key (attempt_id, position),
  constraint attempt_answers_choices_are_graded check (is_typed or is_right is not null)
);

alter table public.attempt_answers enable row level security;
revoke all on public.attempt_answers from anon, authenticated;
grant select on public.attempt_answers to authenticated;

create policy "Read the answers of own attempts"
on public.attempt_answers for select
to authenticated
using (exists (
  select 1 from public.quiz_attempts a
  where a.id = attempt_id and a.user_id = (select auth.uid())
));

-- ---------------------------------------------------------------- learners

-- As before, with typed answers. CT004: an attempt is waiting already.
create or replace function private.submit_quiz(p_lesson_id uuid, p_answers jsonb)
returns table (
  score_percent int,
  passed boolean,
  completed boolean,
  results jsonb
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_total int;
  v_answered int;
  v_correct int;
  v_typed int;
  v_results jsonb;
  v_score int;
  v_passed boolean;
  v_attempt_id uuid;
begin
  if v_user_id is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  if not private.is_published_lesson(p_lesson_id) then
    raise exception 'Lesson is not available' using errcode = '42501';
  end if;

  if p_answers is null or jsonb_typeof(p_answers) <> 'object' then
    raise exception 'Invalid answers' using errcode = '22023';
  end if;

  -- One attempt at a time, so that parallel requests are all counted.
  perform pg_advisory_xact_lock(
    hashtextextended('submit_quiz:' || v_user_id, 0)
  );
  if exists (
    select 1 from public.quiz_attempts a
    where a.user_id = v_user_id and a.lesson_id = p_lesson_id
      and a.passed is null
  ) then
    raise exception 'An attempt is waiting' using errcode = 'CT004';
  end if;
  if (
    select count(*) from public.quiz_attempts a
    where a.user_id = v_user_id and a.created_at > now() - interval '1 hour'
  ) >= 30 then
    raise exception 'Too many attempts' using errcode = 'CT002';
  end if;

  -- IDs are compared as text, so a malformed one is simply not a match.
  -- A typed answer has no result yet: null.
  select
    count(*),
    count(*) filter (where case when q.type = 'typed'
      then char_length(btrim(p_answers ->> q.id::text)) between 1 and 1000
      else c.id is not null end),
    count(*) filter (where c.id = k.choice_id),
    count(*) filter (where q.type = 'typed'),
    jsonb_object_agg(q.id, case when q.type <> 'typed'
      then coalesce(c.id = k.choice_id, false) end)
      filter (where q.id is not null)
  into v_total, v_answered, v_correct, v_typed, v_results
  from public.questions q
  left join public.answer_keys k on k.question_id = q.id
  left join public.answer_choices c
    on c.question_id = q.id and c.id::text = p_answers ->> q.id::text
  where q.lesson_id = p_lesson_id;

  -- Also refuses a lesson without a quiz, and answers to other questions.
  if v_total = 0 or v_answered <> v_total
    or (select count(*) from jsonb_object_keys(p_answers)) <> v_total
  then
    raise exception 'Invalid answers' using errcode = '22023';
  end if;

  if v_typed = 0 then
    -- Rounded down, so 69.9% does not pass a 70% quiz.
    v_score := v_correct * 100 / v_total;
    select v_score >= l.pass_percent into v_passed
    from public.lessons l where l.id = p_lesson_id;
  end if;

  -- Trying the quiz also starts the lesson.
  insert into public.lesson_progress (user_id, lesson_id)
  values (v_user_id, p_lesson_id)
  on conflict (user_id, lesson_id) do nothing;
  perform 1 from public.lesson_progress lp
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  for update;

  insert into public.quiz_attempts
    (user_id, lesson_id, correct_count, question_count, score_percent, passed)
  values (v_user_id, p_lesson_id, v_correct, v_total, v_score, v_passed)
  returning id into v_attempt_id;

  if v_typed > 0 then
    insert into public.attempt_answers
      (attempt_id, position, prompt, answer, is_typed, is_right)
    select v_attempt_id, q.position, q.prompt,
      coalesce(c.label, btrim(p_answers ->> q.id::text)),
      q.type = 'typed',
      case when q.type <> 'typed' then coalesce(c.id = k.choice_id, false) end
    from public.questions q
    left join public.answer_keys k on k.question_id = q.id
    left join public.answer_choices c
      on c.question_id = q.id and c.id::text = p_answers ->> q.id::text
    where q.lesson_id = p_lesson_id;
  end if;

  return query select v_score, v_passed,
    private.complete_lesson_if_done(v_user_id, p_lesson_id), v_results;
end;
$$;

-- ---------------------------------------------------------------- creators

-- Typed answers in the caller's own courses, oldest first. It never tells who
-- the learner is.
create function private.get_attempts_to_mark(p_offset int, p_limit int)
returns table (
  attempt_id uuid,
  course_title text,
  lesson_title text,
  language text,
  submitted_at timestamptz,
  answers jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  select a.id, c.title, l.title, c.language, a.created_at, (
    select jsonb_agg(jsonb_build_object(
      'position', t.position, 'prompt', t.prompt, 'answer', t.answer)
      order by t.position)
    from public.attempt_answers t
    where t.attempt_id = a.id and t.is_typed
  )
  from public.quiz_attempts a
  join public.lessons l on l.id = a.lesson_id
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where a.passed is null
    and c.creator_id = (select auth.uid())
    and (select private.is_permanent_user())
  order by a.created_at, a.id
  offset greatest(p_offset, 0)
  limit least(greatest(p_limit, 0), 50);
$$;

-- p_marks maps the position of every typed answer to true or false.
-- CT001: it was marked already, for example on another phone.
create function private.mark_attempt(p_attempt_id uuid, p_marks jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.quiz_attempts;
  v_pass_percent int;
  v_typed int;
  v_marked int;
  v_right int;
  v_score int;
begin
  select a.* into v_attempt
  from public.quiz_attempts a
  join public.lessons l on l.id = a.lesson_id
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where a.id = p_attempt_id and c.creator_id = auth.uid()
  for update of a;
  if not found or not private.is_permanent_user() then
    raise exception 'Attempt cannot be marked' using errcode = '42501';
  end if;
  if v_attempt.passed is not null then
    raise exception 'Already marked' using errcode = 'CT001';
  end if;
  if p_marks is null or jsonb_typeof(p_marks) <> 'object' then
    raise exception 'Invalid marks' using errcode = '22023';
  end if;

  select count(*),
    count(*) filter (where jsonb_typeof(p_marks -> t.position::text) = 'boolean')
  into v_typed, v_marked
  from public.attempt_answers t
  where t.attempt_id = p_attempt_id and t.is_typed;
  if v_marked <> v_typed
    or (select count(*) from jsonb_object_keys(p_marks)) <> v_typed
  then
    raise exception 'Invalid marks' using errcode = '22023';
  end if;

  update public.attempt_answers t
  set is_right = (p_marks ->> t.position::text)::boolean
  where t.attempt_id = p_attempt_id and t.is_typed;

  select count(*) into v_right from public.attempt_answers t
  where t.attempt_id = p_attempt_id and t.is_right;
  select l.pass_percent into v_pass_percent
  from public.lessons l where l.id = v_attempt.lesson_id;
  v_score := v_right * 100 / v_attempt.question_count;

  update public.quiz_attempts a
  set correct_count = v_right, score_percent = v_score,
    passed = v_score >= v_pass_percent
  where a.id = p_attempt_id;

  perform private.complete_lesson_if_done(v_attempt.user_id, v_attempt.lesson_id);
end;
$$;

-- As in Phase 4. A typed question has no choices and no correct answer.
create or replace function private.save_quiz(p_lesson_id uuid, p_quiz jsonb)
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
    if v_type = 'typed' then
      insert into public.questions (lesson_id, type, prompt, position)
      values (p_lesson_id, v_type, v_question ->> 'prompt', v_index);
      continue;
    end if;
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

-- As in Phase 6, but a typed question needs no correct answer.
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

create function public.get_attempts_to_mark(p_offset int, p_limit int)
returns table (
  attempt_id uuid,
  course_title text,
  lesson_title text,
  language text,
  submitted_at timestamptz,
  answers jsonb
)
language sql stable set search_path = ''
as $$ select * from private.get_attempts_to_mark(p_offset, p_limit); $$;

create function public.mark_attempt(p_attempt_id uuid, p_marks jsonb)
returns void language sql set search_path = ''
as $$ select private.mark_attempt(p_attempt_id, p_marks); $$;

revoke all on function
  private.get_attempts_to_mark(int, int), public.get_attempts_to_mark(int, int),
  private.mark_attempt(uuid, jsonb), public.mark_attempt(uuid, jsonb)
  from public, anon, authenticated;
grant execute on function
  private.get_attempts_to_mark(int, int), public.get_attempts_to_mark(int, int),
  private.mark_attempt(uuid, jsonb), public.mark_attempt(uuid, jsonb)
  to authenticated;
