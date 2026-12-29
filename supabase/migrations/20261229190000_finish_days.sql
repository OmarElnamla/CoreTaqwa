-- Phase 11: a day by which a lesson, quiz or book should be finished (FR-64).

alter table public.lessons add column due_at timestamptz;
grant insert (due_at), update (due_at) on public.lessons to authenticated;

-- The creator also sees how many items each learner is late with.
drop function public.get_course_learners(uuid, integer, integer);
drop function private.get_course_learners(uuid, integer, integer);
create function private.get_course_learners(p_course_id uuid, p_offset integer, p_limit integer)
returns TABLE(nickname text, completed_count integer, lesson_count integer, last_active_at timestamp with time zone, has_certificate boolean, late_count integer)
language plpgsql
stable security definer
set search_path = ''
AS $$
begin
  if not private.can_see_course_stats(p_course_id) then
    raise exception 'Not your course' using errcode = '42501';
  end if;
  return query
  with lessons as (
    select l.id, l.due_at from public.lessons l
    join public.sections s on s.id = l.section_id
    where s.course_id = p_course_id
  )
  select p.nickname,
    count(lp.completed_at)::int,
    (select count(*) from lessons)::int,
    max(lp.last_saved_at),
    exists (select 1 from public.certificates ce
            where ce.course_id = p_course_id and ce.user_id = p.id),
    ((select count(*) from lessons d where d.due_at < now())
      - count(lp.completed_at) filter (where l.due_at < now()))::int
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

create function public.get_course_learners(
  p_course_id uuid, p_offset integer, p_limit integer
)
returns table (
  nickname text, completed_count integer, lesson_count integer,
  last_active_at timestamptz, has_certificate boolean, late_count integer
)
language sql stable set search_path = ''
as $$ select * from private.get_course_learners(p_course_id, p_offset, p_limit); $$;
revoke all on function
  private.get_course_learners(uuid, integer, integer),
  public.get_course_learners(uuid, integer, integer)
  from public, anon, authenticated;
grant execute on function
  private.get_course_learners(uuid, integer, integer),
  public.get_course_learners(uuid, integer, integer)
  to authenticated;
