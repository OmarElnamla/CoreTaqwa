-- The AI helper is now a chat (function course-chat), so one course takes several
-- messages: 30 in 24 hours instead of 10 suggestions. The free plan of the AI has
-- 100 requests a day and model for everyone together.
create or replace function private.use_ai_helper(p_count boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if not private.can_create_courses() then
    raise exception 'Only creators use the helper' using errcode = '42501';
  end if;

  -- One at a time, so that parallel requests are all counted.
  perform pg_advisory_xact_lock(
    hashtextextended('use_ai_helper:' || v_user_id, 0)
  );
  if (
    select count(*) from private.ai_uses a
    where a.user_id = v_user_id and a.used_at > now() - interval '1 day'
  ) >= 30 then
    raise exception 'Too many uses' using errcode = 'CT006';
  end if;

  if p_count then
    insert into private.ai_uses (user_id) values (v_user_id);
  end if;
end;
$$;
