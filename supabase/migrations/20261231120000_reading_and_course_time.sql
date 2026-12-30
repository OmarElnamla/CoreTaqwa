-- FR-73: a book says about how long it takes to read, as its creator thinks.
-- FR-74: a course planned with the AI helper brings its time along.

alter table public.lessons
  add column read_minutes_from smallint,
  add column read_minutes_to smallint,
  add constraint lessons_read_minutes_check check (
    (read_minutes_from is null and read_minutes_to is null)
    or (is_book
      and read_minutes_from is not null and read_minutes_to is not null
      and read_minutes_from >= 1
      and read_minutes_to between read_minutes_from and 6000)
  );

-- Learners can read the table already. Owners of a draft write these.
grant insert (read_minutes_from, read_minutes_to),
  update (read_minutes_from, read_minutes_to)
  on public.lessons to authenticated;

create or replace function public.create_planned_course(p_plan jsonb)
returns uuid
language plpgsql
set search_path = ''
as $$
declare
  v_course_id uuid;
  v_section_id uuid;
  v_lesson_id uuid;
  v_section jsonb;
  v_lesson jsonb;
begin
  -- The time is what the creator saw and accepted. Older apps send none.
  insert into public.courses (title, description, language, estimated_minutes)
  values (p_plan ->> 'title', p_plan ->> 'description', p_plan ->> 'language',
    (p_plan ->> 'minutes')::integer)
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
      values (v_section_id, v_lesson ->> 'title', v_lesson ->> 'video_id')
      returning id into v_lesson_id;
      if v_lesson ? 'quiz' then
        perform public.save_quiz(v_lesson_id, v_lesson -> 'quiz');
      end if;
    end loop;
  end loop;
  return v_course_id;
end;
$$;
