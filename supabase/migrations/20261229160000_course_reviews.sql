-- Phase 10: reviews of a course, asked for by the owner on 2026-12-29: 1 to 5
-- stars and an optional short text. Written reviews are public text, so they
-- can be reported, and admins remove them (CLAUDE.md allows this one kind).

create table public.course_reviews (
  user_id uuid not null references public.profiles (id) on delete cascade,
  course_id uuid not null references public.courses (id) on delete cascade,
  stars smallint not null check (stars between 1 and 5),
  body text not null default ''
    check (body = btrim(body) and char_length(body) <= 300 and body !~ '[[:cntrl:]]'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, course_id)
);
create index course_reviews_course_idx on public.course_reviews (course_id, updated_at desc);

alter table public.course_reviews enable row level security;
revoke all on public.course_reviews from public, anon, authenticated;
grant select on public.course_reviews to authenticated;

-- Readable with the course. Written only through save_review.
create policy "Read reviews of readable courses"
on public.course_reviews for select to authenticated
using (exists (select 1 from public.courses c where c.id = course_id));

-- --------------------------------------------------------------- writing
-- A registered learner with a nickname who started the course, not its
-- creator. Links and email addresses are refused, against spam.
create function private.save_review(p_course_id uuid, p_stars int, p_body text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_body text := btrim(coalesce(p_body, ''));
begin
  if not private.is_permanent_user()
    or not exists (select 1 from public.profiles p where p.id = v_user and p.nickname is not null)
    or not exists (
      select 1 from public.courses c
      where c.id = p_course_id and c.status = 'published' and c.creator_id <> v_user
    )
    or not exists (
      select 1 from public.lesson_progress lp
      join public.lessons l on l.id = lp.lesson_id
      join public.sections s on s.id = l.section_id
      where s.course_id = p_course_id and lp.user_id = v_user
    )
  then
    raise exception 'Cannot review this course' using errcode = '42501';
  end if;
  if p_stars is null or p_stars not between 1 and 5 or char_length(v_body) > 300
    or v_body ~* '(https?://|www\.|[[:alnum:]._%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,})'
  then
    raise exception 'Invalid review' using errcode = '22023';
  end if;
  insert into public.course_reviews (user_id, course_id, stars, body)
  values (v_user, p_course_id, p_stars, v_body)
  on conflict (user_id, course_id) do update
    set stars = excluded.stars, body = excluded.body, updated_at = now();
end;
$$;

create function private.delete_my_review(p_course_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.course_reviews r
  where r.course_id = p_course_id and r.user_id = auth.uid();
$$;

-- The average, only once 3 people rated the course, so one person cannot
-- decide it. Null before that.
create function private.get_course_rating(p_course_id uuid)
returns table (average numeric, review_count int)
language sql
stable
security definer
set search_path = ''
as $$
  select round(avg(r.stars), 1), count(*)::int
  from public.course_reviews r
  where r.course_id = p_course_id
    and exists (select 1 from public.courses c where c.id = p_course_id and c.status = 'published')
  having count(*) >= 3;
$$;

-- ------------------------------------------------------------- reporting
alter table public.reports
  add column review_user_id uuid references public.profiles (id) on delete cascade;
alter table public.reports drop constraint reports_reason_check;
alter table public.reports add constraint reports_reason_check check (
  reason in ('inappropriate', 'copyright', 'misleading', 'spam', 'creator',
    'other', 'ai', 'review')
);
alter table public.reports add constraint reports_review_has_author
  check ((reason = 'review') = (review_user_id is not null));

-- One open report per review and reporter, besides one about the course.
drop index public.reports_one_open_idx;
create unique index reports_one_open_idx
  on public.reports (course_id, reporter_id) where status = 'open' and reason <> 'review';
create unique index reports_one_open_review_idx
  on public.reports (course_id, review_user_id, reporter_id)
  where status = 'open' and reason = 'review';

-- The text of the review is copied into the report, so the admin sees what was
-- reported even if it changes.
create function private.report_review(p_course_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_review public.course_reviews;
begin
  select * into v_review from public.course_reviews r
  where r.course_id = p_course_id and r.user_id = p_user_id;
  if auth.uid() is null or v_review is null or p_user_id = auth.uid() then
    raise exception 'Cannot report this review' using errcode = '42501';
  end if;
  insert into public.reports (course_id, reporter_id, reason, details, review_user_id)
  values (p_course_id, auth.uid(), 'review',
    v_review.stars || '/5' || case when v_review.body <> '' then E'\n' || v_review.body else '' end,
    p_user_id)
  on conflict do nothing;
end;
$$;

-- Removes a review and closes the open reports about it.
create function private.remove_review(p_course_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  delete from public.course_reviews r where r.course_id = p_course_id and r.user_id = p_user_id;
  update public.reports set status = 'resolved', resolved_at = now()
  where course_id = p_course_id and review_user_id = p_user_id and status = 'open';
end;
$$;

create function public.save_review(p_course_id uuid, p_stars int, p_body text)
returns void language sql set search_path = ''
as $$ select private.save_review(p_course_id, p_stars, p_body); $$;
create function public.delete_my_review(p_course_id uuid)
returns void language sql set search_path = ''
as $$ select private.delete_my_review(p_course_id); $$;
create function public.get_course_rating(p_course_id uuid)
returns table (average numeric, review_count int) language sql stable set search_path = ''
as $$ select * from private.get_course_rating(p_course_id); $$;
create function public.report_review(p_course_id uuid, p_user_id uuid)
returns void language sql set search_path = ''
as $$ select private.report_review(p_course_id, p_user_id); $$;
create function public.remove_review(p_course_id uuid, p_user_id uuid)
returns void language sql set search_path = ''
as $$ select private.remove_review(p_course_id, p_user_id); $$;

revoke all on function
  private.save_review(uuid, int, text), public.save_review(uuid, int, text),
  private.delete_my_review(uuid), public.delete_my_review(uuid),
  private.get_course_rating(uuid), public.get_course_rating(uuid),
  private.report_review(uuid, uuid), public.report_review(uuid, uuid),
  private.remove_review(uuid, uuid), public.remove_review(uuid, uuid)
  from public, anon, authenticated;
grant execute on function
  private.save_review(uuid, int, text), public.save_review(uuid, int, text),
  private.delete_my_review(uuid), public.delete_my_review(uuid),
  private.get_course_rating(uuid), public.get_course_rating(uuid),
  private.report_review(uuid, uuid), public.report_review(uuid, uuid),
  private.remove_review(uuid, uuid), public.remove_review(uuid, uuid)
  to authenticated;
