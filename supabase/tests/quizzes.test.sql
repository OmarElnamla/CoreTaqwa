-- Permission and grading tests for Phase 3.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(45);

insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'creator@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a2', 'learner@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a3', null, true),
  ('00000000-0000-0000-0000-0000000000a4', 'admin@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000a4');

-- Course 1 is published, course 2 is a draft.
insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1',
   'Published', 'en', 'published', now()),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1',
   'Draft', 'en', 'draft', null);
insert into public.sections (id, course_id, title, position) values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Section', 0),
  ('20000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000002', 'Section', 0);
-- Lessons 1 and 3 have a quiz, lesson 2 has none, lesson 4 is a draft.
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'Quiz', 'jNQXAC9IVRw', 0),
  ('30000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000001', 'No quiz', 'jNQXAC9IVRw', 1),
  ('30000000-0000-0000-0000-000000000003', '20000000-0000-0000-0000-000000000001', 'Easy quiz', 'jNQXAC9IVRw', 2),
  ('30000000-0000-0000-0000-000000000004', '20000000-0000-0000-0000-000000000002', 'Draft', 'jNQXAC9IVRw', 0);
update public.lessons set pass_percent = 33
  where id = '30000000-0000-0000-0000-000000000003';

-- Question "LQ" is question Q of lesson L. Its choices end in 1 (right) and 2.
insert into public.questions (id, lesson_id, type, prompt, position)
select ('40000000-0000-0000-0000-0000000000' || l || q)::uuid,
  ('30000000-0000-0000-0000-00000000000' || l)::uuid,
  case q when 1 then 'true_false' else 'multiple_choice' end::public.question_type,
  'Question', q
from unnest(array[1, 3, 4]) l, generate_series(1, 3) q;
insert into public.answer_choices (id, question_id, label, position)
select ('50000000-0000-0000-0000-000000000' || right(q.id::text, 2) || n)::uuid, q.id, 'Choice', n
from public.questions q, generate_series(1, 2) n
where q.id::text like '40000000-%';
insert into public.answer_keys (question_id, choice_id)
select question_id, id from public.answer_choices
where id::text like '50000000-%1';

