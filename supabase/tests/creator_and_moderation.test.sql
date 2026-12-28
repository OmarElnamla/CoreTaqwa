-- Permission tests for Phase 4: creator tools, review, reports and blocking.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 and a2 are creators, a3 is a guest, a4 an admin, a5 has no nickname.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000a1', 'creator@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a2', 'other@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a3', null, true),
  ('00000000-0000-0000-0000-0000000000a4', 'admin@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000a5', 'nameless@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000a4');
update public.profiles set nickname = 'p4_creator' where id = '00000000-0000-0000-0000-0000000000a1';
update public.profiles set nickname = 'p4_other' where id = '00000000-0000-0000-0000-0000000000a2';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
select id, 'Test Creator', 'Subjects for tests', 'Reasons for tests', 'approved'
from public.profiles where nickname in ('p4_creator', 'p4_other');

-- Course 1 is a1's draft. Course 2 is a2's published course.
insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1',
   'Draft', 'en', 'draft', null),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a2',
   'Published', 'en', 'published', '2026-01-01');
insert into public.sections (id, course_id, title, position) values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'One', 0),
  ('20000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000002', 'Other', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'One', 'jNQXAC9IVRw', 0),
  ('30000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000002', 'Other', 'jNQXAC9IVRw', 0);

create function pg_temp.login(who text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
create function pg_temp.changed(sql text) returns int language plpgsql as $$
declare n int;
begin
  execute sql;
  get diagnostics n = row_count;
  return n;
end $$;
create function pg_temp.status(course int) returns text language sql security definer as $$
  select status::text from public.courses
  where id = ('10000000-0000-0000-0000-00000000000' || course)::uuid;
$$;
-- Reviews the submission that is waiting now.
create function pg_temp.review(approve boolean, reason text) returns text language sql security definer as $$
  select format('select public.review_course(%L, %L, %L, %L)', id, approve, reason, submitted_at)
  from public.courses where id = '10000000-0000-0000-0000-000000000001';
$$;
create function pg_temp.call(fn text, args text) returns text language sql as $$
  select format('select public.%s(%s)', fn, args);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

\set c1 '''10000000-0000-0000-0000-000000000001'''
\set c2 '''10000000-0000-0000-0000-000000000002'''
\set quiz '''[{"type":"multiple_choice","prompt":"Pick","choices":["a","b","c"],"correct":2},{"type":"true_false","prompt":"Sure?","correct":1}]'''

-- -------------------------------------------------------------- no session
set local role anon;
select throws_ok('select * from public.reports', '42501', null, 'no session: reports');
select throws_ok('select * from public.blocked_creators', '42501', null, 'no session: blocks');
select throws_ok(pg_temp.call('submit_course', :'c1'), '42501', null, 'no session: submitting');
reset role;

-- ------------------------------------------------------------------- guest
select pg_temp.login('a3', true);
set local role authenticated;
select throws_ok($$insert into public.courses (title, language) values ('Mine', 'en')$$,
  '42501', null, 'a guest cannot create a course');
select throws_ok(pg_temp.call('submit_course', :'c1'), '42501', null, 'a guest cannot submit');
select throws_ok(pg_temp.call('get_creator_email', '''00000000-0000-0000-0000-0000000000a2'''),
  '42501', null, 'a guest cannot read an email');
select lives_ok(format('insert into public.reports (course_id, reason) values (%s, %L)', :'c2', 'spam'),
  'a guest can report a published course');
select throws_ok(format('insert into public.reports (course_id, reason) values (%s, %L)', :'c2', 'other'),
  '23505', null, 'but has one open report per course');
select throws_ok(format('insert into public.reports (course_id, reason) values (%s, %L)', :'c1', 'spam'),
  '42501', null, 'a draft cannot be reported');
select throws_ok(format('insert into public.reports (course_id, reason) values (%s, %L)', :'c2', 'boring'),
  '23514', null, 'the reason must be known');
select throws_ok(
  format('insert into public.reports (course_id, reason, reporter_id) values (%s, %L, %L)',
    :'c2', 'spam', '00000000-0000-0000-0000-0000000000a2'),
  '42501', null, 'nobody reports in the name of another user');
select throws_ok($$update public.reports set status = 'dismissed'$$, '42501', null,
  'a learner cannot close a report');
reset role;

select pg_temp.login('a5');
set local role authenticated;
select throws_ok($$insert into public.courses (title, language) values ('Mine', 'en')$$,
  '42501', null, 'a creator needs a nickname');
select is_empty('select * from public.reports', 'reports are private');
reset role;

-- ------------------------------------------------------------ own draft
select pg_temp.login('a1');
set local role authenticated;
select lives_ok($$insert into public.courses (title, language) values ('Created', 'ar')$$,
  'a registered user with a nickname creates a course');
select results_eq(
  $$select status::text, creator_id from public.courses where title = 'Created'$$,
  $$values ('draft', '00000000-0000-0000-0000-0000000000a1'::uuid)$$,
  'it is their own draft');
select throws_ok(
  $$insert into public.courses (title, language, creator_id)
    values ('Theirs', 'en', '00000000-0000-0000-0000-0000000000a2')$$,
  '42501', null, 'cannot create for someone else');
select throws_ok(
  $$insert into public.courses (title, language, status, published_at)
    values ('Public', 'en', 'published', now())$$, '42501', null, 'cannot create a published course');
select throws_ok($$update public.courses set status = 'published'$$, '42501', null,
  'cannot publish directly');
select throws_ok($$update public.courses set published_at = now()$$, '42501', null,
  'cannot set review dates');
select is(pg_temp.changed($$update public.courses set title = 'Edited' where id = '10000000-0000-0000-0000-000000000001'$$),
  1, 'edits the own draft');

select lives_ok($$insert into public.sections (course_id, title)
  values ('10000000-0000-0000-0000-000000000001', 'Two')$$, 'adds a section');
select lives_ok($$insert into public.lessons (section_id, title, youtube_video_id)
  values ('20000000-0000-0000-0000-000000000001', 'Two', 'aqz-KE-bpKQ')$$, 'adds a lesson');
select results_eq(
  $$select title, position from public.lessons
    where section_id = '20000000-0000-0000-0000-000000000001' order by position$$,
  $$values ('One', 0), ('Two', 1)$$, 'new items go to the end');
select throws_ok($$insert into public.sections (course_id, title, position)
  values ('10000000-0000-0000-0000-000000000001', 'x', 9)$$, '42501', null, 'positions are not writable');

-- Order.
select lives_ok($$select public.reorder_lessons('20000000-0000-0000-0000-000000000001',
  array(select id from public.lessons where section_id = '20000000-0000-0000-0000-000000000001'
    order by position desc))$$, 'reorders lessons');
select results_eq(
  $$select title from public.lessons
    where section_id = '20000000-0000-0000-0000-000000000001' order by position$$,
  $$values ('Two'), ('One')$$, 'the order is saved');
select lives_ok($$select public.reorder_sections('10000000-0000-0000-0000-000000000001',
  array(select id from public.sections where course_id = '10000000-0000-0000-0000-000000000001'
    order by position desc))$$, 'reorders sections');
select throws_ok($$select public.reorder_sections('10000000-0000-0000-0000-000000000001',
  array['20000000-0000-0000-0000-000000000001'::uuid])$$, '22023', null, 'an incomplete order is refused');
select throws_ok($$select public.reorder_lessons('20000000-0000-0000-0000-000000000002',
  array['30000000-0000-0000-0000-000000000002'::uuid])$$, '42501', null, 'cannot reorder others');

-- Quiz.
\set l1 '''30000000-0000-0000-0000-000000000001'''
select lives_ok(pg_temp.call('save_quiz', :'l1' || ',' || :'quiz'), 'saves a quiz');
select results_eq(
  $$select q.type::text, c.label from public.questions q
    join public.answer_keys k on k.question_id = q.id
    join public.answer_choices c on c.id = k.choice_id
    where q.lesson_id = '30000000-0000-0000-0000-000000000001' order by q.position$$,
  $$values ('multiple_choice', 'c'), ('true_false', 'False')$$, 'with the right answers');
update public.courses set language = 'ar' where id = '10000000-0000-0000-0000-000000000001';
select results_eq(
  $$select c.label from public.questions q join public.answer_choices c on c.question_id = q.id
    where q.lesson_id = '30000000-0000-0000-0000-000000000001' and q.type = 'true_false'
    order by c.position$$,
  $$values ('صحيح'), ('خطأ')$$, 'true and false follow the course language');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[{"type":"multiple_choice","prompt":"P","choices":["a","b"]}]'$$),
  '22023', null, 'a question needs a correct answer');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[{"type":"multiple_choice","prompt":"P","choices":["a","b"],"correct":2}]'$$),
  '22023', null, 'which must be one of the choices');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[{"type":"multiple_choice","prompt":"P","choices":["a"],"correct":0}]'$$),
  '22023', null, 'one choice is not enough');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[{"type":"multiple_choice","prompt":"P","choices":["1","2","3","4","5","6","7"],"correct":0}]'$$),
  '22023', null, 'seven choices are too many');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[{"type":"multiple_choice","prompt":"P","choices":["a"," "],"correct":0}]'$$),
  '23514', null, 'a choice needs text');
