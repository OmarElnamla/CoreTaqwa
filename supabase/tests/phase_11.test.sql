-- Tests for books, recordings, finish days and intro pages.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is an admin, a4 is a guest, a5 creates too.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000012a1', 'creator12@test.invalid', false),
  ('00000000-0000-0000-0000-0000000012a2', 'learner12@test.invalid', false),
  ('00000000-0000-0000-0000-0000000012a3', 'admin12@test.invalid', false),
  ('00000000-0000-0000-0000-0000000012a4', null, true),
  ('00000000-0000-0000-0000-0000000012a5', 'other12@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000012a3');
update public.profiles set nickname = 'p12_one' where id = '00000000-0000-0000-0000-0000000012a1';
update public.profiles set nickname = 'p12_two' where id = '00000000-0000-0000-0000-0000000012a2';
update public.profiles set nickname = 'p12_five' where id = '00000000-0000-0000-0000-0000000012a5';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
select ('00000000-0000-0000-0000-0000000012' || who)::uuid, 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved'
from unnest(array['a1', 'a5']) who;
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000012' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('12000000-0000-0000-0000-00000000000' || n)::uuid;
$$;
create function pg_temp.file(course int, name text) returns text language sql as $$
  select pg_temp.id(course) || '/22222222-0000-0000-0000-' || name;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  (pg_temp.id(1), '00000000-0000-0000-0000-0000000012a1', 'Course with a book', 'en'),
  (pg_temp.id(2), '00000000-0000-0000-0000-0000000012a5', 'Course of another', 'en');
insert into public.sections (id, course_id, title) values (pg_temp.id(3), pg_temp.id(1), 'S');
select pg_temp.login('a1');
set local role authenticated;

-- ------------------------------------------------------------------- books
select lives_ok($$insert into public.lessons (section_id, title, is_book) values (pg_temp.id(3), 'Book', true)$$, 'a book without a video');
select lives_ok($$update public.lessons set read_minutes_from = 60, read_minutes_to = 180 where is_book and section_id = pg_temp.id(3)$$, 'a book can say how long it takes to read');
select throws_ok($$update public.lessons set read_minutes_to = 30 where is_book and section_id = pg_temp.id(3)$$, '23514', null, 'never to less than from');
select throws_ok($$update public.lessons set read_minutes_to = null where is_book and section_id = pg_temp.id(3)$$, '23514', null, 'never only half of it');
select throws_ok($$update public.lessons set read_minutes_to = 6001 where is_book and section_id = pg_temp.id(3)$$, '23514', null, 'nor more than 100 hours');
select throws_ok($$insert into public.lessons (section_id, title, youtube_video_id, read_minutes_from, read_minutes_to) values (pg_temp.id(3), 'Video', 'jNQXAC9IVRw', 1, 2)$$, '23514', null, 'a video has no reading time');
select throws_ok($$insert into public.lessons (section_id, title, is_book, youtube_video_id) values (pg_temp.id(3), 'Both', true, 'jNQXAC9IVRw')$$, '23514', null, 'a book has no video');
select throws_ok($$update public.lessons set is_book = false where title = 'Book'$$, '42501', null, 'a book stays a book');
insert into public.lessons (section_id, title, youtube_video_id, due_at) values (pg_temp.id(3), 'Video', 'jNQXAC9IVRw', now() + interval '1 day');
reset role;
update public.lessons set id = pg_temp.id(4) where title = 'Book';
update public.lessons set id = pg_temp.id(5) where title = 'Video';
set local role authenticated;
select is(public.submit_course(pg_temp.id(1)), array['empty_book'], 'a book needs its file');

