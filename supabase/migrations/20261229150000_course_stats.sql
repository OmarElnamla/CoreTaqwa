-- Phase 10: statistics of a course for its creator, asked for by the owner on
-- 2026-12-29: numbers, and the nicknames of the learners with their progress.
-- Only the creator of the course and admins can call these. Emails, real names
-- and the names on certificates are never returned. Guests have no nickname, so
-- they are only counted.

create function private.can_see_course_stats(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_admin() or (
    private.is_permanent_user() and exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.creator_id = (select auth.uid())
    )
  );
$$;

create function private.get_course_stats(p_course_id uuid)
returns table (
  learners int, guests int, started_this_week int, finished int,
  certificates int, entered int
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.can_see_course_stats(p_course_id) then
    raise exception 'Not your course' using errcode = '42501';
  end if;
  return query
  with lessons as (
    select l.id from public.lessons l
    join public.sections s on s.id = l.section_id
    where s.course_id = p_course_id
  ),
  people as (
    select lp.user_id, u.is_anonymous, min(lp.started_at) as started_at,
      count(lp.completed_at) as completed
    from public.lesson_progress lp
    join lessons l on l.id = lp.lesson_id
    join auth.users u on u.id = lp.user_id
    join public.courses c on c.id = p_course_id
    where lp.user_id <> c.creator_id
    group by lp.user_id, u.is_anonymous
  )
  select
    (select count(*) from people where not is_anonymous)::int,
    (select count(*) from people where is_anonymous)::int,
    (select count(*) from people where started_at > now() - interval '7 days')::int,
    (select count(*) from people
     where completed > 0 and completed = (select count(*) from lessons))::int,
    (select count(*) from public.certificates ce where ce.course_id = p_course_id)::int,
    (select count(*) from public.entrance_passes ep where ep.course_id = p_course_id)::int;
end;
$$;

-- Registered learners with a nickname, the most recently active first.
create function private.get_course_learners(p_course_id uuid, p_offset int, p_limit int)
returns table (
  nickname text, completed_count int, lesson_count int,
  last_active_at timestamptz, has_certificate boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.can_see_course_stats(p_course_id) then
    raise exception 'Not your course' using errcode = '42501';
  end if;
  return query
  with lessons as (
    select l.id from public.lessons l
    join public.sections s on s.id = l.section_id
    where s.course_id = p_course_id
  )
  select p.nickname,
    count(lp.completed_at)::int,
    (select count(*) from lessons)::int,
    max(lp.last_saved_at),
    exists (select 1 from public.certificates ce
            where ce.course_id = p_course_id and ce.user_id = p.id)
  from public.lesson_progress lp
  join lessons l on l.id = lp.lesson_id
  join public.profiles p on p.id = lp.user_id
  join auth.users u on u.id = lp.user_id
  join public.courses c on c.id = p_course_id
  where not u.is_anonymous and p.nickname is not null and p.id <> c.creator_id
  group by p.id, p.nickname
  order by max(lp.last_saved_at) desc, p.nickname
  offset greatest(p_offset, 0)
  limit least(greatest(p_limit, 0), 50);
end;
$$;

create function public.get_course_stats(p_course_id uuid)
returns table (
  learners int, guests int, started_this_week int, finished int,
  certificates int, entered int
) language sql stable set search_path = ''
as $$ select * from private.get_course_stats(p_course_id); $$;
create function public.get_course_learners(p_course_id uuid, p_offset int, p_limit int)
returns table (
  nickname text, completed_count int, lesson_count int,
  last_active_at timestamptz, has_certificate boolean
) language sql stable set search_path = ''
as $$ select * from private.get_course_learners(p_course_id, p_offset, p_limit); $$;

revoke all on function private.can_see_course_stats(uuid),
  private.get_course_stats(uuid), public.get_course_stats(uuid),
  private.get_course_learners(uuid, int, int), public.get_course_learners(uuid, int, int)
  from public, anon, authenticated;
grant execute on function private.can_see_course_stats(uuid),
  private.get_course_stats(uuid), public.get_course_stats(uuid),
  private.get_course_learners(uuid, int, int), public.get_course_learners(uuid, int, int)
  to authenticated;
