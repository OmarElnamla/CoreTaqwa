-- Tests for trusted accounts and badges (FR-70, FR-71).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 becomes trusted, a2 learns, a3 is an admin, a4 is a guest, a5 creates.
insert into auth.users (id, email, is_anonymous, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000015a1', 'one15@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000015a2', 'two15@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000015a3', 'three15@test.invalid', false, now()),
  ('00000000-0000-0000-0000-0000000015a4', null, true, null),
  ('00000000-0000-0000-0000-0000000015a5', 'five15@test.invalid', false, now());
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000015a3');
update public.profiles set nickname = 'p15_one' where id = '00000000-0000-0000-0000-0000000015a1';
update public.profiles set nickname = 'p15_boss' where id = '00000000-0000-0000-0000-0000000015a3';
update public.profiles set nickname = 'p15_five' where id = '00000000-0000-0000-0000-0000000015a5';
insert into public.creator_applications (user_id, full_name, subject, motivation, status) values
  ('00000000-0000-0000-0000-0000000015a5', 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved');
create function pg_temp.person(who text) returns uuid language sql as $$
  select ('00000000-0000-0000-0000-0000000015' || who)::uuid;
$$;
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', pg_temp.person(who), 'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.make_course(p_title text) returns void language plpgsql as $$
declare c uuid; s uuid;
begin
  insert into public.courses (title, language) values (p_title, 'en') returning id into c;
  insert into public.sections (course_id, title) values (c, 'S') returning id into s;
  insert into public.lessons (section_id, title, youtube_video_id) values (s, 'L', 'jNQXAC9IVRw');
end;
$$;
create function pg_temp.course(p_title text) returns uuid language sql security definer as $$
  select id from public.courses where title = p_title;
$$;
create function pg_temp.status(p_title text) returns text language sql security definer as $$
  select status::text from public.courses where title = p_title;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- ------------------------------------------------------- who can give trust
select pg_temp.login('a1');
set local role authenticated;
select is(public.am_i_trusted(), false, 'nobody is trusted at first');
select throws_ok($$select public.set_trusted(pg_temp.person('a1'), true)$$, '42501', null, 'people cannot trust themselves');
select throws_ok($$select public.trust_nickname('p15_one')$$, '42501', null, 'not by nickname either');
select throws_ok($$select * from public.get_trusted_accounts(0, 10)$$, '42501', null, 'nor read the list');
select throws_ok($$select * from private.trusted_creators$$, '42501', null, 'nor the table');
select throws_ok($$insert into private.trusted_creators (user_id) values (pg_temp.person('a1'))$$, '42501', null, 'nor write to it');
select throws_ok($$insert into public.courses (title, language) values ('No', 'en')$$, '42501', null, 'without trust or application there is no course');
reset role;

select pg_temp.login('a3');
set local role authenticated;
select lives_ok($$select public.trust_nickname(' P15_ONE ')$$, 'an admin trusts by nickname');
select results_eq('select nickname from public.get_trusted_accounts(0, 10) where nickname like ''p15%''', array['p15_one'], 'and sees the list');
select throws_ok($$select public.trust_nickname('p15_nobody')$$, 'CT008', null, 'an unknown nickname is refused');
select throws_ok($$select public.set_trusted(pg_temp.person('a4'), true)$$, 'CT008', null, 'a guest cannot be trusted');
select throws_ok($$select public.set_trusted(pg_temp.person('a2'), true)$$, 'CT008', null, 'nor someone without a nickname');
reset role;

-- --------------------------------------------------------- publish at once
select pg_temp.login('a1');
set local role authenticated;
select is(public.am_i_trusted(), true, 'the person knows');
select lives_ok($$select pg_temp.make_course('Trusted 15')$$, 'a course without an application');
select throws_ok($$select private.publish_course(pg_temp.course('Trusted 15'))$$, '42501', null, 'the inner function is closed');
select throws_ok($$update public.courses set status = 'published' where title = 'Trusted 15'$$, '42501', null, 'and the status too');
select is(public.submit_course(pg_temp.course('Trusted 15')), '{}'::text[], 'it is complete');
select is(pg_temp.status('Trusted 15'), 'published', 'and public at once');
select is((select reviewed_at from public.courses where title = 'Trusted 15'), null, 'nobody reviewed it');
insert into public.courses (title, language) values ('Empty 15', 'en');
select is(public.submit_course(pg_temp.course('Empty 15')), array['no_sections'], 'an unfinished course is still refused');
select is(pg_temp.status('Empty 15'), 'draft', 'and stays a draft');
reset role;

select pg_temp.login('a5');
set local role authenticated;
select pg_temp.make_course('Normal 15');
select is(public.submit_course(pg_temp.course('Normal 15')), '{}'::text[], 'someone without trust submits');
select is(pg_temp.status('Normal 15'), 'pending_review', 'and waits for an admin');
reset role;
select pg_temp.login('a3');
set local role authenticated;
select lives_ok($$select public.review_course(pg_temp.course('Normal 15'), true, null,
  (select submitted_at from public.courses where title = 'Normal 15'))$$, 'the admin approves it');
select is(pg_temp.status('Normal 15'), 'published', 'and it is public');
select isnt((select reviewed_at from public.courses where title = 'Normal 15'), null, 'with a review date');
reset role;

-- ------------------------------------------------------------------ badges
insert into public.course_reviews (course_id, user_id, stars) values
  (pg_temp.course('Normal 15'), pg_temp.person('a3'), 5), (pg_temp.course('Normal 15'), pg_temp.person('a2'), 4);
select pg_temp.login('a4');
set local role authenticated;
select is((select badge from public.get_profile(pg_temp.person('a3'))), 'admin', 'a guest sees who is an admin');
select is((select badge from public.get_profile(pg_temp.person('a1'))), 'trusted', 'and who is trusted');
select is((select badge from public.get_profile(pg_temp.person('a5'))), null, 'others have no badge');
select is((select badge from public.get_creator_card(pg_temp.person('a1'))), 'trusted', 'on the course page');
select is((select public.creator_badge(c) from public.course_cards c where c.title = 'Trusted 15'), 'trusted', 'on Home');
select is((select public.creator_badge(c) from public.course_cards c where c.title = 'Normal 15'), null, 'not on other courses');
select results_eq($$select public.author_badge(r) from public.course_reviews r where r.course_id = pg_temp.course('Normal 15') order by stars desc$$,
  array['admin', null], 'and next to a review');
reset role;

-- ------------------------------------------------------------ losing trust
select pg_temp.login('a3');
set local role authenticated;
select lives_ok($$select public.remove_course(pg_temp.course('Trusted 15'), 'Bad')$$, 'the admin removes the course');
select is_empty($$select 1 from public.get_trusted_accounts(0, 100) where nickname = 'p15_one'$$, 'which ends the trust');
reset role;
select pg_temp.login('a1');
set local role authenticated;
select is(public.am_i_trusted(), false, 'the person knows');
select throws_ok($$select public.submit_course(pg_temp.course('Trusted 15'))$$, '42501', null, 'and cannot publish it again');
reset role;
select pg_temp.login('a3');
set local role authenticated;
select public.set_trusted(pg_temp.person('a5'), true);
select public.set_trusted(pg_temp.person('a5'), false);
select is_empty($$select 1 from public.get_trusted_accounts(0, 100) where nickname = 'p15_five'$$, 'trust can be taken back');
select is(pg_temp.status('Normal 15'), 'published', 'and published courses stay');
reset role;

select * from finish();
rollback;
