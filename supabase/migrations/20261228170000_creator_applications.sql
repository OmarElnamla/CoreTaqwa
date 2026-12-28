-- Phase 6: people apply before they can create courses, and an admin decides.

create type public.application_status as enum ('pending', 'approved', 'rejected');

-- One application per user. It holds a real name, so only the applicant and
-- admins can read it. It is deleted with the account.
create table public.creator_applications (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 3 and 100),
  subject text not null check (char_length(btrim(subject)) between 10 and 500),
  motivation text not null check (char_length(btrim(motivation)) between 10 and 1000),
  -- A channel or website that shows who the person is. Optional.
  link text check (char_length(link) <= 300 and link ~ '^https?://[^[:space:]]+$'),
  status public.application_status not null default 'pending',
  rejection_reason text check (char_length(rejection_reason) <= 1000),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,

  constraint creator_applications_rejection_has_reason
    check (status <> 'rejected' or btrim(coalesce(rejection_reason, '')) <> '')
);

create index creator_applications_queue_idx
  on public.creator_applications (submitted_at) where status = 'pending';

alter table public.creator_applications enable row level security;
revoke all on public.creator_applications from public, anon, authenticated;
-- Written only by the functions below.
grant select on public.creator_applications to authenticated;

create policy "Read own application, or all as admin"
on public.creator_applications for select
to authenticated
using (user_id = (select auth.uid()) or (select private.is_admin()));

-- ------------------------------------------------------------- permission

-- A creator is a registered user with a nickname whose application was
-- approved. Admins need no application, because they would approve their own.
-- The insert policy on courses and submit_course both use this.
create or replace function private.can_create_courses()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_permanent_user()
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and nickname is not null
    )
    and (
      private.is_admin()
      or exists (
        select 1 from public.creator_applications a
        where a.user_id = (select auth.uid()) and a.status = 'approved'
      )
    );
$$;

-- ------------------------------------------------------------- functions

-- Sends an application, or a new one after a refusal.
create function private.apply_as_creator(
  p_full_name text,
  p_subject text,
  p_motivation text,
  p_link text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_permanent_user() or not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.nickname is not null
  ) then
    raise exception 'An account with a nickname is needed' using errcode = '42501';
  end if;

  insert into public.creator_applications as a
    (user_id, full_name, subject, motivation, link, submitted_at)
  values (
    auth.uid(), btrim(p_full_name), btrim(p_subject), btrim(p_motivation),
    nullif(btrim(coalesce(p_link, '')), ''), clock_timestamp()
  )
  on conflict (user_id) do update
  set full_name = excluded.full_name,
    subject = excluded.subject,
    motivation = excluded.motivation,
    link = excluded.link,
    status = 'pending',
    rejection_reason = null,
    submitted_at = excluded.submitted_at,
    reviewed_at = null
  -- A waiting or approved application cannot be changed.
  where a.status = 'rejected';
  if not found then
    raise exception 'Already applied' using errcode = '42501';
  end if;
end;
$$;

-- p_submitted_at is the application the admin read. If it was handled or sent
-- again since then, this raises CT001, as review_course does.
create function private.review_application(
  p_user_id uuid,
  p_approve boolean,
  p_reason text,
  p_submitted_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  if p_approve is null
    or (not p_approve and btrim(coalesce(p_reason, '')) = '')
  then
    raise exception 'A refusal needs a reason' using errcode = '22023';
  end if;

  update public.creator_applications a
  set status = case when p_approve
      then 'approved' else 'rejected' end::public.application_status,
    rejection_reason = case when p_approve then null else btrim(p_reason) end,
    reviewed_at = now()
  where a.user_id = p_user_id
    and a.status = 'pending'
    and a.submitted_at = p_submitted_at;
  if not found then
    raise exception 'The application changed' using errcode = 'CT001';
  end if;
end;
$$;

create function public.apply_as_creator(
  p_full_name text,
  p_subject text,
  p_motivation text,
  p_link text
)
returns void language sql set search_path = ''
as $$
  select private.apply_as_creator(p_full_name, p_subject, p_motivation, p_link);
$$;

create function public.review_application(
  p_user_id uuid,
  p_approve boolean,
  p_reason text,
  p_submitted_at timestamptz
)
returns void language sql set search_path = ''
as $$
  select private.review_application(p_user_id, p_approve, p_reason, p_submitted_at);
$$;

revoke all on function
  private.apply_as_creator(text, text, text, text),
  public.apply_as_creator(text, text, text, text),
  private.review_application(uuid, boolean, text, timestamptz),
  public.review_application(uuid, boolean, text, timestamptz)
  from public, anon, authenticated;
grant execute on function
  private.apply_as_creator(text, text, text, text),
  public.apply_as_creator(text, text, text, text),
  private.review_application(uuid, boolean, text, timestamptz),
  public.review_application(uuid, boolean, text, timestamptz)
  to authenticated;
