-- Tests for course statistics (Phase 10).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- b1 creates, b2 and b3 learn, b4 is a guest, b5 is another creator, b6 an admin.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000000b1', 'creator11@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b2', 'learner11a@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b3', 'learner11b@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b4', null, true),
  ('00000000-0000-0000-0000-0000000000b5', 'other11@test.invalid', false),
  ('00000000-0000-0000-0000-0000000000b6', 'admin11@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000000b6');
update public.profiles set nickname = 'p11_owner' where id = '00000000-0000-0000-0000-0000000000b1';
update public.profiles set nickname = 'p11_huda' where id = '00000000-0000-0000-0000-0000000000b2';
update public.profiles set nickname = 'p11_omar' where id = '00000000-0000-0000-0000-0000000000b3';

create function pg_temp.login(who text, guest boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000000' || who,
    'role', 'authenticated', 'is_anonymous', guest)::text, true);
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language, status, published_at) values
  ('1b000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b1', 'Stats course', 'en', 'published', now());
insert into public.sections (id, course_id, title, position) values
  ('1b500000-0000-0000-0000-000000000001', '1b000000-0000-0000-0000-000000000001', 'S', 0);
insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('1be00000-0000-0000-0000-000000000001', '1b500000-0000-0000-0000-000000000001', 'One', 'jNQXAC9IVRw', 0),
  ('1be00000-0000-0000-0000-000000000002', '1b500000-0000-0000-0000-000000000001', 'Two', 'jNQXAC9IVRw', 1);
-- b2 finished both, b3 started one 10 days ago, the guest one, the creator one.
insert into public.lesson_progress (user_id, lesson_id, completed_at, started_at, last_saved_at) values
  ('00000000-0000-0000-0000-0000000000b2', '1be00000-0000-0000-0000-000000000001', now(), now(), now() - interval '1 hour'),
  ('00000000-0000-0000-0000-0000000000b2', '1be00000-0000-0000-0000-000000000002', now(), now(), now() - interval '1 hour'),
  ('00000000-0000-0000-0000-0000000000b3', '1be00000-0000-0000-0000-000000000001', null, now() - interval '10 days', now()),
  ('00000000-0000-0000-0000-0000000000b4', '1be00000-0000-0000-0000-000000000001', null, now(), now()),
  ('00000000-0000-0000-0000-0000000000b1', '1be00000-0000-0000-0000-000000000001', null, now(), now());

select pg_temp.login('b1');
set local role authenticated;
select results_eq($$select * from public.get_course_stats('1b000000-0000-0000-0000-000000000001')$$,
  $$values (2, 1, 2, 1, 0, 0)$$,
  'learners and guests are counted apart, without the creator');
select results_eq(
  $$select nickname, completed_count, lesson_count, has_certificate
    from public.get_course_learners('1b000000-0000-0000-0000-000000000001', 0, 20)$$,
  $$values ('p11_omar'::text, 0, 2, false), ('p11_huda'::text, 2, 2, false)$$,
  'registered learners by nickname, the most recently active first, without guests or the creator');
select is(
  (select array_to_string(proargnames, ',') from pg_proc where oid = 'public.get_course_learners'::regproc),
  'p_course_id,p_offset,p_limit,nickname,completed_count,lesson_count,last_active_at,has_certificate,late_count',
  'no email, real name or certificate name');
select results_eq($$select count(*)::int from public.get_course_learners('1b000000-0000-0000-0000-000000000001', 1, 1)$$,
  array[1], 'paged');

select pg_temp.login('b5');
select throws_ok($$select * from public.get_course_stats('1b000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'other creators cannot see the numbers');
select throws_ok($$select * from public.get_course_learners('1b000000-0000-0000-0000-000000000001', 0, 20)$$,
  '42501', null, 'nor the learners');
select pg_temp.login('b2');
select throws_ok($$select * from public.get_course_learners('1b000000-0000-0000-0000-000000000001', 0, 20)$$,
  '42501', null, 'learners cannot see each other');
select pg_temp.login('b6');
select lives_ok($$select * from public.get_course_learners('1b000000-0000-0000-0000-000000000001', 0, 20)$$,
  'admins can');
reset role;
set local role anon;
select throws_ok($$select * from public.get_course_stats('1b000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'not without signing in');
reset role;

select * from finish();
rollback;