create function pg_temp.login(user_id text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', user_id, 'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
-- "12" answers question 1 with choice 1 and question 2 with choice 2.
create function pg_temp.answers(lesson int, picks text) returns jsonb language sql as $$
  select jsonb_object_agg(
    '40000000-0000-0000-0000-0000000000' || lesson || i,
    '50000000-0000-0000-0000-000000000' || lesson || i || substr(picks, i, 1))
  from generate_series(1, length(picks)) i;
$$;
create function pg_temp.submit(lesson int, answers jsonb) returns text language sql as $$
  select format(
    'select score_percent, passed, completed from public.submit_quiz(%L, %L)',
    '30000000-0000-0000-0000-00000000000' || lesson, answers);
$$;
create function pg_temp.watch(lesson int, ranges text) returns text language sql as $$
  select format(
    'select is_watched, completed from public.save_watch_progress(%L, %L, 10)',
    '30000000-0000-0000-0000-00000000000' || lesson, ranges);
$$;
-- Only this test's rows, so sample data does not matter.
create function pg_temp.visible(tbl text) returns int language plpgsql as $$
declare n int;
begin
  execute format('select count(*) from public.%I t where t::text ~ ''[45]0{7}-''', tbl) into n;
  return n;
end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- ------------------------------------------------------------ constraints
select throws_ok(
  $$update public.answer_keys set choice_id = '50000000-0000-0000-0000-000000000121'
    where question_id = '40000000-0000-0000-0000-000000000011'$$,
  '23503', null, 'the correct choice must belong to its own question');
select throws_ok(
  $$insert into public.answer_keys (question_id, choice_id)
    values ('40000000-0000-0000-0000-000000000011', '50000000-0000-0000-0000-000000000112')$$,
  '23505', null, 'a question has one correct answer');
select throws_ok(
  $$update public.lessons set pass_percent = 0
    where id = '30000000-0000-0000-0000-000000000001'$$,
  '23514', null, 'the pass mark is at least 1');
select throws_ok(
  $$update public.questions set prompt = ' '
    where id = '40000000-0000-0000-0000-000000000011'$$,
  '23514', null, 'a question needs text');

-- -------------------------------------------------------------- no session
set local role anon;
select throws_ok('select * from public.questions', '42501', null, 'no session: questions');
select throws_ok('select * from public.answer_choices', '42501', null, 'no session: choices');
select throws_ok('select * from public.answer_keys', '42501', null, 'no session: answers');
select throws_ok('select * from public.quiz_attempts', '42501', null, 'no session: attempts');
select throws_ok(pg_temp.submit(1, pg_temp.answers(1, '111')), '42501', null,
  'no session: submitting');
reset role;

-- ------------------------------------------------------------------- guest
select pg_temp.login('00000000-0000-0000-0000-0000000000a3', true);
set local role authenticated;
select is(pg_temp.visible('questions'), 6, 'learners see questions of published courses only');
select is(pg_temp.visible('answer_choices'), 12, 'and only their choices');
select is_empty('select * from public.answer_keys', 'a guest never sees a correct answer');
select throws_ok(
  $$insert into public.quiz_attempts
      (user_id, lesson_id, correct_count, question_count, score_percent, passed)
    values (auth.uid(), '30000000-0000-0000-0000-000000000001', 3, 3, 100, true)$$,
  '42501', null, 'cannot write a score');
select throws_ok($$insert into public.answer_keys (question_id, choice_id)
    values ('40000000-0000-0000-0000-000000000011', '50000000-0000-0000-0000-000000000112')$$,
  '42501', null, 'cannot write an answer key');
select throws_ok($$update public.answer_choices set label = 'x'$$,
  '42501', null, 'cannot edit choices');
select throws_ok('delete from public.questions', '42501', null, 'cannot delete questions');
select throws_ok($$update public.lesson_progress set watched_at = now()$$,
  '42501', null, 'cannot mark a video as watched directly');
select throws_ok(
  $$select private.complete_lesson_if_done(auth.uid(), '30000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'cannot call the completion helper');

-- Refused answers.
select throws_ok(pg_temp.submit(1, pg_temp.answers(1, '11')), '22023', null,
  'every question needs an answer');
select throws_ok(pg_temp.submit(1, pg_temp.answers(1, '111') || pg_temp.answers(3, '1')),
  '22023', null, 'answers to another quiz are refused');
select throws_ok(
  pg_temp.submit(1, pg_temp.answers(1, '111') ||
    '{"40000000-0000-0000-0000-000000000011": "50000000-0000-0000-0000-000000000121"}'),
  '22023', null, 'a choice of another question is refused');
select throws_ok(
  pg_temp.submit(1, pg_temp.answers(1, '111') ||
    '{"40000000-0000-0000-0000-000000000011": "nonsense"}'),
  '22023', null, 'a malformed choice is refused');
select throws_ok(pg_temp.submit(1, '[]'), '22023', null, 'a list is not a set of answers');
select throws_ok(pg_temp.submit(2, '{}'), '22023', null, 'a lesson without a quiz is refused');
select throws_ok(pg_temp.submit(4, pg_temp.answers(4, '111')), '42501', null,
  'a draft quiz cannot be taken');
select is_empty('select * from public.quiz_attempts', 'refused answers are not attempts');

-- Grading.
select results_eq(pg_temp.submit(1, pg_temp.answers(1, '112')), 'values (66, false, false)',
  '2 of 3 fails at 70%');
select results_eq(
  $$select results from public.submit_quiz('30000000-0000-0000-0000-000000000001',
    pg_temp.answers(1, '121'))$$,
  $$values ('{"40000000-0000-0000-0000-000000000011": true,
    "40000000-0000-0000-0000-000000000012": false,
    "40000000-0000-0000-0000-000000000013": true}'::jsonb)$$,
  'the result says which questions were wrong, and nothing else');
select results_eq(pg_temp.submit(3, pg_temp.answers(3, '122')), 'values (33, true, false)',
  'the pass mark of the lesson is used');

-- Quiz first, video second.
select results_eq(pg_temp.submit(1, pg_temp.answers(1, '111')), 'values (100, true, false)',
  'passing alone does not complete the lesson');
select results_eq(pg_temp.watch(1, '[[0,8]]'), 'values (false, false)', '80% is not watched');
select results_eq(pg_temp.watch(1, '[[8,9]]'), 'values (true, true)',
  'watched after passing completes it');
select results_eq(pg_temp.submit(1, pg_temp.answers(1, '222')), 'values (0, false, true)',
  'failing a later attempt does not undo completion');
select results_eq(
  $$select count(*)::int, count(*) filter (where passed)::int, min(question_count)
    from public.quiz_attempts where lesson_id = '30000000-0000-0000-0000-000000000001'$$,
  'values (4, 1, 3)', 'every attempt is kept');
select results_eq(pg_temp.watch(2, '[[0,9]]'), 'values (true, true)',
  'a lesson without a quiz completes when watched');
reset role;

-- ----------------------------------------------------------- another learner
select pg_temp.login('00000000-0000-0000-0000-0000000000a2');
set local role authenticated;
select is_empty('select * from public.quiz_attempts', 'attempts are private');
select is_empty('select * from public.answer_keys', 'a registered learner sees no answers');
-- Video first, quiz second.
select results_eq(pg_temp.watch(1, '[[0,10]]'), 'values (true, false)',
  'watching alone does not complete a lesson with a quiz');
select results_eq(pg_temp.submit(1, pg_temp.answers(1, '222')), 'values (0, false, false)',
  'nor does failing');
select results_eq(pg_temp.submit(1, pg_temp.answers(1, '111')), 'values (100, true, true)',
  'passing after watching completes it');
reset role;

-- ------------------------------------------------------- creator and admin
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
set local role authenticated;
select is(pg_temp.visible('answer_keys'), 9, 'a creator sees the answers of their own courses');
select throws_ok('delete from public.answer_keys', '42501', null,
  'but cannot change them directly');
select is_empty('select * from public.quiz_attempts', 'nor see the attempts of learners');
reset role;
select pg_temp.login('00000000-0000-0000-0000-0000000000a4');
set local role authenticated;
select is(pg_temp.visible('answer_keys'), 9, 'an admin sees all answers');
select is_empty('select * from public.quiz_attempts', 'but no private attempts');
reset role;

select * from finish();
rollback;