select is((select count(*)::int from public.questions where lesson_id = '30000000-0000-0000-0000-000000000001'),
  2, 'a refused quiz changes nothing');
select throws_ok(pg_temp.call('save_quiz', $$'30000000-0000-0000-0000-000000000002','[]'$$),
  '42501', null, 'cannot change the quiz of another creator');

-- Someone else's published course.
select is(pg_temp.changed($$update public.courses set title = 'x' where id = '10000000-0000-0000-0000-000000000002'$$),
  0, 'cannot edit another course');
select is(pg_temp.changed($$update public.lessons set title = 'x' where id = '30000000-0000-0000-0000-000000000002'$$),
  0, 'or its lessons');
select is(pg_temp.changed($$delete from public.sections where id = '20000000-0000-0000-0000-000000000002'$$),
  0, 'or delete its sections');
select throws_ok($$insert into public.sections (course_id, title)
  values ('10000000-0000-0000-0000-000000000002', 'x')$$, '42501', null, 'or add to it');
select throws_ok(pg_temp.call('submit_course', :'c2'), '42501', null, 'or submit it');
select throws_ok(pg_temp.call('return_course_to_draft', :'c2'), '42501', null, 'or take it down');

-- Submission.
select is(public.submit_course(:c1), array['empty_section'], 'an empty section blocks submission');
select is(pg_temp.status(1), 'draft', 'and the course stays a draft');
delete from public.sections where course_id = :c1 and title = 'Two';
select is(public.submit_course((select id from public.courses where title = 'Created')),
  array['no_sections'], 'a course needs a section');
