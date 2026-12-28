-- Tests for Phase 7: the time a course takes, typed answers,
-- pictures and ranks, and certificates.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- e1 creates, e2 learns, e3 is another creator, e4 an admin, e5 a guest.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000e1', 'creator7@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000e2', 'learner7@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000e3', 'other7@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000e4', 'admin7@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000e5', null, true);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000e4');
update public.profiles set nickname = 'p7_salma' where id = '00000000-0000-0000-0000-0000000000e1';
update public.profiles set nickname = 'p7_learner' where id = '00000000-0000-0000-0000-0000000000e2';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000000e1', 'Salma Test', 'Subjects for tests', 'Reasons for tests', 'approved');

create function pg_temp.login(who text, guest boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- ---------------------------------------------------------------- the time
select pg_temp.login('e1');
set local role authenticated;
select lives_ok($$insert into public.courses (title, language, estimated_minutes)
  values ('Zebrafish keeping', 'en', 90)$$,
  'a creator says how long a course takes');
select throws_ok($$update public.courses set estimated_minutes = 0$$, '23514', null, 'zero minutes are refused');
select throws_ok($$update public.courses set estimated_minutes = 6001$$, '23514', null, 'too many minutes are refused');
reset role;
update public.courses set id = '17000000-0000-0000-0000-000000000001',
  status = 'published', published_at = now()
where title = 'Zebrafish keeping';

select pg_temp.login('e2');
set local role authenticated;
select is((select estimated_minutes from public.course_cards where id = '17000000-0000-0000-0000-000000000001'),
  90::smallint, 'learners see the time');
select is((select count(*) from public.search_courses('zebrafish', null, 0, 20)), 1::bigint, 'a search without a time');
select is((select count(*) from public.search_courses('zebrafish', null, 0, 20, 60, 180)), 1::bigint, 'a time that fits');
select is((select count(*) from public.search_courses('zebrafish', null, 0, 20, null, 90)), 0::bigint, 'the upper end is not included');
select is((select count(*) from public.search_courses('zebrafish', null, 0, 20, 90, null)), 1::bigint, 'the lower end is included');
reset role;
update public.courses set estimated_minutes = null where id = '17000000-0000-0000-0000-000000000001';
set local role authenticated;
select is((select count(*) from public.search_courses('zebrafish', null, 0, 20, null, 60)), 0::bigint, 'a course without a time fits no time');
select is_empty($$update public.courses set estimated_minutes = 5 returning id$$,
  'a learner changes no time');
reset role;

-- ----------------------------------------------------------- typed answers
insert into public.courses (id, creator_id, title, language)
values ('17000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000e1', 'Typing course', 'en');
insert into public.sections (id, course_id, title, position)
values ('17500000-0000-0000-0000-000000000002', '17000000-0000-0000-0000-000000000002', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position)
values ('17e00000-0000-0000-0000-000000000002', '17500000-0000-0000-0000-000000000002', 'Typed quiz', null, 0);

create function pg_temp.answers(typed text, choice int) returns jsonb language sql security definer as $$
  select jsonb_object_agg(q.id, case when q.type = 'typed' then typed else
    (select a.id::text from public.answer_choices a where a.question_id = q.id and a.position = choice) end)
  from public.questions q where q.lesson_id = '17e00000-0000-0000-0000-000000000002';
$$;
create function pg_temp.waiting() returns uuid language sql security definer as $$
  select id from public.quiz_attempts
  where lesson_id = '17e00000-0000-0000-0000-000000000002' and passed is null;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

select pg_temp.login('e1');
set local role authenticated;
select lives_ok($$select public.save_quiz('17e00000-0000-0000-0000-000000000002',
  '[{"type":"typed","prompt":"Why?"},{"type":"true_false","prompt":"Yes?","correct":0}]')$$,
  'a creator saves a typed question');
select is(public.submit_course('17000000-0000-0000-0000-000000000002'), '{}'::text[],
  'a typed question needs no correct answer');
reset role;
update public.courses set status = 'published', published_at = now()
where id = '17000000-0000-0000-0000-000000000002';

select pg_temp.login('e2');
set local role authenticated;
select throws_ok($$select * from public.submit_quiz('17e00000-0000-0000-0000-000000000002', pg_temp.answers('  ', 0))$$,
  '22023', null, 'an empty typed answer is refused');
select throws_ok($$select * from public.submit_quiz('17e00000-0000-0000-0000-000000000002', pg_temp.answers(repeat('x', 1001), 0))$$,
  '22023', null, 'a typed answer that is too long is refused');
select results_eq($$select score_percent, passed, completed from public.submit_quiz(
  '17e00000-0000-0000-0000-000000000002', pg_temp.answers(' Because ', 0))$$,
  $$values (null::int, null::boolean, false)$$, 'an attempt with a typed answer waits');
select throws_ok($$select * from public.submit_quiz('17e00000-0000-0000-0000-000000000002', pg_temp.answers('Again', 0))$$,
  'CT004', null, 'only one attempt waits');
select results_eq('select prompt, answer, is_typed, is_right from public.attempt_answers order by position',
  $$values ('Why?', 'Because', true, null::boolean), ('Yes?', 'True', false, true)$$, 'the learner reads the own answers');
select throws_ok('update public.attempt_answers set is_right = true', '42501', null, 'nobody writes a mark directly');
select throws_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{"0":true}'), '42501', null, 'learners do not mark');
select is_empty('select * from public.get_attempts_to_mark(0, 20)', 'learners have nothing to mark');
reset role;

select pg_temp.login('e3');
set local role authenticated;
select is_empty('select * from public.attempt_answers', 'others do not read the answers');
select is_empty('select * from public.get_attempts_to_mark(0, 20)', 'another creator gets nothing');
select throws_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{"0":true}'), '42501', null, 'another creator does not mark');
reset role;

-- The creator changes the quiz before marking.
update public.courses set status = 'draft' where id = '17000000-0000-0000-0000-000000000002';
select pg_temp.login('e1');
set local role authenticated;
select lives_ok($$select public.save_quiz('17e00000-0000-0000-0000-000000000002',
  '[{"type":"typed","prompt":"New question"}]')$$, 'the quiz changes');
select results_eq('select course_title, lesson_title, answers from public.get_attempts_to_mark(0, 20)',
  $$values ('Typing course', 'Typed quiz', '[{"prompt": "Why?", "answer": "Because", "position": 0}]'::jsonb)$$,
  'the creator still sees the question that was answered, and no name');
select throws_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{}'), '22023', null, 'every answer needs a mark');
select throws_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{"0":true,"1":true}'), '22023', null, 'other answers cannot be marked');
select throws_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{"0":"yes"}'), '22023', null, 'a mark is true or false');
select set_config('test.attempt', pg_temp.waiting()::text, true);
select lives_ok(format('select public.mark_attempt(%L, %L)', pg_temp.waiting(), '{"0":true}'), 'the creator marks');
select throws_ok(format('select public.mark_attempt(%L, %L)', current_setting('test.attempt'), '{"0":false}'), 'CT001', null, 'a mark is final');
select is_empty('select * from public.quiz_attempts', 'the creator does not see whose attempt it was');
reset role;

select results_eq($$select score_percent::int, passed, correct_count from public.quiz_attempts
  where user_id = '00000000-0000-0000-0000-0000000000e2'$$, $$values (100, true, 2)$$, 'both kinds count for the score');
select isnt((select completed_at from public.lesson_progress
  where user_id = '00000000-0000-0000-0000-0000000000e2' and lesson_id = '17e00000-0000-0000-0000-000000000002'),
  null, 'a passed quiz completes the lesson');

-- ------------------------------------------------------ pictures and ranks
\set png 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='

select pg_temp.login('e5', true);
set local role authenticated;
select throws_ok(format('insert into public.profile_pictures (picture) values (%L)', :'png'), '42501', null, 'a guest adds no picture');
reset role;

select pg_temp.login('e1');
set local role authenticated;
select lives_ok(format('insert into public.profile_pictures (picture) values (%L)', :'png'), 'a registered user adds a picture');
select throws_ok($$update public.profile_pictures set picture = 'PHNjcmlwdD4='$$, '23514', null, 'only PNG pictures');
select throws_ok(format('insert into public.profile_pictures (user_id, picture) values (%L, %L)', '00000000-0000-0000-0000-0000000000e2', :'png'),
  '42501', null, 'nobody adds a picture for someone else');
select throws_ok($$select public.remove_profile_picture('00000000-0000-0000-0000-0000000000e1')$$, '42501', null, 'only admins remove pictures of others');
reset role;

-- A guest and the creator open the course too. Both must not count.
insert into public.lesson_progress (user_id, lesson_id) values
  ('00000000-0000-0000-0000-0000000000e5', '17e00000-0000-0000-0000-000000000002'),
  ('00000000-0000-0000-0000-0000000000e1', '17e00000-0000-0000-0000-000000000002');

select pg_temp.login('e2');
set local role authenticated;
select is_empty('select * from public.profile_pictures', 'pictures of others are not in the table');
select results_eq($$select picture is not null, learner_count from public.get_creator_card('00000000-0000-0000-0000-0000000000e1')$$,
  $$values (true, 1)$$, 'learners see the picture and only registered learners count');
select is_empty($$select * from public.get_creator_card('00000000-0000-0000-0000-0000000000e3')$$, 'nothing about someone without a course');
reset role;

select pg_temp.login('e4');
set local role authenticated;
select lives_ok($$select public.remove_profile_picture('00000000-0000-0000-0000-0000000000e1')$$, 'an admin removes a picture');
reset role;
select is_empty($$select 1 from public.profile_pictures where user_id = '00000000-0000-0000-0000-0000000000e1'$$, 'the picture is gone');

-- ------------------------------------------------------------ certificates
-- A course with one quiz that has a single question, and one video.
insert into public.courses (id, creator_id, title, language) values
  ('17000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000e1', 'Certified course', 'en'),
  ('17000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000e1', 'Only a video', 'en');
insert into public.sections (id, course_id, title, position) values
  ('17500000-0000-0000-0000-000000000003', '17000000-0000-0000-0000-000000000003', 'S', 0),
  ('17500000-0000-0000-0000-000000000004', '17000000-0000-0000-0000-000000000004', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('17e00000-0000-0000-0000-000000000003', '17500000-0000-0000-0000-000000000003', 'Quiz', null, 0),
  ('17e00000-0000-0000-0000-000000000004', '17500000-0000-0000-0000-000000000003', 'Video', 'jNQXAC9IVRw', 1),
  ('17e00000-0000-0000-0000-000000000005', '17500000-0000-0000-0000-000000000004', 'Video', 'jNQXAC9IVRw', 0);

select pg_temp.login('e1');
set local role authenticated;
select lives_ok($$select public.save_quiz('17e00000-0000-0000-0000-000000000003',
  '[{"type":"true_false","prompt":"Yes?","correct":0}]')$$, 'a quiz for the certificate');
select lives_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000003',
  '{"template":"night","font":"amiri"}')$$, 'a creator picks a design');
