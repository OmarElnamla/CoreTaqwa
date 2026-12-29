-- Tests for entrance exams (Phase 10).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is a guest, a4 is an admin.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'creator10@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a2', 'learner10@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a3', null, true),
  ('00000000-0000-0000-0000-0000000000a4', 'admin10@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000a4');
update public.profiles set nickname = 'p10_rana' where id = '00000000-0000-0000-0000-0000000000a1';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000000a1', 'Rana Test', 'Subjects for tests', 'Reasons for tests', 'approved');

create function pg_temp.login(who text, guest boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
-- The id of the choice at a position of the question at a position.
create function pg_temp.choice(q int, c int) returns text language sql security definer as $$
  select ch.id::text from public.entrance_choices ch
  join public.entrance_questions eq on eq.id = ch.question_id
  where eq.course_id = '1a000000-0000-0000-0000-000000000001' and eq.position = q and ch.position = c;
$$;
create function pg_temp.question(q int) returns text language sql security definer as $$
  select eq.id::text from public.entrance_questions eq
  where eq.course_id = '1a000000-0000-0000-0000-000000000001' and eq.position = q;
$$;
create function pg_temp.answers(first int, second int) returns jsonb language sql as $$
  select jsonb_build_object(pg_temp.question(0), pg_temp.choice(0, first),
                            pg_temp.question(1), pg_temp.choice(1, second));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  ('1a000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'Entrance course', 'en');
insert into public.sections (id, course_id, title, position) values
  ('1a500000-0000-0000-0000-000000000001', '1a000000-0000-0000-0000-000000000001', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('1ae00000-0000-0000-0000-000000000001', '1a500000-0000-0000-0000-000000000001', 'Video', 'jNQXAC9IVRw', 0);

-- ---------------------------------------------------------------- creating
select pg_temp.login('a2');
set local role authenticated;
select throws_ok($$select public.save_entrance_exam('1a000000-0000-0000-0000-000000000001',
  '[{"type":"true_false","prompt":"Yes?","correct":0}]', 70)$$, '42501', null,
  'only the owner saves an exam');
select pg_temp.login('a1');
select throws_ok($$select public.save_entrance_exam('1a000000-0000-0000-0000-000000000001',
  '[{"type":"typed","prompt":"Name?"}]', 70)$$, '22023', null,
  'no typed questions, so it is graded at once');
select throws_ok($$select public.save_entrance_exam('1a000000-0000-0000-0000-000000000001',
  '[{"type":"true_false","prompt":"Yes?","correct":0}]', 0)$$, '22023', null,
  'the pass mark is between 1 and 100');
select lives_ok($$select public.save_entrance_exam('1a000000-0000-0000-0000-000000000001',
  '[{"type":"multiple_choice","prompt":"Which?","choices":["A","B","C"],"correct":2},
    {"type":"true_false","prompt":"True?","correct":0}]', 100)$$,
  'the owner saves an exam');
select is((select count(*)::int from public.entrance_answer_keys), 2, 'the owner reads the answers');
reset role;
update public.courses set status = 'published', published_at = now()
where id = '1a000000-0000-0000-0000-000000000001';

-- ---------------------------------------------------------------- the gate
select pg_temp.login('a2');
set local role authenticated;
select is((select count(*)::int from public.entrance_questions), 2, 'learners read the questions');
select is_empty($$select * from public.entrance_answer_keys$$, 'but never the answers');
select is_empty($$select * from public.lessons where id = '1ae00000-0000-0000-0000-000000000001'$$,
  'lessons are hidden before the exam');
select throws_ok($$select public.save_watch_progress('1ae00000-0000-0000-0000-000000000001', '[[0,10]]', 100)$$,
  null, null, 'progress is refused before the exam');
select throws_ok($$select * from public.submit_entrance_exam('1a000000-0000-0000-0000-000000000001',
  jsonb_build_object(pg_temp.question(0), pg_temp.choice(0, 2)))$$, '22023', null,
  'every question must be answered');
select results_eq($$select score, passed from public.submit_entrance_exam(
  '1a000000-0000-0000-0000-000000000001', pg_temp.answers(2, 1))$$,
  $$values (50, false)$$, 'a wrong answer fails a 100% exam, and only the score comes back');
select is_empty($$select * from public.lessons where id = '1ae00000-0000-0000-0000-000000000001'$$,
  'still hidden after failing');
select results_eq($$select score, passed from public.submit_entrance_exam(
  '1a000000-0000-0000-0000-000000000001', pg_temp.answers(2, 0))$$,
  $$values (100, true)$$, 'all right passes');
select isnt_empty($$select * from public.lessons where id = '1ae00000-0000-0000-0000-000000000001'$$,
  'lessons open after passing');
select isnt_empty($$select * from public.entrance_passes$$, 'the learner sees the pass');

select pg_temp.login('a3', true);
select is_empty($$select * from public.entrance_passes$$, 'nobody sees the passes of others');
select results_eq($$select passed from public.submit_entrance_exam(
  '1a000000-0000-0000-0000-000000000001', pg_temp.answers(2, 0))$$,
  $$values (true)$$, 'guests can take the exam');

select pg_temp.login('a4');
select isnt_empty($$select * from public.lessons where id = '1ae00000-0000-0000-0000-000000000001'$$,
  'admins see the lessons without the exam');

-- A learner who started before the exam was added keeps the lessons.
reset role;
insert into auth.users (id, email, is_anonymous) values ('00000000-0000-0000-0000-0000000000a5', 'early10@test.invalid', false);
insert into public.lesson_progress (user_id, lesson_id) values ('00000000-0000-0000-0000-0000000000a5', '1ae00000-0000-0000-0000-000000000001');
select pg_temp.login('a5');
set local role authenticated;
select isnt_empty($q$select * from public.lessons where id = '1ae00000-0000-0000-0000-000000000001'$q$,
  'people who started before the exam keep the lessons');
select ok(public.has_entered_course('1a000000-0000-0000-0000-000000000001'), 'and the app is told so');
select pg_temp.login('a2');
reset role;
set local role authenticated;
-- ---------------------------------------------------------------- limit
select pg_temp.login('a2');
select lives_ok($q$do $d$ begin for i in 1..8 loop
  perform public.submit_entrance_exam('1a000000-0000-0000-0000-000000000001', pg_temp.answers(0, 0));
  end loop; end $d$ $q$, '10 attempts in an hour');
select throws_ok($$select * from public.submit_entrance_exam('1a000000-0000-0000-0000-000000000001',
  pg_temp.answers(0, 0))$$, 'CT002', null, 'but not 11');
reset role;
set local role anon;
select throws_ok($$select * from public.submit_entrance_exam('1a000000-0000-0000-0000-000000000001', '{}')$$,
  '42501', null, 'people who are not signed in cannot take it');
reset role;

select * from finish();
rollback;
