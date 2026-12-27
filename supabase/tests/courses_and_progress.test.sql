-- Permission and watch-tracking tests for Phase 2.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(41);

insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'creator@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a2', 'learner@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a3', null, true),
  ('00000000-0000-0000-0000-0000000000a4', 'admin@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000a4');
update public.profiles set nickname = 'test_creator'
  where id = '00000000-0000-0000-0000-0000000000a1';

-- One course per status. The last digit names it.
insert into public.courses
  (id, creator_id, title, language, status, rejection_reason, published_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1',
   'Published', 'en', 'published', null, now()),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1',
   'Draft', 'en', 'draft', null, null),
  ('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1',
   'Pending', 'ar', 'pending_review', null, null),
  ('10000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1',
   'Rejected', 'ar', 'rejected', 'Reason', null);
insert into public.sections (id, course_id, title, position)
select ('20000000-0000-0000-0000-00000000000' || n)::uuid,
  ('10000000-0000-0000-0000-00000000000' || n)::uuid, 'Section', 0
from generate_series(1, 4) n;
insert into public.lessons (id, section_id, title, youtube_video_id, position)
select ('30000000-0000-0000-0000-00000000000' || n)::uuid,
  ('20000000-0000-0000-0000-00000000000' || n)::uuid, 'Lesson', 'jNQXAC9IVRw', 0
from generate_series(1, 4) n;
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('30000000-0000-0000-0000-000000000005', '20000000-0000-0000-0000-000000000001',
   'Second lesson', 'aqz-KE-bpKQ', 1);