select is(public.submit_course(:c1), '{}'::text[], 'a finished course is submitted');
select is(pg_temp.status(1), 'pending_review', 'and waits for review');

-- Locked while waiting.
select is(pg_temp.changed($$update public.courses set title = 'x' where id = '10000000-0000-0000-0000-000000000001'$$),
  0, 'a waiting course is locked');
select is(pg_temp.changed($$update public.lessons set youtube_video_id = 'xxxxxxxxxxx' where id = '30000000-0000-0000-0000-000000000001'$$),
  0, 'its videos cannot be swapped');
select is(pg_temp.changed($$delete from public.courses where id = '10000000-0000-0000-0000-000000000001'$$),
  0, 'it cannot be deleted');
select throws_ok(pg_temp.call('save_quiz', :'l1' || $$,'[]'$$), '42501', null, 'its quiz is locked');
select throws_ok(pg_temp.review(true, null), '42501', null, 'a creator cannot approve their own course');
select throws_ok(pg_temp.call('remove_course', :'c2' || $$,'x'$$), '42501', null, 'or remove others');
select throws_ok(pg_temp.call('dismiss_report', 'gen_random_uuid()'), '42501', null, 'or dismiss reports');

-- Remember this submission, withdraw it, swap the video and submit again.
select set_config('test.old_review', pg_temp.review(true, null), true);
select lives_ok(pg_temp.call('return_course_to_draft', :'c1'), 'a submission can be withdrawn');
select is(pg_temp.changed($$update public.lessons set youtube_video_id = 'aqz-KE-bpKQ' where id = '30000000-0000-0000-0000-000000000001'$$),
  1, 'and edited again');
