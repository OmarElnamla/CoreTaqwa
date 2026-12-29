-- Phase 11: the AI helper also drafts quizzes (FR-61).

create table private.quiz_writer_uses (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  used_at timestamptz not null default now()
);
create index quiz_writer_uses_user_idx
  on private.quiz_writer_uses (user_id, used_at);
alter table private.quiz_writer_uses enable row level security;
revoke all on private.quiz_writer_uses from public, anon, authenticated;

-- Counts one request to the quiz writer, or raises an error. One request is for
-- up to 4 videos or for one text, so a course of 50 videos needs 13. The free plan of
-- the AI allows 100 requests a day for everyone together.
create function private.use_quiz_writer()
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
    hashtextextended('use_quiz_writer:' || v_user_id, 0)
  );
  if (
    select count(*) from private.quiz_writer_uses u
    where u.user_id = v_user_id and u.used_at > now() - interval '1 day'
  ) >= 20 then
    raise exception 'Too many uses' using errcode = 'CT006';
  end if;
  insert into private.quiz_writer_uses (user_id) values (v_user_id);
end;
$$;

create function public.use_quiz_writer()
returns void language sql set search_path = ''
as $$ select private.use_quiz_writer(); $$;

select cron.schedule(
  'delete-old-quiz-writer-uses', '39 3 * * *',
  $$delete from private.quiz_writer_uses where used_at < now() - interval '1 day'$$
);

-- The same as before, and a lesson may bring its quiz.
create or replace function public.create_planned_course(p_plan jsonb)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_course_id uuid;
  v_section_id uuid;
  v_lesson_id uuid;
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

revoke all on function private.use_quiz_writer(), public.use_quiz_writer()
  from public, anon, authenticated;
grant execute on function private.use_quiz_writer(), public.use_quiz_writer()
  to authenticated;