select lives_ok(format('select public.save_certificate(%L, %L)', '17000000-0000-0000-0000-000000000003',
  json_build_object('picture', :'png', 'font', 'kufi', 'name_x', 0.4, 'name_y', 0.7, 'name_size', 0.05, 'name_color', '#FFFFFF')),
  'or uploads one');
select results_eq($$select template, font, name_y from public.certificate_designs where course_id = '17000000-0000-0000-0000-000000000003'$$,
  $$values (null::text, 'kufi', 0.7::real)$$, 'the unused old design is gone');
select throws_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000003', '{"font":"amiri"}')$$,
  '23514', null, 'a design needs a template or a picture');
select throws_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000003', '{"template":"night","font":"amiri","name_x":2}')$$,
  '23514', null, 'the name stays on the picture');
select throws_ok($$insert into public.certificate_designs (course_id, template, font)
  values ('17000000-0000-0000-0000-000000000003', 'night', 'amiri')$$, '42501', null, 'designs are written by the function only');
select lives_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000004', '{"template":"night","font":"amiri"}')$$, 'a design for a course without a quiz');
select is(public.submit_course('17000000-0000-0000-0000-000000000004'), array['certificate_without_quiz'], 'which cannot be submitted');
select is(public.submit_course('17000000-0000-0000-0000-000000000003'), '{}', 'the other one can');
select throws_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000003', null)$$, '42501', null, 'a submitted design is locked');
reset role;