select is(public.submit_course(:c1), '{}'::text[], 'and submitted again');
reset role;

-- ------------------------------------------------------------------- admin
select pg_temp.login('a4');
set local role authenticated;
select throws_ok(current_setting('test.old_review'), 'CT001', null,
  'an admin cannot approve a version they did not see');
select throws_ok(pg_temp.review(false, ' '), '22023', null, 'a rejection needs a reason');
select lives_ok(pg_temp.review(false, 'Fix the title'), 'an admin rejects');
select throws_ok(pg_temp.review(true, null), 'CT001', null, 'a handled course cannot be reviewed again');
select is(public.get_creator_email('00000000-0000-0000-0000-0000000000a1'), 'creator@test.invalid',
  'an admin sees the email of a creator');
select is(public.get_creator_email('00000000-0000-0000-0000-0000000000a5'), null,
  'but not of someone without a course');
select is((select count(*)::int from public.reports), 1, 'an admin sees all reports');
reset role;

select pg_temp.login('a1');
set local role authenticated;
select is((select rejection_reason from public.courses where id = :c1), 'Fix the title',
  'the creator reads the reason');
select is(pg_temp.changed($$update public.courses set title = 'Fixed' where id = '10000000-0000-0000-0000-000000000001'$$),
  1, 'and can edit a rejected course');
select is(public.submit_course(:c1), '{}'::text[], 'and resubmit it');
reset role;

-- A learner who watched, but waits for a quiz that the creator then removes.
insert into public.lesson_progress (user_id, lesson_id, watched_at)
values ('00000000-0000-0000-0000-0000000000a3', :l1, now()),
  ('00000000-0000-0000-0000-0000000000a5', :l1, null);
select pg_temp.login('a4');
set local role authenticated;
select lives_ok(pg_temp.review(true, null), 'an admin approves');
reset role;
select is(pg_temp.status(1), 'published', 'the course is public');
select is((select completed_at from public.lesson_progress
  where lesson_id = :l1 and user_id = '00000000-0000-0000-0000-0000000000a3'), null,
  'a lesson still waits for its quiz');
create temp table first_date as select published_at from public.courses where id = :c1;

select pg_temp.login('a1');
set local role authenticated;
select is(pg_temp.changed($$update public.courses set title = 'x' where id = '10000000-0000-0000-0000-000000000001'$$),
  0, 'a published course is locked');
select throws_ok(format('insert into public.reports (course_id, reason) values (%s, %L)', :'c1', 'spam'),
  '42501', null, 'creators cannot report themselves');
select lives_ok(pg_temp.call('return_course_to_draft', :'c1'), 'to edit, it goes back to draft');
select lives_ok(pg_temp.call('save_quiz', :'l1' || $$,'[]'$$), 'an empty list removes the quiz');
select is(public.submit_course(:c1), '{}'::text[], 'and needs approval again');
reset role;
select is((select count(*)::int from public.lesson_progress where lesson_id = :l1), 2,
  'learner progress is kept');
