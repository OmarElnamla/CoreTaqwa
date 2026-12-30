-- Permission tests for Phase 1. Run with: npx supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(37);

-- Users: Amal and Badr are registered, one guest, one admin.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-00000000000a', 'amal@example.com', false),
  ('00000000-0000-0000-0000-00000000000b', 'badr@example.com', false),
  ('00000000-0000-0000-0000-00000000000c', null, true),
  ('00000000-0000-0000-0000-00000000000d', 'boss@example.com', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-00000000000d');
update public.profiles set nickname = 'Test_Badr'
  where id = '00000000-0000-0000-0000-00000000000b';

create function pg_temp.login(user_id text, guest boolean default false)
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object(
    'sub', user_id, 'role', 'authenticated', 'is_anonymous', guest)::text, true);
end $$;

-- ------------------------------------------------------------ structure
select is(
  (select count(*)::int from public.profiles
   where id::text like '00000000-0000-0000-0000-00000000000_'), 4,
  'every new auth user gets a profile, guests included');
select is(
  (select count(*)::int from pg_tables
   where schemaname in ('public', 'private') and not rowsecurity), 0,
  'RLS is enabled on every table');
select hasnt_column('public', 'profiles', 'email', 'profiles has no email column');
select is(
  (select nickname from public.profiles
   where id = '00000000-0000-0000-0000-00000000000a'), null,
  'a nickname is never generated from the email');
select is(
  (select count(*)::int from information_schema.view_table_usage
   where table_schema = 'auth' and view_schema = 'public'), 0,
  'no public view reads the auth schema');

-- ---------------------------------------------------------- no session
set local role anon;
select throws_ok('select * from public.profiles', '42501', null,
  'without a session, profiles cannot be read');
select throws_ok('select public.am_i_admin()', '42501', null,
  'without a session, am_i_admin cannot be called');
reset role;

-- ------------------------------------------------- registered user: Amal
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
set local role authenticated;

select lives_ok(
  $$update public.profiles set nickname = 'Test_Amal' where id = auth.uid()$$,
  'a registered user can set a nickname');
select is(
  (select nickname from public.profiles where id = auth.uid()), 'Test_Amal',
  'the nickname was saved');
select is(
  (select count(*)::int from public.profiles
   where id = '00000000-0000-0000-0000-00000000000b'), 1,
  'other users'' nicknames are readable');
select is(
  (select count(*)::int from public.profiles
   where id = '00000000-0000-0000-0000-00000000000c'), 0,
  'guests without a nickname are not visible to others');

-- Cannot edit another profile.
select is_empty(
  $$update public.profiles set nickname = 'stolen'
    where id = '00000000-0000-0000-0000-00000000000b' returning id$$,
  'cannot edit another user''s profile');
select throws_ok(
  $$update public.profiles set id = gen_random_uuid() where id = auth.uid()$$,
  '42501', null, 'cannot change the profile ID');
select throws_ok(
  $$insert into public.profiles (id) values (gen_random_uuid())$$,
  '42501', null, 'cannot create profiles directly');
select throws_ok(
  $$delete from public.profiles where id = auth.uid()$$,
  '42501', null, 'cannot delete profiles directly');

-- Cannot read emails.
select throws_ok('select email from auth.users', '42501', null,
  'cannot read emails from auth.users');

-- Cannot become admin.
select throws_ok('insert into private.admins (user_id) values (auth.uid())',
  '42501', null, 'cannot make themselves admin');
select throws_ok('select * from private.admins', '42501', null,
  'cannot list admins');
select is(public.am_i_admin(), false, 'is not an admin');
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated",
    "is_admin":true,"user_metadata":{"role":"admin","is_admin":true}}', true);
select is(public.am_i_admin(), false, 'admin claims in user metadata are ignored');

-- Nickname rules.
create function pg_temp.set_nickname(value text) returns text
language sql as $$ select format(
  'update public.profiles set nickname = %L where id = auth.uid()', value) $$;
select throws_ok(pg_temp.set_nickname('ab'), '23514', null, 'too short');
select throws_ok(pg_temp.set_nickname(repeat('a', 21)), '23514', null, 'too long');
select throws_ok(pg_temp.set_nickname('amal@example.com'), '23514', null,
  'an email is not a valid nickname');
select throws_ok(pg_temp.set_nickname('two words'), '23514', null, 'no spaces');
select throws_ok(pg_temp.set_nickname('TaqwaCore'), '23514', null,
  'the name of the app');
select throws_ok(pg_temp.set_nickname('CoreTaqwa'), '23514', null,
  'the old name of the app');
select throws_ok(pg_temp.set_nickname('ADMIN'), '23514', null, 'reserved word');
select throws_ok(pg_temp.set_nickname('الإدارة'), '23514', null,
  'reserved Arabic word');
select throws_ok(pg_temp.set_nickname(null), '42501', null,
  'a nickname cannot be removed');
select throws_ok(pg_temp.set_nickname('tEST_bADR'), '23505', null,
  'taken, ignoring letter case');
select lives_ok(pg_temp.set_nickname('أحمد_تجربة'), 'Arabic nicknames are allowed');
reset role;

select pg_temp.login('00000000-0000-0000-0000-00000000000b');
set local role authenticated;
select throws_ok(pg_temp.set_nickname('احمد_تجربه'), '23505', null,
  'taken, ignoring the form of alef');
reset role;

-- -------------------------------------------------------------- guest
select pg_temp.login('00000000-0000-0000-0000-00000000000c', true);
set local role authenticated;
select is_empty(
  $$update public.profiles set nickname = 'guest_1' where id = auth.uid() returning id$$,
  'a guest cannot set a nickname');
select is(public.am_i_admin(), false, 'a guest is not an admin');
reset role;

insert into private.admins (user_id) values ('00000000-0000-0000-0000-00000000000c');
set local role authenticated;
select is(public.am_i_admin(), false, 'a guest is never an admin, even if listed');
reset role;

-- -------------------------------------------------------------- admin
select pg_temp.login('00000000-0000-0000-0000-00000000000d');
set local role authenticated;
select is(public.am_i_admin(), true, 'a listed registered user is an admin');
select throws_ok('select email from auth.users', '42501', null,
  'even an admin cannot query emails directly');
reset role;

select * from finish();
rollback;
