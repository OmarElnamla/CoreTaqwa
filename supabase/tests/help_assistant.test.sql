-- Tests for the limits of the help assistant and the reports about it.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();
delete from private.help_uses;

-- b1 learns, b2 is a guest, b3 learns too.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000009b1', 'learnerb1@test.invalid', false),
  ('00000000-0000-0000-0000-0000000009b2', null, true),
  ('00000000-0000-0000-0000-0000000009b3', 'learnerb3@test.invalid', false);
create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000009' || who,
    'role', 'authenticated', 'is_anonymous', who = 'b2')::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

set local role anon;
select throws_ok('select public.use_help_assistant()', '42501', null, 'nobody asks without a session');
reset role;
select pg_temp.login('ff');
set local role authenticated;
select throws_ok('select public.use_help_assistant()', '42501', null, 'nor with a deleted account');

select pg_temp.login('b1');
select throws_ok($$insert into public.reports (reason, details) values ('ai', 'x')$$, '42501', null, 'nothing asked, nothing to report');
select lives_ok('select public.use_help_assistant() from generate_series(1, 10)', 'ten questions a day');
select throws_ok('select public.use_help_assistant()', 'CT006', null, 'not eleven');
select throws_ok('select * from private.help_uses', '42501', null, 'nobody reads the count');
select throws_ok($$insert into private.help_uses (user_id) values (null)$$, '42501', null, 'or writes it');

select pg_temp.login('b2');
select lives_ok('select public.use_help_assistant()', 'a guest can ask');
select lives_ok($$insert into public.reports (reason, details) values ('ai', 'Q and A')$$, 'and report the answer');
select throws_ok($$insert into public.reports (reason, details) values ('ai', 'again')$$, '42501', null, 'once for each question');
select throws_ok($$insert into public.reports (reason, details) values ('spam', 'x')$$, '42501', null, 'other reports still need a course');

reset role;
delete from auth.users where id = '00000000-0000-0000-0000-0000000009b2';
select is((select count(*) from private.help_uses), 11::bigint, 'a deleted guest still counts for everyone');
insert into private.help_uses (user_id) select null from generate_series(1, 289);
select pg_temp.login('b3');
set local role authenticated;
select throws_ok('select public.use_help_assistant()', 'CT007', null, 'everyone together has a limit');
reset role;
update private.help_uses set used_at = now() - interval '25 hours';
select pg_temp.login('b1');
set local role authenticated;
select lives_ok('select public.use_help_assistant()', 'the next day it works again');
reset role;
select is((select count(*) from cron.job where jobname = 'delete-old-help-uses'), 1::bigint, 'old uses are deleted every night');
select * from finish();
rollback;
