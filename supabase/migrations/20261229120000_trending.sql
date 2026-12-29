-- Phase 9, FR-57: the "Trending" row on Home.
--
-- Trending courses are open courses that the most different registered
-- learners started in the last 14 days. A start is someone's first
-- lesson_progress.started_at in that course. Guests do not count, because anyone
-- can make many, and neither does the course's creator. A course needs at least
-- 3 such learners.
--
-- Learners cannot read each other's progress, so the counting runs as the
-- owner. It returns only the order of the courses, never a number of learners
-- or anything about them.
create function private.trending_course_ids()
returns table (course_id uuid, place int)
language sql
stable
security definer
set search_path = ''
as $$
  with starts as (
    select s.course_id, lp.user_id, min(lp.started_at) as started_at
    from public.lesson_progress lp
    join public.lessons l on l.id = lp.lesson_id
    join public.sections s on s.id = l.section_id
    group by s.course_id, lp.user_id
  ),
  counted as (
    select c.id, c.published_at, count(*) as learners
    from starts st
    join public.courses c on c.id = st.course_id
    join auth.users u on u.id = st.user_id
    where st.started_at > now() - interval '14 days'
      and not u.is_anonymous
      and st.user_id <> c.creator_id
      and c.status = 'published'
      and (c.opens_at is null or c.opens_at <= now())
      and (c.closes_at is null or c.closes_at > now())
    group by c.id, c.published_at
    having count(*) >= 3
  )
  select id, (row_number() over (order by learners desc, published_at desc, id))::int
  from counted
  where (select auth.uid()) is not null
  order by 2
  -- More than 5, so that a learner who blocked a creator still gets 5.
  limit 50;
$$;

-- Runs as the caller and reads course_cards, so the usual rules decide what
-- the caller may see: blocked creators, closed and unopened courses are gone.
-- Shows nothing when fewer than 2 courses qualify.
create function public.get_trending_courses()
returns setof public.course_cards
language sql
stable
set search_path = ''
as $$
  with picked as (
    select cc.*, t.place
    from private.trending_course_ids() t
    join public.course_cards cc on cc.id = t.course_id
    where cc.opens_at is null
    order by t.place
    limit 5
  )
  select id, title, language, published_at, creator_nickname, lesson_count,
         cover_video_id, quiz_count, closes_at, estimated_minutes, opens_at
  from picked
  where (select count(*) from picked) >= 2
  order by place;
$$;

revoke all on function private.trending_course_ids(), public.get_trending_courses()
  from public, anon, authenticated;
grant execute on function private.trending_course_ids(), public.get_trending_courses()
  to authenticated;
