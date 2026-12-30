-- Tests for quizzes that must be passed before the rest of a course appears.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is an admin, a4 is a guest.
insert into auth.users (id, email, is_anonymous, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000014a1', 'creator14@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000014a2', 'learner14@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000014a3', 'admin14@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000014a4', null, true, null);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000014a3');
update public.profiles set nickname = 'p14_one' where id = '00000000-0000-0000-0000-0000000014a1';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000014a1', 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved');
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000014' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('14000000-0000-0000-0000-00000000000' || n)::uuid;
$$;
-- The answer to the quiz of a lesson: choice 0 is right.
create function pg_temp.answers(lesson int, c int) returns jsonb language sql security definer as $$
  select jsonb_object_agg(q.id, ch.id) from public.questions q
  join public.answer_choices ch on ch.question_id = q.id and ch.position = c
  where q.lesson_id = pg_temp.id(lesson);
$$;
create function pg_temp.seen() returns text language sql as $$
  select coalesce(string_agg(l.title, ',' order by s.position, l.position), '')
  from public.lessons l join public.sections s on s.id = l.section_id
  where s.course_id = pg_temp.id(1);
$$;
create function pg_temp.hidden() returns int language sql as $$
  select public.hidden_items(c) from public.courses c where c.id = pg_temp.id(1);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  (pg_temp.id(1), '00000000-0000-0000-0000-0000000014a1', 'Levels', 'en');
insert into public.sections (id, course_id, title) values
  (pg_temp.id(2), pg_temp.id(1), 'Level 1'), (pg_temp.id(3), pg_temp.id(1), 'Level 2');
-- Level 1: A, the quiz, B. Level 2: C with a quiz.
insert into public.lessons (id, section_id, title, youtube_video_id) values
  (pg_temp.id(4), pg_temp.id(2), 'A', 'jNQXAC9IVRw');
insert into public.lessons (id, section_id, title) values (pg_temp.id(5), pg_temp.id(2), 'Gate');
insert into public.lessons (id, section_id, title, youtube_video_id) values
  (pg_temp.id(6), pg_temp.id(2), 'B', 'jNQXAC9IVRw'),
  (pg_temp.id(7), pg_temp.id(3), 'C', 'jNQXAC9IVRw');

select pg_temp.login('a1');
set local role authenticated;
select is((select bool_or(unlocks_next) from public.lessons), false, 'nothing is a condition by default');
select lives_ok($$update public.lessons set unlocks_next = true where id = pg_temp.id(5)$$, 'the creator makes a quiz a condition');
select ok('gate_without_quiz' = any(public.submit_course(pg_temp.id(1))), 'it needs questions');
select public.save_quiz(pg_temp.id(5), '[{"type":"multiple_choice","prompt":"Q","choices":["right","wrong"],"correct":0}]');
select public.save_quiz(pg_temp.id(7), '[{"type":"multiple_choice","prompt":"Q2","choices":["right","wrong"],"correct":0}]');
select is(public.submit_course(pg_temp.id(1)), '{}'::text[], 'then the course can be submitted');
reset role;
update public.courses set status = 'published', published_at = now() where id = pg_temp.id(1);

-- ------------------------------------------------------ before passing
select pg_temp.login('a2');
set local role authenticated;
select is(pg_temp.seen(), 'A,Gate', 'a learner sees up to the quiz');
select is((select string_agg(title, ',') from public.sections where course_id = pg_temp.id(1)), 'Level 1', 'the next level is not there, not even its name');
select is((select count(*) from public.questions where lesson_id = pg_temp.id(7)), 0::bigint, 'nor its questions');
select is((select count(*) from public.answer_choices c join public.questions q on q.id = c.question_id where q.lesson_id = pg_temp.id(7)), 0::bigint, 'nor its choices');
select is(pg_temp.hidden(), 2, 'only how much is hidden');
select throws_ok($$select public.save_watch_progress(pg_temp.id(6), '[]', 100)$$, '42501', null, 'progress on a hidden lesson is refused');
select throws_ok($$select public.submit_quiz(pg_temp.id(7), pg_temp.answers(7, 0))$$, '42501', null, 'and answers to a hidden quiz');
select is((select passed from public.submit_quiz(pg_temp.id(5), pg_temp.answers(5, 1))), false, 'a wrong answer');
select is(pg_temp.seen(), 'A,Gate', 'opens nothing');