select pg_temp.login('e3');
set local role authenticated;
select is_empty('select * from public.certificate_designs', 'other creators do not see a design');
select throws_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000004', null)$$, '42501', null, 'or change it');
reset role;
select pg_temp.login('e4');
set local role authenticated;
select isnt_empty('select * from public.certificate_designs', 'an admin sees the designs');
reset role;
update public.courses set status = 'published', published_at = now() where id = '17000000-0000-0000-0000-000000000003';

select pg_temp.login('e2');
set local role authenticated;
select results_eq($$select * from public.get_certificate_progress('17000000-0000-0000-0000-000000000003')$$, 'values (1, 0)', 'the video does not count');
select is_empty($$select * from public.get_certificate_progress('17000000-0000-0000-0000-000000000004')$$, 'nothing about a course that is not public');
select throws_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', 'Amal')$$, '42501', null, 'no certificate before the quiz is passed');
reset role;
insert into public.quiz_attempts (user_id, lesson_id, correct_count, question_count, score_percent, passed) values
  ('00000000-0000-0000-0000-0000000000e2', '17e00000-0000-0000-0000-000000000003', 0, 1, 0, false);
set local role authenticated;
select throws_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', 'Amal')$$, '42501', null, 'or after a failed attempt');
reset role;
insert into public.quiz_attempts (user_id, lesson_id, correct_count, question_count, score_percent, passed) values
  ('00000000-0000-0000-0000-0000000000e2', '17e00000-0000-0000-0000-000000000003', 1, 1, 100, true),
  ('00000000-0000-0000-0000-0000000000e5', '17e00000-0000-0000-0000-000000000003', 1, 1, 100, true);
