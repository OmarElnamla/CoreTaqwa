-- Tests for group links, and for the limit, the saving and the reports of the
-- AI helper.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- a1 creates, a2 learns, a3 is an admin, a4 is a guest, a5 creates too.
insert into auth.users (id, email, is_anonymous) values
  ('00000000-0000-0000-0000-0000000009a1', 'creator9@test.invalid', false),
  ('00000000-0000-0000-0000-0000000009a2', 'learner9@test.invalid', false),
  ('00000000-0000-0000-0000-0000000009a3', 'admin9@test.invalid', false),
  ('00000000-0000-0000-0000-0000000009a4', null, true),
  ('00000000-0000-0000-0000-0000000009a5', 'other9@test.invalid', false);
insert into private.admins (user_id) values ('00000000-0000-0000-0000-0000000009a3');
update public.profiles set nickname = 'p9_one' where id = '00000000-0000-0000-0000-0000000009a1';
update public.profiles set nickname = 'p9_two' where id = '00000000-0000-0000-0000-0000000009a2';
update public.profiles set nickname = 'p9_five' where id = '00000000-0000-0000-0000-0000000009a5';
insert into public.creator_applications (user_id, full_name, subject, motivation, status)
select ('00000000-0000-0000-0000-0000000009' || who)::uuid, 'Name Test', 'Subjects for tests', 'Reasons for tests', 'approved'
from unnest(array['a1', 'a5']) who;

create function pg_temp.login(who text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-0000-0000-0000000009' || who,
    'role', 'authenticated', 'is_anonymous', who = 'a4')::text, true);
$$;
create function pg_temp.course() returns uuid language sql as $$
  select '19000000-0000-0000-0000-000000000001'::uuid;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

insert into public.courses (id, creator_id, title, language) values
  (pg_temp.course(), '00000000-0000-0000-0000-0000000009a1', 'Course with a group', 'en');

-- ------------------------------------------------------------------- links
select pg_temp.login('a1');
set local role authenticated;
select throws_ok(format('insert into public.course_groups values (pg_temp.course(), %L)', link), '23514', null, 'refused: ' || link)
from unnest(array[
  'https://example.com/group', 'http://t.me/quran_group', 'https://t.me.evil.com/quran',
  'https://chat.whatsapp.com/', 'https://t.me/quran_group?start=1', 'https://wa.me/201234567890',
  'https://t.me/+201234567890?text=hi', 'https://t.me/+201234567890', E'https://t.me/quran_group\nx', 'javascript:alert(1)'
]) link;
select lives_ok($$insert into public.course_groups values (pg_temp.course(), 'https://chat.whatsapp.com/AbCdEfGhIjKlMnOpQrStUv')$$, 'a WhatsApp group');
select lives_ok(format('update public.course_groups set link = %L', link), 'accepted: ' || link)
from unnest(array[
  'https://whatsapp.com/channel/0029VaAbCdEfGhIjKlMn', 'https://t.me/+AbCdEfGhIjKlMnOp',
  'https://t.me/joinchat/AbCdEfGhIjKlMnOp', 'https://t.me/quran_group'
]) link;
select is((select link from public.course_groups), 'https://t.me/quran_group', 'its creator reads it');
select is((select public.has_group(c) from public.courses c where c.id = pg_temp.course()), true, 'the course has a group');

select pg_temp.login('a5');
select is_empty('select * from public.course_groups', 'another creator cannot read the group of a draft');
select throws_ok($$insert into public.course_groups values (pg_temp.course(), 'https://t.me/other_group')$$, '42501', null, 'or add one');
select is_empty($$update public.course_groups set link = 'https://t.me/other_group' returning 1$$, 'or change it');
select is_empty('delete from public.course_groups returning 1', 'or remove it');
reset role;

update public.courses set status = 'published', published_at = now() where id = pg_temp.course();
select pg_temp.login('a1');
set local role authenticated;
select is_empty($$update public.course_groups set link = 'https://t.me/unseen_group' returning 1$$, 'the group of an approved course is locked');
select is_empty('delete from public.course_groups returning 1', 'and stays');
select pg_temp.login('a2');
select is((select link from public.course_groups where course_id = pg_temp.course()), 'https://t.me/quran_group', 'a learner with an account reads it');
select pg_temp.login('a3');
select is((select link from public.course_groups where course_id = pg_temp.course()), 'https://t.me/quran_group', 'an admin reads it');
select pg_temp.login('a4');
select is_empty('select * from public.course_groups', 'a guest cannot read the link');
select is((select public.has_group(c) from public.courses c where c.id = pg_temp.course()), true, 'but sees that there is a group');
reset role;
insert into public.blocked_creators (user_id, creator_id) values ('00000000-0000-0000-0000-0000000009a2', '00000000-0000-0000-0000-0000000009a1');
select pg_temp.login('a2');
set local role authenticated;
select is_empty('select * from public.course_groups', 'not after blocking the creator');
reset role;
delete from public.blocked_creators where user_id = '00000000-0000-0000-0000-0000000009a2';
update public.courses set closes_at = now() - interval '1 minute' where id = pg_temp.course();
set local role authenticated;
select is_empty('select * from public.course_groups', 'and not after the course closed');
reset role;
set local role anon;
select throws_ok('select * from public.course_groups', '42501', null, 'nobody without a session reads groups');
reset role;

