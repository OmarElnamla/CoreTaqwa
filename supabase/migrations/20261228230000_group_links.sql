-- One WhatsApp or Telegram group per course.

-- In its own table, because the link is hidden from guests: a policy can hide a
-- row, but not one column of a course they may read.
create table public.course_groups (
  course_id uuid primary key references public.courses (id) on delete cascade,
  -- The app cleans the link. Anything else, such as a link to another website
  -- or one with extra parameters, is refused.
  link text not null check (
    link ~ '^https://chat\.whatsapp\.com/[A-Za-z0-9_-]{10,64}$'
    or link ~ '^https://whatsapp\.com/channel/[A-Za-z0-9_-]{10,64}$'
    or (
      link ~ '^https://t\.me/(\+|joinchat/)[A-Za-z0-9_-]{10,64}$'
      -- This form is the phone number of a person.
      and link !~ '^https://t\.me/\+[0-9]+$'
    )
    or link ~ '^https://t\.me/[A-Za-z][A-Za-z0-9_]{3,31}$'
  )
);

alter table public.course_groups enable row level security;
revoke all on public.course_groups from anon, authenticated;
grant select, delete, insert (course_id, link), update (course_id, link)
  on public.course_groups to authenticated;

-- The courses that the caller can read are limited by their own policy, which
-- leaves out closed courses and blocked creators.
create policy "Registered users read groups of published courses"
on public.course_groups for select to authenticated
using (exists (
  select 1 from public.courses c
  where c.id = course_id
    and (
      c.creator_id = (select auth.uid())
      or (select private.is_admin())
      or (c.status = 'published' and (select private.is_permanent_user()))
    )
));

create policy "Add a group to own editable courses"
on public.course_groups for insert to authenticated
with check (private.can_edit_course(course_id));

create policy "Change the group of own editable courses"
on public.course_groups for update to authenticated
using (private.can_edit_course(course_id))
with check (private.can_edit_course(course_id));

create policy "Remove the group of own editable courses"
on public.course_groups for delete to authenticated
using (private.can_edit_course(course_id));

-- Guests see that there is a group, but not its link.
create function private.has_group(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.course_groups g where g.course_id = p_course_id
  );
$$;

-- A computed column for the course page.
create function public.has_group(p_course public.courses)
returns boolean
language sql stable set search_path = ''
as $$ select private.has_group(p_course.id); $$;

revoke all on function
  private.has_group(uuid), public.has_group(public.courses)
  from public, anon, authenticated;
grant execute on function
  private.has_group(uuid), public.has_group(public.courses)
  to authenticated;
