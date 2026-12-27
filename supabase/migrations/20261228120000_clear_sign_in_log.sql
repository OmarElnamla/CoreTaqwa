-- Supabase writes every sign-in to auth.audit_log_entries, with the email. That
-- log has no link to the user, so deleting an account left the email behind.

create or replace function private.delete_my_account()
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

  delete from auth.audit_log_entries e
  where e.payload ->> 'actor_id' = v_user_id::text
    or e.payload -> 'traits' ->> 'user_id' = v_user_id::text;
  delete from auth.users u where u.id = v_user_id;
end;
$$;

-- Also covers accounts that an admin deletes in the Supabase dashboard.
create function private.delete_old_sign_in_log()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted int;
begin
  delete from auth.audit_log_entries e
  where e.created_at < now() - interval '30 days';
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function private.delete_old_sign_in_log()
  from public, anon, authenticated;

select cron.schedule(
  'delete-old-sign-in-log', '27 3 * * *',
  'select private.delete_old_sign_in_log()'
);
