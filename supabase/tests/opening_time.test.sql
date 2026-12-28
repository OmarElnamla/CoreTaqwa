-- Tests for courses that open and close at a chosen day and time.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- f1 creates, f2 learns, f3 is an admin.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000f1', 'creator8@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000f2', 'learner8@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000f3', 'admin8@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000f3');
update public.profiles set nickname = 'p8_salma' where id = '00000000-0000-0000-0000-0000000000f1';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000000f1', 'Salma Test', 'Subjects for tests', 'Reasons for tests', 'approved');

create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', false)::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  ('18000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000f1', 'Xylophone evening', 'en');
insert into public.sections (id, course_id, title, position) values
  ('18500000-0000-0000-0000-000000000001', '18000000-0000-0000-0000-000000000001', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('18e00000-0000-0000-0000-000000000001', '18500000-0000-0000-0000-000000000001', 'Video', 'jNQXAC9IVRw', 0),
  ('18e00000-0000-0000-0000-000000000002', '18500000-0000-0000-0000-000000000001', 'Quiz', null, 1);

-- ---------------------------------------------------------- choosing times
select pg_temp.login('f1');
set local role authenticated;
select lives_ok($$select public.save_quiz('18e00000-0000-0000-0000-000000000002',
  '[{"type":"true_false","prompt":"Yes?","correct":0}]')$$, 'a quiz');
select throws_ok($$update public.courses set opens_at = now() + interval '2 days', chosen_close_at = now() + interval '1 day'
  where id = '18000000-0000-0000-0000-000000000001'$$, '23514', null, 'a course closes after it opens');
select throws_ok($$update public.courses set open_days = 3, chosen_close_at = now() + interval '1 day'
  where id = '18000000-0000-0000-0000-000000000001'$$, '23514', null, 'days or a closing time, not both');
select lives_ok($$update public.courses set chosen_close_at = now() - interval '1 minute'
  where id = '18000000-0000-0000-0000-000000000001'$$, 'a time that has passed can be saved');
select is(public.submit_course('18000000-0000-0000-0000-000000000001'), array['closing_passed'], 'but not submitted');
select lives_ok($$update public.courses set opens_at = now() + interval '2 days', chosen_close_at = now() + interval '9 days'
  where id = '18000000-0000-0000-0000-000000000001'$$, 'an opening and a closing time');
select is(public.submit_course('18000000-0000-0000-0000-000000000001'), '{}', 'can be submitted');
reset role;

-- ---------------------------------------------------------------- approval
create function pg_temp.approve() returns void language sql as $$
  select public.review_course('18000000-0000-0000-0000-000000000001', true, null,
    (select submitted_at from public.courses where id = '18000000-0000-0000-0000-000000000001'));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;
update public.courses set opens_at = null, chosen_close_at = now() - interval '1 second' where id = '18000000-0000-0000-0000-000000000001';
select pg_temp.login('f3');
set local role authenticated;
select throws_ok('select pg_temp.approve()', 'CT005', null, 'an admin cannot approve after the closing time');
reset role;
update public.courses set opens_at = now() + interval '2 days', chosen_close_at = now() + interval '9 days' where id = '18000000-0000-0000-0000-000000000001';
set local role authenticated;
select lives_ok('select pg_temp.approve()', 'and can before it');
select is((select closes_at from public.courses where id = '18000000-0000-0000-0000-000000000001'), now() + interval '9 days', 'it closes at the chosen time');
select is((select count(*) from public.lessons where section_id = '18500000-0000-0000-0000-000000000001'), 2::bigint, 'an admin reads the lessons before the opening');
reset role;

-- ------------------------------------------------------ before the opening
select pg_temp.login('f2');
set local role authenticated;
select results_eq($$select lesson_count, quiz_count, cover_video_id, opens_at from public.course_cards where id = '18000000-0000-0000-0000-000000000001'$$,
  $$values (1, 1, null::text, now() + interval '2 days')$$, 'learners see the course, the numbers and the time, but no video');
select is((select count(*) from public.search_courses('xylophone', null, 0, 20)), 1::bigint, 'and find it');
select is((select c.upcoming_at from public.courses c where id = '18000000-0000-0000-0000-000000000001'), now() + interval '2 days', 'its page can be opened and says when');
select is_empty($$select * from public.lessons where section_id = '18500000-0000-0000-0000-000000000001'$$, 'the lessons are locked');
select is_empty($$select * from public.questions where lesson_id = '18e00000-0000-0000-0000-000000000002'$$, 'the questions are locked');
select is_empty($$select a.* from public.answer_choices a join public.questions q on q.id = a.question_id where q.lesson_id = '18e00000-0000-0000-0000-000000000002'$$, 'the choices are locked');
select throws_ok($$select * from public.save_watch_progress('18e00000-0000-0000-0000-000000000001', '[]', null)$$, '42501', null, 'no progress is saved');
select throws_ok($$select * from public.submit_quiz('18e00000-0000-0000-0000-000000000002', '{}')$$, '42501', null, 'no quiz is graded');
reset role;
select pg_temp.login('f1');
set local role authenticated;
select is((select count(*) from public.lessons where section_id = '18500000-0000-0000-0000-000000000001'), 2::bigint, 'the creator reads the own lessons');
reset role;
insert into public.lesson_progress (user_id, lesson_id) values ('00000000-0000-0000-0000-0000000000f2', '18e00000-0000-0000-0000-000000000001');
select pg_temp.login('f2');
set local role authenticated;
select results_eq($$select opens_at, is_closed, cover_video_id from public.get_my_learning()$$,
  $$values (now() + interval '2 days', false, null::text)$$, 'My Learning says when it opens');
reset role;

-- ------------------------------------------------------- after the opening
update public.courses set opens_at = now() where id = '18000000-0000-0000-0000-000000000001';
set local role authenticated;
select is((select count(*) from public.lessons where section_id = '18500000-0000-0000-0000-000000000001'), 2::bigint, 'the lessons open by themselves');
select results_eq($$select cover_video_id, opens_at from public.course_cards where id = '18000000-0000-0000-0000-000000000001'$$,
  $$values ('jNQXAC9IVRw', null::timestamptz)$$, 'the card shows the video and no opening time');
select is((select c.upcoming_at from public.courses c where id = '18000000-0000-0000-0000-000000000001'), null, 'and so does its page');
select lives_ok($$select * from public.save_watch_progress('18e00000-0000-0000-0000-000000000001', '[]', 10)$$, 'progress is saved');
reset role;

-- ------------------------------------------------------- opening it again
update public.courses set opens_at = now() - interval '3 days', chosen_close_at = now() - interval '1 day', closes_at = now() where id = '18000000-0000-0000-0000-000000000001';
select pg_temp.login('f1');
set local role authenticated;
select throws_ok($$select public.reopen_course('18000000-0000-0000-0000-000000000001', null, now())$$, '22023', null, 'not until a time that has passed');
select throws_ok($$select public.reopen_course('18000000-0000-0000-0000-000000000001', 3, now() + interval '1 day')$$, '22023', null, 'not days and a time');
select lives_ok($$select public.reopen_course('18000000-0000-0000-0000-000000000001', null, now() + interval '5 hours')$$, 'until a chosen time');
select is((select closes_at from public.courses where id = '18000000-0000-0000-0000-000000000001'), now() + interval '5 hours', 'which counts');
reset role;

-- Days start when the course opens.
update public.courses set status = 'pending_review', submitted_at = now(), opens_at = now() + interval '4 days', chosen_close_at = null, open_days = 7 where id = '18000000-0000-0000-0000-000000000001';
select pg_temp.login('f3');
set local role authenticated;
select lives_ok('select pg_temp.approve()', 'a course with an opening time and days');
select is((select closes_at from public.courses where id = '18000000-0000-0000-0000-000000000001'), now() + interval '11 days', 'the days start at the opening');
reset role;

select * from finish();
rollback;