-- ------------------------------------------------------------- the AI limit
select pg_temp.login('a1');
set local role authenticated;
select lives_ok('select public.use_ai_helper(false) from generate_series(1, 40)', 'asking does not count');
select lives_ok('select public.use_ai_helper(true) from generate_series(1, 30)', 'thirty messages a day');
select throws_ok('select public.use_ai_helper(true)', 'CT006', null, 'not one more');
select throws_ok('select public.use_ai_helper(false)', 'CT006', null, 'which is known before YouTube is read');
select throws_ok('select * from private.ai_uses', '42501', null, 'nobody reads the count');
select pg_temp.login('a5');
select lives_ok('select public.use_ai_helper(true)', 'another creator has their own limit');
select pg_temp.login('a3');
select throws_ok('select public.use_ai_helper(true)', '42501', null, 'an admin without a nickname is no creator');
select pg_temp.login('a2');
select throws_ok('select public.use_ai_helper(false)', '42501', null, 'learners cannot use it');
select pg_temp.login('a4');
select throws_ok('select public.use_ai_helper(false)', '42501', null, 'nor guests');
reset role;
update private.ai_uses set used_at = now() - interval '25 hours';
select pg_temp.login('a1');
set local role authenticated;
select lives_ok('select public.use_ai_helper(true)', 'the next day it works again');
reset role;
select is((select count(*) from cron.job where jobname = 'delete-old-ai-uses'), 1::bigint, 'old uses are deleted every night');

-- ------------------------------------------------------------ saving a plan
create function pg_temp.plan() returns jsonb language sql as $$
  select '{"title":"Planned course","description":"About it","language":"ar","sections":[
    {"title":"Second letter B","lessons":[{"title":"Z first","video_id":"jNQXAC9IVRw"},{"title":"A second","video_id":"7xRvkC3iO_c"}]},
    {"title":"First letter A","lessons":[{"title":"Alone","video_id":"1g-hq8KpYG0"}]}]}'::jsonb;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;
set local role authenticated;
select lives_ok('select public.create_planned_course(pg_temp.plan())', 'a creator saves a plan');
select results_eq($$select s.title, l.title, l.youtube_video_id from public.courses c
    join public.sections s on s.course_id = c.id join public.lessons l on l.section_id = s.id
    where c.title = 'Planned course' and c.status = 'draft' and c.creator_id = auth.uid()
    order by s.position, l.position$$,
  $$values ('Second letter B', 'Z first', 'jNQXAC9IVRw'), ('Second letter B', 'A second', '7xRvkC3iO_c'), ('First letter A', 'Alone', '1g-hq8KpYG0')$$,
  'as a draft, in the planned order');
select lives_ok($$select public.create_planned_course(pg_temp.plan() || '{"title": "Timed course", "minutes": 90}')$$, 'a plan can bring its time');
select is((select estimated_minutes::integer from public.courses where title = 'Timed course'), 90, 'which is saved');
select throws_ok($$select public.create_planned_course(pg_temp.plan() || '{"minutes": 0}')$$, '23514', null, 'but not a time of nothing');
select throws_ok($$select public.create_planned_course(jsonb_set(pg_temp.plan(), '{sections,1,lessons,0,video_id}', '"not a video"'))$$, '23514', null, 'a bad video is refused');
select is((select count(*) from public.courses where title = 'Planned course'), 1::bigint, 'and then nothing is saved');
select pg_temp.login('a2');
select throws_ok('select public.create_planned_course(pg_temp.plan())', '42501', null, 'a learner cannot save a plan');
select pg_temp.login('a4');
select throws_ok('select public.create_planned_course(pg_temp.plan())', '42501', null, 'nor a guest');

-- ----------------------------------------------------------------- reports
select throws_ok($$insert into public.reports (reason, details) values ('ai', 'x')$$, '42501', null, 'a guest cannot report the AI');
select pg_temp.login('a1');
select lives_ok($$insert into public.reports (reason, details) values ('ai', repeat('x', 10000))$$, 'a creator reports a suggestion');
select lives_ok($$insert into public.reports (reason, details) values ('ai', 'another')$$, 'and another one');
select throws_ok($$insert into public.reports (reason, details) values ('ai', repeat('x', 10001))$$, '23514', null, 'up to 10000 characters');
select throws_ok($$insert into public.reports (reason, details) values ('spam', 'x')$$, '42501', null, 'other reports need a course');
reset role;
select throws_ok($$insert into public.reports (reason, details) values ('spam', 'x')$$, '23514', null, 'always');
update public.courses set closes_at = null where id = pg_temp.course();
select pg_temp.login('a2');
set local role authenticated;
select throws_ok($$insert into public.reports (course_id, reason, details) values (pg_temp.course(), 'ai', 'x')$$, '23514', null, 'a course is not reported as AI');
select throws_ok($$insert into public.reports (course_id, reason, details) values (pg_temp.course(), 'spam', repeat('x', 1001))$$, '23514', null, 'and keeps its limit of 1000');
select lives_ok($$insert into public.reports (course_id, reason, details) values (pg_temp.course(), 'spam', 'x')$$, 'reporting a course still works');
select pg_temp.login('a3');
select is((select count(*) from public.reports where reason = 'ai' and status = 'open'), 2::bigint, 'an admin sees reports about the AI');
select lives_ok($$select public.dismiss_report(id) from public.reports where reason = 'ai'$$, 'and closes them');
select is((select count(*) from public.reports where reason = 'ai' and status = 'open'), 0::bigint, 'so none is open');

select * from finish();
rollback;
