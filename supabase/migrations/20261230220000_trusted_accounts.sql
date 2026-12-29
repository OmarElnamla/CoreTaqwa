-- Trusted accounts publish without a review, and admins and trusted accounts get
-- a badge next to their name (FR-70, FR-71).

create table private.trusted_creators (
  user_id uuid primary key references auth.users (id) on delete cascade,
  trusted_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);
create index trusted_creators_trusted_by on private.trusted_creators (trusted_by);
alter table private.trusted_creators enable row level security;
revoke all on private.trusted_creators from public, anon, authenticated, service_role;

create function private.is_trusted() returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_permanent_user() and exists (
    select 1 from private.trusted_creators t where t.user_id = (select auth.uid())
  );
$$;

-- What everyone may know about an account: 'admin', 'trusted' or null.
create function private.account_badge(p_user_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case
    when exists (select 1 from private.admins a where a.user_id = p_user_id) then 'admin'
    when exists (select 1 from private.trusted_creators t where t.user_id = p_user_id) then 'trusted'
  end;
$$;

create function private.course_badge(p_course_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select private.account_badge(c.creator_id) from public.courses c where c.id = p_course_id;
$$;

-- Extra columns for the API, next to the name of a person.
create function public.creator_badge(p_card public.course_cards) returns text
language sql stable set search_path = '' as $$ select private.course_badge(p_card.id); $$;
create function public.author_badge(p_review public.course_reviews) returns text
language sql stable set search_path = '' as $$ select private.account_badge(p_review.user_id); $$;

CREATE OR REPLACE FUNCTION private.can_create_courses()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.is_permanent_user()
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and nickname is not null
    )
    and (
      private.is_admin()
      or private.is_trusted()
      or exists (
        select 1 from public.creator_applications a
        where a.user_id = (select auth.uid()) and a.status = 'approved'
      )
    );
$function$;

-- Makes a submitted course public. Only for submit_course and review_course.
create function private.publish_course(p_course_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.courses c
  set status = 'published',
    -- A course published again keeps its place on Home.
    published_at = coalesce(c.published_at, now()),
    -- The days start when the course opens. Null days give a null date: the
    -- course never closes.
    closes_at = coalesce(c.chosen_close_at,
      greatest(now(), c.opens_at) + make_interval(days => c.open_days))
  where c.id = p_course_id and c.status = 'pending_review';

  -- The creator may have removed a quiz that watched lessons waited for.
  update public.lesson_progress lp
  set completed_at = now()
  from public.lessons l
  join public.sections s on s.id = l.section_id
  where l.id = lp.lesson_id
    and s.course_id = p_course_id
    and lp.watched_at is not null
    and lp.completed_at is null
    and not exists (select 1 from public.questions q where q.lesson_id = l.id);
end;
$$;

CREATE OR REPLACE FUNCTION private.submit_course(p_course_id uuid)
 RETURNS text[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_problems text[];
begin
  -- Locks the course against edits until this is done.
  perform 1 from public.courses c
  where c.id = p_course_id
    and c.creator_id = auth.uid()
    and c.status in ('draft', 'rejected')
  for update;
  if not found or not private.can_create_courses() then
    raise exception 'Course cannot be submitted' using errcode = '42501';
  end if;

  v_problems := array_remove(array[
    case when not exists (
      select 1 from public.sections s where s.course_id = p_course_id
    ) then 'no_sections' end,
    case when exists (
      select 1 from public.sections s
      where s.course_id = p_course_id and not exists (
        select 1 from public.lessons l where l.section_id = s.id)
    ) then 'empty_section' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.youtube_video_id is null
        and not l.is_book and not l.is_media
        and not exists (
          select 1 from public.questions q where q.lesson_id = l.id)
    ) then 'empty_quiz' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_book and not exists (
        select 1 from public.lesson_files f
        where f.lesson_id = l.id and f.kind = 'book')
    ) then 'empty_book' end,
    case when exists (
      select 1 from public.lessons l
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and l.is_media and not exists (
        select 1 from public.lesson_files f where f.lesson_id = l.id)
    ) then 'empty_lesson' end,
    case when exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and q.type <> 'typed' and not exists (
        select 1 from public.answer_keys k where k.question_id = q.id)
    ) then 'missing_answer' end,
    case when exists (
      select 1 from public.certificate_designs d
      where d.course_id = p_course_id and d.is_current
    ) and not exists (
      select 1 from public.questions q
      join public.lessons l on l.id = q.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id
    ) then 'certificate_without_quiz' end,
    case when exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.chosen_close_at <= now()
    ) then 'closing_passed' end
  ], null);

  if v_problems = '{}' then
    -- clock_timestamp: every submission gets its own time, see review_course.
    update public.courses
    set status = 'pending_review', submitted_at = clock_timestamp(),
      rejection_reason = null
    where id = p_course_id;
    -- Nobody reviews the course of a trusted creator, so there is no review
    -- date.
    if private.is_trusted() then
      perform private.publish_course(p_course_id);
    end if;
  end if;
  return v_problems;
