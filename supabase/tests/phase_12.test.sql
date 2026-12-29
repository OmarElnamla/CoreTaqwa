-- Tests for own MP4 and MP3 lessons, typed entrance questions, profiles and
-- feedback.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is an admin, a4 is a guest, a5 creates too.
insert into auth.users (id, email, is_anonymous, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000013a1', 'creator13@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000013a2', 'learner13@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000013a3', 'admin13@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000013a4', null, true, null),
  ('00000000-0000-0000-0000-0000000013a5', 'other13@test.invalid', false, now());
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000013a3');
update public.profiles set nickname = 'p13_one' where id = '00000000-0000-0000-0000-0000000013a1';
update public.profiles set nickname = 'p13_two' where id = '00000000-0000-0000-0000-0000000013a2';
update public.profiles set nickname = 'p13_five' where id = '00000000-0000-0000-0000-0000000013a5';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
select ('00000000-0000-0000-0000-0000000013' || who)::uuid, 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved'
from unnest(array['a1', 'a5']) who;
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000013' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.person(who text) returns uuid language sql as $$
  select ('00000000-0000-0000-0000-0000000013' || who)::uuid;
$$;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('13000000-0000-0000-0000-00000000000' || n)::uuid;
$$;
create function pg_temp.question(q int) returns text language sql security definer as $$
  select eq.id::text from public.entrance_questions eq
  where eq.course_id = pg_temp.id(1) and eq.position = q;
$$;
create function pg_temp.choice(c int) returns text language sql security definer as $$
  select ch.id::text from public.entrance_choices ch
  where ch.question_id = pg_temp.question(0)::uuid and ch.position = c;
$$;
-- A true/false answer and a sentence.
create function pg_temp.answers(c int, sentence text) returns jsonb language sql as $$
  select jsonb_build_object(pg_temp.question(0), pg_temp.choice(c), pg_temp.question(1), sentence);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  (pg_temp.id(1), pg_temp.person('a1'), 'Own files', 'en');
insert into public.sections (id, course_id, title) values (pg_temp.id(3), pg_temp.id(1), 'S');

-- ----------------------------------------------------- lessons with own files
select pg_temp.login('a1');
set local role authenticated;
select lives_ok($$insert into public.lessons (section_id, title, is_media) values (pg_temp.id(3), 'Sound', true)$$, 'a lesson without YouTube');
select throws_ok($$insert into public.lessons (section_id, title, is_media, youtube_video_id) values (pg_temp.id(3), 'Both', true, 'jNQXAC9IVRw')$$, '23514', null, 'the flag means: no YouTube video');
select throws_ok($$insert into public.lessons (section_id, title, is_media, is_book) values (pg_temp.id(3), 'Both', true, true)$$, '23514', null, 'and it is no book');
insert into public.lessons (section_id, title) values (pg_temp.id(3), 'Quiz');
reset role;
update public.lessons set id = pg_temp.id(4) where title = 'Sound';
update public.lessons set id = pg_temp.id(5) where title = 'Quiz';
set local role authenticated;
select ok('empty_lesson' = any(public.submit_course(pg_temp.id(1))), 'it needs a file');
select lives_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id, is_audio) values (pg_temp.id(4), 'recording', 'Drive MP3', repeat('a', 30), true)$$, 'an MP3 on Google Drive');
select lives_ok($$insert into public.lesson_files (lesson_id, kind, title, path, is_audio) values (pg_temp.id(4), 'recording', 'MP4', pg_temp.id(1) || '/22222222-0000-0000-0000-000000000001.mp4', true)$$, 'and an MP4');
select is((select is_audio from public.lesson_files where title = 'Drive MP3'), true, 'the creator says that the Drive file is a sound');
select is((select is_audio from public.lesson_files where title = 'MP4'), false, 'an upload shows its own type');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(5), 'recording', 'R', repeat('a', 30))$$, '22023', null, 'a quiz has no files');
delete from public.lessons where id = pg_temp.id(5);

-- ------------------------------------------------------------- intro colors
select lives_ok($$insert into public.course_intros (course_id, color) values (pg_temp.id(1), '#12AB9F')$$, 'any color');
select throws_ok($$update public.course_intros set color = '#12ab9' where course_id = pg_temp.id(1)$$, '23514', null, 'but only a color');
select throws_ok($$update public.course_intros set color = 'red' where course_id = pg_temp.id(1)$$, '23514', null, 'or a known name');

