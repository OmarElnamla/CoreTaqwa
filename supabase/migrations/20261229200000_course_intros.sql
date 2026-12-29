-- Phase 11: an intro page for a course (FR-65).

create function private.are_short_lines(p_lines text[], p_max integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(bool_and(
    line is not null and char_length(btrim(line)) between 1 and p_max), true)
  from unnest(p_lines) line;
$$;

create table public.course_intros (
  course_id uuid primary key references public.courses (id) on delete cascade,
  color text not null default 'teal'
    check (color in ('teal', 'blue', 'plum', 'clay', 'olive', 'slate')),
  tagline text not null default '' check (char_length(tagline) <= 120),
  audience text not null default '' check (char_length(audience) <= 300),
  outcomes text[] not null default '{}'
    check (cardinality(outcomes) <= 6 and private.are_short_lines(outcomes, 120)),
  cover_path text unique check (
    cover_path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.png$'
    and split_part(cover_path, '/', 1) = course_id::text
  )
);
alter table public.course_intros enable row level security;
revoke all on public.course_intros from public, anon, authenticated;
grant select, insert, delete on public.course_intros to authenticated;
grant update (color, tagline, audience, outcomes, cover_path)
  on public.course_intros to authenticated;

create policy "Read intros of readable courses"
on public.course_intros for select to authenticated
using (exists (select 1 from public.courses c where c.id = course_id));
create policy "Add an intro to own editable courses"
on public.course_intros for insert to authenticated
with check (private.can_edit_course(course_id));
create policy "Edit the intro of own editable courses"
on public.course_intros for update to authenticated
using (private.can_edit_course(course_id))
with check (private.can_edit_course(course_id));
create policy "Remove the intro of own editable courses"
on public.course_intros for delete to authenticated
using (private.can_edit_course(course_id));

create policy "Read covers of readable courses"
on storage.objects for select to authenticated
using (
  bucket_id = 'course-files'
  and exists (select 1 from public.course_intros i where i.cover_path = name)
);

create or replace function public.unused_course_files()
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select o.name from storage.objects o
  where o.bucket_id = 'course-files'
    and o.created_at < now() - interval '1 day'
    and not exists (select 1 from public.lesson_files f where f.path = o.name)
    and not exists (
      select 1 from public.course_intros i where i.cover_path = o.name)
  limit 500;
$$;

revoke all on function private.are_short_lines(text[], integer)
  from public, anon, authenticated;
grant execute on function private.are_short_lines(text[], integer)
  to authenticated;
