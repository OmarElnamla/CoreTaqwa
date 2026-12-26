-- Phase 1: profiles, nickname rules, admin flag.
-- Design: docs/database.md and docs/security.md.

-- Nothing new is reachable by app users until a migration grants it.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke execute on functions from anon, authenticated;
alter default privileges revoke execute on functions from public;

-- Not exposed through the API. Holds the admin list and privileged functions.
create schema private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- ---------------------------------------------------------------- profiles

-- Normalized copy of a nickname, used only to detect lookalikes:
-- ignores letter case, alef/yeh/teh marbuta variants and Arabic digits.
create function private.nickname_key(nickname text)
returns text
language sql
immutable
strict
set search_path = ''
as $$
  select translate(
    lower(normalize(nickname, NFKC)),
    'أإآىة٠١٢٣٤٥٦٧٨٩',
    'اااىه0123456789'
  );
$$;

-- Every column here can be read by other users. Never add private data.
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nickname text,
  nickname_key text generated always as (private.nickname_key(nickname)) stored,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint profiles_nickname_format check (
    -- English letters, Arabic letters, digits (both kinds) and underscore.
    nickname ~ U&'^[A-Za-z0-9_\0621-\063A\0641-\064A\0660-\0669]{3,20}$'
  ),
  constraint profiles_nickname_reserved check (
    nickname_key not in (
      'admin', 'administrator', 'moderator', 'mod', 'support', 'system',
      'official', 'coretaqwa', 'core_taqwa',
      'ادمن', 'الادمن', 'مشرف', 'المشرف', 'مدير', 'المدير', 'الاداره',
      'اداره', 'دعم', 'الدعم', 'النظام'
    )
  ),
  constraint profiles_nickname_unique unique (nickname_key)
);

comment on table public.profiles is
  'Public profile. Readable by other users: never store an email or private data here.';

create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function private.set_updated_at();

-- Every auth user, guest or registered, gets a profile. The email is not copied.
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute function private.handle_new_user();

-- ------------------------------------------------------------------ admins

-- Rows are added only by the project owner in the SQL editor.
create table private.admins (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now()
);

-- -------------------------------------------------------- permission helpers

-- Supabase guests also have the `authenticated` role, so creator permissions
-- must call this. It reads the live value, not the login token.
create function private.is_permanent_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from auth.users
    where id = (select auth.uid()) and is_anonymous is false
  );
$$;

create function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_permanent_user() and exists (
    select 1 from private.admins where user_id = (select auth.uid())
  );
$$;

-- Lets the app decide which screens to show. It is not a protection by itself.
create function public.am_i_admin()
returns boolean
language sql
stable
set search_path = ''
as $$
  select private.is_admin();
$$;

-- ----------------------------------------------------------- grants and RLS

revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.is_permanent_user() to authenticated;
grant execute on function private.is_admin() to authenticated;
-- Needed because the generated column runs as the user who edits the nickname.
grant execute on function private.nickname_key(text) to authenticated;

revoke all on function public.am_i_admin() from public, anon;
grant execute on function public.am_i_admin() to authenticated;

alter table private.admins enable row level security;
revoke all on private.admins from public, anon, authenticated;

alter table public.profiles enable row level security;
revoke all on public.profiles from public, anon, authenticated;
grant select on public.profiles to authenticated;
grant update (nickname) on public.profiles to authenticated;

create policy "Read own profile, named profiles, or all as admin"
on public.profiles for select
to authenticated
using (
  id = (select auth.uid())
  or nickname is not null
  or (select private.is_admin())
);

create policy "Registered users edit their own nickname"
on public.profiles for update
to authenticated
using (id = (select auth.uid()) and (select private.is_permanent_user()))
with check (id = (select auth.uid()) and nickname is not null);
