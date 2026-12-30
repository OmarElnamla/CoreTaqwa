-- Phase 13: practising wrong answers, private notes, a study streak, the hardest
-- questions, copying a course, checking a certificate, and days for reminders.

-- ------------------------------------------------ results of each question
-- The first and the latest answer to a question with choices: right or wrong.
create table public.question_results (
  user_id uuid not null references auth.users (id) on delete cascade,
  question_id uuid not null references public.questions (id) on delete cascade,
  first_right boolean not null,
  last_right boolean not null,
  answered_at timestamptz not null default now(),
  primary key (user_id, question_id)
);
create index question_results_question_idx on public.question_results (question_id);
alter table public.question_results enable row level security;
revoke all on public.question_results from public, anon, authenticated;
grant select on public.question_results to authenticated;
create policy "Read own results" on public.question_results for select
to authenticated using (user_id = (select auth.uid()));

-- ------------------------------------------------------------ study times
-- Quizzes and book pages only. Watching never counts: YouTube forbids rewards
-- for it. A quarter of an hour, so that days fit every time zone.
create table private.study_times (
  user_id uuid not null references auth.users (id) on delete cascade,
  studied_at timestamptz not null,
  primary key (user_id, studied_at)
);
alter table private.study_times enable row level security;
revoke all on private.study_times from public, anon, authenticated;

create function private.note_study()
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.study_times (user_id, studied_at)
  select auth.uid(), date_bin('15 minutes', now(), 'epoch'::timestamptz)
  where auth.uid() is not null
  on conflict do nothing;
$$;
revoke all on function private.note_study() from public, anon, authenticated;

