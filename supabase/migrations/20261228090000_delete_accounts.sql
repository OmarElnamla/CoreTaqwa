-- Phase 5: account deletion, clean-up of old guests, reports about creators.

-- --------------------------------------------------------- account deletion

-- Deletes the caller with everything that belongs to them: profile, progress,
-- attempts, blocks and courses. Reports stay, without the name of the author.
--
-- A registered user must have logged in during the last 5 minutes, so a phone
-- left unlocked is not enough. The app asks for the password and logs in again,
-- which Supabase protects against guessing. CT003 means: log in again.
create function private.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  if private.is_permanent_user() and not exists (
    select 1 from auth.sessions s
    where s.id::text = auth.jwt() ->> 'session_id'
      and s.user_id = v_user_id
      and s.created_at > now() - interval '5 minutes'
  ) then
    raise exception 'Log in again' using errcode = 'CT003';
  end if;

  delete from auth.users u where u.id = v_user_id;
end;
$$;

create function public.delete_my_account()
returns void language sql set search_path = ''
as $$ select private.delete_my_account(); $$;

-- --------------------------------------------------------------- old guests

-- Deletes guests that were not used for 180 days. Opening the app refreshes
-- the session, so every visit counts as use.
create function private.delete_old_guests()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted int;
begin
  delete from auth.users u
  where u.is_anonymous
    and greatest(u.created_at, u.last_sign_in_at) < now() - interval '180 days'
    and not exists (
      select 1 from auth.sessions s
      where s.user_id = u.id
        -- refreshed_at has no time zone and holds UTC.
        and greatest(s.created_at, s.refreshed_at at time zone 'utc')
          >= now() - interval '180 days'
    )
    and not exists (
      select 1 from public.lesson_progress lp
      where lp.user_id = u.id and lp.last_saved_at >= now() - interval '180 days'
    );
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

create extension if not exists pg_cron;
-- Every night. Scheduling the same name again replaces the job.
select cron.schedule(
  'delete-old-guests', '17 3 * * *', 'select private.delete_old_guests()'
);

-- ------------------------------------------------------ reports on creators

-- Google Play requires a way to report users, not only content.
alter table public.reports drop constraint reports_reason_check;
alter table public.reports add constraint reports_reason_check check (
  reason in ('inappropriate', 'copyright', 'misleading', 'spam', 'creator', 'other')
);

-- ------------------------------------------------------------------ grants

revoke all on function
  private.delete_my_account(), public.delete_my_account(),
  private.delete_old_guests()
  from public, anon, authenticated;
grant execute on function
  private.delete_my_account(), public.delete_my_account()
  to authenticated;