select pg_temp.login('a4');
set local role authenticated;
select lives_ok(pg_temp.review(true, null), 'approved again');
reset role;
select is((select published_at from public.courses where id = :c1),
  (select published_at from first_date), 'it keeps its place on Home');
select results_eq(
  $$select user_id::text like '%a3', completed_at is not null from public.lesson_progress
    where lesson_id = '30000000-0000-0000-0000-000000000001' order by 1 desc$$,
  'values (true, true), (false, false)', 'watched lessons complete when the quiz is gone, others do not');

-- ---------------------------------------------------------------- blocking
insert into public.lesson_progress (user_id, lesson_id)
values ('00000000-0000-0000-0000-0000000000a3', '30000000-0000-0000-0000-000000000002');
select pg_temp.login('a3', true);
set local role authenticated;
select is((select count(*)::int from public.course_cards where id::text like '10000000-%'), 2, 'two public courses');
select lives_ok($$insert into public.blocked_creators (creator_id)
  values ('00000000-0000-0000-0000-0000000000a2')$$, 'a guest blocks a creator');
select is((select count(*)::int from public.course_cards where id::text like '10000000-%'), 1, 'their course leaves Home');
select is_empty($$select 1 from public.lessons where id = '30000000-0000-0000-0000-000000000002'$$,
  'and cannot be opened');
select is_empty($$select 1 from public.get_my_learning() where course_id = '10000000-0000-0000-0000-000000000002'$$,
  'and leaves My Learning');
select throws_ok($$insert into public.blocked_creators (creator_id)
  values ('00000000-0000-0000-0000-0000000000a3')$$, '23514', null, 'nobody blocks themselves');
reset role;
select pg_temp.login('a4');
set local role authenticated;
select is_empty('select * from public.blocked_creators', 'blocks are private');
insert into public.blocked_creators (creator_id) values ('00000000-0000-0000-0000-0000000000a2');
select is((select count(*)::int from public.course_cards where id::text like '10000000-%'), 1,
  'a block also works for an admin on Home');
select is((select count(*)::int from public.courses where id = :c2), 1, 'who can still moderate the course');
reset role;
select pg_temp.login('a3', true);
set local role authenticated;
select is(pg_temp.changed('delete from public.blocked_creators'), 1, 'unblocks only their own');
select is((select count(*)::int from public.course_cards where id::text like '10000000-%'), 2, 'the course is back');
select isnt_empty($$select 1 from public.get_my_learning() where course_id = '10000000-0000-0000-0000-000000000002'$$,
  'also in My Learning');
reset role;

-- ----------------------------------------------------------------- reports
select pg_temp.login('a1');
set local role authenticated;
select lives_ok(format('insert into public.reports (course_id, reason, details) values (%s, %L, %L)',
  :'c2', 'copyright', 'Copied'), 'another user reports the same course');
select is((select count(*)::int from public.reports), 1, 'and sees only their own report');
reset role;
select pg_temp.login('a4');
set local role authenticated;
select lives_ok($$select public.dismiss_report(id) from public.reports where reason = 'spam'$$, 'an admin dismisses a report');
select throws_ok(pg_temp.call('remove_course', :'c2' || $$,''$$), '22023', null, 'a removal needs a reason');
select lives_ok(pg_temp.call('remove_course', :'c2' || $$,'Copyright'$$), 'an admin removes a course');
select results_eq('select reason, status::text, resolved_at is not null from public.reports order by reason',
  $$values ('copyright', 'resolved', true), ('spam', 'dismissed', true)$$, 'which closes its open reports');
select throws_ok(pg_temp.call('remove_course', :'c2' || $$,'x'$$), 'CT001', null, 'it is no longer published');
reset role;
select is(pg_temp.status(2), 'rejected', 'the creator can fix and resubmit it');

select * from finish();
rollback;