end;
$function$;

CREATE OR REPLACE FUNCTION private.review_course(p_course_id uuid, p_approve boolean, p_reason text, p_submitted_at timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.require_admin();
  if p_approve is null
    or (not p_approve and btrim(coalesce(p_reason, '')) = '')
  then
    raise exception 'A rejection needs a reason' using errcode = '22023';
  end if;

  if p_approve and exists (
    select 1 from public.courses c
    where c.id = p_course_id and c.status = 'pending_review'
      and c.submitted_at = p_submitted_at and c.chosen_close_at <= now()
  ) then
    raise exception 'The closing time has passed' using errcode = 'CT005';
  end if;

  update public.courses c
  set status = case when p_approve
      then c.status else 'rejected'::public.course_status end,
    rejection_reason = case when p_approve then null else btrim(p_reason) end,
    reviewed_at = now()
  where c.id = p_course_id
    and c.status = 'pending_review'
    and c.submitted_at = p_submitted_at;
  if not found then
    raise exception 'The course changed' using errcode = 'CT001';
  end if;

  if p_approve then
    perform private.publish_course(p_course_id);
  end if;
end;
$function$;

-- Also ends the trust.
CREATE OR REPLACE FUNCTION private.remove_course(p_course_id uuid, p_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform private.require_admin();
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'A removal needs a reason' using errcode = '22023';
  end if;

  update public.courses c
  set status = 'rejected', rejection_reason = btrim(p_reason), reviewed_at = now()
  where c.id = p_course_id and c.status = 'published';
  if not found then
    raise exception 'The course changed' using errcode = 'CT001';
  end if;

  -- A trusted creator could publish it again at once.
  delete from private.trusted_creators t using public.courses c
  where c.id = p_course_id and t.user_id = c.creator_id;

  update public.reports r set status = 'resolved', resolved_at = now()
  where r.course_id = p_course_id and r.status = 'open';
end;
$function$;

drop function public.get_creator_card(uuid);
drop function private.get_creator_card(uuid);
CREATE OR REPLACE FUNCTION private.get_creator_card(p_user_id uuid)
 RETURNS TABLE(picture text, learner_count integer, badge text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
       and not u.is_anonymous),
    private.account_badge(p_user_id)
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
$function$;
create function public.get_creator_card(p_user_id uuid)
returns table (picture text, learner_count integer, badge text)
language sql stable set search_path = '' as $$ select * from private.get_creator_card(p_user_id); $$;

drop function public.get_profile(uuid);
drop function private.get_profile(uuid);
CREATE OR REPLACE FUNCTION private.get_profile(p_user_id uuid)
 RETURNS TABLE(nickname text, bio text, link text, email text, picture text, learner_count integer, is_creator boolean, badge text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
        and (c.closes_at is null or c.closes_at > now())),
    private.account_badge(p.id)
  from public.profiles p
  join auth.users u on u.id = p.id
  where p.id = p_user_id and p.nickname is not null
    and (select auth.uid()) is not null;
$function$;
create function public.get_profile(p_user_id uuid)
returns table (nickname text, bio text, link text, email text, picture text, learner_count integer, is_creator boolean, badge text)
language sql stable set search_path = '' as $$ select * from private.get_profile(p_user_id); $$;

-- ------------------------------------------------------------- for admins

create function private.set_trusted(p_user_id uuid, p_trusted boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  if p_trusted is null then
    raise exception 'Say yes or no' using errcode = '22023';
  end if;
  if not p_trusted then
    delete from private.trusted_creators t where t.user_id = p_user_id;
    return;
  end if;
  if not exists (
    select 1 from public.profiles p join auth.users u on u.id = p.id
    where p.id = p_user_id and p.nickname is not null and not u.is_anonymous
  ) then
    raise exception 'No such account' using errcode = 'CT008';
  end if;
  insert into private.trusted_creators (user_id, trusted_by)
  values (p_user_id, auth.uid()) on conflict (user_id) do nothing;
end;
$$;

create function private.trust_nickname(p_nickname text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_admin();
  perform private.set_trusted((
    select p.id from public.profiles p
    where p.nickname_key = private.nickname_key(btrim(p_nickname))
  ), true);
end;
$$;

create function private.get_trusted_accounts(p_offset integer, p_limit integer)
returns table (user_id uuid, nickname text)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.require_admin();
  return query
  select t.user_id, p.nickname
  from private.trusted_creators t join public.profiles p on p.id = t.user_id
  order by t.created_at desc, t.user_id
  offset greatest(p_offset, 0) limit least(greatest(p_limit, 0), 100);
end;
$$;

create function public.am_i_trusted() returns boolean
language sql stable set search_path = '' as $$ select private.is_trusted(); $$;
create function public.set_trusted(p_user_id uuid, p_trusted boolean) returns void
language sql set search_path = '' as $$ select private.set_trusted(p_user_id, p_trusted); $$;
create function public.trust_nickname(p_nickname text) returns void
language sql set search_path = '' as $$ select private.trust_nickname(p_nickname); $$;
create function public.get_trusted_accounts(p_offset integer, p_limit integer)
returns table (user_id uuid, nickname text)
language sql stable set search_path = '' as $$ select * from private.get_trusted_accounts(p_offset, p_limit); $$;

revoke all on function
  private.is_trusted(), private.account_badge(uuid), private.course_badge(uuid),
  private.publish_course(uuid), private.get_creator_card(uuid), private.get_profile(uuid),
  private.set_trusted(uuid, boolean), private.trust_nickname(text),
  private.get_trusted_accounts(integer, integer),
  public.creator_badge(public.course_cards), public.author_badge(public.course_reviews),
  public.get_creator_card(uuid), public.get_profile(uuid), public.am_i_trusted(),
  public.set_trusted(uuid, boolean), public.trust_nickname(text),
  public.get_trusted_accounts(integer, integer)
from public, anon, authenticated, service_role;
-- Not publish_course: only the two functions above may call it.
grant execute on function
  private.is_trusted(), private.account_badge(uuid), private.course_badge(uuid),
  private.get_creator_card(uuid), private.get_profile(uuid),
  private.set_trusted(uuid, boolean), private.trust_nickname(text),
  private.get_trusted_accounts(integer, integer),
  public.creator_badge(public.course_cards), public.author_badge(public.course_reviews),
  public.get_creator_card(uuid), public.get_profile(uuid), public.am_i_trusted(),
  public.set_trusted(uuid, boolean), public.trust_nickname(text),
  public.get_trusted_accounts(integer, integer)
to authenticated;
