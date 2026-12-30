-- Tests for practice, notes, the streak, the hardest questions, copies of
-- courses, checking a certificate and the days for reminders.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2, a5 and a6 learn, a3 is an admin, a4 is a guest.
insert into auth.users (id, email, is_anonymous, email_confirmed_at)
select ('00000000-0000-0000-0000-0000000015a' || n)::uuid,
  case when n <> 4 then 'p15_' || n || '@test.invalid' end, n = 4,
  case when n <> 4 then now() end
from generate_series(1, 6) n;
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000015a3');
update public.profiles set nickname = 'p15_one' where id = '00000000-0000-0000-0000-0000000015a1';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
values ('00000000-0000-0000-0000-0000000015a1', 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved');
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000015' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('15000000-0000-0000-0000-00000000000' || n)::uuid;
$$;
-- The question and choices of the quiz in lesson 3: choice 0 is right.
create function pg_temp.question() returns uuid language sql security definer as $$
  select id from public.questions where lesson_id = pg_temp.id(3);
$$;
create function pg_temp.choice(c int) returns uuid language sql security definer as $$
  select id from public.answer_choices where question_id = pg_temp.question() and position = c;
$$;
create function pg_temp.answer(c int) returns jsonb language sql as $$
  select jsonb_build_object(pg_temp.question(), pg_temp.choice(c));
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language, estimated_minutes) values
  (pg_temp.id(1), '00000000-0000-0000-0000-0000000015a1', 'Phase 13', 'en', 90);
insert into public.sections (id, course_id, title) values (pg_temp.id(2), pg_temp.id(1), 'Part');
insert into public.lessons (id, section_id, title, youtube_video_id, due_at) values
  (pg_temp.id(3), pg_temp.id(2), 'With quiz', 'jNQXAC9IVRw', now() + interval '2 days');
insert into public.lessons (id, section_id, title, is_book) values (pg_temp.id(4), pg_temp.id(2), 'Book', true);
insert into public.lesson_files (lesson_id, kind, title, drive_id)
values (pg_temp.id(4), 'book', 'Book', 'abcdefghijklmnopqrstuvwxyz01');
select pg_temp.login('a1');
set local role authenticated;
select public.save_quiz(pg_temp.id(3), '[{"type":"multiple_choice","prompt":"Q","choices":["right","wrong"],"correct":0}]');
reset role;
update public.courses set status = 'published', published_at = now() where id = pg_temp.id(1);

-- --------------------------------------------------- results and practice
select pg_temp.login('a2');
set local role authenticated;
select throws_ok($$select public.practice_question(pg_temp.question(), pg_temp.choice(0))$$, '42501', null, 'only a question answered wrong can be practised');
select is((select days from public.get_my_streak(0)), 0, 'no streak yet');
select lives_ok($$select public.submit_quiz(pg_temp.id(3), pg_temp.answer(1))$$, 'a wrong answer');
select results_eq('select first_right, last_right from public.question_results', $$values (false, false)$$, 'is remembered as wrong');
select is((select days from public.get_my_streak(0)), 1, 'a quiz counts for the streak');
select is(public.practice_question(pg_temp.question(), pg_temp.choice(1)), false, 'wrong again');
select throws_ok($$select public.practice_question(pg_temp.question(), gen_random_uuid())$$, '22023', null, 'a foreign choice is refused');
select is(public.practice_question(pg_temp.question(), pg_temp.choice(0)), true, 'right now');
select results_eq('select first_right, last_right from public.question_results', $$values (false, true)$$, 'and it is learned');
select throws_ok($$update public.question_results set last_right = false$$, '42501', null, 'nobody writes results');
select is((select count(*) from public.quiz_attempts), 1::bigint, 'practice is not an attempt');
select pg_temp.login('a4');
select is_empty('select * from public.question_results', 'others see no results');

-- ---------------------------------------------------------------- streak
reset role;
insert into private.study_times (user_id, studied_at)
select '00000000-0000-0000-0000-0000000015a5', date_bin('15 minutes', now(), 'epoch') - make_interval(days => d)
from unnest(array[1, 2, 4]) d;
select pg_temp.login('a5');
set local role authenticated;
select results_eq('select days, is_today from public.get_my_streak(0)', $$values (2, false)$$, 'yesterday keeps the streak, a gap ends it');
select lives_ok($$select public.save_book_progress(pg_temp.id(4), '{1}', 1, 10)$$, 'reading a page');
select results_eq('select days, is_today from public.get_my_streak(0)', $$values (3, true)$$, 'adds today');
select lives_ok($$select public.get_my_streak(99999)$$, 'a strange clock does no harm');
select pg_temp.login('a6');
select lives_ok($$select public.save_watch_progress(pg_temp.id(3), '[]', 100)$$, 'watching');
select is((select days from public.get_my_streak(0)), 0, 'never counts');
select throws_ok('select * from private.study_times', '42501', null, 'the times are private');