select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(4), 'book', 'B', 'https://drive.google.com')$$, '23514', null, 'only the ID of a Drive file');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title) values (pg_temp.id(4), 'book', 'B')$$, '23514', null, 'a file has a place');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, path) values (pg_temp.id(4), 'book', 'B', pg_temp.file(1, '000000000001.mp4'))$$, '23514', null, 'a book is a PDF');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, path) values (pg_temp.id(4), 'book', 'B', pg_temp.file(2, '000000000001.pdf'))$$, '22023', null, 'not a file of another course');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, path) values (pg_temp.id(5), 'book', 'B', pg_temp.file(1, '000000000001.pdf'))$$, '22023', null, 'a video lesson has no book');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, path) values (pg_temp.id(4), 'recording', 'R', pg_temp.file(1, '000000000001.mp3'))$$, '22023', null, 'and a book no recording');
select lives_ok($$insert into public.lesson_files (lesson_id, kind, title, path) values (pg_temp.id(4), 'book', 'B', pg_temp.file(1, '000000000001.pdf'))$$, 'a book with its file');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(4), 'book', 'B', repeat('a', 30))$$, '23505', null, 'only one');
select lives_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) select pg_temp.id(5), 'recording', 'R' || n, repeat('a', 30) from generate_series(1, 5) n$$, 'five recordings');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(5), 'recording', 'R', repeat('a', 30))$$, '22023', null, 'not six');

-- ----------------------------------------------------------------- uploads
select lives_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000001.pdf'))$$, 'a creator uploads into their course');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(2, '000000000001.pdf'))$$, '42501', null, 'not into the course of another');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', 'free/file.pdf')$$, '42501', null, 'nor anywhere else');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000001.exe'))$$, '42501', null, 'nor another kind of file');
reset role;
update storage.objects set metadata = '{"size": 209715200}' where name = pg_temp.file(1, '000000000001.pdf');
set local role authenticated;
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000002.pdf'))$$, '42501', null, 'not more than 200 MB');
select pg_temp.login('a5');
select is_empty('select 1 from public.lesson_files', 'another creator sees no files of a draft');
select is_empty($$select 1 from storage.objects where bucket_id = 'course-files'$$, 'nor the uploads');
select throws_ok($$insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(5), 'recording', 'X', repeat('a', 30))$$, '42501', null, 'and adds none');
select is_empty('delete from public.lesson_files returning 1', 'and removes none');
select pg_temp.login('a3');
select is((select count(*) from public.lesson_files), 6::bigint, 'an admin sees the files');
select is((select count(*) from storage.objects where bucket_id = 'course-files'), 1::bigint, 'and opens the uploads');
select pg_temp.login('a4');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000003.pdf'))$$, '42501', null, 'a guest uploads nothing');
select throws_ok('select public.save_book_progress(pg_temp.id(4), array[1], 1, 10)', '42501', null, 'the book of a draft cannot be read');

-- ------------------------------------------------------------------ intros
select pg_temp.login('a1');
select lives_ok($$insert into public.course_intros (course_id, color, tagline, outcomes, cover_path) values (pg_temp.id(1), 'plum', 'Hello', array['One', 'Two'], pg_temp.file(1, '000000000009.png'))$$, 'an intro');
select throws_ok($$update public.course_intros set color = 'red'$$, '23514', null, 'only the colors of the app');
select throws_ok($$update public.course_intros set outcomes = array_fill('x'::text, array[7])$$, '23514', null, 'at most six points');
select throws_ok($$update public.course_intros set outcomes = array['ok', ' ']$$, '23514', null, 'none of them empty');
select throws_ok($$update public.course_intros set cover_path = pg_temp.file(2, '000000000009.png')$$, '23514', null, 'no picture of another course');
select throws_ok($$insert into public.course_intros (course_id) values (pg_temp.id(2))$$, '42501', null, 'no intro for the course of another');
select pg_temp.login('a5');
select is_empty('select 1 from public.course_intros', 'the intro of a draft is private');
select is_empty($$update public.course_intros set tagline = 'x' returning 1$$, 'and safe');

