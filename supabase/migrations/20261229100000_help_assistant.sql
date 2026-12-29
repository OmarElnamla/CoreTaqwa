-- The help assistant: its limits, and reports about its answers. The assistant
-- itself is the function answer-question. Questions and answers are not saved.

-- Kept for a day only. The user may be deleted before that, but the use still
-- counts for everyone, so new guests cannot go around the limit of the day.
create table private.help_uses (
  id bigint generated always as identity primary key,
  user_id uuid references public.profiles (id) on delete set null,
  used_at timestamptz not null default now()
);
create index help_uses_user_idx on private.help_uses (user_id, used_at);
create index help_uses_time_idx on private.help_uses (used_at);
alter table private.help_uses enable row level security;
revoke all on private.help_uses from public, anon, authenticated;

-- Counts a question of the caller, who may be a guest, or raises an error.
create function private.use_help_assistant()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if not exists (select 1 from public.profiles p where p.id = v_user_id) then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  -- One at a time, so that parallel questions are all counted.
  perform pg_advisory_xact_lock(hashtextextended('use_help_assistant', 0));
  if (
    select count(*) from private.help_uses h
    where h.user_id = v_user_id and h.used_at > now() - interval '1 day'
  ) >= 10 then
    raise exception 'Too many questions' using errcode = 'CT006';
  end if;
  if (
    select count(*) from private.help_uses h
    where h.used_at > now() - interval '1 day'
  ) >= 300 then
    raise exception 'Too many questions by everyone' using errcode = 'CT007';
  end if;
  insert into private.help_uses (user_id) values (v_user_id);
end;
$$;

create function public.use_help_assistant()
returns void language sql set search_path = ''
as $$ select private.use_help_assistant(); $$;

select cron.schedule(
  'delete-old-help-uses', '41 3 * * *',
  $$delete from private.help_uses where used_at < now() - interval '1 day'$$
);

-- One report for each question of the last day, so nobody can flood the admins.
create function private.can_report_help()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (
    select count(*) from private.help_uses h
    where h.user_id = auth.uid() and h.used_at > now() - interval '1 day'
  ) > (
    select count(*) from public.reports r
    where r.reporter_id = auth.uid() and r.reason = 'ai'
      and r.created_at > now() - interval '1 day'
  );
$$;

create policy "People report the help assistant"
on public.reports for insert to authenticated
with check (
  reporter_id = (select auth.uid())
  and reason = 'ai'
  and (select private.can_report_help())
);

revoke all on function
  private.use_help_assistant(), public.use_help_assistant(),
  private.can_report_help()
  from public, anon, authenticated;
grant execute on function
  private.use_help_assistant(), public.use_help_assistant(),
  private.can_report_help()
  to authenticated;
