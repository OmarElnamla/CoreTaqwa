-- Limits quiz attempts, and starts a lesson again when its video changes.

-- ---------------------------------------------------------- changed videos

-- The seconds watched belong to the old video. Completion is permanent, so
-- completed lessons keep everything.
create function private.reset_watched_seconds()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.lesson_progress lp
  set watched = '{}', watched_at = null
  where lp.lesson_id = new.id and lp.completed_at is null;
  return null;
end;
$$;

revoke all on function private.reset_watched_seconds()
  from public, anon, authenticated;

create trigger lessons_reset_watched_seconds
after update of youtube_video_id on public.lessons
for each row when (old.youtube_video_id is distinct from new.youtube_video_id)
execute function private.reset_watched_seconds();

-- ------------------------------------------------------------ quiz attempts

-- Finds the newest attempts of one user in all lessons.
create index quiz_attempts_user_created_idx
  on public.quiz_attempts (user_id, created_at desc);

-- As in Phase 3, with at most 30 attempts in an hour. More raise CT002.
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
  v_results jsonb;
  v_score int;
  v_passed boolean;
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
  if (
    select count(*) from public.quiz_attempts a
    where a.user_id = v_user_id and a.created_at > now() - interval '1 hour'
  ) >= 30 then
    raise exception 'Too many attempts' using errcode = 'CT002';
  end if;

  -- IDs are compared as text, so a malformed one is simply not a match.
  select
    count(*),
    count(c.id),
    count(*) filter (where c.id = k.choice_id),
    jsonb_object_agg(q.id, coalesce(c.id = k.choice_id, false))
      filter (where q.id is not null)
  into v_total, v_answered, v_correct, v_results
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

  -- Rounded down, so 69.9% does not pass a 70% quiz.
  v_score := v_correct * 100 / v_total;
  select v_score >= l.pass_percent into v_passed
  from public.lessons l where l.id = p_lesson_id;

  -- Trying the quiz also starts the lesson.
  insert into public.lesson_progress (user_id, lesson_id)
  values (v_user_id, p_lesson_id)
  on conflict (user_id, lesson_id) do nothing;
  perform 1 from public.lesson_progress lp
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  for update;

  insert into public.quiz_attempts
    (user_id, lesson_id, correct_count, question_count, score_percent, passed)
  values (v_user_id, p_lesson_id, v_correct, v_total, v_score, v_passed);

  return query select v_score, v_passed,
    private.complete_lesson_if_done(v_user_id, p_lesson_id), v_results;
end;
$$;