-- ------------------------------------------------------- after passing
select is((select passed from public.submit_quiz(pg_temp.id(5), pg_temp.answers(5, 0))), true, 'the right answer');
select is(pg_temp.seen(), 'A,Gate,B,C', 'opens the rest');
select is(pg_temp.hidden(), 0, 'and nothing is hidden');
select lives_ok($$select public.save_watch_progress(pg_temp.id(6), '[]', 100)$$, 'progress is saved');

-- ------------------------------------------------------------ others
select pg_temp.login('a4');
select is(pg_temp.seen(), 'A,Gate', 'a guest has to pass too, whoever else did');
select is((select passed from public.submit_quiz(pg_temp.id(5), pg_temp.answers(5, 0))), true, 'and can');
select is(pg_temp.seen(), 'A,Gate,B,C', 'with the same result');
select pg_temp.login('a1');
select is(pg_temp.seen(), 'A,Gate,B,C', 'the creator sees everything');
select is(pg_temp.hidden(), 0, 'without a note');
select pg_temp.login('a3');
select is(pg_temp.seen(), 'A,Gate,B,C', 'and so does an admin');

-- --------------------------------------------------- added afterwards
reset role;
update public.lessons set unlocks_next = false where id = pg_temp.id(5);
delete from public.quiz_attempts where lesson_id = pg_temp.id(5);
select pg_temp.login('a4');
set local role authenticated;
select lives_ok($$select public.save_watch_progress(pg_temp.id(7), '[]', 100)$$, 'without the condition every lesson opens');
reset role;
delete from public.lesson_progress where user_id = '00000000-0000-0000-0000-0000000014a2';
update public.lessons set unlocks_next = true where id = pg_temp.id(5);
set local role authenticated;
select is(pg_temp.seen(), 'A,Gate,B,C', 'whoever was further keeps what they had');
select pg_temp.login('a2');
select is(pg_temp.seen(), 'A,Gate', 'others have to pass');
reset role;
delete from public.questions where lesson_id = pg_temp.id(5);
set local role authenticated;
select is(pg_temp.seen(), 'A,Gate,B,C', 'without questions it stops nobody');

-- ------------------------------------------------ a quiz in its own section
reset role;
insert into public.courses (id, creator_id, title, language, status, published_at) values
  (pg_temp.id(8), '00000000-0000-0000-0000-0000000014a1', 'Own section', 'en', 'published', now());
insert into public.sections (id, course_id, title) values
  ('14000000-0000-0000-0000-000000000011', pg_temp.id(8), 'Videos 1'),
  ('14000000-0000-0000-0000-000000000012', pg_temp.id(8), 'Test 1'),
  ('14000000-0000-0000-0000-000000000013', pg_temp.id(8), 'Videos 2');
insert into public.lessons (section_id, title, youtube_video_id) values
  ('14000000-0000-0000-0000-000000000011', 'V1', 'jNQXAC9IVRw'),
  ('14000000-0000-0000-0000-000000000013', 'V2', 'jNQXAC9IVRw');
insert into public.lessons (id, section_id, title, unlocks_next) values
  (pg_temp.id(9), '14000000-0000-0000-0000-000000000012', 'Test', true);
insert into public.questions (id, lesson_id, position, type, prompt) values
  ('14000000-0000-0000-0000-000000000021', pg_temp.id(9), 0, 'multiple_choice', 'Q');
insert into public.answer_choices (question_id, position, label) values
  ('14000000-0000-0000-0000-000000000021', 0, 'right'), ('14000000-0000-0000-0000-000000000021', 1, 'wrong');
insert into public.answer_keys (question_id, choice_id)
select question_id, id from public.answer_choices where question_id = '14000000-0000-0000-0000-000000000021' and position = 0;
select pg_temp.login('a2');
set local role authenticated;
select is((select string_agg(title, ',' order by position) from public.sections where course_id = pg_temp.id(8)), 'Videos 1,Test 1', 'a quiz in its own section hides the next section');
select is((select passed from public.submit_quiz(pg_temp.id(9), pg_temp.answers(9, 0))), true, 'passing it');
select is((select string_agg(title, ',' order by position) from public.sections where course_id = pg_temp.id(8)), 'Videos 1,Test 1,Videos 2', 'opens the next section');
select * from finish();
rollback;
