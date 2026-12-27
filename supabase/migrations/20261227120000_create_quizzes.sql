-- Phase 3: quizzes, graded on the server.
-- Creators write quizzes in Phase 4. Until then app users can only read them.

create type public.question_type as enum ('multiple_choice', 'true_false');

-- ----------------------------------------------------------------- tables

-- Ignored when the lesson has no questions.
alter table public.lessons
  add column pass_percent smallint not null default 70
    check (pass_percent between 1 and 100);

-- When 90% of the video was reached. The video length is not stored, so this
-- cannot be worked out later, when the quiz is passed.
alter table public.lesson_progress add column watched_at timestamptz;
update public.lesson_progress set watched_at = completed_at;

create table public.questions (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons (id) on delete cascade,
  type public.question_type not null,
  prompt text not null check (char_length(btrim(prompt)) between 1 and 500),
  position int not null check (position >= 0),

  constraint questions_position_unique unique (lesson_id, position)
);

-- Learners read this table, so nothing in it may hint at the correct choice.
create table public.answer_choices (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.questions (id) on delete cascade,
  label text not null check (char_length(btrim(label)) between 1 and 200),
  position int not null check (position >= 0),

  constraint answer_choices_position_unique unique (question_id, position),
  -- Needed by the foreign key of answer_keys.
  constraint answer_choices_question_unique unique (question_id, id)
);

-- The correct answers. Learners can never read them.
create table public.answer_keys (
  question_id uuid primary key references public.questions (id) on delete cascade,
  choice_id uuid not null,

  -- The correct choice must belong to its own question.
  constraint answer_keys_choice_fkey foreign key (question_id, choice_id)
    references public.answer_choices (question_id, id) on delete cascade
);

create table public.quiz_attempts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  lesson_id uuid not null references public.lessons (id) on delete cascade,
  correct_count int not null check (correct_count >= 0),
  question_count int not null check (question_count > 0),
  score_percent smallint not null check (score_percent between 0 and 100),
  passed boolean not null,
  created_at timestamptz not null default now()
);

create index quiz_attempts_user_lesson_idx
  on public.quiz_attempts (user_id, lesson_id, created_at desc);
create index quiz_attempts_lesson_idx on public.quiz_attempts (lesson_id);

-- ----------------------------------------------------------- grants and RLS

alter table public.questions enable row level security;
alter table public.answer_choices enable row level security;
alter table public.answer_keys enable row level security;
alter table public.quiz_attempts enable row level security;

revoke all on public.questions, public.answer_choices, public.answer_keys,
  public.quiz_attempts from public, anon, authenticated;
grant select on public.questions, public.answer_choices, public.answer_keys,
  public.quiz_attempts to authenticated;

-- The inner queries obey the policies of their tables, so visibility follows
-- the course.
create policy "Read questions of readable courses"
on public.questions for select
to authenticated
using (exists (select 1 from public.lessons l where l.id = lesson_id));

create policy "Read choices of readable courses"
on public.answer_choices for select
to authenticated
using (exists (select 1 from public.questions q where q.id = question_id));

-- Being able to read the course is not enough here.
create policy "Read answers of own courses, or all as admin"
on public.answer_keys for select
to authenticated
using (
  (select private.is_admin())
  or (
    (select private.is_permanent_user())
    and exists (
      select 1
      from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      join public.courses c on c.id = s.course_id
      where q.id = question_id and c.creator_id = (select auth.uid())
    )
  )
);

create policy "Read own attempts"
on public.quiz_attempts for select
to authenticated
using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------- completion

-- A lesson is complete when it is watched and its quiz, if any, was passed.
-- Completion is permanent. Call this while holding the lock on the progress
-- row, so that a video and a quiz finishing together cannot miss each other.
create function private.complete_lesson_if_done(p_user_id uuid, p_lesson_id uuid)
returns boolean
language sql
security definer
set search_path = ''
as $$
  update public.lesson_progress lp
  set completed_at = coalesce(
    lp.completed_at,
    case
      when lp.watched_at is not null and (
        not exists (
          select 1 from public.questions q where q.lesson_id = p_lesson_id
        )
        or exists (
          select 1 from public.quiz_attempts a
          where a.user_id = p_user_id and a.lesson_id = p_lesson_id and a.passed
        )
      ) then now()
    end
  )
  where lp.user_id = p_user_id and lp.lesson_id = p_lesson_id
  returning lp.completed_at is not null;