set local role authenticated;
select throws_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', ' A ')$$, '23514', null, 'a name has two characters or more');
select throws_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', E'Am\nal')$$, '23514', null, 'and one line');
select lives_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', ' أمل النملة ')$$, 'the learner gets the certificate without watching');
select lives_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', 'Someone else')$$, 'asking again is no error');
select results_eq('select name, course_title from public.certificates', $$values ('أمل النملة', 'Certified course')$$, 'and keeps the first name');
select results_eq('select font from public.certificate_designs', $$values ('kufi')$$, 'the holder sees the design');
select throws_ok($$update public.certificates set name = 'Other'$$, '42501', null, 'the name cannot be changed');
reset role;

select pg_temp.login('e5', true);
set local role authenticated;
select throws_ok($$select public.claim_certificate('17000000-0000-0000-0000-000000000003', 'Guest')$$, '42501', null, 'a guest gets none');
reset role;

-- The creator changes the design. The given certificate keeps the old one.
update public.courses set status = 'draft' where id = '17000000-0000-0000-0000-000000000003';
select pg_temp.login('e1');
set local role authenticated;
select lives_ok($$select public.save_certificate('17000000-0000-0000-0000-000000000003', '{"template":"modern","font":"plex"}')$$, 'a new design');
select is_empty('select * from public.certificates', 'the creator does not see who holds a certificate');
reset role;
select pg_temp.login('e2');
set local role authenticated;
select results_eq('select d.font from public.certificates c join public.certificate_designs d on d.id = c.design_id', $$values ('kufi')$$, 'an old certificate keeps its design');
select is((select count(*) from public.certificate_designs), 1::bigint, 'and the holder does not see the new one');
reset role;

select * from finish();
rollback;