-- ----------------------------------------------------------------- notes
select lives_ok($$select public.save_note(pg_temp.id(3), '  My note ')$$, 'a note is saved');
select lives_ok($$select public.save_note(pg_temp.id(3), 'Changed')$$, 'and changed');
select results_eq('select body from public.lesson_notes', $$values ('Changed')$$, 'there is one per lesson');
select throws_ok($$select public.save_note(pg_temp.id(3), repeat('x', 2001))$$, '23514', null, 'not too long');
select throws_ok($$select public.save_note(gen_random_uuid(), 'x')$$, '42501', null, 'only for a lesson one can open');
select pg_temp.login('a1');
select is_empty('select * from public.lesson_notes', 'the creator does not see notes');
select pg_temp.login('a3');
select is_empty('select * from public.lesson_notes', 'nor does an admin');
select pg_temp.login('a6');
select lives_ok($$select public.save_note(pg_temp.id(3), ' ')$$, 'an empty text');
select is_empty('select * from public.lesson_notes', 'removes the note');

-- --------------------------------------------------- hardest questions
select throws_ok($$select * from public.get_hardest_questions(pg_temp.id(1))$$, '42501', null, 'a learner cannot see the hardest questions');
select lives_ok($$select public.submit_quiz(pg_temp.id(3), pg_temp.answer(0))$$, 'a second learner is right');
select pg_temp.login('a1');
select is_empty($$select * from public.get_hardest_questions(pg_temp.id(1))$$, 'two learners are too few');
select pg_temp.login('a5');
select lives_ok($$select public.submit_quiz(pg_temp.id(3), pg_temp.answer(1))$$, 'a third is wrong');
select pg_temp.login('a1');
select results_eq($$select prompt, lesson_title, learner_count, wrong_percent from public.get_hardest_questions(pg_temp.id(1))$$,
  $$values ('Q', 'With quiz', 3, 66)$$, 'the first answers count, not the practice');

-- ------------------------------------------------------ reminder days
select pg_temp.login('a6');
select results_eq('select lesson_title, course_title from public.get_my_due_items()', $$values ('With quiz', 'Phase 13')$$, 'an unfinished item with a day');
select pg_temp.login('a4');
select is_empty('select * from public.get_my_due_items()', 'not from a course that was never started');
reset role;
update public.lessons set due_at = now() - interval '1 day' where id = pg_temp.id(3);
select pg_temp.login('a6');
set local role authenticated;
select is_empty('select * from public.get_my_due_items()', 'nor a day that has passed');

-- ----------------------------------------------------------- copying
select throws_ok($$select public.copy_course(pg_temp.id(1))$$, '42501', null, 'a learner cannot copy a course');
select pg_temp.login('a3');
select throws_ok($$select public.copy_course(pg_temp.id(1))$$, '42501', null, 'nor can an admin, because it is not theirs');
select pg_temp.login('a1');
create temporary table copied as select public.copy_course(pg_temp.id(1)) as id;
select results_eq('select title, status::text, estimated_minutes::int from public.courses where id = (select id from copied)',
  $$values ('Phase 13 (copy)', 'draft', 90)$$, 'the copy is a draft');
select results_eq($$select l.title, l.due_at from public.lessons l join public.sections s on s.id = l.section_id
  where s.course_id = (select id from copied) order by l.position$$,
  $$values ('With quiz', null::timestamptz), ('Book', null)$$, 'with the lessons in order and no days');
select results_eq($$select f.drive_id from public.lesson_files f join public.lessons l on l.id = f.lesson_id
  join public.sections s on s.id = l.section_id where s.course_id = (select id from copied)$$,
  $$values ('abcdefghijklmnopqrstuvwxyz01')$$, 'and files from Google Drive');
select results_eq($$select q.prompt, c.label from public.questions q
  join public.answer_keys k on k.question_id = q.id join public.answer_choices c on c.id = k.choice_id
  join public.lessons l on l.id = q.lesson_id join public.sections s on s.id = l.section_id
  where s.course_id = (select id from copied)$$, $$values ('Q', 'right')$$, 'and the quiz with its right answer');
select is((select count(*) from public.lessons l join public.sections s on s.id = l.section_id where s.course_id = pg_temp.id(1)), 2::bigint, 'the old course stays as it was');

-- ------------------------------------------------- checking a certificate
reset role;
insert into public.certificate_designs (id, course_id, template, font)
values (pg_temp.id(8), pg_temp.id(1), 'classic', (select 'amiri'));
insert into public.certificates (user_id, course_id, design_id, name, course_title, course_language, creator_nickname, code)
values ('00000000-0000-0000-0000-0000000015a2', pg_temp.id(1), pg_temp.id(8), 'Amal Test', 'Phase 13', 'en', 'p15_one', 'ABCDEF012345');
select matches((select column_default from information_schema.columns where table_name = 'certificates' and column_name = 'code'), 'gen_random_uuid', 'codes cannot be guessed');
select pg_temp.login('a4');
set local role authenticated;
select results_eq($$select name, course_title from public.check_certificate('abcd-ef01-2345')$$, $$values ('Amal Test', 'Phase 13')$$, 'whoever has the code can check it');
select is_empty($$select * from public.check_certificate('ABCDEF012346')$$, 'a wrong code finds nothing');
select is_empty($$select * from public.check_certificate(null)$$, 'nor does no code');
select is_empty('select * from public.certificates', 'and nobody can list certificates');
reset role;
set local role anon;
select throws_ok($$select * from public.check_certificate('ABCDEF012345')$$, '42501', null, 'without a session nothing works');

reset role;
select * from finish();
rollback;
