-- Tests for quizzes that can be taken only once (FR-69).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(12);

-- a1 creates, a2 and a3 learn.
insert into auth.users (id, email, is_anonymous, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000014a1', 'creator14@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000014a2', 'learner14@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000014a3', 'other14@test.invalid', false, now());
update public.profiles set nickname = 'p14_one' where id = '00000000-0000-0000-0000-0000000014a1';
insert into public.creator_applications (user_id, full_name, subject, motivation, status) values
  ('00000000-0000-0000-0000-0000000014a1', 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved');
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000014' || who,
    'role', 'authenticated', 'is_anonymous', false)::text, true);
$$;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('14000000-0000-0000-0000-00000000000' || n)::uuid;
$$;
-- Lesson 3 has a true/false quiz, lesson 4 a typed one.
create function pg_temp.answers(lesson int, choice int) returns jsonb
language sql security definer as $$
  select jsonb_object_agg(q.id, coalesce(
    (select c.id::text from public.answer_choices c where c.question_id = q.id and c.position = choice),
    'A sentence'))
  from public.questions q where q.lesson_id = pg_temp.id(lesson);
$$;
create function pg_temp.submit(lesson int, choice int) returns boolean language sql as $$
  select passed from public.submit_quiz(pg_temp.id(lesson), pg_temp.answers(lesson, choice));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  (pg_temp.id(1), '00000000-0000-0000-0000-0000000014a1', 'Once', 'en');
insert into public.sections (id, course_id, title) values (pg_temp.id(2), pg_temp.id(1), 'S');
insert into public.lessons (id, section_id, title) values
  (pg_temp.id(3), pg_temp.id(2), 'Quiz'), (pg_temp.id(4), pg_temp.id(2), 'Typed');

select pg_temp.login('a1');
set local role authenticated;
select is((select bool_or(single_attempt) from public.lessons where section_id = pg_temp.id(2)),
  false, 'a quiz can be repeated unless the creator decides otherwise');
select lives_ok($$select public.save_quiz(pg_temp.id(3), '[{"type":"true_false","prompt":"Q","correct":0}]')$$, 'a quiz');
select lives_ok($$select public.save_quiz(pg_temp.id(4), '[{"type":"typed","prompt":"Why?"}]')$$, 'a typed quiz');
select lives_ok($$update public.lessons set single_attempt = true where section_id = pg_temp.id(2)$$,
  'the creator allows one attempt');
reset role;
update public.courses set status = 'published', published_at = now() where id = pg_temp.id(1);

select pg_temp.login('a2');
set local role authenticated;
select is(pg_temp.submit(3, 1), false, 'the first attempt is graded');
select throws_ok($$select pg_temp.submit(3, 0)$$, 'CT007', null, 'there is no second one');
select is((select count(*)::int from public.quiz_attempts), 1, 'and it is not saved');
select is(pg_temp.submit(4, 0), null, 'a typed attempt waits');
select throws_ok($$select pg_temp.submit(4, 0)$$, 'CT004', null, 'a waiting attempt is still reported as waiting');
reset role;

select pg_temp.login('a3');
set local role authenticated;
select is(pg_temp.submit(3, 0), true, 'another learner has an own attempt');
update public.lessons set single_attempt = false where id = pg_temp.id(3);
select is((select single_attempt from public.lessons where id = pg_temp.id(3)), true,
  'a learner cannot change the rule');
reset role;

-- The creator can allow more attempts later.
update public.lessons set single_attempt = false where id = pg_temp.id(3);
select pg_temp.login('a2');
set local role authenticated;
select is(pg_temp.submit(3, 0), true, 'the learner can try again after the creator allowed it');
reset role;

select * from finish();
rollback;
