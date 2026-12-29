-- Phase 12: public profiles with a bio (FR-67) and feedback about the app
-- (FR-68).

-- ----------------------------------------------------------------- profiles
-- The email itself stays in auth.users. Here is only the user's choice.
alter table public.profiles
  add column bio text not null default '' check (char_length(bio) <= 300),
  add column link text check (
    char_length(link) <= 200 and link ~ '^https://[^\s/?#@]+\.[^\s/?#@]+([/?#]\S*)?$'),
  add column shows_email boolean not null default false;
grant update (bio, link, shows_email) on public.profiles to authenticated;

-- What everyone may see about a person with a nickname.
create function private.get_profile(p_user_id uuid)
returns table (nickname text, bio text, link text, email text, picture text,
  learner_count int, is_creator boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select p.nickname, p.bio, p.link,
    case when p.shows_email and u.email_confirmed_at is not null then u.email::text end,
    (select pp.picture from public.profile_pictures pp where pp.user_id = p.id),
    (select count(distinct lp.user_id)::int
     from public.courses c
     join public.sections s on s.course_id = c.id
     join public.lessons l on l.section_id = s.id
     join public.lesson_progress lp on lp.lesson_id = l.id
     join auth.users v on v.id = lp.user_id
     where c.creator_id = p.id and lp.user_id <> p.id and not v.is_anonymous),
    exists (
      select 1 from public.courses c
      where c.creator_id = p.id and c.status = 'published'
        and (c.closes_at is null or c.closes_at > now()))
  from public.profiles p
  join auth.users u on u.id = p.id
  where p.id = p_user_id and p.nickname is not null
    and (select auth.uid()) is not null;
$$;
create function public.get_profile(p_user_id uuid)
returns table (nickname text, bio text, link text, email text, picture text,
  learner_count int, is_creator boolean)
language sql stable set search_path = ''
as $$ select * from private.get_profile(p_user_id); $$;

-- ------------------------------------------------------ reports of profiles
alter table public.reports
  add column profile_user_id uuid references public.profiles (id) on delete cascade,
  drop constraint reports_reason_check,
  add constraint reports_reason_check check (reason in (
    'inappropriate', 'copyright', 'misleading', 'spam', 'creator', 'other',
    'ai', 'review', 'profile')),
  drop constraint reports_ai_has_no_course,
  add constraint reports_course_only_if_about_one
    check ((reason in ('ai', 'profile')) = (course_id is null)),
  add constraint reports_profile_has_person
    check ((reason = 'profile') = (profile_user_id is not null));
create unique index reports_one_open_profile_idx
  on public.reports (profile_user_id, reporter_id)
  where status = 'open' and reason = 'profile';

create function private.report_profile(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.profiles;
begin
  select * into v_profile from public.profiles p
  where p.id = p_user_id and p.nickname is not null;
  if auth.uid() is null or v_profile.id is null or p_user_id = auth.uid() then
    raise exception 'Cannot report this profile' using errcode = '42501';
  end if;
  insert into public.reports (reporter_id, reason, details, profile_user_id)
  values (auth.uid(), 'profile',
    concat_ws(E'\n', v_profile.nickname, nullif(v_profile.bio, ''), v_profile.link),
    p_user_id)
  on conflict do nothing;
end;
$$;
create function public.report_profile(p_user_id uuid)
returns void language sql set search_path = ''
as $$ select private.report_profile(p_user_id); $$;

-- Removes what the person wrote and their picture. The account stays.
create function private.clear_profile(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  update public.profiles p set bio = '', link = null, shows_email = false
  where p.id = p_user_id;
  delete from public.profile_pictures pp where pp.user_id = p_user_id;
  update public.reports r set status = 'resolved', resolved_at = now()
  where r.profile_user_id = p_user_id and r.status = 'open';
end;
$$;
create function public.clear_profile(p_user_id uuid)
returns void language sql set search_path = ''
as $$ select private.clear_profile(p_user_id); $$;

-- ----------------------------------------------------------------- feedback
create table public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles (id) on delete set null,
  kind text not null check (kind in ('problem', 'idea', 'other')),
  body text not null check (char_length(btrim(body)) between 1 and 1000),
  created_at timestamptz not null default now(),
  done_at timestamptz
);
create index app_feedback_open_idx on public.app_feedback (created_at) where done_at is null;
create index app_feedback_user_idx on public.app_feedback (user_id, created_at);
alter table public.app_feedback enable row level security;
revoke all on public.app_feedback from public, anon, authenticated;
grant select on public.app_feedback to authenticated;
create policy "Admins read feedback"
on public.app_feedback for select to authenticated
using ((select private.is_admin()));

-- At most 5 a day from one person, and 200 from everyone, because guests are
-- easy to make.
create function private.send_feedback(p_kind text, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('send_feedback', 0));
  if (select count(*) from public.app_feedback f
      where f.user_id = auth.uid() and f.created_at > now() - interval '1 day') >= 5
    or (select count(*) from public.app_feedback f
      where f.created_at > now() - interval '1 day') >= 200
  then
    raise exception 'Too much feedback' using errcode = 'CT006';
  end if;
  insert into public.app_feedback (user_id, kind, body)
  values (auth.uid(), p_kind, btrim(p_body));
end;
$$;
create function public.send_feedback(p_kind text, p_body text)
returns void language sql set search_path = ''
as $$ select private.send_feedback(p_kind, p_body); $$;

create function private.finish_feedback(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin();
  update public.app_feedback f set done_at = now()
  where f.id = p_id and f.done_at is null;
end;
$$;
create function public.finish_feedback(p_id uuid)
returns void language sql set search_path = ''
as $$ select private.finish_feedback(p_id); $$;

revoke all on function private.get_profile(uuid), public.get_profile(uuid),
  private.report_profile(uuid), public.report_profile(uuid),
  private.clear_profile(uuid), public.clear_profile(uuid),
  private.send_feedback(text, text), public.send_feedback(text, text),
  private.finish_feedback(uuid), public.finish_feedback(uuid)
  from public, anon, authenticated;
grant execute on function private.get_profile(uuid), public.get_profile(uuid),
  private.report_profile(uuid), public.report_profile(uuid),
  private.clear_profile(uuid), public.clear_profile(uuid),
  private.send_feedback(text, text), public.send_feedback(text, text),
  private.finish_feedback(uuid), public.finish_feedback(uuid)
  to authenticated;