create function pg_temp.login(user_id text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', user_id, 'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
create function pg_temp.save(lesson int, ranges text, duration int default 100)
returns text language sql as $$
  select format(
    'select watched_seconds, completed, accepted
     from public.save_watch_progress(%L, %L, %s)',
    '30000000-0000-0000-0000-00000000000' || lesson, ranges, duration);
$$;
-- Only this test's courses, so sample data does not matter.
create function pg_temp.visible(tbl text) returns int language plpgsql as $$
declare n int;
begin
  execute format('select count(*) from public.%I where id::text ~ ''^[123]0{7}-''', tbl) into n;
  return n;
end $$;

-- Pretends the last save was an hour ago, because now() stands still in a test.
create function pg_temp.wait_an_hour() returns void language sql security definer as $$
  update public.lesson_progress set last_saved_at = now() - interval '1 hour';
$$;
-- How many rows a statement changes. RLS hides rows instead of raising an error.
create function pg_temp.changed(sql text) returns int language plpgsql as $$
declare n int;
begin
  execute sql;
  get diagnostics n = row_count;
  return n;
end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- ------------------------------------------------------------ constraints
select throws_ok(
  $$insert into public.lessons (section_id, title, youtube_video_id, position)
    values ('20000000-0000-0000-0000-000000000001', 'x', 'https://youtu.be/x', 9)$$,
  '23514', null, 'a full link is not a video ID');
select throws_ok(
  $$update public.courses set status = 'rejected', rejection_reason = ' '
    where id = '10000000-0000-0000-0000-000000000001'$$,
  '23514', null, 'a rejection needs a reason');
select throws_ok(
  $$update public.courses set language = 'fr'
    where id = '10000000-0000-0000-0000-000000000001'$$,
  '23514', null, 'only Arabic and English courses');

-- -------------------------------------------------------------- no session
set local role anon;
select throws_ok('select * from public.courses', '42501', null, 'no session: courses');
select throws_ok('select * from public.course_cards', '42501', null, 'no session: cards');
select throws_ok('select * from public.lesson_progress', '42501', null, 'no session: progress');
select throws_ok(pg_temp.save(1, '[[0,10]]'), '42501', null, 'no session: saving');
select throws_ok('select * from public.get_my_learning()', '42501', null, 'no session: learning');
reset role;

-- ------------------------------------------------------------------- guest
select pg_temp.login('00000000-0000-0000-0000-0000000000a3', true);
set local role authenticated;
select is(pg_temp.visible('courses'), 1, 'learners see only published courses');
select is(pg_temp.visible('sections'), 1, 'and only their sections');
select is(pg_temp.visible('lessons'), 2, 'and only their lessons');
select results_eq(
  $$select title, creator_nickname, lesson_count, cover_video_id from public.course_cards
    where id::text like '10000000-%'$$,
  $$values ('Published', 'test_creator', 2, 'jNQXAC9IVRw')$$,
  'cards show the nickname, lesson count and first video');
select throws_ok(
  $$insert into public.courses (title, language) values ('Mine', 'en')$$,
  '42501', null, 'a guest cannot create a course');
select is(pg_temp.changed($$update public.courses set title = 'Hacked'$$), 0,
  'a guest cannot edit courses');
select is(pg_temp.changed('delete from public.lessons'), 0, 'or delete lessons');

-- Watch tracking.
select results_eq(pg_temp.save(1, '[]'), 'values (0, false, true)',
  'opening a lesson starts it');
select results_eq(pg_temp.save(1, '[[0,50]]'), 'values (0, false, false)',
  '50 seconds cannot be played in no time');
select results_eq(pg_temp.save(1, '[[0,10]]'), 'values (10, false, true)',
  'a small delay is tolerated');
select pg_temp.wait_an_hour();
select results_eq(pg_temp.save(1, '[[0,30],[20,50]]'), 'values (50, false, true)',
  'overlapping ranges count once');
select results_eq(pg_temp.save(1, '[[0,50]]'), 'values (50, false, true)',
  'watching again adds nothing');
select results_eq(pg_temp.save(1, '[[95,100]]'), 'values (55, false, true)',
  'jumping to the end does not complete the lesson');
select pg_temp.wait_an_hour();
select results_eq(pg_temp.save(1, '[[50,84]]'), 'values (89, false, true)',
  '89% is not enough');
select results_eq(pg_temp.save(1, '[[84,85]]'), 'values (90, true, true)',
  '90% completes it');
select results_eq(pg_temp.save(1, '[[0,1]]', 1000), 'values (90, true, true)',
  'completion is permanent');
select results_eq(pg_temp.save(5, '[[95,500]]'), 'values (5, false, true)',
  'seconds outside the video do not count');
select throws_ok(pg_temp.save(2, '[[0,10]]'), '42501', null,
  'cannot save progress for a draft');
select throws_ok(pg_temp.save(1, '{}'), '22023', null, 'malformed progress is refused');
select throws_ok(pg_temp.save(1, '[[0,10]]', 0), '22023', null, 'zero length is refused');
select throws_ok(
  $$update public.lesson_progress set completed_at = now()$$,
  '42501', null, 'cannot complete a lesson directly');
select throws_ok(
  $$insert into public.lesson_progress (user_id, lesson_id)
    values (auth.uid(), '30000000-0000-0000-0000-000000000005')$$,
  '42501', null, 'cannot write progress directly');
select results_eq(
  'select title, lesson_count, completed_count from public.get_my_learning()',
  $$values ('Published', 2, 1)$$, 'My Learning shows progress');
reset role;

-- ----------------------------------------------------------- another learner
select pg_temp.login('00000000-0000-0000-0000-0000000000a2');
set local role authenticated;
select is_empty('select * from public.lesson_progress', 'progress is private');
select is_empty('select * from public.get_my_learning()', 'nothing started yet');
select throws_ok(
  $$insert into public.courses (title, language, status, published_at)
    values ('Mine', 'en', 'published', now())$$,
  '42501', null, 'cannot publish directly');
reset role;

-- ------------------------------------------------------- creator and admin
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
set local role authenticated;
select is(pg_temp.visible('courses'), 4, 'a creator sees all their courses');
select is(
  (select count(*)::int from public.course_cards where id::text like '10000000-%'), 1,
  'but Home lists only published ones');
select throws_ok(
  $$update public.courses set status = 'published'$$,
  '42501', null, 'a creator cannot publish');
reset role;
select pg_temp.login('00000000-0000-0000-0000-0000000000a4');
set local role authenticated;
select is(pg_temp.visible('courses'), 4, 'an admin sees all courses');
select is_empty('select * from public.lesson_progress',
  'an admin does not see private progress');
reset role;

-- ------------------------------------------------------ course taken offline
update public.courses set status = 'draft'
  where id = '10000000-0000-0000-0000-000000000001';
select pg_temp.login('00000000-0000-0000-0000-0000000000a3', true);
set local role authenticated;
select results_eq(
  'select title, cover_video_id, completed_count from public.get_my_learning()',
  'values (null::text, null::text, 1)',
  'an unavailable course stays listed without its content');
select is((select count(*)::int from public.lesson_progress), 2, 'and progress is kept');
reset role;

select * from finish();
rollback;
