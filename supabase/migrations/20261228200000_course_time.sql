-- Phase 7: how long a course takes, as its creator says. It is never taken
-- from YouTube, whose data may be stored for 30 days only.

alter table public.courses
  add column estimated_minutes smallint
    check (estimated_minutes between 1 and 6000);

grant insert (estimated_minutes), update (estimated_minutes)
  on public.courses to authenticated;

-- As in Phase 6, with the time.
create or replace view public.course_cards
with (security_invoker = true)
as
select
  c.id,
  c.title,
  c.language,
  c.published_at,
  p.nickname as creator_nickname,
  l.lesson_count,
  coalesce(c.trailer_video_id, l.cover_video_id) as cover_video_id,
  l.quiz_count,
  c.closes_at,
  c.estimated_minutes
from public.courses c
join public.profiles p on p.id = c.creator_id
cross join lateral (
  select
    count(l.youtube_video_id)::int as lesson_count,
    (array_agg(l.youtube_video_id order by s.position, l.position)
      filter (where l.youtube_video_id is not null))[1] as cover_video_id,
    (count(*) - count(l.youtube_video_id))::int as quiz_count
  from public.sections s
  join public.lessons l on l.section_id = s.id
  where s.course_id = c.id
) l
where c.status = 'published'
  and (c.closes_at is null or c.closes_at > now())
  and c.creator_id not in (
    select b.creator_id from public.blocked_creators b
    where b.user_id = (select auth.uid())
  );

-- As in Phase 6, with a time from p_min_minutes to just under p_max_minutes.
-- The defaults keep older versions of the app working.
drop function public.search_courses(text, text, int, int);
create function public.search_courses(
  p_query text,
  p_language text,
  p_offset int,
  p_limit int,
  p_min_minutes int default null,
  p_max_minutes int default null
)
returns setof public.course_cards
language sql
stable
set search_path = ''
as $$
  with words as (
    select distinct w.word
    from regexp_split_to_table(private.search_text(left(p_query, 100)), ' ') as w (word)
    where w.word <> ''
  ),
  scores as (
    select c.id, greatest(
      private.word_score(c.search_title, w.word),
      private.word_score(private.search_text(p.nickname), w.word) * 0.8,
      (select max(private.word_score(l.search_title, w.word))
       from public.sections s join public.lessons l on l.section_id = s.id
       where s.course_id = c.id) * 0.6,
      private.word_score(c.search_description, w.word) * 0.4
    ) as score
    from public.courses c
    join public.profiles p on p.id = c.creator_id
    cross join words w
    where c.status = 'published'
      and (p_language is null or c.language = p_language)
      and (p_min_minutes is null or c.estimated_minutes >= p_min_minutes)
      and (p_max_minutes is null or c.estimated_minutes < p_max_minutes)
  ),
  matches as (
    select id, avg(score) as score from scores group by id having min(score) > 0
  )
  select k.*
  from public.course_cards k
  join matches m on m.id = k.id
  order by m.score desc, k.published_at desc, k.id
  offset greatest(p_offset, 0)
  limit least(greatest(p_limit, 0), 50);
$$;

revoke all on function public.search_courses(text, text, int, int, int, int)
  from public, anon, authenticated;
grant execute on function public.search_courses(text, text, int, int, int, int)
  to authenticated;