$$;

create function private.is_published_lesson(p_lesson_id uuid)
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
    where l.id = p_lesson_id and c.status = 'published'
  );
$$;

-- ---------------------------------------------------------- watch tracking

-- Replaces the Phase 2 version: reaching 90% now sets watched_at, and the
-- result says so in "is_watched". The rest is unchanged.
drop function public.save_watch_progress(uuid, jsonb, int);
drop function private.save_watch_progress(uuid, jsonb, int);

create function private.save_watch_progress(
  p_lesson_id uuid,
  p_ranges jsonb,
  p_duration_seconds int
)
returns table (
  watched_seconds int,
  is_watched boolean,
  completed boolean,
  accepted boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_row public.lesson_progress;
  v_merged int4multirange;
  v_allowed numeric;
  v_completed boolean;
begin
  if v_user_id is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  if not private.is_published_lesson(p_lesson_id) then
    raise exception 'Lesson is not available' using errcode = '42501';
  end if;

  if p_duration_seconds is null or p_duration_seconds not between 1 and 86400
    or p_ranges is null or jsonb_typeof(p_ranges) <> 'array'
    or jsonb_array_length(p_ranges) > 500
  then
    raise exception 'Invalid progress' using errcode = '22023';
  end if;

  insert into public.lesson_progress (user_id, lesson_id)
  values (v_user_id, p_lesson_id)
  on conflict (user_id, lesson_id) do nothing;

  -- The lock makes two saves at the same moment wait for each other.
  select * into v_row from public.lesson_progress lp
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  for update;

  select range_agg(int4range((r ->> 0)::int, (r ->> 1)::int)) into v_merged
  from jsonb_array_elements(p_ranges) as r;
  -- Nothing outside the video counts.
  v_merged := v_row.watched + coalesce(v_merged, '{}')
    * int4multirange(int4range(0, p_duration_seconds));

  -- YouTube plays at up to 2x speed. 10 extra seconds allow for slow networks.
  v_allowed := 2 * extract(epoch from now() - v_row.last_saved_at) + 10;
  if private.range_seconds(v_merged) - v_row.watched_seconds > v_allowed then
    return query select v_row.watched_seconds, v_row.watched_at is not null,
      v_row.completed_at is not null, false;
    return;
  end if;

  update public.lesson_progress lp
  set watched = v_merged,
    last_saved_at = now(),
    watched_at = coalesce(
      lp.watched_at,
      case
        when private.range_seconds(v_merged) * 10 >= p_duration_seconds * 9
        then now()
      end
    )
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  returning * into v_row;
  v_completed := private.complete_lesson_if_done(v_user_id, p_lesson_id);

  return query select v_row.watched_seconds, v_row.watched_at is not null,
    v_completed, true;
end;
$$;

create function public.save_watch_progress(
  p_lesson_id uuid,
  p_ranges jsonb,
  p_duration_seconds int
)
returns table (
  watched_seconds int,
  is_watched boolean,
  completed boolean,
  accepted boolean
)
language sql
set search_path = ''
as $$
  select * from private.save_watch_progress(
    p_lesson_id, p_ranges, p_duration_seconds
  );
$$;

-- ------------------------------------------------------------------ grading

-- Grades the caller's answers, for example {"<question id>": "<choice id>"}.
-- Every question needs an answer. "results" says which questions were right,
-- for example {"<question id>": true}, and never which choice was correct.
create function private.submit_quiz(p_lesson_id uuid, p_answers jsonb)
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

create function public.submit_quiz(p_lesson_id uuid, p_answers jsonb)
returns table (
  score_percent int,
  passed boolean,
  completed boolean,
  results jsonb
)
language sql
set search_path = ''
as $$
  select * from private.submit_quiz(p_lesson_id, p_answers);
$$;

-- The two helpers are for the functions above only.
revoke all on function
  private.complete_lesson_if_done(uuid, uuid), private.is_published_lesson(uuid),
  private.save_watch_progress(uuid, jsonb, int),
  public.save_watch_progress(uuid, jsonb, int),
  private.submit_quiz(uuid, jsonb), public.submit_quiz(uuid, jsonb)
  from public, anon, authenticated;
grant execute on function
  private.save_watch_progress(uuid, jsonb, int),
  public.save_watch_progress(uuid, jsonb, int),
  private.submit_quiz(uuid, jsonb), public.submit_quiz(uuid, jsonb)
  to authenticated;
