-- Tests for deleting accounts and old guests.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(24);

insert into auth.users (id, email, is_anonymous, created_at, last_sign_in_at) values
  ('00000000-0000-0000-0000-0000000000c1', 'creator@test.invalid', false, now(), now()),
  ('00000000-0000-0000-0000-0000000000c2', 'learner@test.invalid', false, now(), now()),
  ('00000000-0000-0000-0000-0000000000c3', null, true, now(), now()),
  -- Old guests: unused, opened the app lately, watched lately, 179 days old.
  ('00000000-0000-0000-0000-0000000000d1', null, true, now() - interval '200 days', now() - interval '200 days'),
  ('00000000-0000-0000-0000-0000000000d2', null, true, now() - interval '200 days', now() - interval '200 days'),
  ('00000000-0000-0000-0000-0000000000d3', null, true, now() - interval '200 days', now() - interval '200 days'),
  ('00000000-0000-0000-0000-0000000000d4', null, true, now() - interval '179 days', now() - interval '179 days'),
  ('00000000-0000-0000-0000-0000000000d5', 'old@test.invalid', false, now() - interval '900 days', now() - interval '900 days');
insert into auth.sessions (id, user_id, created_at, refreshed_at) values
  ('5e000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000c1', now() - interval '4 minutes', null),
  ('5e000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c2', now() - interval '6 minutes', null),
  ('5e000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000d1', now() - interval '200 days', (now() - interval '181 days') at time zone 'utc'),
  ('5e000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000d2', now() - interval '200 days', (now() - interval '2 days') at time zone 'utc');
insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('12000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c1', 'Course', 'en', 'published', now());
insert into public.sections (id, course_id, title, position) values
  ('22000000-0000-0000-0000-000000000001', '12000000-0000-0000-0000-000000000001', 'Section', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('32000000-0000-0000-0000-000000000001', '22000000-0000-0000-0000-000000000001', 'One', 'jNQXAC9IVRw', 0);
insert into public.lesson_progress (user_id, lesson_id, last_saved_at) values
  ('00000000-0000-0000-0000-0000000000c3', '32000000-0000-0000-0000-000000000001', now()),
  ('00000000-0000-0000-0000-0000000000d3', '32000000-0000-0000-0000-000000000001', now() - interval '10 days');
insert into public.reports (course_id, reporter_id, reason) values
  ('12000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000c3', 'creator');

insert into auth.audit_log_entries (instance_id, id, payload, created_at, ip_address) values
  ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), '{"action":"login","actor_id":"00000000-0000-0000-0000-0000000000c1","actor_username":"creator@test.invalid"}', now(), ''),
  ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), '{"action":"user_signedup","actor_id":"00000000-0000-0000-0000-000000000000","traits":{"user_id":"00000000-0000-0000-0000-0000000000c1","user_email":"creator@test.invalid"}}', now(), ''),
  ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), '{"action":"login","actor_id":"00000000-0000-0000-0000-0000000000c2","actor_username":"learner@test.invalid"}', now() - interval '29 days', ''),
  ('00000000-0000-0000-0000-000000000000', gen_random_uuid(), '{"action":"login","actor_id":"00000000-0000-0000-0000-0000000000c2","actor_username":"older@test.invalid"}', now() - interval '31 days', '');

create function pg_temp.login(who text, guest boolean, session_of text default null)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who, 'role', 'authenticated',
    'is_anonymous', guest,
    'session_id', '5e000000-0000-0000-0000-0000000000' || coalesce(session_of, who))::text, true);
$$;
create function pg_temp.exists_user(who text) returns boolean language sql security definer as $$
  select exists (select 1 from auth.users
    where id = ('00000000-0000-0000-0000-0000000000' || who)::uuid);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- ------------------------------------------------------------- permissions
select function_privs_are('public', 'delete_my_account', '{}'::text[], 'anon', '{}'::text[],
  'visitors without a session delete nothing');
