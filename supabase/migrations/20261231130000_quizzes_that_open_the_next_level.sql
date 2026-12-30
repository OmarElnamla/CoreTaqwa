-- FR-76: a creator can make a quiz a condition for going on. Everything after it
-- in the course stays hidden until the learner passes it.

alter table public.lessons
  add column unlocks_next boolean not null default false;

grant select (unlocks_next), insert (unlocks_next), update (unlocks_next)
  on public.lessons to authenticated;

-- Whether the user got as far as this place in a course. Without a lesson
-- position it is about the section itself. A quiz without questions stops
-- nobody. Whoever already started something here or later may go on, when the
-- creator adds the condition afterwards.
create function private.is_reached(
  p_course_id uuid, p_section_position integer, p_lesson_position integer
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
      select 1 from public.lessons g
      join public.sections gs on gs.id = g.section_id
      where gs.course_id = p_course_id and g.unlocks_next
        and (gs.position < p_section_position
          or (gs.position = p_section_position and g.position < p_lesson_position))
        and exists (select 1 from public.questions q where q.lesson_id = g.id)
        and not exists (
          select 1 from public.quiz_attempts a
          where a.lesson_id = g.id and a.user_id = (select auth.uid()) and a.passed
        )
    )
    or exists (
      select 1 from public.lesson_progress lp
      join public.lessons l on l.id = lp.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and lp.user_id = (select auth.uid())
        and (s.position > p_section_position
          or (s.position = p_section_position
            and l.position >= coalesce(p_lesson_position, 0)))
    )
    or exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.creator_id = (select auth.uid())
    )
    or private.is_admin();
$$;
revoke all on function private.is_reached(uuid, integer, integer)
  from public, anon, authenticated;
grant execute on function private.is_reached(uuid, integer, integer)
  to authenticated;

-- Questions, choices and files follow the lessons.
alter policy "Read sections of readable courses" on public.sections
  using (
    exists (select 1 from public.courses c where c.id = sections.course_id)
    and private.is_reached(course_id, position, null)
  );

do $$
declare
  v_name text;
begin
  select policyname into strict v_name from pg_policies
  where schemaname = 'public' and tablename = 'lessons' and cmd = 'SELECT';
  execute format($policy$
    alter policy %I on public.lessons using (
      exists (
        select 1 from public.sections s
        join public.courses c on c.id = s.course_id
        where s.id = lessons.section_id and (
          c.creator_id = (select auth.uid())
          or (select private.is_admin())
          or ((c.opens_at is null or c.opens_at <= now())
            and private.has_entered(c.id)
            and private.is_reached(c.id, s.position, lessons.position))
        )
      )
    )$policy$, v_name);
end;
$$;

-- Progress and answers are refused as well.
create or replace function private.is_published_lesson(p_lesson_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.lessons l
    join public.sections s on s.id = l.section_id
    join public.courses c on c.id = s.course_id
    where l.id = p_lesson_id
      and c.status = 'published'
      and (c.opens_at is null or c.opens_at <= now())
      and (c.closes_at is null or c.closes_at > now())
      and private.has_entered(c.id)
      and private.is_reached(c.id, s.position, l.position)
  );
$$;

-- How much is still hidden, without saying what.
create function private.hidden_items(p_course_id uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from public.lessons l
  join public.sections s on s.id = l.section_id
  join public.courses c on c.id = s.course_id
  where c.id = p_course_id and c.status = 'published'
    and not private.is_reached(c.id, s.position, l.position);
$$;
create function public.hidden_items(p_course public.courses)
returns integer
language sql
stable
set search_path = ''
as $$ select private.hidden_items(p_course.id); $$;
revoke all on function private.hidden_items(uuid),
  public.hidden_items(public.courses) from public, anon, authenticated;
grant execute on function private.hidden_items(uuid),
  public.hidden_items(public.courses) to authenticated;

-- As before, and a condition needs a quiz.
CREATE OR REPLACE FUNCTION private.submit_course(p_course_id uuid)
 RETURNS text[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_problems text[];
begin
  -- Locks the course against edits until this is done.
  perform 1 from public.courses c
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status in ('draft', 'rejected')
  for update;
  if not found or not private.can_create_courses() then
    raise exception 'Course cannot be submitted' using errcode = '42501';
  end if;

  v_problems := array_remove(array[
    case when not exists (
      select 1 from public.sections s where s.course_id = p_course_id
    ) then 'no_sections' end,
    case when exists (
      select 1 from public.sections s
      where s.course_id = p_course_id and not exists (
        select 1 from public.lessons l where l.section_id = s.id)
    ) then 'empty_section' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.youtube_video_id is null
        and not l.is_book and not l.is_media
        and not exists (
          select 1 from public.questions q where q.lesson_id = l.id)
    ) then 'empty_quiz' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_book and not exists (
        select 1 from public.lesson_files f
        where f.lesson_id = l.id and f.kind = 'book')
    ) then 'empty_book' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_media and not exists (
        select 1 from public.lesson_files f where f.lesson_id = l.id)
    ) then 'empty_lesson' end,
    case when exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and q.type <> 'typed' and not exists (
        select 1 from public.answer_keys k where k.question_id = q.id)
    ) then 'missing_answer' end,
    case when exists (
      select 1 from public.certificate_designs d
      where d.course_id = p_course_id and d.is_current
    ) and not exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id
    ) then 'certificate_without_quiz' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.unlocks_next and not exists (
        select 1 from public.questions q where q.lesson_id = l.id)
    ) then 'gate_without_quiz' end,
    case when exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.chosen_close_at <= now()
    ) then 'closing_passed' end
  ], null);

  if v_problems = '{}' then
    -- clock_timestamp: every submission gets its own time, see review_course.
    update public.courses
    set status = 'pending_review', submitted_at = clock_timestamp(),
      rejection_reason = null
    where id = p_course_id;
    -- Nobody reviews the course of a trusted creator, so there is no review
    -- date.
    if private.is_trusted() then
      perform private.publish_course(p_course_id);
    end if;
  end if;
  return v_problems;
end;
$function$
;

