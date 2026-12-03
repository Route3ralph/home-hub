-- =====================================================================
-- HOME HUB v2 — migration 0042: missed steps (after an assignment's due date, each planned step still not ticked
-- costs points)
-- Apply once, after 0041, and only once the site that understands it is live (docs/v1.3-homework.md §42.4).
-- No Edge Function and no cron.sql change: the hourly school read already calls private.school_apply.
-- The contract is docs/v1.3-homework.md §42; the database side is docs/v2-design.md §48.
--
-- Why
--   Ticking a step earned points (a milestone, a start), but leaving one unticked cost nothing. A test's study steps
--   (0038) could sit unticked through the test with no consequence, and the parents couldn't tell whether he had
--   studied. A parent asked that a step not ticked by its due date cost points.
--
-- What it adds
--   • homework_kids.pts_step_miss (3; 0 to 20, 0 = off): points off for each step not ticked by the due date, and
--     homework_kids.pts_step_miss_max (15; 0 to 100): the most one assignment costs. A parent changes them with the
--     other points values (column grants).
--   • assignments.miss_at: when the missed steps of this assignment were counted. Set once; never again, so a step
--     ticked late, an edit or a parent's change of the values never charges it twice.
--   • points_ledger kind 'step_miss' (points off), with its assignment_id, written "Home Hub".
--   • private.step_misses(p_kid): for each of his open assignments and lessons due before today (never one marked done
--     or dropped) with no miss_at, counts its steps with no tick, takes pts_step_miss for each, at most pts_step_miss_max,
--     never more than his free points (his balance less what his waiting asks hold), writes one line ("Not ticked by
--     the due date: Rock Test (3 steps)") and sets miss_at. With homework or points off, or the values at 0, it sets
--     miss_at and takes nothing. Answers how many points it took.
--   • private.school_apply(p_feed) now counts his missed steps after 0038's work (0038's body moved to
--     private.school_apply_v41, unchanged), so the morning after a due date the next hourly read charges it.
--   • hub_schema_version() (42). The Homework page shows the two values only on 42.
--
-- Rules
--   • One transaction. It refuses to run without 0041, twice, on a database set back to 41 (the column already there),
--     or on one that isn't as 0041 left it.
--   • Never back in time: every assignment already due before today when this runs is marked counted, so nothing
--     that happened before it is charged.
--   • Never below zero, never what his waiting asks hold; a parent gives points back with Give as with any line.
--   • set search_path = '' on every function; revoke then grant.
--
-- Undo (not needed: set Points off for each step not ticked to 0 and nothing more is taken). If wanted, in one go:
--   drop function private.school_apply(uuid);
--   alter function private.school_apply_v41(uuid) rename to school_apply;
--   drop function private.step_misses(uuid);
--   delete from public.points_ledger where kind = 'step_miss';
--   alter table public.points_ledger drop constraint points_ledger_check;
--   alter table public.points_ledger add constraint points_ledger_check check ((kind in ('void', 'trade', 'taken', 'mark_off')) = (delta < 0));
--   alter table public.points_ledger drop constraint points_ledger_kind_check;
--   alter table public.points_ledger add constraint points_ledger_kind_check check (kind in ('focus', 'on_time', 'milestone_done', 'milestone', 'given', 'void', 'trade', 'routine', 'taken', 'start', 'mark_off', 'mark_on'));
--   alter table public.assignments drop column miss_at;
--   alter table public.homework_kids drop column pts_step_miss, drop column pts_step_miss_max;
--   then 0041's hub_schema_version ("create or replace function public.hub_schema_version()", to its "$$;").
-- =====================================================================
begin;

do $$
begin
  if to_regprocedure('public.hub_schema_version()') is null then
    raise exception 'Home Hub v2 (migration 0002) isn''t installed. Run 0002 to 0041 first. Nothing was changed.';
  end if;
  if public.hub_schema_version() < 41 then
    raise exception 'The gift switch (migration 0041) isn''t installed (hub_schema_version() is %). Run 0041_birthday_gift_switch.sql first. Nothing was changed.',
                    public.hub_schema_version();
  end if;
  if public.hub_schema_version() >= 42 then
    raise exception 'Missed steps (migration 0042) is already installed (hub_schema_version() is %). Nothing was changed.',
                    public.hub_schema_version();
  end if;
  if exists (select 1 from pg_attribute a where a.attrelid = 'public.homework_kids'::regclass and a.attname = 'pts_step_miss' and not a.attisdropped) then
    raise exception 'Missed steps (migration 0042) is already installed, but hub_schema_version() was set back to 41. To switch it on again, make hub_schema_version() return 42 (docs/v1.3-homework.md §42). Nothing was changed.';
  end if;
  -- What this migration reads and changes is as 0041 left it.
  if to_regprocedure('private.school_apply(uuid)') is null
     or to_regprocedure('private.school_apply_v37(uuid)') is null
     or to_regprocedure('private.school_apply_v41(uuid)') is not null
     or to_regprocedure('private.step_misses(uuid)') is not null
     or to_regprocedure('private.test_prep(uuid)') is null
     or to_regprocedure('private.points_balance(uuid)') is null
     or to_regprocedure('private.now()') is null
     or to_regprocedure('public.today_local()') is null
     or not exists (select 1 from pg_attribute a where a.attrelid = 'public.birthdays'::regclass and a.attname = 'gift' and not a.attisdropped)
     or not exists (select 1 from pg_attribute a where a.attrelid = 'public.points_ledger'::regclass and a.attname = 'assignment_id' and not a.attisdropped)
     or exists (select 1 from pg_attribute a where a.attrelid = 'public.assignments'::regclass and a.attname = 'miss_at' and not a.attisdropped)
     or (select pg_get_constraintdef(c.oid) from pg_constraint c where c.conrelid = 'public.points_ledger'::regclass and c.conname = 'points_ledger_kind_check')
        is distinct from 'CHECK ((kind = ANY (ARRAY[''focus''::text, ''on_time''::text, ''milestone_done''::text, ''milestone''::text, ''given''::text, ''void''::text, ''trade''::text, ''routine''::text, ''taken''::text, ''start''::text, ''mark_off''::text, ''mark_on''::text])))'
     or (select pg_get_constraintdef(c.oid) from pg_constraint c where c.conrelid = 'public.points_ledger'::regclass and c.conname = 'points_ledger_check')
        is distinct from 'CHECK (((kind = ANY (ARRAY[''void''::text, ''trade''::text, ''taken''::text, ''mark_off''::text])) = (delta < 0)))' then
    raise exception 'This database isn''t as migration 0041 left it. Nothing was changed.';
  end if;
