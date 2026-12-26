-- Phase 2: courses, sections, lessons and watch progress.
-- App users can only read courses here. Creator permissions arrive in Phase 4.

create type public.course_status as enum (
  'draft', 'pending_review', 'published', 'rejected'
);

-- ----------------------------------------------------------------- tables

create table public.courses (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 100),
  description text not null default '' check (char_length(description) <= 2000),
  language text not null check (language in ('ar', 'en')),
  status public.course_status not null default 'draft',
  rejection_reason text check (char_length(rejection_reason) <= 1000),
  submitted_at timestamptz,
  reviewed_at timestamptz,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint courses_rejection_has_reason
    check (status <> 'rejected' or btrim(coalesce(rejection_reason, '')) <> ''),
  constraint courses_published_has_date
    check (status <> 'published' or published_at is not null)
);

create index courses_creator_idx on public.courses (creator_id);
create index courses_published_idx on public.courses (published_at desc, id)
  where status = 'published';
create index courses_review_queue_idx on public.courses (submitted_at)
  where status = 'pending_review';

create table public.sections (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses (id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 100),
  position int not null check (position >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint sections_position_unique
    unique (course_id, position) deferrable initially immediate
);

-- Only the video ID comes from YouTube. Its length is not stored, because
-- YouTube limits stored data to 30 days.
create table public.lessons (
  id uuid primary key default gen_random_uuid(),
  section_id uuid not null references public.sections (id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 100),
  youtube_video_id text not null check (youtube_video_id ~ '^[A-Za-z0-9_-]{11}$'),
  position int not null check (position >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint lessons_position_unique
    unique (section_id, position) deferrable initially immediate
);

create function private.range_seconds(ranges int4multirange)
returns int
language sql
immutable
strict
set search_path = ''
as $$
  select coalesce(sum(upper(r) - lower(r)), 0)::int from unnest(ranges) as r;
$$;

create table public.lesson_progress (
  user_id uuid not null references public.profiles (id) on delete cascade,
  lesson_id uuid not null references public.lessons (id) on delete cascade,
  -- The seconds actually played, for example {[0,50),[90,100)}.
  watched int4multirange not null default '{}',
  watched_seconds int not null
    generated always as (private.range_seconds(watched)) stored,
  completed_at timestamptz,
  started_at timestamptz not null default now(),
  last_saved_at timestamptz not null default now(),

  primary key (user_id, lesson_id)
);

create index lesson_progress_lesson_idx on public.lesson_progress (lesson_id);

create trigger courses_set_updated_at before update on public.courses
for each row execute function private.set_updated_at();
create trigger sections_set_updated_at before update on public.sections
for each row execute function private.set_updated_at();
create trigger lessons_set_updated_at before update on public.lessons
for each row execute function private.set_updated_at();

-- ----------------------------------------------------------- grants and RLS

alter table public.courses enable row level security;
alter table public.sections enable row level security;
alter table public.lessons enable row level security;
alter table public.lesson_progress enable row level security;

revoke all on public.courses, public.sections, public.lessons,
  public.lesson_progress from public, anon, authenticated;
grant select on public.courses, public.sections, public.lessons,
  public.lesson_progress to authenticated;

create policy "Read published courses, own courses, or all as admin"
on public.courses for select
to authenticated
using (
  status = 'published'
  or creator_id = (select auth.uid())
  or (select private.is_admin())
);

-- The inner query obeys the policy above, so visibility follows the course.
create policy "Read sections of readable courses"
on public.sections for select
to authenticated
using (exists (select 1 from public.courses c where c.id = course_id));

create policy "Read lessons of readable courses"
on public.lessons for select
to authenticated
using (exists (select 1 from public.sections s where s.id = section_id));

create policy "Read own progress"
on public.lesson_progress for select
to authenticated
using (user_id = (select auth.uid()));

-- ------------------------------------------------------------------- reads

-- One row per published course, for Home. Obeys RLS (security_invoker).
create view public.course_cards
with (security_invoker = true)
as
select
  c.id,
  c.title,
  c.language,
  c.published_at,
  p.nickname as creator_nickname,
  l.lesson_count,
  l.cover_video_id
from public.courses c
join public.profiles p on p.id = c.creator_id
cross join lateral (
  select
    count(*)::int as lesson_count,
    (array_agg(l.youtube_video_id order by s.position, l.position))[1]
      as cover_video_id
  from public.sections s
  join public.lessons l on l.section_id = s.id
  where s.course_id = c.id
) l
where c.status = 'published';

revoke all on public.course_cards from public, anon, authenticated;
grant select on public.course_cards to authenticated;

-- Started courses, newest activity first. A course that is no longer public
-- is still listed, without its title or content.
create function private.get_my_learning()
returns table (
  course_id uuid,
  title text,
  language text,
  cover_video_id text,
  lesson_count int,
  completed_count int
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.id,
    case when c.status = 'published' then c.title end,
    case when c.status = 'published' then c.language end,
    case when c.status = 'published' then
      (array_agg(l.youtube_video_id order by s.position, l.position))[1]
    end,
    count(l.id)::int,
    count(lp.completed_at)::int
  from public.courses c
  join public.sections s on s.course_id = c.id
  join public.lessons l on l.section_id = s.id
  left join public.lesson_progress lp
    on lp.lesson_id = l.id and lp.user_id = (select auth.uid())
  group by c.id
  having count(lp.lesson_id) > 0
  order by max(lp.last_saved_at) desc;
$$;

create function public.get_my_learning()
returns table (
  course_id uuid,
  title text,
  language text,
  cover_video_id text,
  lesson_count int,
  completed_count int
)
language sql
stable
set search_path = ''
as $$
  select * from private.get_my_learning();
$$;

-- ---------------------------------------------------------- watch tracking

-- Adds played ranges, for example [[0,30],[60,90]], to the caller's progress.
-- Overlaps count once and completion is permanent. Opening a lesson sends an
-- empty list, which starts the clock for the speed check.
--
-- "accepted" is false when more seconds arrive than could have been played.
-- Nothing is lost: the app keeps them and sends them again later.
create function private.save_watch_progress(
  p_lesson_id uuid,
  p_ranges jsonb,
  p_duration_seconds int
)
returns table (watched_seconds int, completed boolean, accepted boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_row public.lesson_progress;
  v_merged int4multirange;
  v_allowed numeric;
begin
  if v_user_id is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.lessons l
    join public.sections s on s.id = l.section_id
    join public.courses c on c.id = s.course_id
    where l.id = p_lesson_id and c.status = 'published'
  ) then
    raise exception 'Lesson is not available' using errcode = '42501';
  end if;

  if p_duration_seconds is null or p_duration_seconds not between 1 and 86400
    or p_ranges is null or jsonb_typeof(p_ranges) <> 'array'
    or jsonb_array_length(p_ranges) > 500
  then
    raise exception 'Invalid progress' using errcode = '22023';
  end if;

  insert into public.lesson_progress (user_id, lesson_id)
  values (v_user_id, p_lesson_id)
  on conflict (user_id, lesson_id) do nothing;

  -- The lock makes two saves at the same moment wait for each other.
  select * into v_row from public.lesson_progress lp
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  for update;

  select range_agg(int4range((r ->> 0)::int, (r ->> 1)::int)) into v_merged
  from jsonb_array_elements(p_ranges) as r;
  -- Nothing outside the video counts.
  v_merged := v_row.watched + coalesce(v_merged, '{}')
    * int4multirange(int4range(0, p_duration_seconds));

  -- YouTube plays at up to 2x speed. 10 extra seconds allow for slow networks.
  v_allowed := 2 * extract(epoch from now() - v_row.last_saved_at) + 10;
  if private.range_seconds(v_merged) - v_row.watched_seconds > v_allowed then
    return query select v_row.watched_seconds, v_row.completed_at is not null, false;
    return;
  end if;

  return query
  update public.lesson_progress lp
  set watched = v_merged,
    last_saved_at = now(),
    completed_at = coalesce(
      lp.completed_at,
      case
        when private.range_seconds(v_merged) * 10 >= p_duration_seconds * 9
        then now()
      end
    )
  where lp.user_id = v_user_id and lp.lesson_id = p_lesson_id
  returning lp.watched_seconds, lp.completed_at is not null, true;
end;
$$;

create function public.save_watch_progress(
  p_lesson_id uuid,
  p_ranges jsonb,
  p_duration_seconds int
)
returns table (watched_seconds int, completed boolean, accepted boolean)
language sql
set search_path = ''
as $$
  select * from private.save_watch_progress(
    p_lesson_id, p_ranges, p_duration_seconds
  );
$$;

revoke all on function private.range_seconds(int4multirange),
  private.get_my_learning(), private.save_watch_progress(uuid, jsonb, int),
  public.get_my_learning(), public.save_watch_progress(uuid, jsonb, int)
  from public, anon, authenticated;
grant execute on function
  private.get_my_learning(), private.save_watch_progress(uuid, jsonb, int),
  public.get_my_learning(), public.save_watch_progress(uuid, jsonb, int)
  to authenticated;
