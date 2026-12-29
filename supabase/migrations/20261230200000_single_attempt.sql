-- A creator can allow only one attempt at a quiz (FR-69).

alter table public.lessons
  add column single_attempt boolean not null default false;
grant select (single_attempt), insert (single_attempt), update (single_attempt)
  on public.lessons to authenticated;

-- As before, and refuses a second attempt. The lock above the check makes
-- parallel requests wait for each other.
CREATE OR REPLACE FUNCTION private.submit_quiz(p_lesson_id uuid, p_answers jsonb)
 RETURNS TABLE(score_percent integer, passed boolean, completed boolean, results jsonb)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  if exists (
    select 1 from public.lessons l
    join public.quiz_attempts a on a.lesson_id = l.id and a.user_id = v_user_id
    where l.id = p_lesson_id and l.single_attempt
  ) then
    raise exception 'The only attempt is used' using errcode = 'CT007';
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
$function$;
