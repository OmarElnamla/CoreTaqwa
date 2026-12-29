-- Phase 12: typed questions in entrance exams (FR-58). The creator marks them
-- together with the typed answers of quizzes, without the learner's name.
-- Until then the learner waits, and the lessons stay hidden.

alter table public.entrance_questions drop constraint entrance_questions_type_check;

alter table public.entrance_attempts
  -- Attempts of quizzes and exams share one list for the creator.
  add column mark_id uuid not null unique default gen_random_uuid(),
  add column is_waiting boolean not null default false,
  add column score int check (score between 0 and 100),
  add column passed boolean;
create unique index entrance_attempts_waiting_idx
  on public.entrance_attempts (user_id, course_id) where is_waiting;
create index entrance_attempts_to_mark_idx
  on public.entrance_attempts (course_id, attempted_at) where is_waiting;

create table public.entrance_attempt_answers (
  attempt_id bigint not null references public.entrance_attempts (id) on delete cascade,
  position int not null check (position >= 0),
  prompt text not null,
  answer text not null check (char_length(answer) between 1 and 1000),
  is_typed boolean not null,
  is_right boolean,
  primary key (attempt_id, position),
  constraint entrance_answers_choices_are_graded check (is_typed or is_right is not null)
);
alter table public.entrance_attempt_answers enable row level security;
-- Nobody reads it directly. The functions below show what is needed.
revoke all on public.entrance_attempt_answers from public, anon, authenticated;

create or replace function private.save_entrance_exam(p_course_id uuid, p_exam jsonb, p_pass_percent integer)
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
    if v_type = 'typed' then
      insert into public.entrance_questions (course_id, type, prompt, position)
      values (p_course_id, v_type, v_question ->> 'prompt', v_index);
      continue;
    end if;
    v_choices := case v_type
      when 'true_false' then jsonb_build_array(
        private.true_false_label(v_language, true),
        private.true_false_label(v_language, false))
      else v_question -> 'choices'
    end;
    v_correct := (v_question ->> 'correct')::int;
    if v_type is null or v_choices is null or jsonb_typeof(v_choices) <> 'array'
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

