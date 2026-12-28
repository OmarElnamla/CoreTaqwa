-- Phase 7: profile pictures and creator ranks.
--
-- Pictures are small and live in the database, not in Storage, so that they
-- are deleted with the account and follow the same rules as everything else.

create table public.profile_pictures (
  user_id uuid primary key default auth.uid()
    references public.profiles (id) on delete cascade,
  -- A PNG in base64, at most about 200 kB. The app makes it 256 x 256.
  picture text not null
    check (char_length(picture) <= 280000 and picture ~ '^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profile_pictures_set_updated_at
before update on public.profile_pictures
for each row execute function private.set_updated_at();

alter table public.profile_pictures enable row level security;
revoke all on public.profile_pictures from anon, authenticated;
grant select, delete, insert (picture), update (picture)
  on public.profile_pictures to authenticated;

-- Others get a picture only through get_creator_card.
create policy "Read own picture"
on public.profile_pictures for select to authenticated
using (user_id = (select auth.uid()));
create policy "Registered users add their own picture"
on public.profile_pictures for insert to authenticated
with check (user_id = (select auth.uid()) and (select private.is_permanent_user()));
create policy "Registered users change their own picture"
on public.profile_pictures for update to authenticated
using (user_id = (select auth.uid()) and (select private.is_permanent_user()))
with check (user_id = (select auth.uid()));
create policy "Delete own picture"
on public.profile_pictures for delete to authenticated
using (user_id = (select auth.uid()));

-- What learners see about the creator of an open course: the picture, and how
-- many different registered people started a course. The app turns the number
-- into a rank. Guests are not counted, because anyone can make many.
create function private.get_creator_card(p_user_id uuid)
returns table (picture text, learner_count int)
language sql
stable
security definer
set search_path = ''
as $$
  select
    (select pp.picture from public.profile_pictures pp where pp.user_id = p_user_id),
    (select count(distinct lp.user_id)::int
     from public.courses c
     join public.sections s on s.course_id = c.id
     join public.lessons l on l.section_id = s.id
     join public.lesson_progress lp on lp.lesson_id = l.id
     join auth.users u on u.id = lp.user_id
     where c.creator_id = p_user_id
       and lp.user_id <> p_user_id
       and not u.is_anonymous)
  where (select auth.uid()) is not null and (
    p_user_id = (select auth.uid())
    or (select private.is_admin())
    or exists (
      select 1 from public.courses c
      where c.creator_id = p_user_id
        and c.status = 'published'
        and (c.closes_at is null or c.closes_at > now())
    )
  );
$$;

create function private.remove_profile_picture(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  delete from public.profile_pictures pp where pp.user_id = p_user_id;
end;
$$;

create function public.get_creator_card(p_user_id uuid)
returns table (picture text, learner_count int)
language sql stable set search_path = ''
as $$ select * from private.get_creator_card(p_user_id); $$;

create function public.remove_profile_picture(p_user_id uuid)
returns void language sql set search_path = ''
as $$ select private.remove_profile_picture(p_user_id); $$;

revoke all on function
  private.get_creator_card(uuid), public.get_creator_card(uuid),
  private.remove_profile_picture(uuid), public.remove_profile_picture(uuid)
  from public, anon, authenticated;
grant execute on function
  private.get_creator_card(uuid), public.get_creator_card(uuid),
  private.remove_profile_picture(uuid), public.remove_profile_picture(uuid)
  to authenticated;
