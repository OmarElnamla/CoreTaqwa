-- Tests for the limit of the quiz writer and for plans with quizzes.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is a guest.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000011a1', 'creator11@test.invalid', false),
  ('00000000-0000-0000-0000-0000000011a2', 'learner11@test.invalid', false),
  ('00000000-0000-0000-0000-0000000011a3', null, true);
update public.profiles set nickname = 'p11_one' where id = '00000000-0000-0000-0000-0000000011a1';
update public.profiles set nickname = 'p11_two' where id = '00000000-0000-0000-0000-0000000011a2';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000011a1', 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved');
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000011' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a3')::text, true);
$$;
create function pg_temp.plan(quiz jsonb) returns jsonb language sql as $$
  select jsonb_build_object('title', 'Plan with quizzes', 'description', '', 'language', 'en',
    'sections', jsonb_build_array(jsonb_build_object('title', 'S', 'lessons', jsonb_build_array(
      jsonb_build_object('title', 'With', 'video_id', 'jNQXAC9IVRw', 'quiz', quiz),
      jsonb_build_object('title', 'Without', 'video_id', '7xRvkC3iO_c')))));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

select pg_temp.login('a1');
set local role authenticated;
select lives_ok('select public.use_quiz_writer() from generate_series(1, 20)', 'twenty requests a day');
select throws_ok('select public.use_quiz_writer()', 'CT006', null, 'not one more');
select throws_ok('select * from private.quiz_writer_uses', '42501', null, 'nobody reads the count');
select pg_temp.login('a2');
select throws_ok('select public.use_quiz_writer()', '42501', null, 'learners cannot use it');
select pg_temp.login('a3');
select throws_ok('select public.use_quiz_writer()', '42501', null, 'nor guests');
reset role;
set local role anon;
select throws_ok('select public.use_quiz_writer()', '42501', null, 'nor anyone without a session');
reset role;
update private.quiz_writer_uses set used_at = now() - interval '25 hours';
select pg_temp.login('a1');
set local role authenticated;
select lives_ok('select public.use_quiz_writer()', 'the next day it works again');

select lives_ok($$select public.create_planned_course(pg_temp.plan('[
  {"type":"multiple_choice","prompt":"Two?","choices":["1","2","3"],"correct":1},
  {"type":"true_false","prompt":"Yes?","correct":0}]'))$$, 'a plan with a quiz');
select results_eq($$select l.title, q.prompt, a.label from public.lessons l
    join public.questions q on q.lesson_id = l.id
    join public.answer_keys k on k.question_id = q.id
    join public.answer_choices a on a.id = k.choice_id order by q.position$$,
  $$values ('With', 'Two?', '2'), ('With', 'Yes?', 'True')$$,
  'its questions and answers belong to the right lesson');
select throws_ok($$select public.create_planned_course(pg_temp.plan('[
  {"type":"multiple_choice","prompt":"Two?","choices":["1","2"],"correct":5}]'))$$,
  '22023', null, 'a bad question is refused');
select is((select count(*) from public.courses where title = 'Plan with quizzes'), 1::bigint, 'and then nothing is saved');
reset role;
select * from finish();
rollback;
