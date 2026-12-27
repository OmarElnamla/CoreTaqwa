-- Tests for the attempt limit and for lessons whose video changes.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(15);

insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000b1', 'creator@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b2', 'learner@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b3', null, true);
insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('11000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b1',
   'Course', 'en', 'published', now());
insert into public.sections (id, course_id, title, position) values
  ('21000000-0000-0000-0000-000000000001', '11000000-0000-0000-0000-000000000001', 'Section', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('31000000-0000-0000-0000-000000000001', '21000000-0000-0000-0000-000000000001', 'One', 'jNQXAC9IVRw', 0),
  ('31000000-0000-0000-0000-000000000002', '21000000-0000-0000-0000-000000000001', 'Two', 'jNQXAC9IVRw', 1);
insert into public.questions (id, lesson_id, type, prompt, position)
select ('41000000-0000-0000-0000-00000000000' || l)::uuid,
  ('31000000-0000-0000-0000-00000000000' || l)::uuid, 'true_false', 'Question', 0
from generate_series(1, 2) l;
insert into public.answer_choices (id, question_id, label, position)
select ('51000000-0000-0000-0000-0000000000' || l || n)::uuid,
  ('41000000-0000-0000-0000-00000000000' || l)::uuid, 'Choice', n
from generate_series(1, 2) l, generate_series(1, 2) n;
insert into public.answer_keys (question_id, choice_id)
select ('41000000-0000-0000-0000-00000000000' || l)::uuid,
  ('51000000-0000-0000-0000-0000000000' || l || 1)::uuid
from generate_series(1, 2) l;

create function pg_temp.login(user_id text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', user_id, 'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
create function pg_temp.submit(lesson int, choice int) returns text language sql as $$
  select format(
    'select passed from public.submit_quiz(%L, %L)',
    '31000000-0000-0000-0000-00000000000' || lesson,
    jsonb_build_object('41000000-0000-0000-0000-00000000000' || lesson,
      '51000000-0000-0000-0000-0000000000' || lesson || choice));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- --------------------------------------------------------------- the limit
-- 29 attempts within the hour, and many that are older.
insert into public.quiz_attempts
  (user_id, lesson_id, correct_count, question_count, score_percent, passed, created_at)
select '00000000-0000-0000-0000-0000000000b2', '31000000-0000-0000-0000-000000000001',
  0, 1, 0, false, now() - case when n <= 29 then interval '59 minutes' else interval '61 minutes' end
from generate_series(1, 80) n;

select pg_temp.login('00000000-0000-0000-0000-0000000000b2');
set local role authenticated;
select results_eq(pg_temp.submit(1, 2), 'values (false)', 'attempt 30 in an hour is graded');
select throws_ok(pg_temp.submit(1, 1), 'CT002', null, 'attempt 31 is refused');
select throws_ok(pg_temp.submit(2, 1), 'CT002', null, 'also in another lesson');
select is((select count(*)::int from public.quiz_attempts), 81, 'a refused attempt is not stored');
reset role;

select pg_temp.login('00000000-0000-0000-0000-0000000000b3', true);
set local role authenticated;
select results_eq(pg_temp.submit(1, 1), 'values (true)', 'other users are not affected');
reset role;

update public.quiz_attempts set created_at = created_at - interval '1 hour'
  where user_id = '00000000-0000-0000-0000-0000000000b2';
select pg_temp.login('00000000-0000-0000-0000-0000000000b2');
set local role authenticated;
select results_eq(pg_temp.submit(2, 1), 'values (true)', 'an hour later it works again');
reset role;

-- ---------------------------------------------------------- changed videos
-- The guest completed lesson 1. The learner watched it but failed the quiz.
delete from public.lesson_progress;
insert into public.lesson_progress (user_id, lesson_id, watched, watched_at, completed_at) values
  ('00000000-0000-0000-0000-0000000000b2', '31000000-0000-0000-0000-000000000001', '{[0,18)}', now(), null),
  ('00000000-0000-0000-0000-0000000000b2', '31000000-0000-0000-0000-000000000002', '{[0,18)}', now(), null),
  ('00000000-0000-0000-0000-0000000000b3', '31000000-0000-0000-0000-000000000001', '{[0,18)}', now(), now());
update public.courses set status = 'draft';

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
set local role authenticated;
select lives_ok($$update public.lessons set title = 'New title', youtube_video_id = 'jNQXAC9IVRw'
  where id = '31000000-0000-0000-0000-000000000001'$$, 'the creator saves without changing the video');
reset role;
create function pg_temp.progress(learner int, lesson int) returns text language sql as $$
  select concat_ws(' ', watched_seconds, watched_at is not null, completed_at is not null)
  from public.lesson_progress
  where user_id = ('00000000-0000-0000-0000-0000000000b' || learner)::uuid
    and lesson_id = ('31000000-0000-0000-0000-00000000000' || lesson)::uuid;
$$;
select is(pg_temp.progress(2, 1), '18 t f', 'which keeps the watched time');

select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
set local role authenticated;
select lives_ok($$update public.lessons set youtube_video_id = 'aqz-KE-bpKQ'
  where id = '31000000-0000-0000-0000-000000000001'$$, 'the creator changes the video');
reset role;
select is(pg_temp.progress(2, 1), '0 f f', 'the old watched time no longer counts');
select is(pg_temp.progress(3, 1), '18 t t', 'a completed lesson stays complete');
select is(pg_temp.progress(2, 2), '18 t f', 'other lessons are not affected');

-- ------------------------------------------------------------- permissions
select function_privs_are('private', 'reset_watched_seconds', '{}'::text[], 'authenticated',
  '{}'::text[], 'app users cannot call the trigger function');
select function_privs_are('private', 'submit_quiz', array['uuid', 'jsonb'], 'anon',
  '{}'::text[], 'visitors without a session cannot submit');
select function_privs_are('private', 'submit_quiz', array['uuid', 'jsonb'], 'authenticated',
  array['EXECUTE'], 'app users still can');

select * from finish();
rollback;
