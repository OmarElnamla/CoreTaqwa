-- People who started a course before its creator added an entrance exam keep
-- their lessons. Only new learners take the exam.
create or replace function private.has_entered(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (select 1 from public.entrance_questions q where q.course_id = p_course_id)
    or exists (
      select 1 from public.entrance_passes p
      where p.course_id = p_course_id and p.user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.lesson_progress lp
      join public.lessons l on l.id = lp.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and lp.user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.creator_id = (select auth.uid())
    )
    or private.is_admin();
$$;

-- So that the app knows, without reading progress of the whole course.
create function private.has_entered_course(p_course_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select private.has_entered(p_course_id); $$;
create function public.has_entered_course(p_course_id uuid)
returns boolean language sql stable set search_path = ''
as $$ select private.has_entered_course(p_course_id); $$;
revoke all on function private.has_entered_course(uuid), public.has_entered_course(uuid)
  from public, anon, authenticated;
grant execute on function private.has_entered_course(uuid), public.has_entered_course(uuid)
  to authenticated;
