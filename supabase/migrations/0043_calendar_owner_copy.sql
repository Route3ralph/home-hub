-- =====================================================================
-- HOME HUB v2 — migration 0043: one copy of an event on the wall (the person in charge's calendar only)
-- Apply once, after 0042, and only once the site that understands it is live (docs/v1.1-google-calendar.md §12).
-- No Edge Function and no cron.sql change: the calendar job already writes what private.calendar_desired gives.
-- The database side is docs/v2-design.md §49.
--
-- Why
--   The hub copies an event to the person in charge's Google calendar and to the calendar of each person along, so
--   the kitchen wall (Hearth), which shows every Hub calendar in its own column, showed one event three or four times.
--   A parent asked for one copy, on the calendar of the person in charge.
--
-- What it adds
--   • household.calendar_copies: 'each' (the default, as before: the person in charge and each person along get a
--     copy) or 'owner' (one copy: the person in charge's calendar; with nobody in charge, or someone in charge with
--     no calendar, the first person along who has one; 4 or more family members, or nobody, Family, as before).
--     A parent picks it on Settings → Google Calendar & Hearth. The one copy still names everyone along:
--     "Piano (with Sam)".
--   • private.calendar_desired_v3 follows it (0003's routing, as 0004 kept it, moved to private.calendar_desired_v42
--     unchanged). Tasks, project jobs, late lines and meals already go to one calendar each: unchanged.
--     On 'owner', the next calendar run deletes the copies the hub no longer wants; on 'each' it writes them again.
--   • hub_schema_version() (43). Settings shows the choice only on 43.
--
-- Rules
--   • One transaction. It refuses to run without 0042, twice, on a database set back to 42 (the column already there),
--     or on one that isn't as 0042 left it.
--   • With the default ('each'), every row calendar_desired gives is as on 42.
--   • set search_path = '' on every function; revoke then grant.
--
-- Undo (not needed: pick "Each person's calendar" on Settings and every copy comes back). If wanted, in one go:
--   drop function private.calendar_desired_v3(date, date, text);
--   alter function private.calendar_desired_v42(date, date, text) rename to calendar_desired_v3;
--   alter table public.household drop column calendar_copies;
--   then 0042's hub_schema_version ("create or replace function public.hub_schema_version()", to its "$$;").
-- =====================================================================
begin;

do $$
begin
  if to_regprocedure('public.hub_schema_version()') is null then
    raise exception 'Home Hub v2 (migration 0002) isn''t installed. Run 0002 to 0042 first. Nothing was changed.';
  end if;
  if public.hub_schema_version() < 42 then
    raise exception 'Missed steps (migration 0042) isn''t installed (hub_schema_version() is %). Run 0042_missed_steps.sql first. Nothing was changed.',
                    public.hub_schema_version();
  end if;
  if public.hub_schema_version() >= 43 then
    raise exception 'One copy on the wall (migration 0043) is already installed (hub_schema_version() is %). Nothing was changed.',
                    public.hub_schema_version();
  end if;
  if exists (select 1 from pg_attribute a where a.attrelid = 'public.household'::regclass and a.attname = 'calendar_copies' and not a.attisdropped) then
    raise exception 'One copy on the wall (migration 0043) is already installed, but hub_schema_version() was set back to 42. To switch it on again, make hub_schema_version() return 43 (docs/v1.1-google-calendar.md §12). Nothing was changed.';
  end if;
  -- What this migration reads and changes is as 0042 left it.
  if to_regprocedure('private.calendar_desired(date, date, text)') is null
     or to_regprocedure('private.calendar_desired_v3(date, date, text)') is null
     or to_regprocedure('private.calendar_desired_v42(date, date, text)') is not null
     or to_regprocedure('private.step_misses(uuid)') is null
     or to_regprocedure('private.active_only(public.agenda_item)') is null
     or to_regclass('public.calendars') is null then
    raise exception 'This database isn''t as migration 0042 left it. Nothing was changed.';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- The setting (docs/v1.1-google-calendar.md §12)
-- ---------------------------------------------------------------------
-- Admins change the household (its policy, as for every other setting).
alter table public.household
  add column calendar_copies text not null default 'each' check (calendar_copies in ('each', 'owner'));

-- ---------------------------------------------------------------------
-- The events Google should have, replaced
-- ---------------------------------------------------------------------
-- 0003's body (0004 named it _v3) keeps its body and its grants, as private.calendar_desired_v42; the 0004 wrapper,
-- private.calendar_desired, calls _v3 by name, so it gets the new routing with no change of its own.
alter function private.calendar_desired_v3(date, date, text) rename to calendar_desired_v42;

-- 0003's calendar_desired, word for word, but (0043) the hh row and rules 1, 2 and 5b in ev_rows follow
-- household.calendar_copies. With 'each' it gives exactly what _v42 gives.
create function private.calendar_desired_v3(p_from date, p_to date, p_site text)
returns table (calendar_id uuid, google_calendar text, base_id text, item_kind text, item_id uuid, job_id text,
               occurrence date, part text, day date, end_day date, title text, private boolean, body jsonb, hash text)
language sql
stable
set search_path = ''
as $$
  with s as (
    select private.tz() as tz, public.today_local() as today, nullif(btrim(p_site), '') as site
  ),
  -- 0043: 'each' (the default): a copy for the person in charge and for each person along; 'owner': one copy only.
  hh as (
    select coalesce((select h.calendar_copies from public.household h where h.id), 'each') as copies
  ),
  -- The calendars the hub writes to, the language of their fixed words, and whether grown-ups
  -- read them (they get the "Skip this day" hint and the link to the hub). A person's calendar
  -- counts only while they are on the family list.
  cal as (
    select c.id, c.google_id, c.kind, c.person_id, c.label,
           case when c.kind = 'person' then p.language else 'en' end as lang,
           c.kind <> 'person' or p.role in ('parent', 'adult') as grown_up
    from public.calendars c
    left join public.people p on p.id = c.person_id
    where c.writes and (c.kind <> 'person' or coalesce(p.active, false))
  ),
  -- Events and tasks; people off the family list count as nobody (private.active_only), and
  -- each person along counts once. Health tasks are private, whatever their own switch.
  src as (
    select x.kind, x.item_id, x.occurrence, x.title, x.day, x.end_day, x.all_day, x.start_at,
           case when x.kind = 'task' then x.start_at + interval '30 minutes' else x.end_at end as end_at,
           x.responsible_id as resp,
           array(select u.id from unnest(x.participant_ids) with ordinality u (id, n)
                 where u.id is distinct from x.responsible_id
                 group by u.id order by min(u.n)) as parts,
           x.category, x.location,
           nullif(concat_ws(' ', x.contractor_name, x.contractor_phone), '') as contact,
           coalesce(x.private, false) or coalesce(x.category = 'health', false) as hidden,
           coalesce(x.repeating, false) as repeating
    from public.agenda(p_from, p_to) a
    cross join lateral private.active_only(a) x
    cross join s
    where (x.kind = 'event' and x.status <> 'cancelled')
       or (x.kind = 'task' and x.status = 'open' and x.occurrence >= s.today)
  ),
  -- Rule 3: an event with 4 or more family members (parents, adults, kids) goes once on Family.
  ev as (
    select e.*,
           exists (select 1 from cal f where f.kind = 'family')
           and (select count(*) from public.people p
                where (p.id = e.resp or p.id = any (e.parts)) and p.role in ('parent', 'adult', 'kid')) >= 4 as on_family
    from src e
    where e.kind = 'event'
  ),
  ev_rows as (
    select e.*, f.id as cal_id, 'family'::text as how, null::uuid as who
    from ev e join cal f on f.kind = 'family'
    where e.on_family
    union all
    -- Rule 1: the person in charge (on a Family event, only a helper still gets her own copy; with one copy only,
    -- a Family event stays on Family alone).
    select e.*, c.id, 'charge', e.resp
    from ev e join cal c on c.kind = 'person' and c.person_id = e.resp
    cross join hh
    where not e.on_family
       or (hh.copies = 'each' and exists (select 1 from public.people p where p.id = e.resp and p.role = 'helper'))
    union all
    -- Rules 2 and 5b: a copy for each person along. With one copy only (0043): none while the person in charge has a
    -- calendar; otherwise (nobody in charge, or someone with no calendar) only the first person along who has one.
    select e.*, c.id, 'along', u.id
    from ev e
    cross join lateral unnest(e.parts) with ordinality u (id, n)
    join cal c on c.kind = 'person' and c.person_id = u.id
    cross join hh
    where case when hh.copies = 'each'
               then not e.on_family or exists (select 1 from public.people p where p.id = u.id and p.role = 'helper')
               else not e.on_family
                    and not exists (select 1 from cal k where k.kind = 'person' and k.person_id = e.resp)
                    and u.n = (select min(v.n) from unnest(e.parts) with ordinality v (id, n)
                               where exists (select 1 from cal k where k.kind = 'person' and k.person_id = v.id)) end
    union all
    -- Rule 5: nobody in charge and nobody along.
    select e.*, f.id, 'nobody', null
    from ev e join cal f on f.kind = 'family'
    where e.resp is null and cardinality(e.parts) = 0
  ),
  ev_out (cal_id, kind, item_id, job_id, occurrence, part, day, end_day, all_day, start_at, end_at,
          hidden, repeating, title, who_line, location, contact) as (
    select r.cal_id, r.kind, r.item_id, null::text, r.occurrence, ''::text, r.day, r.end_day, r.all_day, r.start_at, r.end_at,
           r.hidden, r.repeating,
           case when r.hidden then private.word('private_item', c.lang)
                when r.how = 'charge'
                  then r.title || coalesce(' (' || private.word('with', c.lang) || ' ' || private.names(r.parts) || ')', '')
                when r.how = 'along' and r.resp is not null
                  then r.title || coalesce(' (' || private.names(array[r.resp]) || ')', '')
                when r.how = 'along'
                  then r.title || coalesce(' (' || private.word('with', c.lang) || ' ' || private.names(array_remove(r.parts, r.who)) || ')', '')
                else r.title end,
           case when r.how = 'family'
                then replace(private.calendar_word('who_is_on', c.lang), '{names}',
                             concat_ws(' ' || private.word('with', c.lang) || ' ',
                                       private.names(array[r.resp]), private.names(r.parts))) end,
           r.location, r.contact
    from ev_rows r join cal c on c.id = r.cal_id
  ),
  -- Tasks (rules 1, 4 and 6): the person in charge's calendar; nobody in charge: Pets, House
  -- or Family by category, then Family. Pets and home tasks someone is in charge of get a prefix.
  tk_out as (
    select t.cal_id, 'task'::text, t.item_id, null::text, t.occurrence, ''::text, t.day, t.end_day, t.all_day, t.start_at, t.end_at,
           t.hidden, t.repeating,
           '☐ ' || case when t.hidden then private.word('private_item', c.lang)
                        else coalesce(case when t.resp is not null and t.category = 'pets'
                                             then coalesce((select p.label from cal p where p.kind = 'pets'), private.calendar_word('pets', c.lang))
                                           when t.resp is not null and t.category = 'home'
                                             then coalesce((select h.label from cal h where h.kind = 'house'), private.calendar_word('house', c.lang))
                                      end || ': ', '') || t.title end,
           null::text, null::text, t.contact
    from (
      select x.*,
             case when x.resp is not null then (select c.id from cal c where c.kind = 'person' and c.person_id = x.resp)
                  else coalesce(case x.category when 'pets' then (select c.id from cal c where c.kind = 'pets')
                                                when 'home' then (select c.id from cal c where c.kind = 'house') end,
                                (select c.id from cal c where c.kind = 'family')) end as cal_id
      from src x
      where x.kind = 'task'
    ) t
    join cal c on c.id = t.cal_id
  ),
  -- Project jobs (rule 11), as agenda() picks them; the first row per (project, job id).
  jobs as (
    select distinct on (p.id, x.value ->> 'id')
           p.id as project_id, p.name as project_name, p.schedule, private.active_person(p.owner_id) as owner, x.value as job
    from public.projects p
    cross join lateral jsonb_array_elements(p.task_dates) with ordinality x (value, n)
    where p.on_calendar and p.task_dates is not null and p.status not in ('idea', 'on-hold', 'done')
      and x.value ->> 'id' is not null
    order by p.id, x.value ->> 'id', x.n
  ),
  job_days as (
    select j.project_id, j.project_name, j.owner, j.job ->> 'id' as job_id, coalesce(j.job ->> 'name', '') as job_name,
           private.safe_date(j.job ->> 'start') as s_day, private.safe_date(j.job ->> 'end') as e_day,
           coalesce(j.job -> 'milestone' = 'true', false) as milestone,
           nullif(concat_ws(' ', k.name, k.phone), '') as contact
    from jobs j
    left join public.contractors k on k.id::text = j.schedule -> 'trades' -> (j.job ->> 'trade') ->> 'contractor_id'
    where coalesce(j.job ->> 'status', '') <> 'done'
  ),
  -- A job over 2 calendar days or less (or a milestone) is one all-day event over its days;
  -- a longer one is two markers, "starts" on its first day and "finishes" on its last, each
  -- only when its day is in the range.
  pj as (
    select coalesce((select c.id from cal c where c.kind = 'person' and c.person_id = d.owner),
                    (select c.id from cal c where c.kind = 'house'),
                    (select c.id from cal c where c.kind = 'family')) as cal_id,
           d.project_id, d.job_id, m.part, m.day, m.end_day, d.project_name || ': ' || d.job_name as title, m.word, d.contact
    from job_days d
    cross join lateral (
      select ''::text as part, d.s_day as day, d.e_day as end_day, null::text as word
      where d.milestone or d.e_day - d.s_day + 1 <= 2
      union all
      select 'start', d.s_day, d.s_day, 'starts'
      where not (d.milestone or d.e_day - d.s_day + 1 <= 2) and d.s_day between p_from and p_to
      union all
      select 'finish', d.e_day, d.e_day, 'finishes'
      where not (d.milestone or d.e_day - d.s_day + 1 <= 2) and d.e_day between p_from and p_to
    ) m
    where d.s_day is not null and d.e_day is not null and d.e_day >= d.s_day and d.s_day <= p_to and d.e_day >= p_from
  ),
  pj_out as (
    select p.cal_id, 'project'::text, p.project_id, p.job_id, null::date, p.part, p.day, p.end_day, true,
           null::timestamptz, null::timestamptz, false, false,
           p.title || case p.word when 'starts' then ' ' || private.word('starts', c.lang)
                                  when 'finishes' then ' ' || private.calendar_word('finishes', c.lang) else '' end,
           null::text, null::text, p.contact
    from pj p join cal c on c.id = p.cal_id
  ),
  -- Rule 8: late tasks aren't events of their own. Each calendar that has some (by the task
  -- rules) gets one all-day line on today: "2 late: Heartworm pill, Nail trim". Private and
  -- health tasks are counted and shown as "Private item".
  late_out as (
    select l.cal_id, 'late'::text, null::uuid, null::text, null::date, ''::text, s.today, s.today, true,
           null::timestamptz, null::timestamptz, false, false,
           private.count_word('n_late', count(*)::int, c.lang) || ': '
             || string_agg(case when l.hidden then private.word('private_item', c.lang) else l.title end, ', ' order by l.due, l.title),
           null::text, null::text, null::text
    from (
      select x.title, x.day as due,
             coalesce(x.private, false) or coalesce(x.category = 'health', false) as hidden,
             case when x.responsible_id is not null
                  then (select c.id from cal c where c.kind = 'person' and c.person_id = x.responsible_id)
                  else coalesce(case x.category when 'pets' then (select c.id from cal c where c.kind = 'pets')
                                                when 'home' then (select c.id from cal c where c.kind = 'house') end,
                                (select c.id from cal c where c.kind = 'family')) end as cal_id
      from public.late_items() i
      cross join lateral private.active_only(i) x
    ) l
    join cal c on c.id = l.cal_id
    cross join s
    where s.today between p_from and p_to
    group by l.cal_id, c.lang, s.today
  ),
  all_rows as (
    select * from ev_out
    union all select * from tk_out
    union all select * from pj_out
    union all select * from late_out
  ),
  built as (
    select r.*, c.google_id, c.grown_up, k.base,
           left(r.title, 120) as summary,
           concat_ws(E'\n',
             private.calendar_word('made_by_hub', c.lang)
               || case when r.kind = 'event' and r.repeating and c.grown_up then ' ' || private.calendar_word('skip_hint', c.lang) else '' end,
             case when not r.hidden then r.who_line end,
             case when not r.hidden then r.contact end,
             case when not r.hidden and c.grown_up and s.site is not null
                  then replace(private.calendar_word('open_in_hub', c.lang), '{url}',
                               s.site || '#/calendar/' || to_char(r.day::timestamp, 'YYYY-MM-DD')) end) as description
    from all_rows r
    join cal c on c.id = r.cal_id
    cross join s
    cross join lateral (select private.calendar_event_id(
                          private.calendar_key(r.kind, r.item_id, r.job_id, r.occurrence, c.google_id, r.part)) as base) k
  ),
  bodies as (
    select b.*, jsonb_strip_nulls(jsonb_build_object(
             'id', b.base,
             'status', 'confirmed',
             'summary', b.summary,
             'location', case when b.kind = 'event' and not b.hidden then nullif(btrim(b.location), '') end,
             'description', b.description,
             'start', case when b.all_day or b.start_at is null
                           then jsonb_build_object('date', to_char(b.day::timestamp, 'YYYY-MM-DD'))
                           else jsonb_build_object('dateTime', to_char(b.start_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                                                   'timeZone', s.tz) end,
             'end', case when b.all_day or b.start_at is null
                         then jsonb_build_object('date', to_char((b.end_day + 1)::timestamp, 'YYYY-MM-DD'))
                         else jsonb_build_object('dateTime', to_char(b.end_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                                                 'timeZone', s.tz) end,
             'transparency', case when b.all_day or b.start_at is null then 'transparent' else 'opaque' end,
             'visibility', case when b.hidden then 'private' else 'default' end,
             'extendedProperties', jsonb_build_object('private', jsonb_build_object(
               'homehub', '1',
               'homehub_base', b.base,
               'homehub_kind', b.kind,
               'homehub_item', b.item_id::text,
               'homehub_occurrence', to_char(b.occurrence::timestamp, 'YYYY-MM-DD'),
               'homehub_job', b.job_id,
               'homehub_part', nullif(b.part, ''))))) as body
    from built b
    cross join s
  )
  -- Two rows can't share an id on one Google calendar: the first in a fixed order is kept.
  select distinct on (x.google_id, x.base)
         x.cal_id, x.google_id, x.base, x.kind, x.item_id, x.job_id, x.occurrence, x.part, x.day, x.end_day,
         x.summary, x.hidden, x.body, md5(x.body::text)
  from bodies x
  order by x.google_id, x.base, x.day, x.summary, x.kind, x.item_id;
$$;

revoke execute on function private.calendar_desired_v3(date, date, text) from public, anon;
grant  execute on function private.calendar_desired_v3(date, date, text) to authenticated, service_role;

-- ---------------------------------------------------------------------
-- Schema version
-- ---------------------------------------------------------------------
-- Settings shows the choice only on 43. (create or replace keeps the grants.)
create or replace function public.hub_schema_version()
returns int
language sql
immutable
set search_path = ''
as $$
  select 43;
$$;

commit;
