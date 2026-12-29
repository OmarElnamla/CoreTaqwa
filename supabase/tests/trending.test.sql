-- Tests for the "Trending" row on Home (FR-57).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- 91 and 92 create. 93 to 96 are registered learners, 97 to 99 guests.
-- 9a is a registered learner who blocked creator 92.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-000000000091', 'creator91@test.invalid', false),
  ('00000000-0000-0000-0000-000000000092', 'creator92@test.invalid', false),
  ('00000000-0000-0000-0000-000000000093', 'l93@test.invalid', false),
  ('00000000-0000-0000-0000-000000000094', 'l94@test.invalid', false),
  ('00000000-0000-0000-0000-000000000095', 'l95@test.invalid', false),
  ('00000000-0000-0000-0000-000000000096', 'l96@test.invalid', false),
  ('00000000-0000-0000-0000-000000000097', null, true),
  ('00000000-0000-0000-0000-000000000098', null, true),
  ('00000000-0000-0000-0000-000000000099', null, true),
  ('00000000-0000-0000-0000-00000000009a', 'l9a@test.invalid', false);
update public.profiles set nickname = 't9_one' where id = '00000000-0000-0000-0000-000000000091';
update public.profiles set nickname = 't9_two' where id = '00000000-0000-0000-0000-000000000092';
insert into public.blocked_creators (user_id, creator_id)
values ('00000000-0000-0000-0000-00000000009a', '00000000-0000-0000-0000-000000000092');

create function pg_temp.u(who text) returns uuid language sql as $$
  select ('00000000-0000-0000-0000-0000000000' || who)::uuid;
$$;
create function pg_temp.c(k text) returns uuid language sql as $$
  select md5('trending-' || k)::uuid;
$$;
-- A published course with one lesson.
create function pg_temp.course(k text, creator text, published interval,
  closes timestamptz default null, opens timestamptz default null)
returns void language sql as $$
  insert into public.courses (id, creator_id, title, language, status, published_at, closes_at, opens_at)
  values (pg_temp.c(k), pg_temp.u(creator), 'Trending ' || k, 'en', 'published', now() - published, closes, opens);
  insert into public.sections (id, course_id, title, position)
  values (pg_temp.c(k), pg_temp.c(k), 'S', 0);
  insert into public.lessons (id, section_id, title, youtube_video_id, position)
  values (pg_temp.c(k), pg_temp.c(k), 'Video', 'jNQXAC9IVRw', 0);
$$;
create function pg_temp.start(k text, who text, ago interval default '1 day')
returns void language sql as $$
  insert into public.lesson_progress (user_id, lesson_id, started_at)
  values (pg_temp.u(who), pg_temp.c(k), now() - ago);
$$;
create function pg_temp.login(who text, guest boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', pg_temp.u(who), 'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- a: 4 learners. b, h: 3 learners, h is newer. e: 3 learners, by creator 92.
select pg_temp.course('a', '91', '10 days');
select pg_temp.course('b', '91', '9 days');
select pg_temp.course('h', '91', '2 days');
select pg_temp.course('e', '92', '20 days');
select pg_temp.start('a', w) from unnest(array['93', '94', '95', '96']) w;
select pg_temp.start(k, w) from unnest(array['b', 'h', 'e']) k, unnest(array['93', '94', '95']) w;
-- c: 2 learners, plus 3 guests and the creator, who do not count.
select pg_temp.course('c', '91', '8 days');
select pg_temp.start('c', w) from unnest(array['93', '94', '97', '98', '99', '91']) w;
-- d: 3 learners, but one started 20 days ago.
select pg_temp.course('d', '91', '30 days');
select pg_temp.start('d', '93', '20 days');
select pg_temp.start('d', w) from unnest(array['94', '95']) w;
-- f: closed. g: opens later.
select pg_temp.course('f', '91', '7 days', closes => now() - interval '1 hour');
select pg_temp.course('g', '91', '6 days', opens => now() + interval '1 day');
select pg_temp.start(k, w) from unnest(array['f', 'g']) k, unnest(array['93', '94', '95']) w;

-- ----------------------------------------------------------------- the order
select pg_temp.login('96');
set local role authenticated;
select results_eq(
  $$select title from public.get_trending_courses()$$,
  array['Trending a', 'Trending h', 'Trending b', 'Trending e'],
  'most learners first, then the newest course; guests, the creator, old starts, closed and unopened courses do not count');

select pg_temp.login('97', true);
select results_eq($$select count(*)::int from public.get_trending_courses()$$, array[4],
  'guests can see the row');

select pg_temp.login('9a');
select results_eq(
  $$select title from public.get_trending_courses()$$,
  array['Trending a', 'Trending h', 'Trending b'],
  'courses of a blocked creator never appear');

-- ---------------------------------------------------------------- privacy
select is(
  (select string_agg(a.attname, ',' order by a.attnum)
   from pg_attribute a where a.attrelid = 'public.course_cards'::regclass and a.attnum > 0),
  'id,title,language,published_at,creator_nickname,lesson_count,cover_video_id,quiz_count,closes_at,estimated_minutes,opens_at',
  'the cards it returns have no number of learners');
select function_returns('public', 'get_trending_courses', array[]::text[], 'setof course_cards',
  'it returns ordinary course cards');
select is(
  (select array_to_string(proargnames, ',') from pg_proc where oid = 'private.trending_course_ids'::regproc),
  'course_id,place',
  'the counting gives only the order of the courses');
reset role;
set local role anon;
select throws_ok($$select * from public.get_trending_courses()$$, '42501', null,
  'people who are not signed in cannot call it');
select throws_ok($$select * from private.trending_course_ids()$$, '42501', null,
  'nor the counting');
reset role;

-- ---------------------------------------------------------------- limits
select pg_temp.course('i', '91', '40 days');
select pg_temp.course('j', '91', '41 days');
select pg_temp.start(k, w) from unnest(array['i', 'j']) k, unnest(array['93', '94', '95']) w;
select pg_temp.login('96');
set local role authenticated;
select results_eq(
  $$select title from public.get_trending_courses()$$,
  array['Trending a', 'Trending h', 'Trending b', 'Trending e', 'Trending i'],
  'at most 5 courses');
reset role;

delete from public.lesson_progress where lesson_id in (
  select pg_temp.c(k) from unnest(array['b', 'h', 'e', 'i', 'j']) k);
set local role authenticated;
select is_empty($$select * from public.get_trending_courses()$$,
  'no row when fewer than 2 courses have at least 3 learners');
reset role;

select * from finish();
rollback;
