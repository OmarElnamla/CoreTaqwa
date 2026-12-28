-- Tests for Phase 6: creator applications, separate quizzes, trailers, limited
-- courses and search.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- d1 creates, d2 learns, d3 is a guest, d4 an admin, d5 has no nickname.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000d1', 'creator@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000d2', 'learner@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000d3', null, true),
  ('00000000-0000-0000-0000-0000000000d4', 'admin@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000d5', 'nameless@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000d4');
update public.profiles set nickname = 'p6_khalid' where id = '00000000-0000-0000-0000-0000000000d1';
update public.profiles set nickname = 'p6_learner' where id = '00000000-0000-0000-0000-0000000000d2';
update public.profiles set nickname = 'p6_boss' where id = '00000000-0000-0000-0000-0000000000d4';

create function pg_temp.login(who text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
create function pg_temp.review(approve boolean, reason text) returns text language sql security definer as $$
  select format('select public.review_application(%L, %L, %L, %L)', user_id, approve, reason, submitted_at)
  from public.creator_applications where user_id = '00000000-0000-0000-0000-0000000000d1';
$$;
create function pg_temp.review_course() returns text language sql security definer as $$
  select format('select public.review_course(%L, true, null, %L)', id, submitted_at)
  from public.courses where id = '16000000-0000-0000-0000-000000000001';
$$;
create function pg_temp.found(query text, lang text default null) returns text language sql as $$
  select coalesce(string_agg(title, ' | '), '') from public.search_courses(query, lang, 0, 20)
  where creator_nickname like 'p6%';
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

\set apply 'select public.apply_as_creator(''Khalid Test'', ''Arabic grammar for beginners'', ''I taught it at a school for years'', '
\set new_course 'insert into public.courses (title, language) values (''Mine'', ''en'')'

-- ------------------------------------------------------------ applications
set local role anon;
select throws_ok('select * from public.creator_applications', '42501', null, 'no session: applications');
select throws_ok(:'apply' || 'null)', '42501', null, 'no session: applying');
reset role;

select pg_temp.login('d3', true);
set local role authenticated;
select throws_ok(:'apply' || 'null)', '42501', null, 'a guest cannot apply');
reset role;

select pg_temp.login('d5');
set local role authenticated;
select throws_ok(:'apply' || 'null)', '42501', null, 'applying needs a nickname');
reset role;

select pg_temp.login('d1');
set local role authenticated;
select throws_ok(:'new_course', '42501', null, 'no course without an application');
select throws_ok($$insert into public.creator_applications (user_id, full_name, subject, motivation, status)
  values ('00000000-0000-0000-0000-0000000000d1', 'Khalid', 'Subjects for tests', 'Reasons for tests', 'approved')$$,
  '42501', null, 'nobody writes an application directly');
select throws_ok($$select public.apply_as_creator('K', 'Arabic grammar', 'I taught it before', null)$$,
  '23514', null, 'a name that is too short is refused');
select throws_ok(:'apply' || '''javascript:alert(1)'')', '23514', null, 'only web links');
select lives_ok(:'apply' || '''https://example.com/me'')', 'a registered user applies');
select throws_ok(:'apply' || 'null)', '42501', null, 'a waiting application cannot be changed');
select throws_ok(:'new_course', '42501', null, 'no course while waiting');
select throws_ok(pg_temp.review(true, null), '42501', null, 'nobody approves themselves');
select throws_ok($$update public.creator_applications set status = 'approved'$$,
  '42501', null, 'the status cannot be written');
reset role;

select pg_temp.login('d2');
set local role authenticated;
select is((select count(*)::int from public.creator_applications), 0, 'others cannot read a real name');
reset role;

select pg_temp.login('d4');
set local role authenticated;
select is((select full_name from public.creator_applications
  where user_id = '00000000-0000-0000-0000-0000000000d1'), 'Khalid Test', 'an admin reads it');
select throws_ok(pg_temp.review(false, ' '), '22023', null, 'a refusal needs a reason');
select throws_ok($$select public.review_application('00000000-0000-0000-0000-0000000000d1', true, null, now() - interval '1 day')$$,
  'CT001', null, 'an outdated decision is refused');
select lives_ok(pg_temp.review(false, 'Please add a link'), 'an admin refuses');
select throws_ok(pg_temp.review(true, null), 'CT001', null, 'it is decided only once');
select lives_ok(:'new_course', 'an admin needs no application');
reset role;

select pg_temp.login('d1');
set local role authenticated;
select is((select rejection_reason from public.creator_applications), 'Please add a link', 'the applicant reads the reason');
select throws_ok(:'new_course', '42501', null, 'no course after a refusal');
select lives_ok(:'apply' || 'null)', 'they can apply again');
select results_eq('select status::text, rejection_reason, link from public.creator_applications',
  $$values ('pending', null::text, null::text)$$, 'the new application waits');
reset role;

select pg_temp.login('d4');
set local role authenticated;
select lives_ok(pg_temp.review(true, null), 'an admin approves');
reset role;

select pg_temp.login('d1');
set local role authenticated;
select lives_ok(:'new_course', 'an approved creator makes a course');
select throws_ok(:'apply' || 'null)', '42501', null, 'an approved application is final');

-- -------------------------------------------- a course with everything new
reset role;
insert into public.courses (id, creator_id, title, description, language) values
  ('16000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000d1',
   'Kitchen chemistry', 'Why bread rises', 'en');
insert into public.sections (id, course_id, title, position) values
  ('26000000-0000-0000-0000-000000000001', '16000000-0000-0000-0000-000000000001', 'One', 0);

select pg_temp.login('d1');
set local role authenticated;
select lives_ok($$update public.courses set trailer_video_id = 'jNQXAC9IVRw', open_days = 7
  where id = '16000000-0000-0000-0000-000000000001'$$, 'a creator sets a trailer and the days');
select throws_ok($$update public.courses set trailer_video_id = 'https://bad'
  where id = '16000000-0000-0000-0000-000000000001'$$, '23514', null, 'a trailer is a video ID');
select throws_ok($$update public.courses set open_days = 0
  where id = '16000000-0000-0000-0000-000000000001'$$, '23514', null, 'at least one day');
select throws_ok($$update public.courses set closes_at = now() + interval '9 years'
  where id = '16000000-0000-0000-0000-000000000001'$$, '42501', null, 'the closing date cannot be written');
select lives_ok($$insert into public.lessons (section_id, title)
  values ('26000000-0000-0000-0000-000000000001', 'Final quiz')$$, 'a quiz without a video');
select is(public.submit_course('16000000-0000-0000-0000-000000000001'),
  array['empty_quiz'], 'a separate quiz needs questions');
reset role;
update public.lessons set id = '36000000-0000-0000-0000-000000000001'
where section_id = '26000000-0000-0000-0000-000000000001';
select pg_temp.login('d1');
set local role authenticated;
select lives_ok($$select public.save_quiz('36000000-0000-0000-0000-000000000001',
  '[{"type":"true_false","prompt":"Yeast makes gas","correct":0}]')$$, 'the quiz gets a question');
select lives_ok($$insert into public.lessons (section_id, title, youtube_video_id)
  values ('26000000-0000-0000-0000-000000000001', 'Sourdough', 'lkF0TQJO0bA')$$, 'and a video lesson');
select is(public.submit_course('16000000-0000-0000-0000-000000000001'), '{}'::text[], 'now it is submitted');
reset role;
select pg_temp.login('d4');
set local role authenticated;
select lives_ok(pg_temp.review_course(), 'the course is approved');
reset role;

-- ---------------------------------------------------------------- learners
create function pg_temp.answer(is_right boolean) returns text language sql security definer as $$
  select format('select passed, completed from public.submit_quiz(%L, %L)',
    q.lesson_id, jsonb_build_object(q.id, c.id))
  from public.questions q
  join public.answer_choices c on c.question_id = q.id
  join public.answer_keys k on k.question_id = q.id
  where q.lesson_id = '36000000-0000-0000-0000-000000000001'
    and (c.id = k.choice_id) = is_right;
$$;
grant execute on function pg_temp.answer(boolean) to authenticated;

select pg_temp.login('d3', true);
set local role authenticated;
select results_eq($$select lesson_count, quiz_count, cover_video_id, closes_at = now() + interval '7 days'
  from public.course_cards where id = '16000000-0000-0000-0000-000000000001'$$,
  $$values (1, 1, 'jNQXAC9IVRw', true)$$, 'the card counts both kinds, and shows the trailer and the end');
select results_eq(pg_temp.answer(false), 'values (false, false)', 'a failed separate quiz is not complete');
select results_eq(pg_temp.answer(true), 'values (true, true)', 'a passed one is complete without a video');
select results_eq($$select completed_count, lesson_count, is_closed from public.get_my_learning()$$,
  'values (1, 2, false)', 'it counts in My Learning');

-- ------------------------------------------------------------------ search
select is(pg_temp.found('chemistry'), 'Kitchen chemistry', 'finds a word of the title');
select is(pg_temp.found('chemsitry KITCHEN'), 'Kitchen chemistry', 'any order, any case, swapped letters');
select is(pg_temp.found('khalid'), 'Kitchen chemistry', 'finds the creator');
select is(pg_temp.found('sourdough'), 'Kitchen chemistry', 'finds a lesson');
select is(pg_temp.found('bread'), 'Kitchen chemistry', 'finds the description');
select is(pg_temp.found('kitchen cars'), '', 'every word must fit');
select is(pg_temp.found('kitchen', 'ar'), '', 'the language filter');
select is(pg_temp.found('?!'), '', 'only punctuation finds nothing');
select is(pg_temp.found('%'), '', 'a wildcard finds nothing');
reset role;

insert into public.courses (creator_id, title, language, status, published_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'تفسيرُ القُرآنِ الكريم', 'ar', 'published', now()),
  ('00000000-0000-0000-0000-0000000000d1', 'Secret chemistry draft', 'en', 'draft', null);
select pg_temp.login('d3', true);
set local role authenticated;
select is(pg_temp.found('تفسير قران'), 'تفسيرُ القُرآنِ الكريم', 'Arabic without marks, hamza or article');
select is(pg_temp.found('تفسر'), 'تفسيرُ القُرآنِ الكريم', 'Arabic with a missing letter');
reset role;
select pg_temp.login('d1');
set local role authenticated;
select is(pg_temp.found('chemistry'), 'Kitchen chemistry', 'drafts are never found, not even by their creator');
select throws_ok($$select public.reopen_course('16000000-0000-0000-0000-000000000001', 30)$$,
  '42501', null, 'an open course cannot be extended');
reset role;

-- ----------------------------------------------------------------- closing
update public.courses set closes_at = now() - interval '1 second'
where id = '16000000-0000-0000-0000-000000000001';
select pg_temp.login('d3', true);
set local role authenticated;
select is((select count(*)::int from public.courses where id = '16000000-0000-0000-0000-000000000001'), 0, 'a closed course is hidden');
select is((select count(*)::int from public.lessons where section_id = '26000000-0000-0000-0000-000000000001'), 0, 'with its lessons');
select is(pg_temp.found('chemistry'), '', 'it is not found');
select throws_ok(pg_temp.answer(true), '42501', null, 'its quiz cannot be taken');
select results_eq('select title, completed_count, is_closed from public.get_my_learning()',
  $$values ('Kitchen chemistry', 1, true)$$, 'progress stays in My Learning');
select throws_ok($$select public.reopen_course('16000000-0000-0000-0000-000000000001', 7)$$,
  '42501', null, 'learners cannot open it');
reset role;

select pg_temp.login('d1');
set local role authenticated;
select is((select count(*)::int from public.courses where id = '16000000-0000-0000-0000-000000000001'), 1, 'its creator still sees it');
select throws_ok($$select public.reopen_course('16000000-0000-0000-0000-000000000001', 0)$$,
  '22023', null, 'not for zero days');
select lives_ok($$select public.reopen_course('16000000-0000-0000-0000-000000000001', 3)$$, 'its creator opens it again');
reset role;
select is((select closes_at from public.courses where id = '16000000-0000-0000-0000-000000000001'),
  now() + interval '3 days', 'for the chosen days');
update public.courses set closes_at = now() where id = '16000000-0000-0000-0000-000000000001';
select pg_temp.login('d1');
set local role authenticated;
select lives_ok($$select public.reopen_course('16000000-0000-0000-0000-000000000001', null)$$, 'or for good');
reset role;
select is((select closes_at from public.courses where id = '16000000-0000-0000-0000-000000000001'), null, 'then it never closes');

-- ---------------------------------------------------------------- deletion
delete from auth.users where id = '00000000-0000-0000-0000-0000000000d1';
select is((select count(*)::int from public.creator_applications
  where user_id = '00000000-0000-0000-0000-0000000000d1'), 0, 'the application goes with the account');

select * from finish();
rollback;