-- --------------------------------------------------- typed entrance questions
select lives_ok($$select public.save_entrance_exam(pg_temp.id(1),
  '[{"type":"true_false","prompt":"Yes?","correct":0},{"type":"typed","prompt":"Why?"}]', 100)$$, 'a typed question');
select is(public.submit_course(pg_temp.id(1)), '{}'::text[], 'the course is complete');
reset role;
update public.courses set status = 'published', published_at = now() where id = pg_temp.id(1);

select pg_temp.login('a2');
set local role authenticated;
select is((select count(*)::int from public.lessons where id = pg_temp.id(4)), 0, 'the lesson is hidden before the exam');
select throws_ok($$select public.submit_entrance_exam(pg_temp.id(1), pg_temp.answers(0, '  '))$$, '22023', null, 'an empty sentence is no answer');
select throws_ok($$select public.submit_entrance_exam(pg_temp.id(1), pg_temp.answers(0, repeat('a', 1001)))$$, '22023', null, 'nor is a very long one');
select results_eq($$select * from public.submit_entrance_exam(pg_temp.id(1), pg_temp.answers(0, ' Because. '))$$, $$values (null::int, null::boolean)$$, 'a sentence waits for the creator');
select results_eq($$select * from public.get_my_entrance(pg_temp.id(1))$$, $$values (true, null::int, null::boolean)$$, 'the learner sees that');
select throws_ok($$select public.submit_entrance_exam(pg_temp.id(1), pg_temp.answers(0, 'Again'))$$, 'CT004', null, 'one attempt at a time');
select is((select count(*)::int from public.lessons where id = pg_temp.id(4)), 0, 'waiting does not open the course');
select throws_ok($$select * from public.entrance_attempt_answers$$, '42501', null, 'nobody reads the answers directly');
select is((select count(*)::int from public.get_attempts_to_mark(0, 50)), 0, 'a learner has nothing to mark');
reset role;
create temp table waiting as select mark_id from public.entrance_attempts where is_waiting;
grant select on waiting to authenticated;
select pg_temp.login('a2');
set local role authenticated;
select throws_ok($$select public.mark_attempt((select mark_id from waiting), '{"1": true}')$$, '42501', null, 'nobody marks their own answers');
select pg_temp.login('a5');
select is((select count(*)::int from public.get_attempts_to_mark(0, 50)), 0, 'another creator does not see them');
select throws_ok($$select public.mark_attempt((select mark_id from waiting), '{"1": true}')$$, '42501', null, 'and cannot mark them');
select pg_temp.login('a1');
select results_eq($$select attempt_id, lesson_title, answers from public.get_attempts_to_mark(0, 50)$$,
  $$select mark_id, '', '[{"prompt": "Why?", "answer": "Because.", "position": 1}]'::jsonb from waiting$$, 'the creator sees only the sentence');
select throws_ok($$select public.mark_attempt((select mark_id from waiting), '{"0": true}')$$, '22023', null, 'every sentence needs a mark');
select throws_ok($$select public.mark_attempt((select mark_id from waiting), '{"1": "true"}')$$, '22023', null, 'a real yes or no');
select lives_ok($$select public.mark_attempt((select mark_id from waiting), '{"1": false}')$$, 'marked as wrong');
select throws_ok($$select public.mark_attempt((select mark_id from waiting), '{"1": true}')$$, 'CT001', null, 'only once');
reset role;
select is((select count(*)::int from public.entrance_attempt_answers), 0, 'the texts are deleted after marking');
select pg_temp.login('a2');
set local role authenticated;
select results_eq($$select * from public.get_my_entrance(pg_temp.id(1))$$, $$values (false, 50, false)$$, 'the learner sees the result');
select lives_ok($$select public.submit_entrance_exam(pg_temp.id(1), pg_temp.answers(0, 'Better'))$$, 'and tries again');
select pg_temp.login('a1');
select lives_ok($$select public.mark_attempt((select attempt_id from public.get_attempts_to_mark(0, 50)), '{"1": true}')$$, 'marked as right');
select pg_temp.login('a2');
select is((select count(*)::int from public.lessons where id = pg_temp.id(4)), 1, 'the course is open now');
select is((select lesson_count from public.course_cards where id = pg_temp.id(1)), 1, 'the lesson counts as a lesson');

-- Watching the own file completes the lesson, as with a video.
select lives_ok($$select public.save_watch_progress(pg_temp.id(4), '[[0, 9]]', 10)$$, 'progress of an own file');
select isnt((select completed_at from public.lesson_progress where lesson_id = pg_temp.id(4)), null, 'which completes the lesson');