end;
$$;

-- ---------------------------------------------------------------------
-- The values and the mark (§42.2)
-- ---------------------------------------------------------------------
alter table public.homework_kids
  add column pts_step_miss     int not null default 3  check (pts_step_miss between 0 and 20),
  add column pts_step_miss_max int not null default 15 check (pts_step_miss_max between 0 and 100);
grant update (pts_step_miss, pts_step_miss_max) on public.homework_kids to authenticated;

alter table public.assignments add column miss_at timestamptz;   -- its missed steps were counted then; never again
-- Never back in time: what was already due is counted as of now, and nothing is taken for it.
update public.assignments a set miss_at = private.now() where a.due_date < public.today_local();

alter table public.points_ledger drop constraint points_ledger_kind_check;
alter table public.points_ledger add constraint points_ledger_kind_check
  check (kind in ('focus', 'on_time', 'milestone_done', 'milestone', 'given', 'void', 'trade', 'routine', 'taken', 'start', 'mark_off', 'mark_on', 'step_miss'));
alter table public.points_ledger drop constraint points_ledger_check;
alter table public.points_ledger add constraint points_ledger_check check ((kind in ('void', 'trade', 'taken', 'mark_off', 'step_miss')) = (delta < 0));

-- ---------------------------------------------------------------------
-- Counting his missed steps (§42.3)
-- ---------------------------------------------------------------------
create function private.step_misses(p_kid uuid)
returns int
language plpgsql
set search_path = ''
as $$
declare
  v_k     public.homework_kids;
  v_today date := public.today_local();
  v_now   timestamptz := private.now();
  v_on    boolean;
  v_a     public.assignments;
  v_n     int;
  v_want  int;
  v_free  int;
  v_took  int := 0;
begin
  select * into v_k from public.homework_kids k where k.kid_id = p_kid for update;
  if v_k.kid_id is null then
    return 0;
  end if;
  v_on := v_k.active and v_k.points_on and v_k.pts_step_miss > 0 and v_k.pts_step_miss_max > 0;
  for v_a in
    select a.* from public.assignments a
    where a.kid_id = p_kid and a.status = 'open' and a.miss_at is null
      and a.due_date is not null and a.due_date < v_today
    order by a.due_date, a.id
    for update of a
  loop
    update public.assignments a set miss_at = v_now where a.id = v_a.id;
    continue when not v_on;
    select count(*)::int into v_n from public.homework_steps s
    where s.assignment_id = v_a.id and s.done_at is null;
    continue when v_n = 0;
    v_want := least(v_n * v_k.pts_step_miss, v_k.pts_step_miss_max);
    select b.balance - b.held into v_free from private.points_balance(p_kid) b;
    v_want := least(v_want, greatest(coalesce(v_free, 0), 0));
    continue when v_want <= 0;
    insert into public.points_ledger (kid_id, at, day, kind, delta, note, who, assignment_id)
    values (p_kid, v_now, v_today, 'step_miss', -v_want,
            left(format('Not ticked by the due date: %s (%s)', v_a.title,
                        case when v_n = 1 then '1 step' else v_n || ' steps' end), 200),
            'Home Hub', v_a.id);
    v_took := v_took + v_want;
  end loop;
  return v_took;
end;
$$;

-- The hourly read counts his missed steps after 0038's work (0038's school_apply moved, unchanged).
alter function private.school_apply(uuid) rename to school_apply_v41;
create function private.school_apply(p_feed uuid)
returns int
language plpgsql
set search_path = ''
as $$
declare
  v_n int;
begin
  v_n := private.school_apply_v41(p_feed);
  perform private.step_misses(f.kid_id) from public.school_feeds f where f.id = p_feed;
  return v_n;
end;
$$;

-- ---------------------------------------------------------------------
-- Grants
-- ---------------------------------------------------------------------
revoke execute on function private.step_misses(uuid)   from public, anon, authenticated;
revoke execute on function private.school_apply(uuid)  from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- Schema version
-- ---------------------------------------------------------------------
-- The Homework page shows the two values only on 42. (create or replace keeps the grants.)
create or replace function public.hub_schema_version()
returns int
language sql
immutable
set search_path = ''
as $$
  select 42;
$$;

commit;