-- Days in a row, until today or yesterday, on the user's own clock.
create function private.get_my_streak(p_offset_minutes integer)
returns table (days integer, is_today boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with clock as (
    select make_interval(mins =>
      least(greatest(coalesce(p_offset_minutes, 0), -840), 840)) as shift
  ),
  studied as (
    select distinct ((t.studied_at at time zone 'UTC') + c.shift)::date as day
    from private.study_times t, clock c
    where t.user_id = (select auth.uid())
  ),
  today as (
    select ((now() at time zone 'UTC') + shift)::date as day from clock
  ),
  start as (
    select max(s.day) as day from studied s, today t
    where s.day between t.day - 1 and t.day
  ),
  numbered as (
    select s.day, (row_number() over (order by s.day desc) - 1)::integer as place
    from studied s, start where s.day <= start.day
  )
  select
    (select count(*)::integer from numbered n, start where start.day - n.day = n.place),
    exists (select 1 from studied s, today t where s.day = t.day);
$$;
create function public.get_my_streak(p_offset_minutes integer)
returns table (days integer, is_today boolean)
language sql stable set search_path = ''
as $$ select * from private.get_my_streak(p_offset_minutes); $$;

-- As before, and remembers the results and the time.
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

  -- Only whether each choice was right, never which one was chosen.
  insert into public.question_results (user_id, question_id, first_right, last_right)
  select v_user_id, r.key::uuid, r.value::boolean, r.value::boolean
  from jsonb_each(v_results) r where jsonb_typeof(r.value) = 'boolean'
  on conflict (user_id, question_id) do update
    set last_right = excluded.last_right, answered_at = now();
  perform private.note_study();

  return query select v_score, v_passed,
    private.complete_lesson_if_done(v_user_id, p_lesson_id), v_results;
end;
$function$
;


-- As before, and remembers the time.
CREATE OR REPLACE FUNCTION private.save_book_progress(p_lesson_id uuid, p_pages integer[], p_last_page integer, p_page_count integer)
 RETURNS TABLE(pages_read integer, completed boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
  if v_new is not null then
    perform private.note_study();
  end if;
  return query select v_read,
    private.complete_lesson_if_done(v_user_id, p_lesson_id);
end;
$function$
;


-- --------------------------------------------------------------- practice
-- Only a question that the user got wrong. Says right or wrong, as a quiz does.
create function private.practice_question(p_question_id uuid, p_choice_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_right boolean;
begin
  if not exists (
    select 1 from public.question_results r
    join public.questions q on q.id = r.question_id
    where r.user_id = auth.uid() and r.question_id = p_question_id
      and not r.last_right and private.is_published_lesson(q.lesson_id)
  ) then
    raise exception 'Question is not available' using errcode = '42501';
  end if;
  select k.choice_id = c.id into v_right
  from public.answer_choices c
  join public.answer_keys k on k.question_id = c.question_id
  where c.id = p_choice_id and c.question_id = p_question_id;
  if v_right is null then
    raise exception 'Invalid answer' using errcode = '22023';
  end if;
  if v_right then
    update public.question_results r
    set last_right = true, answered_at = now()
    where r.user_id = auth.uid() and r.question_id = p_question_id;
  end if;
  perform private.note_study();
  return v_right;
end;
$$;
create function public.practice_question(p_question_id uuid, p_choice_id uuid)
returns boolean
language sql set search_path = ''
as $$ select private.practice_question(p_question_id, p_choice_id); $$;

-- ------------------------------------------------------------------ notes
create table public.lesson_notes (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  lesson_id uuid not null references public.lessons (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  updated_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
create index lesson_notes_lesson_idx on public.lesson_notes (lesson_id);
alter table public.lesson_notes enable row level security;
revoke all on public.lesson_notes from public, anon, authenticated;
grant select, delete on public.lesson_notes to authenticated;
grant insert (lesson_id, body), update (body, updated_at)
  on public.lesson_notes to authenticated;
create policy "Read own notes" on public.lesson_notes for select
to authenticated using (user_id = (select auth.uid()));
create policy "Write notes for readable lessons" on public.lesson_notes for insert
to authenticated with check (
  user_id = (select auth.uid())
  and exists (select 1 from public.lessons l where l.id = lesson_id)
);
create policy "Change own notes" on public.lesson_notes for update
to authenticated using (user_id = (select auth.uid()))
with check (user_id = (select auth.uid()));
create policy "Delete own notes" on public.lesson_notes for delete
to authenticated using (user_id = (select auth.uid()));

-- An empty text removes the note.
create function public.save_note(p_lesson_id uuid, p_body text)
returns void
language plpgsql
set search_path = ''
as $$
begin
  if btrim(coalesce(p_body, '')) = '' then
    delete from public.lesson_notes n
    where n.lesson_id = p_lesson_id and n.user_id = auth.uid();
    return;
  end if;
  insert into public.lesson_notes (lesson_id, body)
  values (p_lesson_id, btrim(p_body))
  on conflict (user_id, lesson_id) do update
    set body = excluded.body, updated_at = now();
end;
$$;

-- ------------------------------------------------------ hardest questions
-- By the first answer of each learner. At least 3, so nobody can be guessed.
create function private.get_hardest_questions(p_course_id uuid)
returns table (prompt text, lesson_title text, learner_count integer, wrong_percent integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.can_see_course_stats(p_course_id) then
    raise exception 'Not your course' using errcode = '42501';
  end if;
  return query
  select q.prompt, l.title, count(*)::integer,
    (count(*) filter (where not r.first_right) * 100 / count(*))::integer as wrong
  from public.question_results r
  join public.questions q on q.id = r.question_id
  join public.lessons l on l.id = q.lesson_id
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where c.id = p_course_id and r.user_id <> c.creator_id
  group by q.id, l.id
  having count(*) >= 3 and bool_or(not r.first_right)
  order by wrong desc, count(*) desc, q.id
  limit 10;
end;
$$;
create function public.get_hardest_questions(p_course_id uuid)
returns table (prompt text, lesson_title text, learner_count integer, wrong_percent integer)
language sql stable set search_path = ''
as $$ select * from private.get_hardest_questions(p_course_id); $$;

-- ---------------------------------------------------------- copy a course
-- Everything becomes a new draft, except uploaded files and the certificate,
-- which belong to the old course. Days are left out, because they have passed.
create function private.copy_course(p_course_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old public.courses;
  v_new uuid;
  v_section record;
  v_section_id uuid;
  v_lesson record;
  v_lesson_id uuid;
  v_question record;
  v_question_id uuid;
begin
  select c.* into v_old from public.courses c
  where c.id = p_course_id and c.creator_id = auth.uid();
  if not found or not private.can_create_courses() then
    raise exception 'Course cannot be copied' using errcode = '42501';
  end if;
  insert into public.courses (creator_id, title, description, language,
    trailer_video_id, open_days, estimated_minutes, entrance_pass_percent)
  values (v_old.creator_id,
    left(v_old.title, 90) || case v_old.language when 'ar' then ' (نسخة)' else ' (copy)' end,
    v_old.description, v_old.language, v_old.trailer_video_id, v_old.open_days,
    v_old.estimated_minutes, v_old.entrance_pass_percent)
  returning id into v_new;
  insert into public.course_intros (course_id, color, tagline, audience, outcomes)
  select v_new, i.color, i.tagline, i.audience, i.outcomes
  from public.course_intros i where i.course_id = p_course_id;
  insert into public.course_groups (course_id, link)
  select v_new, g.link from public.course_groups g where g.course_id = p_course_id;

  for v_question in
    select * from public.entrance_questions q
    where q.course_id = p_course_id order by q.position
  loop
    insert into public.entrance_questions (course_id, type, prompt, position)
    values (v_new, v_question.type, v_question.prompt, v_question.position)
    returning id into v_question_id;
    insert into public.entrance_choices (question_id, label, position)
    select v_question_id, c.label, c.position from public.entrance_choices c
    where c.question_id = v_question.id;
    insert into public.entrance_answer_keys (question_id, choice_id)
    select v_question_id, n.id from public.entrance_answer_keys k
    join public.entrance_choices o on o.id = k.choice_id
    join public.entrance_choices n
      on n.question_id = v_question_id and n.position = o.position
    where k.question_id = v_question.id;
  end loop;

  -- Triggers give sections and lessons their places, in this order.
  for v_section in
    select * from public.sections s where s.course_id = p_course_id order by s.position
  loop
    insert into public.sections (course_id, title) values (v_new, v_section.title)
    returning id into v_section_id;
    for v_lesson in
      select * from public.lessons l where l.section_id = v_section.id order by l.position
    loop
      insert into public.lessons (section_id, title, youtube_video_id, pass_percent,
        is_book, is_media, single_attempt, unlocks_next, read_minutes_from, read_minutes_to)
      values (v_section_id, v_lesson.title, v_lesson.youtube_video_id,
        v_lesson.pass_percent, v_lesson.is_book, v_lesson.is_media,
        v_lesson.single_attempt, v_lesson.unlocks_next, v_lesson.read_minutes_from,
        v_lesson.read_minutes_to)
      returning id into v_lesson_id;
      insert into public.lesson_files (lesson_id, kind, title, drive_id, is_audio)
      select v_lesson_id, f.kind, f.title, f.drive_id, f.is_audio
      from public.lesson_files f
      where f.lesson_id = v_lesson.id and f.drive_id is not null
      order by f.created_at;
      for v_question in
        select * from public.questions q where q.lesson_id = v_lesson.id order by q.position
      loop
        insert into public.questions (lesson_id, type, prompt, position)
        values (v_lesson_id, v_question.type, v_question.prompt, v_question.position)
        returning id into v_question_id;
        insert into public.answer_choices (question_id, label, position)
        select v_question_id, c.label, c.position from public.answer_choices c
        where c.question_id = v_question.id;
        insert into public.answer_keys (question_id, choice_id)
        select v_question_id, n.id from public.answer_keys k
        join public.answer_choices o on o.id = k.choice_id
        join public.answer_choices n
          on n.question_id = v_question_id and n.position = o.position
        where k.question_id = v_question.id;
      end loop;
    end loop;
  end loop;
  return v_new;
end;
$$;
create function public.copy_course(p_course_id uuid)
returns uuid
language sql set search_path = ''
as $$ select private.copy_course(p_course_id); $$;

-- ---------------------------------------------------- check a certificate
alter table public.certificates
  add column code text not null
    default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12)),
  add constraint certificates_code_unique unique (code);
grant select (code) on public.certificates to authenticated;

-- Whoever has the code sees what is written on the certificate.
create function private.check_certificate(p_code text)
returns table (name text, course_title text, course_language text,
  creator_nickname text, created_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select c.name, c.course_title, c.course_language, c.creator_nickname, c.created_at
  from public.certificates c
  where auth.uid() is not null
    and c.code = upper(regexp_replace(coalesce(p_code, ''), '[^0-9A-Fa-f]', '', 'g'));
$$;
create function public.check_certificate(p_code text)
returns table (name text, course_title text, course_language text,
  creator_nickname text, created_at timestamptz)
language sql stable set search_path = ''
as $$ select * from private.check_certificate(p_code); $$;

-- ---------------------------------------------------- days for reminders
-- What the user has not finished in courses they started.
create function private.get_my_due_items()
returns table (lesson_id uuid, lesson_title text, course_id uuid,
  course_title text, due_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select l.id, l.title, c.id, c.title, l.due_at
  from public.lessons l
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where l.due_at > now()
    and private.is_published_lesson(l.id)
    and c.creator_id not in (
      select b.creator_id from public.blocked_creators b
      where b.user_id = (select auth.uid())
    )
    and exists (
      select 1 from public.lesson_progress lp
      join public.lessons l2 on l2.id = lp.lesson_id
      join public.sections s2 on s2.id = l2.section_id
      where s2.course_id = c.id and lp.user_id = (select auth.uid())
    )
    and not exists (
      select 1 from public.lesson_progress lp
      where lp.lesson_id = l.id and lp.user_id = (select auth.uid())
        and lp.completed_at is not null
    )
  order by l.due_at
  limit 30;
$$;
create function public.get_my_due_items()
returns table (lesson_id uuid, lesson_title text, course_id uuid,
  course_title text, due_at timestamptz)
language sql stable set search_path = ''
as $$ select * from private.get_my_due_items(); $$;

do $$
declare
  v_function regprocedure;
begin
  foreach v_function in array array[
    'private.get_my_streak(integer)', 'public.get_my_streak(integer)',
    'private.practice_question(uuid, uuid)', 'public.practice_question(uuid, uuid)',
    'public.save_note(uuid, text)',
    'private.get_hardest_questions(uuid)', 'public.get_hardest_questions(uuid)',
    'private.copy_course(uuid)', 'public.copy_course(uuid)',
    'private.check_certificate(text)', 'public.check_certificate(text)',
    'private.get_my_due_items()', 'public.get_my_due_items()'
  ]::regprocedure[] loop
    execute format('revoke all on function %s from public, anon, authenticated', v_function);
    execute format('grant execute on function %s to authenticated', v_function);
  end loop;
end;
$$;
