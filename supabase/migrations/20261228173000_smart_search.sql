-- Phase 6: search that forgives typos and the different ways to write Arabic.

create extension if not exists fuzzystrmatch with schema extensions;

-- The form in which texts are compared: no letter case, vowel marks, tatweel,
-- punctuation or leading "ال", and one form of alef, yeh, teh marbuta, hamza
-- carriers and digits.
create function private.search_text(p_text text)
returns text
language sql
immutable
strict
set search_path = ''
as $$
  select btrim(regexp_replace(
    regexp_replace(
      translate(
        regexp_replace(
          lower(normalize(p_text, NFKC)),
          U&'[\064B-\065F\0670\0640\06D6-\06ED]', '', 'g'),
        'أإآٱىةؤئ٠١٢٣٤٥٦٧٨٩',
        'اااايهوي0123456789'),
      U&'[[:punct:][:space:]\060C\061B\061F\00AB\00BB]+', ' ', 'g'),
    '(^| )ال(?=[^ ]{2})', '\1', 'g'));
$$;

-- How well one searched word fits a text, from 0 to 1. Both must already be in
-- the form above.
--
-- A word of 4 or 5 letters may have one wrong letter, a longer one two, which
-- also covers two swapped letters. The first letter must be right, otherwise
-- "book" would find "look". A half typed word counts too.
create function private.word_score(p_text text, p_word text)
returns real
language sql
immutable
set search_path = ''
as $$
  select case
    when strpos(' ' || p_text, ' ' || p_word) > 0 then 1
    when strpos(p_text, p_word) > 0 then 0.9
    when char_length(p_word) >= 4 then coalesce((
      select max(case when t.typos <= 1 then 0.7
        when t.typos = 2 and char_length(p_word) >= 6 then 0.5 end)
      from (
        select least(
          extensions.levenshtein(left(w.word, 60), left(p_word, 60)),
          extensions.levenshtein(
            left(w.word, least(char_length(p_word), 60)), left(p_word, 60))
        ) as typos
        from regexp_split_to_table(p_text, ' ') as w (word)
        where left(w.word, 1) = left(p_word, 1)
      ) t
    ), 0)
    else 0
  end::real;
$$;

-- Calculated once, when the text is saved.
alter table public.courses
  add column search_title text
    generated always as (private.search_text(title)) stored,
  add column search_description text
    generated always as (private.search_text(description)) stored;
alter table public.lessons
  add column search_title text
    generated always as (private.search_text(title)) stored;

-- Open courses in which every searched word appears somewhere: in the title,
-- the creator's nickname, a lesson or the description. Best match first.
-- It has no special rights, so RLS decides what can be found.
create function public.search_courses(
  p_query text,
  p_language text,
  p_offset int,
  p_limit int
)
returns setof public.course_cards
language sql
stable
set search_path = ''
as $$
  with words as (
    select distinct w.word
    from regexp_split_to_table(private.search_text(left(p_query, 100)), ' ') as w (word)
    where w.word <> ''
  ),
  scores as (
    select c.id, greatest(
      private.word_score(c.search_title, w.word),
      private.word_score(private.search_text(p.nickname), w.word) * 0.8,
      (select max(private.word_score(l.search_title, w.word))
       from public.sections s join public.lessons l on l.section_id = s.id
       where s.course_id = c.id) * 0.6,
      private.word_score(c.search_description, w.word) * 0.4
    ) as score
    from public.courses c
    join public.profiles p on p.id = c.creator_id
    cross join words w
    where c.status = 'published' and (p_language is null or c.language = p_language)
  ),
  matches as (
    select id, avg(score) as score from scores group by id having min(score) > 0
  )
  select k.*
  from public.course_cards k
  join matches m on m.id = k.id
  order by m.score desc, k.published_at desc, k.id
  offset greatest(p_offset, 0)
  limit least(greatest(p_limit, 0), 50);
$$;

revoke all on function
  private.search_text(text), private.word_score(text, text),
  public.search_courses(text, text, int, int)
  from public, anon, authenticated;
-- The two helpers run as the caller: in the search, and when a text is saved.
grant execute on function
  private.search_text(text), private.word_score(text, text),
  public.search_courses(text, text, int, int)
  to authenticated;