select function_privs_are('private', 'delete_old_guests', '{}'::text[], 'authenticated', '{}'::text[],
  'app users cannot start the clean-up');
select results_eq($$select schedule, command from cron.job where jobname = 'delete-old-guests'$$,
  $$values ('17 3 * * *', 'select private.delete_old_guests()')$$, 'the clean-up runs every night');

-- ---------------------------------------------------------------- deletion
select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
set local role authenticated;
select throws_ok('select public.delete_my_account()', '42501', null, 'a token without a user is refused');
reset role;

select pg_temp.login('c2', false);
set local role authenticated;
select throws_ok('select public.delete_my_account()', 'CT003', null, 'an old login is not enough');
reset role;
select pg_temp.login('c2', false, 'c1');
set local role authenticated;
select throws_ok('select public.delete_my_account()', 'CT003', null, 'nor is the session of someone else');
reset role;
select ok(pg_temp.exists_user('c2'), 'so the account is still there');

select pg_temp.login('c3', true);
set local role authenticated;
select lives_ok('select public.delete_my_account()', 'a guest needs no password');
reset role;
select ok(not pg_temp.exists_user('c3'), 'the guest is deleted');
select is_empty($$select 1 from public.lesson_progress
  where user_id = '00000000-0000-0000-0000-0000000000c3'$$, 'with their progress');
select results_eq('select reporter_id, reason from public.reports',
  $$values (null::uuid, 'creator')$$, 'their report stays without a name');
select ok(pg_temp.exists_user('c1'), 'nobody else is deleted');

select pg_temp.login('c1', false);
set local role authenticated;
select lives_ok('select public.delete_my_account()', 'a recent login may delete the account');
reset role;
select is_empty($$select 1 from auth.users where email = 'creator@test.invalid'$$, 'the email is gone');
select is_empty($$select 1 from public.profiles where id = '00000000-0000-0000-0000-0000000000c1'
  union all select 1 from public.courses where id = '12000000-0000-0000-0000-000000000001'$$,
  'with the profile and the courses');

select is_empty($$select 1 from auth.audit_log_entries where payload::text like '%creator@test.invalid%'$$,
  'the email is also gone from the sign-in log');
select isnt_empty($$select 1 from auth.audit_log_entries where payload::text like '%learner@test.invalid%'$$,
  'the entries of others stay');

-- -------------------------------------------------------------- old guests
insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('12000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000c2', 'Course', 'en', 'published', now());
insert into public.sections (id, course_id, title, position) values
  ('22000000-0000-0000-0000-000000000002', '12000000-0000-0000-0000-000000000002', 'Section', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('32000000-0000-0000-0000-000000000002', '22000000-0000-0000-0000-000000000002', 'One', 'jNQXAC9IVRw', 0);
insert into public.lesson_progress (user_id, lesson_id, last_saved_at) values
  ('00000000-0000-0000-0000-0000000000d3', '32000000-0000-0000-0000-000000000002', now() - interval '10 days');
select is(private.delete_old_guests(), 1, 'one guest is old and unused');
select ok(not pg_temp.exists_user('d1'), 'that guest is deleted');
select ok(pg_temp.exists_user('d2') and pg_temp.exists_user('d3'),
  'guests who opened the app or watched lately stay');
select ok(pg_temp.exists_user('d4'), 'also one that is 179 days old');
select ok(pg_temp.exists_user('d5'), 'registered users are never cleaned up');

select private.delete_old_sign_in_log();
select results_eq($$select count(*)::int from auth.audit_log_entries where payload::text like any (array['%learner@test.invalid%', '%older@test.invalid%'])$$,
  'values (1)', 'the sign-in log keeps 30 days');
select function_privs_are('private', 'delete_old_sign_in_log', '{}'::text[], 'authenticated', '{}'::text[],
  'app users cannot clear the sign-in log');

select * from finish();
rollback;