-- ---------------------------------------------------------------- profiles
select lives_ok($$update public.profiles set bio = 'I teach', link = 'https://example.com/me' where id = pg_temp.person('a2')$$, 'the own bio and link');
select throws_ok($$update public.profiles set link = 'javascript:alert(1)' where id = pg_temp.person('a2')$$, '23514', null, 'only a web address');
select throws_ok($$update public.profiles set link = 'https://google.com@evil.example' where id = pg_temp.person('a2')$$, '23514', null, 'that does not pretend to be another');
select throws_ok($$update public.profiles set bio = repeat('a', 301) where id = pg_temp.person('a2')$$, '23514', null, 'a short bio');
update public.profiles set bio = 'Hacked' where id = pg_temp.person('a1');
select is((select bio from public.profiles where id = pg_temp.person('a1')), '', 'not the bio of another');
select pg_temp.login('a4');
select results_eq($$select nickname, bio, link, email, is_creator from public.get_profile(pg_temp.person('a2'))$$,
  $$values ('p13_two', 'I teach', 'https://example.com/me', null::text, false)$$, 'a guest sees the profile, without the email');
select is((select count(*)::int from public.get_profile(pg_temp.person('a3'))), 0, 'someone without a nickname has no profile');
select is((select is_creator from public.get_profile(pg_temp.person('a1'))), true, 'a creator is one');
update public.profiles set bio = 'Guest' where id = pg_temp.person('a4');
select is((select bio from public.profiles where id = pg_temp.person('a4')), '', 'a guest has no bio');
select pg_temp.login('a2');
update public.profiles set shows_email = true where id = pg_temp.person('a2');
select pg_temp.login('a4');
select is((select email from public.get_profile(pg_temp.person('a2'))), 'learner13@test.invalid', 'the email shows only after the person chose it');

select lives_ok($$select public.report_profile(pg_temp.person('a2'))$$, 'a profile can be reported');
select lives_ok($$select public.report_profile(pg_temp.person('a2'))$$, 'twice changes nothing');
select throws_ok($$select public.report_profile(pg_temp.person('a3'))$$, '42501', null, 'not one that nobody sees');
select throws_ok($$insert into public.reports (reason, profile_user_id) values ('profile', pg_temp.person('a2'))$$, null, null, 'only through the function');
select throws_ok($$select public.clear_profile(pg_temp.person('a2'))$$, '42501', null, 'only admins clear a profile');
reset role;
select is((select count(*)::int from public.reports where reason = 'profile'), 1, 'one report');
select ok((select details not like '%@test.invalid%' from public.reports where reason = 'profile'), 'without the email');
select pg_temp.login('a3');
set local role authenticated;
select lives_ok($$select public.clear_profile(pg_temp.person('a2'))$$, 'an admin clears it');
select results_eq($$select bio, link, email from public.get_profile(pg_temp.person('a2'))$$, $$values ('', null::text, null::text)$$, 'bio, link and email are gone');

-- ---------------------------------------------------------------- feedback
select pg_temp.login('a4');
select lives_ok($$select public.send_feedback('idea', 'More courses') from generate_series(1, 5)$$, 'a guest sends feedback');
select throws_ok($$select public.send_feedback('idea', 'More')$$, 'CT006', null, 'five a day');
select is((select count(*)::int from public.app_feedback), 0, 'and cannot read it');
select throws_ok($$select public.finish_feedback(pg_temp.id(1))$$, '42501', null, 'or close it');
select pg_temp.login('a2');
select throws_ok($$select public.send_feedback('idea', '   ')$$, '23514', null, 'it needs a text');
select throws_ok($$select public.send_feedback('love', 'Text')$$, '23514', null, 'and a known kind');
select throws_ok($$insert into public.app_feedback (kind, body) values ('idea', 'Text')$$, '42501', null, 'only through the function');
select pg_temp.login('a3');
select is((select count(*)::int from public.app_feedback), 5, 'an admin reads it');
select lives_ok($$select public.finish_feedback(id) from public.app_feedback$$, 'and closes it');
select is((select count(*)::int from public.app_feedback where done_at is null), 0, 'nothing is open');
reset role;
set local role anon;
select throws_ok($$select public.get_profile(pg_temp.person('a1'))$$, '42501', null, 'nothing for people who are not signed in');
select throws_ok($$select public.send_feedback('idea', 'Text')$$, '42501', null, 'not even feedback');
reset role;

select ok(not ('video/mp4' = any (allowed_mime_types)), 'videos are not uploaded') from storage.buckets where id = 'course-files';
select * from finish();
rollback;