-- score and passed are null while the creator still has to mark the answers.
create or replace function private.submit_entrance_exam(p_course_id uuid, p_answers jsonb)
returns table (score int, passed boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_total int;
  v_answered int;
  v_right int;
  v_typed int;
  v_score int;
  v_passed boolean;
  v_attempt bigint;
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

  -- One attempt at a time, so that parallel requests are all counted.
  perform pg_advisory_xact_lock(hashtextextended('entrance_exam:' || v_user, 0));
  if exists (
    select 1 from public.entrance_attempts a
    where a.user_id = v_user and a.course_id = p_course_id and a.is_waiting
  ) then
    raise exception 'An attempt is waiting' using errcode = 'CT004';
  end if;

  select count(*),
    count(*) filter (where case when q.type = 'typed'
      then char_length(btrim(p_answers ->> q.id::text)) between 1 and 1000
      else p_answers ? q.id::text end),
    count(*) filter (where k.choice_id::text = p_answers ->> q.id::text),
    count(*) filter (where q.type = 'typed')
  into v_total, v_answered, v_right, v_typed
  from public.entrance_questions q
  left join public.entrance_answer_keys k on k.question_id = q.id
  where q.course_id = p_course_id;
  if v_total = 0 then
    raise exception 'No entrance exam' using errcode = '22023';
  end if;
  if v_answered <> v_total
    or (select count(*) from jsonb_object_keys(p_answers)) <> v_total
  then
    raise exception 'Answer every question' using errcode = '22023';
  end if;
  if (select count(*) from public.entrance_attempts a
      where a.user_id = v_user and a.attempted_at > now() - interval '1 hour') >= 10
  then
    raise exception 'Too many attempts' using errcode = 'CT002';
  end if;

  if v_typed = 0 then
    -- Rounded down, so 69.9% does not pass a 70% exam.
    v_score := floor(100.0 * v_right / v_total)::int;
    select v_score >= c.entrance_pass_percent into v_passed
    from public.courses c where c.id = p_course_id;
  end if;
  insert into public.entrance_attempts (user_id, course_id, is_waiting, score, passed)
  values (v_user, p_course_id, v_typed > 0, v_score, v_passed)
  returning id into v_attempt;

  if v_typed > 0 then
    -- A choice that is not one of the question's is a wrong answer.
    insert into public.entrance_attempt_answers
      (attempt_id, position, prompt, answer, is_typed, is_right)
    select v_attempt, q.position, q.prompt,
      case when q.type = 'typed' then btrim(p_answers ->> q.id::text)
        else coalesce(c.label, '-') end,
      q.type = 'typed',
      case when q.type <> 'typed' then coalesce(c.id = k.choice_id, false) end
    from public.entrance_questions q
    left join public.entrance_answer_keys k on k.question_id = q.id
    left join public.entrance_choices c
      on c.question_id = q.id and c.id::text = p_answers ->> q.id::text
    where q.course_id = p_course_id;
  elsif v_passed then
    insert into public.entrance_passes (user_id, course_id)
    values (v_user, p_course_id) on conflict do nothing;
  end if;
  return query select v_score, v_passed;
end;
$$;

-- The caller's newest attempt that waits or has a result.
create function private.get_my_entrance(p_course_id uuid)
returns table (is_waiting boolean, score int, passed boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select a.is_waiting, a.score, a.passed
  from public.entrance_attempts a
  where a.course_id = p_course_id and a.user_id = (select auth.uid())
    and (a.is_waiting or a.passed is not null)
  order by a.id desc limit 1;
$$;
create function public.get_my_entrance(p_course_id uuid)
returns table (is_waiting boolean, score int, passed boolean)
language sql stable set search_path = ''
as $$ select * from private.get_my_entrance(p_course_id); $$;

-- Quizzes and entrance exams, oldest first. An exam has an empty lesson title.
create or replace function private.get_attempts_to_mark(p_offset integer, p_limit integer)
returns table (attempt_id uuid, course_title text, lesson_title text, language text,
  submitted_at timestamptz, answers jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select w.id, w.course_title, w.lesson_title, w.language, w.submitted_at, w.answers
  from (
    select a.id, c.title as course_title, l.title as lesson_title, c.language,
      a.created_at as submitted_at, (
        select jsonb_agg(jsonb_build_object(
          'position', t.position, 'prompt', t.prompt, 'answer', t.answer)
          order by t.position)
        from public.attempt_answers t
        where t.attempt_id = a.id and t.is_typed
      ) as answers
    from public.quiz_attempts a
    join public.lessons l on l.id = a.lesson_id
    join public.sections s on s.id = l.section_id
    join public.courses c on c.id = s.course_id
    where a.passed is null and c.creator_id = (select auth.uid())
    union all
    select a.mark_id, c.title, '', c.language, a.attempted_at, (
        select jsonb_agg(jsonb_build_object(
          'position', t.position, 'prompt', t.prompt, 'answer', t.answer)
          order by t.position)
        from public.entrance_attempt_answers t
        where t.attempt_id = a.id and t.is_typed
      )
    from public.entrance_attempts a
    join public.courses c on c.id = a.course_id
    where a.is_waiting and c.creator_id = (select auth.uid())
  ) w
  where (select private.is_permanent_user())
  order by w.submitted_at, w.id
  offset greatest(p_offset, 0)
  limit least(greatest(p_limit, 0), 50);
$$;

create function private.mark_entrance_attempt(p_mark_id uuid, p_marks jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.entrance_attempts;
  v_pass int;
  v_typed int;
  v_marked int;
  v_score int;
begin
  select a.* into v_attempt
  from public.entrance_attempts a
  join public.courses c on c.id = a.course_id
  where a.mark_id = p_mark_id and c.creator_id = auth.uid()
  for update of a;
  if not found or not private.is_permanent_user() then
    raise exception 'Attempt cannot be marked' using errcode = '42501';
  end if;
  if not v_attempt.is_waiting then
    raise exception 'Already marked' using errcode = 'CT001';
  end if;
  if p_marks is null or jsonb_typeof(p_marks) <> 'object' then
    raise exception 'Invalid marks' using errcode = '22023';
  end if;
  select count(*),
    count(*) filter (where jsonb_typeof(p_marks -> t.position::text) = 'boolean')
  into v_typed, v_marked
  from public.entrance_attempt_answers t
  where t.attempt_id = v_attempt.id and t.is_typed;
  if v_marked <> v_typed
    or (select count(*) from jsonb_object_keys(p_marks)) <> v_typed
  then
    raise exception 'Invalid marks' using errcode = '22023';
  end if;

  select floor(100.0 * count(*) filter (where case when t.is_typed
      then (p_marks ->> t.position::text)::boolean else t.is_right end) / count(*))::int
  into v_score
  from public.entrance_attempt_answers t where t.attempt_id = v_attempt.id;
  select c.entrance_pass_percent into v_pass
  from public.courses c where c.id = v_attempt.course_id;
  update public.entrance_attempts a
  set is_waiting = false, score = v_score, passed = v_score >= v_pass
  where a.id = v_attempt.id;
  if v_score >= v_pass then
    insert into public.entrance_passes (user_id, course_id)
    values (v_attempt.user_id, v_attempt.course_id) on conflict do nothing;
  end if;
  -- What people wrote is not needed any more.
  delete from public.entrance_attempt_answers t where t.attempt_id = v_attempt.id;
end;
$$;

create or replace function public.mark_attempt(p_attempt_id uuid, p_marks jsonb)
returns void
language plpgsql
set search_path = ''
as $$
begin
  if private.is_entrance_attempt(p_attempt_id) then
    perform private.mark_entrance_attempt(p_attempt_id, p_marks);
  else
    perform private.mark_attempt(p_attempt_id, p_marks);
  end if;
end;
$$;
create function private.is_entrance_attempt(p_mark_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.entrance_attempts a where a.mark_id = p_mark_id); $$;

revoke all on function private.get_my_entrance(uuid), public.get_my_entrance(uuid),
  private.mark_entrance_attempt(uuid, jsonb), private.is_entrance_attempt(uuid)
  from public, anon, authenticated;
grant execute on function private.get_my_entrance(uuid), public.get_my_entrance(uuid),
  private.mark_entrance_attempt(uuid, jsonb), private.is_entrance_attempt(uuid)
  to authenticated;