-- --------------------------------------------------------------- published
reset role;
insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000009.png'));
update public.courses set status = 'published', published_at = now() where id = pg_temp.id(1);
select pg_temp.login('a1');
set local role authenticated;
select throws_ok($$insert into storage.objects (bucket_id, name) values ('course-files', pg_temp.file(1, '000000000004.pdf'))$$, '42501', null, 'no uploads into an approved course');
select is_empty('delete from public.lesson_files returning 1', 'its files stay');
select is_empty($$update public.course_intros set tagline = 'unseen' returning 1$$, 'and its intro');

select pg_temp.login('a4');
select is((select lesson_count from public.course_cards where id = pg_temp.id(1)), 2, 'a book counts as a lesson');
select is((select quiz_count from public.course_cards where id = pg_temp.id(1)), 0, 'not as a quiz');
select is((select count(*) from public.lesson_files), 6::bigint, 'a guest sees the files');
select is((select count(*) from storage.objects where bucket_id = 'course-files'), 2::bigint, 'the book and the cover');
select is((select tagline from public.course_intros), 'Hello', 'and the intro');
select results_eq('select * from public.save_book_progress(pg_temp.id(4), array[1, 2, 2, 99], 2, 10)', 'values (2, false)', 'pages count once, and only real ones');
select results_eq('select * from public.save_book_progress(pg_temp.id(4), array[5], 5, 10)', 'values (3, false)', 'pages add up');
select results_eq('select last_page, page_count, pages_read from public.lesson_progress', 'values (5, 10, 3)', 'the last page is kept');
select throws_ok('select public.save_book_progress(pg_temp.id(4), array[5], 11, 10)', '22023', null, 'no page after the end');
select throws_ok('select public.save_book_progress(pg_temp.id(5), array[5], 1, 10)', '42501', null, 'a video has no pages');
select results_eq('select * from public.save_book_progress(pg_temp.id(4), array[1,2,3,4,5,6,7,8,9], 9, 10)', 'values (9, true)', 'nine of ten pages finish it');
select throws_ok('select public.unused_course_files()', '42501', null, 'nobody lists the unused files');

-- -------------------------------------------------------------- finish days
select pg_temp.login('a2');
select lives_ok('select public.save_book_progress(pg_temp.id(4), array[1], 1, 10)', 'a learner starts the book');
select pg_temp.login('a1');
select is((select late_count from public.get_course_learners(pg_temp.id(1), 0, 10)), 0, 'nobody is late yet');
reset role;
update public.lessons set due_at = now() - interval '1 minute';
set local role authenticated;
select is((select late_count from public.get_course_learners(pg_temp.id(1), 0, 10)), 2, 'two items are late');
reset role;
update public.lesson_progress set completed_at = now() where user_id = '00000000-0000-0000-0000-0000000012a2';
set local role authenticated;
select is((select late_count from public.get_course_learners(pg_temp.id(1), 0, 10)), 1, 'a finished one is not');
select pg_temp.login('a2');
select throws_ok('select public.get_course_learners(pg_temp.id(1), 0, 10)', '42501', null, 'learners do not see who is late');

-- ---------------------------------------------------------------- changes
reset role;
update public.courses set status = 'draft' where id = pg_temp.id(1);
update public.lesson_progress set completed_at = null where user_id = '00000000-0000-0000-0000-0000000012a2';
select pg_temp.login('a1');
set local role authenticated;
delete from public.lesson_files where kind = 'book';
insert into public.lesson_files (lesson_id, kind, title, drive_id) values (pg_temp.id(4), 'book', 'New', repeat('b', 30));
reset role;
select results_eq($$select pages_read, page_count, completed_at is not null from public.lesson_progress where lesson_id = pg_temp.id(4) order by 3$$,
  'values (0, null::int, false), (9, 10, true)', 'another book starts again, a finished one stays finished');
update storage.objects set created_at = now() - interval '2 days' where bucket_id = 'course-files';
select results_eq('select public.unused_course_files()', $$values (pg_temp.file(1, '000000000001.pdf'))$$, 'only files that nothing uses are listed');
select * from finish();
rollback;
