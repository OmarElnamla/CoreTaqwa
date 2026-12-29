-- Tests for course reviews (Phase 10).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- c1 creates. c2, c3, c4 learn. c5 has not started. c6 is a guest. c7 an admin.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000c1', 'creator12@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000c2', 'l12a@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000c3', 'l12b@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000c4', 'l12c@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000c5', 'l12d@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000c6', null, true),
  ('00000000-0000-0000-0000-0000000000c7', 'admin12@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000c7');
update public.profiles set nickname = 'p12_' || right(id::text, 2)
where id::text like '00000000-0000-0000-0000-0000000000c_' and id <> '00000000-0000-0000-0000-0000000000c6';

create function pg_temp.login(who text, guest boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c1', 'Review course', 'en', 'published', now());
insert into public.sections (id, course_id, title, position) values
  ('1c500000-0000-0000-0000-000000000001', '1c000000-0000-0000-0000-000000000001', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('1ce00000-0000-0000-0000-000000000001', '1c500000-0000-0000-0000-000000000001', 'One', 'jNQXAC9IVRw', 0);
insert into public.lesson_progress (user_id, lesson_id)
select ('00000000-0000-0000-0000-0000000000' || w)::uuid, '1ce00000-0000-0000-0000-000000000001'
from unnest(array['c1', 'c2', 'c3', 'c4', 'c6']) w;

-- ------------------------------------------------------------------ writing
set local role authenticated;
select pg_temp.login('c2');
select lives_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 5, ' Very clear. ')$$,
  'a learner who started reviews');
select lives_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 4, '')$$,
  'and changes the review');
select results_eq($$select stars, body from public.course_reviews where user_id = '00000000-0000-0000-0000-0000000000c2'$$,
  $$values (4::smallint, ''::text)$$, 'one review per person, the latest');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 6, '')$$,
  '22023', null, '1 to 5 stars');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 3, 'see www.example.com')$$,
  '22023', null, 'no links');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 3, 'write me at a@b.co')$$,
  '22023', null, 'no email addresses');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 3, repeat('a', 301))$$,
  '22023', null, 'at most 300 characters');
select throws_ok($$insert into public.course_reviews (user_id, course_id, stars)
  values ('00000000-0000-0000-0000-0000000000c2', '1c000000-0000-0000-0000-000000000001', 5)$$,
  '42501', null, 'no writing around the function');

select pg_temp.login('c5');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 1, '')$$,
  '42501', null, 'only people who started the course');
select pg_temp.login('c1');
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 5, '')$$,
  '42501', null, 'not its creator');
select pg_temp.login('c6', true);
select throws_ok($$select public.save_review('1c000000-0000-0000-0000-000000000001', 5, '')$$,
  '42501', null, 'not guests');
select is((select count(*)::int from public.course_reviews), 1, 'guests can read reviews');

-- ------------------------------------------------------------------ rating
select is_empty($$select * from public.get_course_rating('1c000000-0000-0000-0000-000000000001')$$,
  'no average with fewer than 3 reviews');
select pg_temp.login('c3');
select public.save_review('1c000000-0000-0000-0000-000000000001', 2, 'Too fast for me.');
select pg_temp.login('c4');
select public.save_review('1c000000-0000-0000-0000-000000000001', 5, '');
select results_eq($$select * from public.get_course_rating('1c000000-0000-0000-0000-000000000001')$$,
  $$values (3.7::numeric, 3)$$, 'the average of 3 reviews, rounded');

-- ------------------------------------------------------------------ reports
select pg_temp.login('c4');
select lives_ok($$select public.report_review('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3')$$,
  'a review can be reported');
select lives_ok($$select public.report_review('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3')$$,
  'twice is ignored');
select throws_ok($$select public.report_review('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c4')$$,
  '42501', null, 'not one''s own');
select throws_ok($$insert into public.reports (course_id, reason, details)
  values ('1c000000-0000-0000-0000-000000000001', 'review', 'x')$$,
  '23514', null, 'a review report always names the review');
select lives_ok($$insert into public.reports (course_id, reason, details)
  values ('1c000000-0000-0000-0000-000000000001', 'spam', '')$$,
  'the course can still be reported too');
select throws_ok($$select public.remove_review('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3')$$,
  '42501', null, 'only admins remove reviews');

select pg_temp.login('c7');
select results_eq($$select details from public.reports where reason = 'review'$$,
  $$values ('2/5' || E'\n' || 'Too fast for me.')$$, 'the admin sees what was reported');
select lives_ok($$select public.remove_review('1c000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3')$$,
  'admins remove a review');
select is((select count(*)::int from public.course_reviews), 2, 'it is gone');
select results_eq($$select status::text from public.reports where reason = 'review'$$,
  $$values ('resolved')$$, 'and its report is resolved');

select pg_temp.login('c2');
select lives_ok($$select public.delete_my_review('1c000000-0000-0000-0000-000000000001')$$,
  'people delete their own review');
select is((select count(*)::int from public.course_reviews), 1, 'only theirs');
reset role;

select * from finish();
rollback;
