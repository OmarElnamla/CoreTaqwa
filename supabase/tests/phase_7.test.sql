-- Tests for Phase 7: the time a course takes.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- e1 creates, e2 learns.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000e1', 'creator7@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000e2', 'learner7@test.invalid', false);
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

select * from finish();
rollback;
