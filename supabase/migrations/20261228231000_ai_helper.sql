-- The AI helper for creators: its daily limit, saving its plan as a course, and
-- reports about it. The helper itself is the function organize-course.

-- ------------------------------------------------------------------- limit

-- Every use costs money, so they are counted. Kept for a day only.
create table private.ai_uses (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  used_at timestamptz not null default now()
);
create index ai_uses_user_idx on private.ai_uses (user_id, used_at);
alter table private.ai_uses enable row level security;
revoke all on private.ai_uses from public, anon, authenticated;

-- Raises an error when the caller may not use the helper now. With p_count it
-- also counts a use. The function asks once before it reads YouTube, and counts
-- just before it asks the AI, so a wrong link costs nothing.
create function private.use_ai_helper(p_count boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if not private.can_create_courses() then
    raise exception 'Only creators use the helper' using errcode = '42501';
  end if;

  -- One at a time, so that parallel requests are all counted.
  perform pg_advisory_xact_lock(
    hashtextextended('use_ai_helper:' || v_user_id, 0)
  );
  if (
    select count(*) from private.ai_uses a
    where a.user_id = v_user_id and a.used_at > now() - interval '1 day'
  ) >= 10 then
    raise exception 'Too many uses' using errcode = 'CT006';
  end if;

  if p_count then
    insert into private.ai_uses (user_id) values (v_user_id);
  end if;
end;
$$;

create function public.use_ai_helper(p_count boolean)
returns void language sql set search_path = ''
as $$ select private.use_ai_helper(p_count); $$;

select cron.schedule(
  'delete-old-ai-uses', '37 3 * * *',
  $$delete from private.ai_uses where used_at < now() - interval '1 day'$$
);

-- ----------------------------------------------------------- saving a plan

-- Saves a whole course as a draft, or nothing. It runs as the caller, so the
-- policies and grants for courses, sections and lessons apply as always.
create function public.create_planned_course(p_plan jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_course_id uuid;
  v_section_id uuid;
  v_section jsonb;
  v_lesson jsonb;
begin
  insert into public.courses (title, description, language)
  values (p_plan ->> 'title', p_plan ->> 'description', p_plan ->> 'language')
  returning id into v_course_id;

  -- Triggers give sections and lessons their places, in this order.
  for v_section in
    select s.value from jsonb_array_elements(p_plan -> 'sections')
      with ordinality as s (value, place) order by s.place
  loop
    insert into public.sections (course_id, title)
    values (v_course_id, v_section ->> 'title')
    returning id into v_section_id;
    for v_lesson in
      select l.value from jsonb_array_elements(v_section -> 'lessons')
        with ordinality as l (value, place) order by l.place
    loop
      insert into public.lessons (section_id, title, youtube_video_id)
      values (v_section_id, v_lesson ->> 'title', v_lesson ->> 'video_id');
    end loop;
  end loop;
  return v_course_id;
end;
$$;

-- ----------------------------------------------------------------- reports

-- Google Play requires a way to report AI content inside the app. Such a report
-- is about a suggestion that is not a course yet, so it has no course.
alter table public.reports alter column course_id drop not null;
alter table public.reports drop constraint reports_reason_check;
alter table public.reports drop constraint reports_details_check;
alter table public.reports
  add constraint reports_reason_check check (
    reason in ('inappropriate', 'copyright', 'misleading', 'spam', 'creator',
      'other', 'ai')
  ),
  add constraint reports_ai_has_no_course
    check ((reason = 'ai') = (course_id is null)),
  -- A report about the AI carries the suggestion.
  add constraint reports_details_check check (
    char_length(details) <= case when reason = 'ai' then 10000 else 1000 end
  );

create policy "Creators report the AI helper"
on public.reports for insert to authenticated
with check (
  reporter_id = (select auth.uid())
  and reason = 'ai'
  and (select private.can_create_courses())
);

revoke all on function
  private.use_ai_helper(boolean), public.use_ai_helper(boolean),
  public.create_planned_course(jsonb)
  from public, anon, authenticated;
grant execute on function
  private.use_ai_helper(boolean), public.use_ai_helper(boolean),
  public.create_planned_course(jsonb)
  to authenticated;
