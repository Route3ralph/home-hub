#!/usr/bin/env bash
# Database tests. Starts a throwaway Postgres, loads the Supabase stand-ins, supabase/schema.sql,
# a v1-era household (v1_data.sql) and supabase/migrations/*.sql in order, then runs each
# tests/db/*.test.sql against its own fresh copy of that database.
# Before that: preflight.sql's checks, each migration's refusal to run twice (or too early), that
# migration 0003 leaves the email, day_text and My day exactly as 0002 made them while no Google
# calendar is set up (same_output.sql), that migration 0004 leaves every event on the wall as
# 0003 made it while no meal is planned (step 5c), and that migration 0005 leaves the email,
# day_text and My day exactly as 0004 made them while homework is off for everyone (step 5d), and
# migration 0006 too, with school links and their items in that household (step 5d), and that with
# homework on and no school link 0006 leaves My day, his homework view and Pat's as 0005 made them (step 5e),
# and 0007 (the coach view) too while it is off, as 0007 leaves every link (5d, 5e); turning it on for a link
# adds one key to that link's view and changes nothing else (step 5f); and that migration 0008 changes only the
# school status card's first-import check and what a removed link added again keeps of its last read (its refusals,
# its undo, and "same status card"); and that migration 0009 keys the school items by what they are, not by
# Blackbaud's UIDs, and makes the copies a database at 0008 has one row an item (its refusals, its undo, the live
# database's shape: 54 rows of 18 assignments and 570 of 285 classes, and "same views" where there were no copies); and that
# migration 0010 (Hearth people) refuses what it should (twice, too early, set back to 9, a half-applied shape, during a
# calendar run), leaves every answer as 0009 made it while no calendar is sorted (step 5g), holds back a calendar run that
# begins while it runs, and can be undone (hub_09 is the database at 0009).
# Prints one "PASS  name" or "FAIL  name  (detail)" line per check, then the totals,
# and exits non-zero if anything failed.
# Needs the PostgreSQL 16 server binaries (PG_BIN overrides where they are); cluster.sh starts
# the throwaway server (as the postgres user when run as root, since initdb refuses root).
#
# A test file starts with "\ir roles.sql" (and "\ir fixtures.sql" for the shared v2 household),
# switches who it runs as with lines like ":as_admin" or ":as_anon", pins the clock with
# "set hub.now = '…'", and checks with test.is, test.ok, test.throws and test.matrix (lib.sql).
set -u
cd "$(dirname "$0")/../.."
# The throwaway server, and the sql / quiet helpers (shared with tests/contract/check.sh).
source tests/db/cluster.sh

pass=0
fail=0
report() { # "PASS  name" or "FAIL  name  (detail)"
  echo "$1"
  if [[ $1 == PASS* ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); fi
}

# 1. The v1 database, as it is live today.
sql -d postgres -c 'create database hub_v1'
if ! quiet -d hub_v1 -f tests/db/standins.sql -f supabase/schema.sql -f tests/db/v1_data.sql >"$dir/load.log" 2>&1; then
  report "FAIL  load schema.sql  ($(tail -n 1 "$dir/load.log"))"
  exit 1
fi

# 2. preflight.sql passes on it (every row ok).
bad=$(quiet -d hub_v1 -A -t -F ' | ' -f supabase/preflight.sql 2>&1 | grep -v ' | t | ' || true)
if [[ -z $bad ]]; then report "PASS  preflight passes on the v1 database"
else report "FAIL  preflight passes on the v1 database  ($(echo "$bad" | tr '\n' ';'))"; fi

# 3. The migrations, in order.
sql -d postgres -c 'create database hub template hub_v1'
for m in supabase/migrations/*.sql; do
  if quiet -d hub -f "$m" >"$dir/load.log" 2>&1; then report "PASS  migration $(basename "$m") applies"
  else report "FAIL  migration $(basename "$m") applies  ($(tail -n 1 "$dir/load.log"))"; exit 1; fi
done

# 4. preflight.sql flags a database that already has v2; the migration refuses to run twice.
bad=$(quiet -d hub -A -t -F ' | ' -f supabase/preflight.sql 2>&1 | grep -c ' | f | ' || true)
if [[ $bad -gt 0 ]]; then report "PASS  preflight flags a database that already has v2"
else report "FAIL  preflight flags a database that already has v2  (every check passed)"; fi
sql -d postgres -c 'create database hub_again template hub'
out=$(quiet -d hub_again -f supabase/migrations/0002_home_hub_v2.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0002 refuses to run twice"
else report "FAIL  migration 0002 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_again -f supabase/migrations/0003_google_calendar.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0003 refuses to run twice"
else report "FAIL  migration 0003 refuses to run twice  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_v1_again template hub_v1'
out=$(quiet -d hub_v1_again -f supabase/migrations/0003_google_calendar.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.calendars')") ]]; then
  report "PASS  migration 0003 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0003 refuses to run on a v1 database  (${out:0:200})"; fi
out=$(quiet -d hub_again -f supabase/migrations/0004_meals_and_shopping.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0004 refuses to run twice"
else report "FAIL  migration 0004 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0004_meals_and_shopping.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.meals')") ]]; then
  report "PASS  migration 0004 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0004 refuses to run on a v1 database  (${out:0:200})"; fi
out=$(quiet -d hub_again -f supabase/migrations/0005_homework.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0005 refuses to run twice"
else report "FAIL  migration 0005 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0005_homework.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.homework_kids')") ]]; then
  report "PASS  migration 0005 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0005 refuses to run on a v1 database  (${out:0:200})"; fi
# A database where the owner turned v1.2 off as docs/v1.2-kitchen.md §15 says (both switches
# off, hub_schema_version() set back to 3): running 0004 again says so, and changes nothing.
sql -d postgres -c 'create database hub_set_back template hub'
quiet -d hub_set_back >/dev/null <<'SQL'
update public.household set helper_list = 'off', meals_on_wall = false;
create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as $$ select 3 $$;
SQL
out=$(quiet -d hub_set_back -f supabase/migrations/0004_meals_and_shopping.sql 2>&1)
got=$(quiet -d hub_set_back -A -t -c "select public.hub_schema_version() || ' ' || (select count(*) from pg_proc where proname in ('digest_for_v3', 'calendar_desired_v3'))")
if [[ $out == *"set back to 3"* && $got == "3 2" ]]; then
  report "PASS  migration 0004 on a database set back to 3: says so (\"set back to 3\"), and changes nothing"
else report "FAIL  migration 0004 on a database set back to 3  (${out:0:200}; version and _v3 functions: $got)"; fi
# The same for 0005: v1.3 turned off as docs/v1.3-homework.md §16.3 says (homework and the AI off,
# hub_schema_version() set back to 4). Running 0005 again says so, and changes nothing.
sql -d postgres -c 'create database hub_set_back_4 template hub'
quiet -d hub_set_back_4 >/dev/null <<'SQL'
update public.homework_kids set active = false;
update public.household set homework_ai = false;
create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as $$ select 4 $$;
SQL
catalog() { quiet -d hub_set_back_4 -A -t -c "select count(*) || ' ' || md5(string_agg(p.oid::regprocedure::text || md5(p.prosrc), ',' order by p.oid::regprocedure::text)) from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)"; }
before=$(catalog)
out=$(quiet -d hub_set_back_4 -f supabase/migrations/0005_homework.sql 2>&1)
got=$(quiet -d hub_set_back_4 -A -t -c "select public.hub_schema_version()")
if [[ $out == *"set back to 4"* && $got == "4" && $(catalog) == "$before" ]]; then
  report "PASS  migration 0005 on a database set back to 4: says so (\"set back to 4\"), and changes nothing"
else report "FAIL  migration 0005 on a database set back to 4  (${out:0:200}; version: $got)"; fi
# 0006 (the school feed) refuses to run twice, and on a v1 database.
out=$(quiet -d hub_again -f supabase/migrations/0006_homework_school.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0006 refuses to run twice"
else report "FAIL  migration 0006 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0006_homework_school.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.school_feeds')") ]]; then
  report "PASS  migration 0006 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0006 refuses to run on a v1 database  (${out:0:200})"; fi
# A database where the owner set the school feed back as docs/v1.3-homework.md §16.5 says (hub_schema_version()
# set back to 5): running 0006 again says so, and changes nothing.
sql -d postgres -c 'create database hub_set_back_5 template hub'
quiet -d hub_set_back_5 >/dev/null <<'SQL'
create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as $$ select 5 $$;
SQL
catalog_of() { quiet -d "$1" -A -t -c "select count(*) || ' ' || md5(string_agg(p.oid::regprocedure::text || md5(p.prosrc), ',' order by p.oid::regprocedure::text)) from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)"; }
before=$(catalog_of hub_set_back_5)
out=$(quiet -d hub_set_back_5 -f supabase/migrations/0006_homework_school.sql 2>&1)
got=$(quiet -d hub_set_back_5 -A -t -c "select public.hub_schema_version()")
if [[ $out == *"set back to 5"* && $got == "5" && $(catalog_of hub_set_back_5) == "$before" ]]; then
  report "PASS  migration 0006 on a database set back to 5: says so (\"set back to 5\"), and changes nothing"
else report "FAIL  migration 0006 on a database set back to 5  (${out:0:200}; version: $got)"; fi
# 0007 (the coach view) refuses to run twice, and on a v1 database.
out=$(quiet -d hub_again -f supabase/migrations/0007_homework_coach.sql 2>&1)
if [[ $out == *"already installed"* ]]; then report "PASS  migration 0007 refuses to run twice"
else report "FAIL  migration 0007 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0007_homework_coach.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.coach_notes')") ]]; then
  report "PASS  migration 0007 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0007 refuses to run on a v1 database  (${out:0:200})"; fi
# A database where the owner set the coach view back as docs/v1.3-homework.md §20.7 says (every link's coach view off,
# hub_schema_version() set back to 6): running 0007 again says so, and changes nothing.
sql -d postgres -c 'create database hub_set_back_6 template hub'
quiet -d hub_set_back_6 >/dev/null <<'SQL'
update public.tutor_links set coach = false;
create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as $$ select 6 $$;
SQL
before=$(catalog_of hub_set_back_6)
out=$(quiet -d hub_set_back_6 -f supabase/migrations/0007_homework_coach.sql 2>&1)
got=$(quiet -d hub_set_back_6 -A -t -c "select public.hub_schema_version()")
if [[ $out == *"set back to 6"* && $got == "6" && $(catalog_of hub_set_back_6) == "$before" ]]; then
  report "PASS  migration 0007 on a database set back to 6: says so (\"set back to 6\"), and changes nothing"
else report "FAIL  migration 0007 on a database set back to 6  (${out:0:200}; version: $got)"; fi

# The database with migration 0002 only, as it is live before 0003 (steps 5 and 5b).
sql -d postgres -c 'create database hub_02 template hub_v1'
if ! quiet -d hub_02 -f supabase/migrations/0002_home_hub_v2.sql >"$dir/load.log" 2>&1; then
  report "FAIL  migration 0002 applies to hub_02  ($(tail -n 1 "$dir/load.log"))"; exit 1
fi
# Migration 0004 refuses a database without 0003 ("Google Calendar (migration 0003) isn't installed").
sql -d postgres -c 'create database hub_02_again template hub_02'
out=$(quiet -d hub_02_again -f supabase/migrations/0004_meals_and_shopping.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_02_again -A -t -c "select to_regclass('public.meals')") ]]; then
  report "PASS  migration 0004 refuses to run without 0003, and changes nothing"
else report "FAIL  migration 0004 refuses to run without 0003  (${out:0:200})"; fi
# Migration 0005 refuses a database without 0004: one at 0002 and one at 0003 ("… (migration 0004) isn't installed").
out=$(quiet -d hub_02_again -f supabase/migrations/0005_homework.sql 2>&1)
if [[ $out == *"(migration 0004) isn't installed"* ]] && [[ -z $(quiet -d hub_02_again -A -t -c "select to_regclass('public.homework_kids')") ]]; then
  report "PASS  migration 0005 refuses to run on a database at 0002, and changes nothing"
else report "FAIL  migration 0005 refuses to run on a database at 0002  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_03_again template hub_02'
quiet -d hub_03_again -f supabase/migrations/0003_google_calendar.sql >/dev/null 2>&1
out=$(quiet -d hub_03_again -f supabase/migrations/0005_homework.sql 2>&1)
if [[ $out == *"(migration 0004) isn't installed"* ]] && [[ -z $(quiet -d hub_03_again -A -t -c "select to_regclass('public.homework_kids')") ]] \
   && [[ $(quiet -d hub_03_again -A -t -c "select public.hub_schema_version()") == 3 ]]; then
  report "PASS  migration 0005 refuses to run without 0004 (a database at 0003), and changes nothing"
else report "FAIL  migration 0005 refuses to run without 0004  (${out:0:200})"; fi
# Migration 0006 refuses a database without 0005: one at 0003 and one at 0004 ("Homework (migration 0005) isn't installed").
out=$(quiet -d hub_03_again -f supabase/migrations/0006_homework_school.sql 2>&1)
if [[ $out == *"(migration 0005) isn't installed"* ]] && [[ -z $(quiet -d hub_03_again -A -t -c "select to_regclass('public.school_feeds')") ]]; then
  report "PASS  migration 0006 refuses to run on a database at 0003, and changes nothing"
else report "FAIL  migration 0006 refuses to run on a database at 0003  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_04_again template hub_03_again'
quiet -d hub_04_again -f supabase/migrations/0004_meals_and_shopping.sql >/dev/null 2>&1
out=$(quiet -d hub_04_again -f supabase/migrations/0006_homework_school.sql 2>&1)
if [[ $out == *"(migration 0005) isn't installed"* ]] && [[ -z $(quiet -d hub_04_again -A -t -c "select to_regclass('public.school_feeds')") ]] \
   && [[ $(quiet -d hub_04_again -A -t -c "select public.hub_schema_version()") == 4 ]]; then
  report "PASS  migration 0006 refuses to run without 0005 (a database at 0004), and changes nothing"
else report "FAIL  migration 0006 refuses to run without 0005  (${out:0:200})"; fi
# Migration 0007 refuses a database without 0006: one at 0004 and one at 0005 ("The school feed (migration 0006) isn't installed").
out=$(quiet -d hub_04_again -f supabase/migrations/0007_homework_coach.sql 2>&1)
if [[ $out == *"(migration 0006) isn't installed"* ]] && [[ -z $(quiet -d hub_04_again -A -t -c "select to_regclass('public.coach_notes')") ]]; then
  report "PASS  migration 0007 refuses to run on a database at 0004, and changes nothing"
else report "FAIL  migration 0007 refuses to run on a database at 0004  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_05_again template hub_04_again'
quiet -d hub_05_again -f supabase/migrations/0005_homework.sql >/dev/null 2>&1
out=$(quiet -d hub_05_again -f supabase/migrations/0007_homework_coach.sql 2>&1)
if [[ $out == *"(migration 0006) isn't installed"* ]] && [[ -z $(quiet -d hub_05_again -A -t -c "select to_regclass('public.coach_notes')") ]] \
   && [[ $(quiet -d hub_05_again -A -t -c "select public.hub_schema_version() || ' ' || (select count(*) from pg_attribute where attrelid = 'public.tutor_links'::regclass and attname = 'coach')") == "5 0" ]]; then
  report "PASS  migration 0007 refuses to run without 0006 (a database at 0005), and changes nothing"
else report "FAIL  migration 0007 refuses to run without 0006  (${out:0:200})"; fi
# 0007 on a database with tasks, events and task entries already there (docs/v1.3-homework.md §20.2): the tasks and
# events take 0007's time as their people_changed_at / responsible_changed_at (so the coach view takes none of their
# earlier days for his), without a save (updated_at as it was); the entries already there have no stamp; a task or
# event made afterwards has no time, and an entry written afterwards takes its task's person.
sql -d postgres -c 'create database hub_06_stamps template hub_05_again'
quiet -d hub_06_stamps -f supabase/migrations/0006_homework_school.sql >/dev/null 2>&1
quiet -d hub_06_stamps >/dev/null <<'SQL'
insert into public.tasks (title, responsible_id, due_date, updated_at) select 'Old chore', id, current_date, '2026-01-02 03:04+00' from public.people where name = 'Sam';
insert into public.events (title, start_date, responsible_id, updated_at) select 'Old class', current_date, id, '2026-01-02 03:04+00' from public.people where name = 'Sam';
insert into public.task_log (task_id, occurrence, status) select id, current_date, 'done' from public.tasks where title = 'Old chore';
SQL
t0=$(quiet -d hub_06_stamps -A -t -c "select now()")
out=$(quiet -d hub_06_stamps -f supabase/migrations/0007_homework_coach.sql 2>&1)
got=$(quiet -d hub_06_stamps -A -t <<SQL
insert into public.tasks (title, responsible_id) select 'New chore', id from public.people where name = 'Sam';
insert into public.events (title, start_date) values ('New class', current_date);
insert into public.task_log (task_id, occurrence, status) select id, current_date, 'skipped' from public.tasks where title = 'Old chore';
select (t.responsible_changed_at >= '$t0') || ' ' || (e.people_changed_at >= '$t0') || ' ' || (t.updated_at = '2026-01-02 03:04+00') || ' '
       || (e.updated_at = '2026-01-02 03:04+00') || ' ' || (select count(*) from public.tasks where title = 'New chore' and responsible_changed_at is null) || ' '
       || (select count(*) from public.events where title = 'New class' and people_changed_at is null) || ' '
       || (select string_agg(l.status || ':' || (l.responsible_id is not distinct from t.responsible_id), ',' order by l.seq) from public.task_log l where l.task_id = t.id)
from public.tasks t, public.events e where t.title = 'Old chore' and e.title = 'Old class';
SQL
)
if [[ $got == "true true true true 1 1 done:false,skipped:true" ]]; then
  report "PASS  migration 0007 stamps the tasks and events already there with its time, without saving them; earlier task entries have no stamp, later ones their task's person"
else report "FAIL  migration 0007 stamps the tasks and events already there  (${out:0:200}; got $got)"; fi

# 0008 (the first-import check's past items) refuses to run twice, on a v1 database, and without 0007 (at 0005 and
# at 0006): each says why, and changes nothing.
# (hub_again is a copy of a fresh install, at 22 since 0022.)
out=$(quiet -d hub_again -f supabase/migrations/0008_school_check.sql 2>&1)
if [[ $out == *"already installed"* ]] && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0008 refuses to run twice"
else report "FAIL  migration 0008 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0008_school_check.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0008 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0008 refuses to run on a v1 database  (${out:0:200})"; fi
before=$(catalog_of hub_05_again)
out=$(quiet -d hub_05_again -f supabase/migrations/0008_school_check.sql 2>&1)
if [[ $out == *"(migration 0007) isn't installed"* ]] && [[ $(catalog_of hub_05_again) == "$before" ]] \
   && [[ $(quiet -d hub_05_again -A -t -c "select public.hub_schema_version()") == 5 ]]; then
  report "PASS  migration 0008 refuses to run on a database at 0005, and changes nothing"
else report "FAIL  migration 0008 refuses to run on a database at 0005  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_06_only template hub_05_again'
quiet -d hub_06_only -f supabase/migrations/0006_homework_school.sql >/dev/null 2>&1
before=$(catalog_of hub_06_only)
out=$(quiet -d hub_06_only -f supabase/migrations/0008_school_check.sql 2>&1)
if [[ $out == *"(migration 0007) isn't installed"* ]] && [[ $(catalog_of hub_06_only) == "$before" ]] \
   && [[ $(quiet -d hub_06_only -A -t -c "select public.hub_schema_version()") == 6 ]]; then
  report "PASS  migration 0008 refuses to run without 0007 (a database at 0006), and changes nothing"
else report "FAIL  migration 0008 refuses to run without 0007  (${out:0:200})"; fi
# ... and on a database at 0007 that isn't as 0007 left it, where what 0008 replaces or reads is missing: the status
# card's function, Add link's (set_school_feed), the column that marks an item gone from the school site, or the
# table that keeps a link's address.
n=0
for broken in 'drop function public.school_feed_status(uuid)' 'drop function public.set_school_feed(uuid, text, text)' \
              'alter table public.school_items drop column gone_at' 'drop table private.school_feed_urls'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_07_shape$n template hub_06_stamps"
  quiet -d "hub_07_shape$n" -c "$broken" >/dev/null
  before=$(catalog_of "hub_07_shape$n")
  out=$(quiet -d "hub_07_shape$n" -f supabase/migrations/0008_school_check.sql 2>&1)
  if [[ $out == *"isn't as migration 0007 left it"* ]] && [[ $(catalog_of "hub_07_shape$n") == "$before" ]] \
     && [[ $(quiet -d "hub_07_shape$n" -A -t -c "select public.hub_schema_version()") == 7 ]]; then
    report "PASS  migration 0008 refuses a database at 0007 not as 0007 left it ($broken), and changes nothing"
  else report "FAIL  migration 0008 refuses a database at 0007 not as 0007 left it ($broken)  (${out:0:200})"; fi
done
# A database at 0008 (0007's, with 0008; a fresh install is at 9 since 0009), for 0008's undo and 0009's checks.
sql -d postgres -c 'create database hub_08 template hub_06_stamps'
if ! quiet -d hub_08 -f supabase/migrations/0008_school_check.sql >"$dir/load.log" 2>&1; then
  report "FAIL  migration 0008 applies to hub_08  ($(tail -n 1 "$dir/load.log"))"
fi
# Undo, as docs/v1.3-homework.md §16.7 says: 0006's school_feed_status and set_school_feed again (their create
# function … $$; blocks from 0006, with create or replace) and hub_schema_version() returning 7. The two functions are
# then 0006's (the same as on a database at 0007, with the same grants), and 0008 runs again, leaving the functions as on
# a database at 0008.
sql -d postgres -c 'create database hub_set_back_7 template hub_08'
{ for f in 'school_feed_status(p_kid uuid)' 'set_school_feed(p_kid uuid, p_kind text, p_url text)'; do
    sed -n "/^create function public\.$f\$/,/^\\$\\$;\$/p" supabase/migrations/0006_homework_school.sql \
      | sed '1s/^create function/create or replace function/'
  done
  echo "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 7 \$\$;"
} >"$dir/undo_0008.sql"
fn_of() { quiet -d "$1" -A -t -c "select string_agg(p.proname || ' ' || md5(p.prosrc) || ' ' || p.prosecdef || ' ' || p.provolatile::text || ' ' || array_to_string(p.proconfig, ',')
                                         || ' ' || has_function_privilege('anon', p.oid, 'execute') || ' ' || has_function_privilege('authenticated', p.oid, 'execute')
                                         || ' ' || has_function_privilege('service_role', p.oid, 'execute'), ' | ' order by p.proname)
                                  from pg_proc p where p.oid in ('public.school_feed_status(uuid)'::regprocedure, 'public.set_school_feed(uuid,text,text)'::regprocedure)"; }
undo=$(quiet -d hub_set_back_7 -f "$dir/undo_0008.sql" 2>&1)
v07=$(fn_of hub_06_stamps)
got_undo="$(quiet -d hub_set_back_7 -A -t -c "select public.hub_schema_version()") $([[ -n $v07 && $(fn_of hub_set_back_7) == "$v07" ]] && echo same-as-0007)"
out=$(quiet -d hub_set_back_7 -f supabase/migrations/0008_school_check.sql 2>&1)
got_again="$(quiet -d hub_set_back_7 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_set_back_7) == "$(catalog_of hub_08)" && -n $(fn_of hub_08) && $(fn_of hub_set_back_7) == "$(fn_of hub_08)" ]] && echo same-as-0008)"
if [[ -z $undo && $got_undo == "7 same-as-0007" && -z $out && $got_again == "8 same-as-0008" ]]; then
  report "PASS  migration 0008's undo: 0006's status card and Add link back, schema 7; then 0008 runs again, as on a database at 0008"
else report "FAIL  migration 0008's undo  (undo: ${undo:0:150}; then: $got_undo; again: ${out:0:150} $got_again)"; fi
# Same output: on a database at 0007 with school links (as 5d's), 0008 changes only the status card's check: every
# other key of every kid's card is as before; a link with five or more items to come gets the same five, each with
# past: false; a link whose items are all past gets its five latest (it had none); a checked link still none.
sql -d postgres -c 'create database hub_07_school template hub_06_stamps'
quiet -d hub_07_school >"$dir/load.log" 2>&1 <<'SQL'
insert into public.people (name, role, sort_order) values ('Taylor', 'kid', 3), ('Robin', 'kid', 4), ('Riley', 'kid', 5);
insert into public.homework_kids (kid_id, active) select id, true from public.people where name in ('Taylor', 'Robin', 'Riley');
insert into public.school_feeds (id, kid_id, kind, host, url_end, checked, last_ok_at, last_count, next_at)
select f.id::uuid, p.id, f.kind, 'academy.school.example', f.url_end, f.checked, '2026-11-02 13:00+00', 7, '2026-11-02 13:50+00'
from (values ('f0000000-0000-4000-8000-000000000001', 'Taylor', 'assignments', 'a1b2', false), ('f0000000-0000-4000-8000-000000000002', 'Taylor', 'schedule', 'c3d4', false),
             ('f0000000-0000-4000-8000-000000000003', 'Robin', 'assignments', 'e5f6', true), ('f0000000-0000-4000-8000-000000000004', 'Riley', 'assignments', 'g7h8', false))
     f (id, name, kind, url_end, checked)
join public.people p on p.name = f.name;
insert into public.assignments (id, kid_id, title, due_date, added_by)
select a.id::uuid, p.id, a.title, a.due::date, 'school' from (values ('a0000000-0000-4000-8000-000000000011', 'Lab write-up', '2026-11-05'),
                                                         ('a0000000-0000-4000-8000-000000000012', 'Old essay', '2026-11-03')) a (id, title, due)
join public.people p on p.name = 'Robin';
insert into public.school_items (feed_id, key, has_uid, title, subject, first_day, last_day, due_date, hidden, gone_at, assignment_id, made_at, applied,
                                 first_seen_at, last_seen_at)
select i.feed::uuid, md5(i.title), true, i.title, 'English', i.due::date, i.due::date, i.due::date, i.hidden, i.gone::timestamptz, i.asg::uuid,
       case when i.asg is not null then '2026-10-30 12:00+00'::timestamptz end,
       case when i.asg is not null then jsonb_build_object('title', i.title, 'subject', 'English', 'due_date', i.applied_due, 'details', null) end,
       '2026-10-20 12:00+00', '2026-11-02 13:00+00'
from (values
  -- Taylor's link, not checked: seven to come, two past, and one gone from the school site that would be first.
  ('f0000000-0000-4000-8000-000000000001', 'Read chapter 5', '2026-11-03', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Lab report', '2026-11-04', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Map quiz', '2026-11-05', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Poem', '2026-11-06', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Essay outline', '2026-11-09', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Spelling test', '2026-11-10', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Science fair form', '2026-11-12', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Reading log', '2026-10-30', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Worksheet', '2026-10-29', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000001', 'Old quiz', '2026-11-02', false, '2026-11-01 12:00+00', null, null),
  -- Robin's link, checked: one new, one hidden, one made homework whose date the school moved, one made homework gone.
  ('f0000000-0000-4000-8000-000000000003', 'Vocabulary quiz', '2026-11-04', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000003', 'Map project', '2026-11-06', true, null, null, null),
  ('f0000000-0000-4000-8000-000000000003', 'Lab write-up', '2026-11-09', false, null, 'a0000000-0000-4000-8000-000000000011', '2026-11-05'),
  ('f0000000-0000-4000-8000-000000000003', 'Old essay', '2026-11-03', false, '2026-11-01 12:00+00', 'a0000000-0000-4000-8000-000000000012', '2026-11-03'),
  -- Riley's link, not checked: everything past (read over a break).
  ('f0000000-0000-4000-8000-000000000004', 'Book report', '2026-10-20', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Fractions', '2026-10-22', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Lab safety', '2026-10-25', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Vocabulary list', '2026-10-27', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Poem recital', '2026-10-28', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Map of Europe', '2026-10-30', false, null, null, null),
  ('f0000000-0000-4000-8000-000000000004', 'Unit review', '2026-11-01', false, null, null, null)
) i (feed, title, due, hidden, gone, asg, applied_due);
insert into public.school_items (feed_id, key, has_uid, title, starts_at, ends_at, first_seen_at, last_seen_at)
values ('f0000000-0000-4000-8000-000000000002', md5('orchestra'), true, 'Orchestra rehearsal', '2026-11-03 21:00+00', '2026-11-03 21:45+00', now(), now());
SQL
[[ $? -ne 0 ]] && report "FAIL  same status card: loading school data  ($(grep -m 1 ERROR "$dir/load.log" || tail -n 1 "$dir/load.log"))"
cards() { # every person's status card, as Alex, on Mon Nov 2 at 9am
  quiet -d hub_07_school -A -t <<'SQL'
set hub.now = '2026-11-02 09:00 America/New_York';
set request.jwt.claims = '{"role": "authenticated", "email": "alex@example.com"}';
set role authenticated;
select jsonb_object_agg(p.name, public.school_feed_status(p.id)) from public.people p;
SQL
}
before=$(cards)
out=$(quiet -d hub_07_school -f supabase/migrations/0008_school_check.sql 2>&1)
got=$(quiet -d hub_07_school -A -t -v before="$before" <<'SQL'
set hub.now = '2026-11-02 09:00 America/New_York';
set request.jwt.claims = '{"role": "authenticated", "email": "alex@example.com"}';
set role authenticated;
with b as (select key as name, nullif(value, 'null') as s from jsonb_each(:'before'::jsonb)),
     a as (select p.name, public.school_feed_status(p.id) as s from public.people p),
     t as (select a.s -> 'check' as now, b.s -> 'check' as was from a join b using (name) where name = 'Taylor'),
     r as (select a.s -> 'check' as now, b.s -> 'check' as was from a join b using (name) where name = 'Riley'),
     o as (select b.s as was, a.s -> 'check' as now from a join b using (name) where name = 'Robin')
select (select count(*) from b) || ' ' || (select count(*) from b where s is not null) || ' '
       || (select bool_and((a.s - 'check') is not distinct from (b.s - 'check')) from a join b using (name)) || ' '
       || (select string_agg(x ->> 'title', ',' order by n) from t, jsonb_array_elements(t.was) with ordinality j (x, n)) || ' '
       || (select (select jsonb_agg(x - 'past' order by n) from jsonb_array_elements(t.now) with ordinality j (x, n)) = t.was
                  and (select bool_and(x -> 'past' = 'false') from jsonb_array_elements(t.now) x) from t) || ' '
       || (select jsonb_array_length(r.was) || ' ' || (select string_agg((x ->> 'due_date') || ':' || (x ->> 'past'), ',' order by n)
                                                       from jsonb_array_elements(r.now) with ordinality j (x, n)) from r) || ' '
       || (select jsonb_array_length(o.was -> 'new') || ',' || jsonb_array_length(o.was -> 'hidden') || ',' || jsonb_array_length(o.was -> 'moved') || ','
                  || jsonb_array_length(o.was -> 'gone') || ',' || jsonb_array_length(o.was -> 'feeds') || ' ' || (o.was -> 'check')::text || ' ' || o.now::text from o);
SQL
)
want="5 3 true Read chapter 5,Lab report,Map quiz,Poem,Essay outline true 0 2026-10-25:true,2026-10-27:true,2026-10-28:true,2026-10-30:true,2026-11-01:true 1,1,1,1,1 [] []"
if [[ -z $out && $got == "$want" ]]; then
  report "PASS  same status card: 0008 changes only the check (past: false on five to come, the five latest for a link with none to come)"
else report "FAIL  same status card: 0008 changes only the check  (${out:0:150}; got ${got:0:400}; want $want)"; fi

# 0009 (the school items' keys: Blackbaud's UIDs change every hour or two) refuses to run twice, on a v1 database,
# without 0008 (at 0006 and at 0007), and on a database at 0008 that isn't as 0008 left it: each says why, and
# changes nothing.
out=$(quiet -d hub_again -f supabase/migrations/0009_school_keys.sql 2>&1)
if [[ $out == *"already installed"* ]] && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0009 refuses to run twice"
else report "FAIL  migration 0009 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f supabase/migrations/0009_school_keys.sql 2>&1)
if [[ $out == *"isn't installed"* ]] && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0009 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0009 refuses to run on a v1 database  (${out:0:200})"; fi
before=$(catalog_of hub_06_only)
out=$(quiet -d hub_06_only -f supabase/migrations/0009_school_keys.sql 2>&1)
if [[ $out == *"(migration 0008) isn't installed"* ]] && [[ $(catalog_of hub_06_only) == "$before" ]] \
   && [[ $(quiet -d hub_06_only -A -t -c "select public.hub_schema_version()") == 6 ]]; then
  report "PASS  migration 0009 refuses to run on a database at 0006, and changes nothing"
else report "FAIL  migration 0009 refuses to run on a database at 0006  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_07_only template hub_06_stamps'
before=$(catalog_of hub_07_only)
out=$(quiet -d hub_07_only -f supabase/migrations/0009_school_keys.sql 2>&1)
if [[ $out == *"(migration 0008) isn't installed"* ]] && [[ $(catalog_of hub_07_only) == "$before" ]] \
   && [[ $(quiet -d hub_07_only -A -t -c "select public.hub_schema_version()") == 7 ]]; then
  report "PASS  migration 0009 refuses to run without 0008 (a database at 0007), and changes nothing"
else report "FAIL  migration 0009 refuses to run without 0008  (${out:0:200})"; fi
# ... on hub_08 (a database at 0008, above) not as 0008 left it, where what 0009 replaces, locks or reads is missing: the
# functions it replaces (private.school_rows, public.school_store), the columns it rekeys (school_items.has_uid) and
# reads (school_feeds.last_ok_at), a helper school_rows calls (private.safe_instant), or the read job's lease it locks
# (private.school_sync: the friendly refusal, not "relation does not exist").
n=0
for broken in 'drop function private.school_rows(text, jsonb, text, int, date)' 'drop function public.school_store(uuid, uuid, jsonb, text, int)' \
              'alter table public.school_items drop column has_uid' 'alter table public.school_feeds drop column last_ok_at' \
              'drop function private.safe_instant(text)' 'drop table private.school_sync'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_08_shape$n template hub_08"
  quiet -d "hub_08_shape$n" -c "$broken" >/dev/null
  before=$(catalog_of "hub_08_shape$n")
  out=$(quiet -d "hub_08_shape$n" -f supabase/migrations/0009_school_keys.sql 2>&1)
  if [[ $out == *"isn't as migration 0008 left it"* ]] && [[ $(catalog_of "hub_08_shape$n") == "$before" ]] \
     && [[ $(quiet -d "hub_08_shape$n" -A -t -c "select public.hub_schema_version()") == 8 ]]; then
    report "PASS  migration 0009 refuses a database at 0008 not as 0008 left it ($broken), and changes nothing"
  else report "FAIL  migration 0009 refuses a database at 0008 not as 0008 left it ($broken)  (${out:0:200})"; fi
done
# A database at 0009 (hub_08, with 0009), as 0009 made hub_08: a fresh install is at 10 since 0010, so 0009's undo starts
# from it, and 0010's refusals and undo are checked on copies of it.
sql -d postgres -c 'create database hub_09 template hub_08'
if ! quiet -d hub_09 -f supabase/migrations/0009_school_keys.sql >"$dir/load.log" 2>&1; then
  report "FAIL  migration 0009 applies to hub_09  ($(tail -n 1 "$dir/load.log"))"
fi
# Undo, as docs/v1.3-homework.md §16.9 says: 0006's school_rows and school_store again (their "create function
# private.school_rows(…)" and "create function public.school_store(…)" blocks, each to its "$$;", with create or
# replace) and hub_schema_version() returning 8. The two are then 0006's (as on a database at 0008, with the same
# grants), and 0009 runs again, leaving the functions as on a database at 0009 (hub_09).
sql -d postgres -c 'create database hub_set_back_8 template hub_09'
{ for f in 'private\.school_rows(p_kind text, p_items jsonb, p_rule text, p_shift int, p_today date)' \
           'public\.school_store(p_run uuid, p_feed uuid, p_items jsonb, p_stop text, p_repeats int default 0)'; do
    sed -n "/^create function $f\$/,/^\\$\\$;\$/p" supabase/migrations/0006_homework_school.sql | sed '1s/^create function/create or replace function/'
  done
  echo "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 8 \$\$;"
} >"$dir/undo_0009.sql"
rows_of() { quiet -d "$1" -A -t -c "select string_agg(p.proname || ' ' || md5(p.prosrc) || ' ' || p.prosecdef || ' ' || p.provolatile::text || ' ' || array_to_string(p.proconfig, ',')
                                           || ' ' || has_function_privilege('anon', p.oid, 'execute') || ' ' || has_function_privilege('authenticated', p.oid, 'execute')
                                           || ' ' || has_function_privilege('service_role', p.oid, 'execute'), ' | ' order by p.proname)
                                    from pg_proc p where p.oid in ('private.school_rows(text,jsonb,text,int,date)'::regprocedure,
                                                                   'public.school_store(uuid,uuid,jsonb,text,int)'::regprocedure)"; }
undo=$(quiet -d hub_set_back_8 -f "$dir/undo_0009.sql" 2>&1)
got_undo="$(quiet -d hub_set_back_8 -A -t -c "select public.hub_schema_version()") $([[ -n $(rows_of hub_08) && $(rows_of hub_set_back_8) == "$(rows_of hub_08)" ]] && echo same-as-0008)"
out=$(quiet -d hub_set_back_8 -f supabase/migrations/0009_school_keys.sql 2>&1)
got_again="$(quiet -d hub_set_back_8 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_set_back_8) == "$(catalog_of hub_09)" && -n $(rows_of hub_09) && $(rows_of hub_set_back_8) == "$(rows_of hub_09)" ]] && echo same-as-hub_09)"
if [[ $(grep -c '^create or replace function' "$dir/undo_0009.sql") == 3 && $(wc -l <"$dir/undo_0009.sql") -gt 150 && -z $undo
      && $got_undo == "8 same-as-0008" && $(rows_of hub_set_back_8 | grep -o ' | ' | wc -l) == 1 && -z $out && $got_again == "9 same-as-hub_09" ]]; then
  report "PASS  migration 0009's undo: 0006's school_rows and school_store back, schema 8; then 0009 runs again, as on a database at 0009 (hub_09)"
else report "FAIL  migration 0009's undo  (undo: ${undo:0:150}; then: $got_undo; again: ${out:0:150} $got_again)"; fi
# The live database's shape (2026-10-31): on 0008, a kid's Assignments link read with 18 assignments whose UIDs all
# change at 19:23 and again at 21:23 UTC (the 20:23 read matched 19:23's), and her Schedule link with 285 classes
# whose UIDs change at 21:23, as hub-jobs stores them (school_begin, school_store, school_finish): 54 rows of
# assignments, three batches of 18, the first gone; 570 of classes, two batches. 0009 leaves 18 and 285, each on the
# school site and the batch seen last, and the next read, with new UIDs again, adds nothing and marks nothing missing.
sql -d postgres -c 'create database hub_08_live template hub_08'
prod_fns() { cat <<'SQL'
create function pg_temp.asg(p_batch text) returns jsonb language sql immutable as $$
  select jsonb_agg(jsonb_build_object('uid', p_batch || '-' || n || '@academy.school.example', 'title', 'Assignment ' || n, 'subject', 'Class ' || (n % 6 + 1),
                                      'first_day', date '2026-11-02' + n % 9, 'last_day', date '2026-11-02' + n % 9) order by n)
  from generate_series(1, 18) n
$$;
create function pg_temp.sched(p_batch text) returns jsonb language sql immutable as $$
  select jsonb_agg(jsonb_build_object('uid', p_batch || '-' || d || '-' || c || '@academy.school.example', 'title', 'Class ' || c,
                                      'starts_at', to_char((timestamptz '2026-11-02 13:00+00' + make_interval(days => d, mins => 30 * c)) at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                                      'ends_at', to_char((timestamptz '2026-11-02 13:25+00' + make_interval(days => d, mins => 30 * c)) at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
                   order by d, c)
  from generate_series(0, 18) d cross join generate_series(1, 15) c
$$;
-- One read of each link at p_now, as hub-jobs stores it; answers "added missing" for each.
create function pg_temp.reads(p_now text, p_asg text, p_sched text) returns text language plpgsql as $$
declare
  b jsonb;
  a jsonb;
  s jsonb;
begin
  perform set_config('hub.now', p_now, false);
  b := public.school_begin(true);
  a := public.school_store((b ->> 'run_id')::uuid, 'f0000000-0000-4000-8000-000000000001', pg_temp.asg(p_asg), null, 0);
  s := public.school_store((b ->> 'run_id')::uuid, 'f0000000-0000-4000-8000-000000000002', pg_temp.sched(p_sched), null, 0);
  perform public.school_finish((b ->> 'run_id')::uuid);
  return concat_ws(' ', a ->> 'added', a ->> 'missing', s ->> 'added', s ->> 'missing');
end;
$$;
SQL
}
live_state() { # the two links' rows, and the status card's first-import check, as Alex
  quiet -d hub_08_live -A -t <<'SQL'
set hub.now = '2026-10-31 21:30+00';
set request.jwt.claims = '{"role": "authenticated", "email": "alex@example.com"}';
select concat_ws(' ', (select count(*) from public.school_items where feed_id = 'f0000000-0000-4000-8000-000000000001'),
                      (select count(*) from public.school_items where feed_id = 'f0000000-0000-4000-8000-000000000001' and gone_at is null and missing = 0),
                      (select count(*) from public.school_items where feed_id = 'f0000000-0000-4000-8000-000000000002'),
                      (select string_agg(x ->> 'title', ',' order by n)
                       from jsonb_array_elements(public.school_feed_status((select id from public.people where name = 'Taylor')) -> 'check') with ordinality t (x, n)));
SQL
}
live_last() { # the ids of each link's batch first seen last (21:23)
  quiet -d hub_08_live -A -t -c "select string_agg(md5(ids), ' ') from (select string_agg(id::text, ',' order by id) as ids from public.school_items
                                 where first_seen_at = '2026-10-31 21:23+00' group by feed_id order by feed_id) x"
}
got_reads=$({ cat <<'SQL'
insert into public.people (name, role, sort_order) values ('Taylor', 'kid', 3);
insert into public.homework_kids (kid_id, active) select id, true from public.people where name = 'Taylor';
insert into public.school_feeds (id, kid_id, kind, host, url_end, next_at)
select f.id::uuid, p.id, f.kind, 'academy.school.example', f.url_end, '2026-10-31 18:00+00'
from (values ('f0000000-0000-4000-8000-000000000001', 'assignments', 'a1b2'), ('f0000000-0000-4000-8000-000000000002', 'schedule', 'c3d4')) f (id, kind, url_end)
cross join public.people p where p.name = 'Taylor';
insert into private.school_feed_urls (feed_id, url) values
  ('f0000000-0000-4000-8000-000000000001', 'https://academy.school.example/podium/feed/iCal.aspx?z=Q1w2E3r4T5y6a1b2'),
  ('f0000000-0000-4000-8000-000000000002', 'https://academy.school.example/podium/feed/iCal.aspx?z=S1s2S3s4S5s6c3d4');
SQL
  prod_fns
  cat <<'SQL'
select concat_ws(' | ', pg_temp.reads('2026-10-31 18:10+00', 'a', 's'), pg_temp.reads('2026-10-31 19:23+00', 'b', 's'),
                        pg_temp.reads('2026-10-31 20:23+00', 'b', 's'), pg_temp.reads('2026-10-31 21:23+00', 'c', 't'));
SQL
} | quiet -d hub_08_live -A -t 2>&1)
live_08=$(live_state)
last_08=$(live_last)
sql -d postgres -c 'create database hub_08_pre9 template hub_08_live'   # for the paste at the same time as a read, below
out=$(quiet -d hub_08_live -f supabase/migrations/0009_school_keys.sql 2>&1)
live_09=$(live_state)
last_09=$(quiet -d hub_08_live -A -t -c "select string_agg(md5(ids), ' ') from (select string_agg(id::text, ',' order by id) as ids from public.school_items group by feed_id order by feed_id) x")
rows_09=$(quiet -d hub_08_live -A -t -c "select count(*) filter (where has_uid) || ' ' || count(*) filter (where key <> md5(case when f.kind = 'assignments'
    then 'title:' || lower(coalesce(i.subject, '')) || E'\n' || lower(i.title) || '|' || to_char(i.first_day, 'YYYY-MM-DD')
    else 'title:' || lower(i.title) || '|' || to_char(i.starts_at at time zone 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS') end))
  || ' ' || bool_and(i.first_seen_at = '2026-10-31 18:10+00') || ' ' || bool_and(i.last_seen_at = '2026-10-31 21:23+00')
  from public.school_items i join public.school_feeds f on f.id = i.feed_id")
next_09=$({ prod_fns; echo "select pg_temp.reads('2026-10-31 22:23+00', 'd', 'u');"; } | quiet -d hub_08_live -A -t 2>&1)
want_reads='18 0 285 0 | 18 18 0 0 | 0 18 0 0 | 18 18 285 285'
if [[ $got_reads == "$want_reads" && $live_08 == "54 18 570 Assignment 18,Assignment 18,Assignment 9,Assignment 9,Assignment 1" && -z $out
      && $live_09 == "18 18 285 Assignment 18,Assignment 9,Assignment 1,Assignment 10,Assignment 11" && -n $last_08 && $last_09 == "$last_08"
      && $rows_09 == "0 0 true true" && $next_09 == "0 0 0 0" ]]; then
  report "PASS  the live database's shape: on 0008, 54 rows of 18 assignments (the check two lines each of two) and 570 of 285 classes; 0009 leaves 18 and 285, the batch seen last, on their keys; the next read with new UIDs adds 0 and marks 0 missing"
else report "FAIL  the live database's shape  (reads: $got_reads; on 0008: $live_08; 0009: ${out:0:150}; on 0009: $live_09; rows: $rows_09; kept the last batch: $([[ $last_09 == "$last_08" ]] && echo yes || echo no); next read: $next_09)"; fi
# Same views: on a database at 0008 whose links were read the usual way, one row an item (the "same status card"
# household above, its items marked gone last seen before their link's last good read, as a read leaves them), 0009
# changes no answer: every person's status card, homework view and My day, byte for byte.
sql -d postgres -c 'create database hub_08_school template hub_07_school'
quiet -d hub_08_school -c "update public.school_items set last_seen_at = '2026-11-02 12:00+00' where gone_at is not null" >/dev/null
views() {
  quiet -d hub_08_school -A -t <<'SQL'
set hub.now = '2026-11-02 09:00 America/New_York';
select set_config('request.jwt.claims', '{"role": "authenticated", "email": "alex@example.com"}', false);
select p.name || ' = ' || coalesce(public.school_feed_status(p.id)::text, 'null') || ' | ' || coalesce(public.homework_by_token(p.day_token)::text, 'null')
       || ' | ' || coalesce(public.get_person_day(p.day_token)::text, 'null')
from public.people p order by p.name;
SQL
}
views_08=$(views)
out=$(quiet -d hub_08_school -f supabase/migrations/0009_school_keys.sql 2>&1)
views_09=$(views)
keys_09=$(quiet -d hub_08_school -A -t -c "select count(*) || ' ' || count(*) filter (where has_uid) from public.school_items")
if [[ -z $out && $views_08 == *'"moved_to": "2026-11-09"'* && $views_08 == *'"gone": true'* && $views_08 == *'"from_school": [{'* && $views_08 == *'"check": [{'*
      && $views_09 == "$views_08" && $keys_09 == "22 0" ]]; then
  report "PASS  same views: with no new UIDs, 0009 changes no status card, homework view or My day (only the keys, has_uid false on 22 rows)"
else report "FAIL  same views: with no new UIDs, 0009 changes no answer  (${out:0:150}; rows $keys_09; first difference: $(diff <(echo "$views_08") <(echo "$views_09") | head -n 3 | cut -c 1-300 | tr '\n' ' '))"; fi
# Pasted at the same moment as a read or a kid's tap (the hourly read at :23, a Check now, Plan with Pat): 0009 locks
# school_sync, school_feeds and school_items against writes after its self-check, so whatever is under way finishes
# first and the rekey sees it, and whatever starts after waits for 0009 and then keys its items the new way. Each from
# the live database's shape above, at 0008 (hub_08_pre9), with a second session held open by pg_sleep.
race_fns() { prod_fns; cat <<'SQL'
-- Batch p_batch with Assignment 1 moved from Tue Nov 3 to Wed Nov 4 (the school moved its date).
create function pg_temp.asg_moved(p_batch text) returns jsonb language sql immutable as $$
  select jsonb_set(jsonb_set(pg_temp.asg(p_batch), '{0,first_day}', '"2026-11-04"'), '{0,last_day}', '"2026-11-04"')
$$;
-- One read of the Assignments link at p_now; answers "added missing".
create function pg_temp.read1(p_now text, p_items jsonb) returns text language plpgsql as $$
declare
  b jsonb;
  a jsonb;
begin
  perform set_config('hub.now', p_now, false);
  b := public.school_begin(true);
  a := public.school_store((b ->> 'run_id')::uuid, 'f0000000-0000-4000-8000-000000000001', p_items, null, 0);
  perform public.school_finish((b ->> 'run_id')::uuid);
  return concat_ws(' ', a ->> 'added', a ->> 'missing');
end;
$$;
SQL
}
wait_sleep() { # until a session on database $1 is in its pg_sleep (at most 60 s)
  local i
  for ((i = 0; i < 600; i++)); do
    [[ $(quiet -d postgres -A -t -c "select count(*) from pg_stat_activity where datname = '$1' and query like 'select pg_sleep(%'") -gt 0 ]] && return 0
    sleep 0.1
  done
  return 1
}
race_state() { # the Assignments link's rows: count, with a UID, on the school site; and the first-import check
  quiet -d "$1" -A -t <<'SQL'
set hub.now = '2026-10-31 23:30+00';
set request.jwt.claims = '{"role": "authenticated", "email": "alex@example.com"}';
select concat_ws(' ', count(*), count(*) filter (where has_uid), count(*) filter (where gone_at is null and missing = 0),
                 (select string_agg(x ->> 'title', ',' order by n)
                  from jsonb_array_elements(public.school_feed_status((select id from public.people where name = 'Taylor')) -> 'check') with ordinality t (x, n)))
from public.school_items where feed_id = 'f0000000-0000-4000-8000-000000000001';
SQL
}
# (1) A read storing (its school_store's transaction open) when 0009 is pasted: 0009 waits for it, then makes its batch
# one row an item with the others.
sql -d postgres -c 'create database hub_08_race1 template hub_08_pre9'
{ race_fns; cat <<'SQL'
set hub.now = '2026-10-31 22:23+00';
select public.school_begin(true) ->> 'run_id' as run \gset
begin;
select public.school_store(:'run'::uuid, 'f0000000-0000-4000-8000-000000000001', pg_temp.asg('d'), null, 0) is not null;
select pg_sleep(3);
commit;
select public.school_finish(:'run'::uuid);
SQL
} | quiet -d hub_08_race1 -A -t >"$dir/race1.log" 2>&1 &
race=$!
if wait_sleep hub_08_race1; then out=$(quiet -d hub_08_race1 -f supabase/migrations/0009_school_keys.sql 2>&1); else out='the read never started'; fi
wait $race
state1=$(race_state hub_08_race1)
next1=$({ race_fns; echo "select pg_temp.read1('2026-10-31 23:23+00', pg_temp.asg('e'));"; } | quiet -d hub_08_race1 -A -t 2>&1)
want_state='18 0 18 Assignment 18,Assignment 9,Assignment 1,Assignment 10,Assignment 11'
if [[ -z $out && $state1 == "$want_state" && $next1 == "0 0" ]]; then
  report "PASS  0009 pasted while a read is storing: it waits, then the read's batch is one row an item with the rest (18, no UID keys); the next read adds 0 and marks 0 missing"
else report "FAIL  0009 pasted while a read is storing  (0009: ${out:0:150}; read: $(tr '\n' ' ' <"$dir/race1.log" | cut -c 1-150); rows: $state1; next read: $next1)"; fi
# (2) A read that starts while 0009 runs (a copy of 0009 held open before its commit), one due date moved in it: it
# waits for 0009, then keys its items the new way (adds nothing, and the moved one keeps its row).
sql -d postgres -c 'create database hub_08_race2 template hub_08_pre9'
sed 's/^commit;$/select pg_sleep(3);\ncommit;/' supabase/migrations/0009_school_keys.sql >"$dir/0009_slow.sql"
run2=$(quiet -d hub_08_race2 -A -t -c "set hub.now = '2026-10-31 22:23+00'; select public.school_begin(true) ->> 'run_id'")
moved_before=$(quiet -d hub_08_race2 -A -t -c "select id from public.school_items where title = 'Assignment 1' and first_seen_at = '2026-10-31 21:23+00'")
quiet -d hub_08_race2 -A -t -f "$dir/0009_slow.sql" >"$dir/race2.log" 2>&1 &   # (its pg_sleep prints an empty line)
race=$!
if wait_sleep hub_08_race2; then
  got2=$({ race_fns; cat <<SQL
set hub.now = '2026-10-31 22:23+00';
select (r ->> 'added') || ' ' || (r ->> 'missing')
from (select public.school_store('$run2', 'f0000000-0000-4000-8000-000000000001', pg_temp.asg_moved('d'), null, 0) r) x;
select public.school_finish('$run2');
SQL
  } | quiet -d hub_08_race2 -A -t 2>&1)
else got2='0009 never started'; fi
wait $race
out=$(cat "$dir/race2.log")
state2=$(race_state hub_08_race2)
moved_after=$(quiet -d hub_08_race2 -A -t -c "select id || ' ' || first_day from public.school_items where title = 'Assignment 1'")
next2=$({ race_fns; echo "select pg_temp.read1('2026-10-31 23:23+00', pg_temp.asg_moved('e'));"; } | quiet -d hub_08_race2 -A -t 2>&1)
if [[ -z $out && $got2 == "0 0" && $state2 == '18 0 18 Assignment 18,Assignment 9,Assignment 10,Assignment 1,Assignment 11' && -n $moved_before
      && $moved_after == "$moved_before 2026-11-04" && $next2 == "0 0" ]]; then
  report "PASS  a read while 0009 runs: it waits, then adds 0 and marks 0 missing (18 rows, no UID keys); the date the school moved keeps its row; the next read the same"
else report "FAIL  a read while 0009 runs  (0009: ${out:0:150}; read: $got2; rows: $state2; moved: $moved_before -> $moved_after; next read: $next2)"; fi
# (3) Plan with Pat on one of two copies (the link checked) while 0009 is pasted: 0009 waits for it, keeps that copy
# (made an assignment) and deletes the other; his New from school then has each of the other 17 once.
sql -d postgres -c 'create database hub_08_race3 template hub_08_pre9'
quiet -d hub_08_race3 -A -t >/dev/null <<'SQL'
set hub.now = '2026-10-31 22:00+00';
set request.jwt.claims = '{"role": "authenticated", "email": "alex@example.com"}';
select public.check_school_feed('f0000000-0000-4000-8000-000000000001', 'end', 0) is not null;
SQL
copy3=$(quiet -d hub_08_race3 -A -t -c "select id from public.school_items where title = 'Assignment 1' and first_seen_at = '2026-10-31 19:23+00'")
quiet -d hub_08_race3 -A -t >"$dir/race3.log" 2>&1 <<SQL &
set hub.now = '2026-10-31 22:00+00';
begin;
select public.school_item_by_token((select day_token from public.people where name = 'Taylor'), '$copy3', 'with_tutor') ->> 'assignment_id';
select pg_sleep(3);
commit;
SQL
race=$!
if wait_sleep hub_08_race3; then out=$(quiet -d hub_08_race3 -f supabase/migrations/0009_school_keys.sql 2>&1); else out='the tap never started'; fi
wait $race
got3=$(quiet -d hub_08_race3 -A -t <<'SQL'
set hub.now = '2026-10-31 22:30+00';
select concat_ws(' ', (select count(*) from public.assignments where added_by = 'school'),
                      (select count(*) from public.assignments a where a.added_by = 'school'
                       and not exists (select 1 from public.school_items i where i.assignment_id = a.id)),
                      (select string_agg((i.made_at is not null) || ' ' || i.has_uid || ' ' || i.missing || ' ' || (i.gone_at is not null), ',')
                       from public.school_items i where i.title = 'Assignment 1'),
                      (select count(*) || ' ' || count(distinct x ->> 'title') || ' ' || count(*) filter (where x ->> 'title' = 'Assignment 1')
                       from jsonb_array_elements(public.homework_by_token((select day_token from public.people where name = 'Taylor')) -> 'from_school') x));
SQL
)
if [[ -z $out && -n $copy3 && $(head -n 1 "$dir/race3.log") =~ ^[0-9a-f-]{36}$ && $got3 == "1 0 true false 0 false 17 17 0" ]]; then
  report "PASS  0009 pasted while he taps Plan with Pat on a copy: it waits, keeps that copy (made an assignment, on the school site) and deletes the other; New from school has the other 17 once each"
else report "FAIL  0009 pasted while he taps Plan with Pat on a copy  (0009: ${out:0:150}; tap: $(tr '\n' ' ' <"$dir/race3.log" | cut -c 1-150); got $got3; want 1 0 true false 0 false 17 17 0)"; fi

# 0010 (Hearth people, docs/v1.1-google-calendar.md §11) refuses to run twice, on a v1 database, without 0009 (at
# 0008), on a database set back to 9, and on a database at 0009 that isn't as 0009 left it (half-applied hand edits
# included): each says why, and changes nothing.
m10=supabase/migrations/0010_hearth_people.sql
out=$(quiet -d hub_again -f $m10 2>&1)
if [[ $out == *"Hearth people (migration 0010) is already installed (hub_schema_version() is 43)"* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0010 refuses to run twice"
else report "FAIL  migration 0010 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m10 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0009 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.hearth_tags')") ]]; then
  report "PASS  migration 0010 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0010 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_08_again template hub_08'
before=$(catalog_of hub_08_again)
out=$(quiet -d hub_08_again -f $m10 2>&1)
if [[ $out == *"The school items' keys (migration 0009) aren't installed (hub_schema_version() is 8). Run 0009_school_keys.sql first. Nothing was changed."* ]] \
   && [[ $(catalog_of hub_08_again) == "$before" && $(quiet -d hub_08_again -A -t -c "select public.hub_schema_version() || ' ' || (to_regclass('public.hearth_tags') is null)") == "8 true" ]]; then
  report "PASS  migration 0010 refuses to run without 0009 (a database at 0008), and changes nothing"
else report "FAIL  migration 0010 refuses to run without 0009  (${out:0:200})"; fi
# Set back to 9 alone (not an undo, §11.9): the database still sorts while a switch is on. 0010 says so.
sql -d postgres -c 'create database hub_set_back_9 template hub'
quiet -d hub_set_back_9 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 9 \$\$" >/dev/null
before=$(catalog_of hub_set_back_9)
out=$(quiet -d hub_set_back_9 -f $m10 2>&1)
if [[ $out == *"Hearth people (migration 0010) is already installed, but hub_schema_version() was set back to 9. To switch it on again, make hub_schema_version() return 10 (docs/v1.1-google-calendar.md §11.9). Nothing was changed."* ]] \
   && [[ $(catalog_of hub_set_back_9) == "$before" && $(quiet -d hub_set_back_9 -A -t -c "select public.hub_schema_version()") == 9 ]]; then
  report "PASS  migration 0010 on a database set back to 9: says so (\"set back to 9\"), and changes nothing"
else report "FAIL  migration 0010 on a database set back to 9  (${out:0:200})"; fi
# ... and on copies of hub_09 not as 0009 left it: the new columns already there, calendar_read_due answering 9 columns,
# private.google_item missing, or one of 0010's functions already there.
n=0
for broken in 'alter table public.calendars add column sort_by_guest boolean not null default false' \
              "alter table public.google_events add column guests text[] not null default '{}'" \
              'drop function public.calendar_read_due(boolean, int); create function public.calendar_read_due(p_force boolean default false, p_limit int default 10) returns table (calendar_id uuid, google_id text, writes boolean, w_from date, w_to date, time_min timestamptz, time_max timestamptz, tz text, sort_by_guest boolean) language sql set search_path = '"''"' as $$ select null::uuid, null::text, null::boolean, null::date, null::date, null::timestamptz, null::timestamptz, null::text, null::boolean where false $$' \
              'drop function private.google_item(public.google_events, public.calendars)' \
              'create function public.set_hearth_tag(p_id uuid, p_to text, p_person uuid default null) returns jsonb language sql as $$ select null::jsonb $$' \
              'create function private.hearth_tag(p_email text) returns text language sql immutable as $$ select null::text $$'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_09_shape$n template hub_09"
  quiet -d "hub_09_shape$n" -c "$broken" >/dev/null
  before=$(catalog_of "hub_09_shape$n")
  cols=$(quiet -d "hub_09_shape$n" -A -t -c "select count(*) from pg_attribute where attrelid in ('public.calendars'::regclass, 'public.google_events'::regclass) and attnum > 0 and not attisdropped")
  out=$(quiet -d "hub_09_shape$n" -f $m10 2>&1)
  if [[ $out == *"This database isn't as migration 0009 left it. Nothing was changed."* ]] && [[ $(catalog_of "hub_09_shape$n") == "$before" ]] \
     && [[ $(quiet -d "hub_09_shape$n" -A -t -c "select public.hub_schema_version() || ' ' || (to_regclass('public.hearth_tags') is null) || ' ' || (select count(*) from pg_attribute where attrelid in ('public.calendars'::regclass, 'public.google_events'::regclass) and attnum > 0 and not attisdropped)") == "9 true $cols" ]]; then
    report "PASS  migration 0010 refuses a database at 0009 not as 0009 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0010 refuses a database at 0009 not as 0009 left it (${broken:0:90})  (${out:0:200})"; fi
done

# 5g. Migration 0010 replaces google_item, google_for, calendars_tidy and calendar_store_events and makes
#     calendar_read_due again. With no calendar sorted, every answer must be 9's: calendar_fixtures.sql's household
#     at 0009 (hub_g09: the v1 database with 0002 to 0009, as hub_03 to hub_05 are made; hub_06_stamps' rows are dated by
#     the real clock), with Jordan's homework on and Pat's link with the coach view on, Google events read into five
#     calendars (two read-only Family ones, one with Show to kids) with Hearth-shaped and other guests sent for every
#     one, and a copy that gets 0010: both give the same digest_for, day_text, get_person_day, google_items,
#     homework_week, tutor view and coach view JSON for every person and the link over the 14 days around Nov 1;
#     again after a second read with guests on both; and again after, on the copy, Sort by Hearth person is turned on
#     for the read-only Family calendar, a read lists its tags, two are matched, and the switch goes off.
g_data() { cat <<'SQL'
set hub.now = '2026-10-27 09:00 America/New_York';
select set_config('request.jwt.claims', '{"role": "authenticated", "email": "alex@example.com"}', false);
insert into public.homework_kids (kid_id) select id from public.people where name = 'Jordan';
select public.add_homework_time((select id from public.people where name = 'Jordan'), '{1,2,3,4,5}', '16:00', '17:30');
insert into public.tutor_links (kid_id, token, label, expires_on, coach)
select id, 'ab000000000000000000000000000cd9', 'Pat Lee, tutor', '2027-05-01', true from public.people where name = 'Jordan';
insert into public.calendars (google_id, kind, label, writes, for_kids, status, access_role, google_name, read_at, checked_at)
values ('school@example.com', 'family', 'School', false, true, 'ok', 'reader', 'Example School', '2026-10-27 12:55+00', '2026-10-27 12:55+00');
select set_config('request.jwt.claims', '', false);
SQL
}
g_store() { # one read of every calendar, guests sent for every event ($1: 2 adds an event)
  cat <<SQL
set hub.now = '2026-10-27 09:0$1 America/New_York';
create function pg_temp.ev(p_id text, p_title text, p_start text, p_end text, p_extra jsonb default '{}') returns jsonb language sql immutable as \$\$
  select jsonb_build_object('id', p_id, 'status', 'confirmed', 'title', p_title,
                            'start', case when p_start ~ 'T' then jsonb_build_object('dateTime', p_start) else jsonb_build_object('date', p_start) end,
                            'end', case when p_end ~ 'T' then jsonb_build_object('dateTime', p_end) else jsonb_build_object('date', p_end) end,
                            'organizer_self', true, 'updated', '2026-10-26T12:00:00Z') || p_extra
\$\$;
create function pg_temp.store(p_label text, p_events jsonb) returns jsonb language sql as \$\$
  select public.calendar_store_events(c.id, c.google_id, public.today_local() - 1, public.today_local() + 60, coalesce(c.google_name, c.label),
                                      case when c.writes then 'writer' else 'reader' end, true, p_events, '[]')
  from public.calendars c where c.label = p_label
\$\$;
select pg_temp.store('Jordan', jsonb_build_array(
  pg_temp.ev('soccer1', 'Soccer', '2026-10-28T21:00:00Z', '2026-10-28T22:00:00Z', '{"guests": ["jordan@team-example-0000", "coach@example.com"]}')));
select pg_temp.store('Family account', jsonb_build_array(
  pg_temp.ev('piano1', 'Piano', '2026-10-28T20:30:00Z', '2026-10-28T21:15:00Z', '{"guests": ["jordan@team-example-0000"]}'),
  pg_temp.ev('visit1', 'Visit', '2026-10-30T20:00:00Z', '2026-10-30T20:30:00Z', '{"guests": ["familyanddogs@team-example-0000"]}'),
  pg_temp.ev('movie1', 'Movie', '2026-11-01T21:00:00Z', '2026-11-01T22:30:00Z', '{"guests": []}'),
  pg_temp.ev('private1', 'Orthodontist', '2026-11-02T21:00:00Z', '2026-11-02T21:30:00Z', '{"guests": ["jordan@team-example-0000"], "visibility": "private"}'),
  pg_temp.ev('trip1', 'Field trip', '2026-11-03', '2026-11-04', '{"guests": ["jordan@team-example-0000", "Sam@Team-Example-0000"]}'),
  pg_temp.ev('dinner1', 'Dinner', '2026-11-04T23:00:00Z', '2026-11-05T00:00:00Z', '{"guests": ["familyanddogs@team-example-0000", "taylor@team-example-0000", "morgan@example.com"]}'))
  || case when '$1' <> '0' then jsonb_build_array(pg_temp.ev('swim1', 'Swim', '2026-11-05T21:00:00Z', '2026-11-05T22:00:00Z', '{"guests": ["jordan@team-example-0000", "dogs@team-example-0000"]}'))
          else '[]' end);
select pg_temp.store('School', jsonb_build_array(pg_temp.ev('hol1', 'School holiday', '2026-10-29', '2026-10-30', '{"guests": ["jordan@team-example-0000"]}')));
select pg_temp.store('Dogs', jsonb_build_array(pg_temp.ev('vet1', 'Vet', '2026-10-29T14:00:00Z', '2026-10-29T15:00:00Z', '{"guests": ["dogs@team-example-0000"]}')));
select pg_temp.store('Taylor', jsonb_build_array(pg_temp.ev('dentista1', 'Dentista', '2026-10-30', '2026-10-31', '{"guests": ["taylor@team-example-0000"]}')));
SQL
}
same_g() { # one line per day (07:00 and 16:45), function and person or link, sorted
  quiet -d "$1" -A -t <<'SQL'
create temp table same_g (k text, v text);
do $$
declare
  d date;
  t text;
  tok text := 'ab000000000000000000000000000cd9';
  kid uuid := (select id from public.people where name = 'Jordan');
begin
  for d in select g::date from generate_series(date '2026-10-25', date '2026-11-07', interval '1 day') g loop
    foreach t in array array['07:00', '16:45'] loop
      perform set_config('hub.now', to_char(d, 'YYYY-MM-DD') || ' ' || t || ' America/New_York', false);
      insert into same_g
      select d || ' ' || t || ' ' || p.name || ' ' || f, v
      from public.people p
      cross join lateral (
        select 'digest_for', public.digest_for(p.id, d)::text
        union all select 'day_text', public.day_text(p.id, d)
        union all select 'get_person_day', public.get_person_day(p.day_token)::text) x (f, v);
      insert into same_g values
        (d || ' ' || t || ' google_items', (select string_agg(g::text, ' | ' order by g.day, g.local_start, g.title, g.item_id) from public.google_items(d, d) g)),
        (d || ' ' || t || ' homework_week', public.homework_week(kid, d, 1)::text),
        (d || ' ' || t || ' tutor_view_by_token', public.tutor_view_by_token(tok)::text),
        (d || ' ' || t || ' coach_view_by_token', public.coach_view_by_token(tok)::text);
    end loop;
  end loop;
end;
$$;
select k || ' = ' || coalesce(v, 'null') from same_g order by k;
SQL
}
sql -d postgres -c 'create database hub_g09 template hub_v1'
ok=1
for m in supabase/migrations/*.sql; do
  [[ $(basename "$m") < 0010 ]] || continue
  if ! quiet -d hub_g09 -f "$m" >"$dir/load.log" 2>&1; then report "FAIL  5g: migration $(basename "$m") applies  ($(tail -n 1 "$dir/load.log"))"; ok=0; fi
done
quiet -d hub_g09 -f tests/db/lib.sql >/dev/null
if ! (cd tests/db && quiet -d hub_g09 -f roles.sql -f calendar_fixtures.sql) >"$dir/load.log" 2>&1 \
   || ! { g_data; g_store 0; } | quiet -d hub_g09 >"$dir/load.log" 2>&1; then
  report "FAIL  5g: loading the household  ($(grep -m 1 ERROR "$dir/load.log" || tail -n 1 "$dir/load.log"))"; ok=0
fi
sql -d postgres -c 'create database hub_g10 template hub_g09'
if ! quiet -d hub_g10 -f $m10 >"$dir/load.log" 2>&1; then report "FAIL  5g: migration 0010 applies to a database with calendars  ($(tail -n 1 "$dir/load.log"))"; ok=0; fi
same_g hub_g09 >"$dir/g09_1.txt" 2>&1
same_g hub_g10 >"$dir/g10_1.txt" 2>&1
g_store 2 | quiet -d hub_g09 >/dev/null 2>&1
g_store 2 | quiet -d hub_g10 >/dev/null 2>&1
same_g hub_g09 >"$dir/g09_2.txt" 2>&1
same_g hub_g10 >"$dir/g10_2.txt" 2>&1
# The switch on and off on the copy, with a read in between that lists the tags, and two matches.
toggled=$({ cat <<'SQL'
set hub.now = '2026-10-27 09:03 America/New_York';
select set_config('request.jwt.claims', '{"role": "authenticated", "email": "alex@example.com"}', false);
update public.calendars set sort_by_guest = true where label = 'Family account';
SQL
  g_store 2 | sed '1d'
  cat <<'SQL'
select public.set_hearth_tag((select id from public.hearth_tags where name = 'jordan'), 'person', (select id from public.people where name = 'Jordan'));
select public.set_hearth_tag((select id from public.hearth_tags where name = 'familyanddogs'), 'family');
select count(*) || ' ' || (select count(*) from public.google_events where guests <> '{}') || ' ' || (select count(*) from public.calendar_read_due()) from public.hearth_tags;
update public.calendars set sort_by_guest = false where label = 'Family account';
SQL
} | quiet -d hub_g10 -A -t 2>&1 | tail -n 1)
same_g hub_g10 >"$dir/g10_3.txt" 2>&1
rows=$(grep -c ' = ' "$dir/g09_1.txt")
if [[ $ok -eq 1 && $rows -gt 300 && $toggled == "5 6 0" ]] && grep -q 'Soccer' "$dir/g09_1.txt" && grep -q '"busy": \[{' "$dir/g09_1.txt" && grep -q 'Swim' "$dir/g09_2.txt" \
   && ! grep -q 'coach_view_by_token = null' "$dir/g09_1.txt" \
   && cmp -s "$dir/g09_1.txt" "$dir/g10_1.txt" && cmp -s "$dir/g09_2.txt" "$dir/g10_2.txt" && cmp -s "$dir/g09_2.txt" "$dir/g10_3.txt"; then
  report "PASS  5g: with no calendar sorted, 0010 leaves digest_for, day_text, get_person_day, google_items, homework_week and the tutor and coach views as 0009 made them, guests sent for every calendar, and after the switch on and off ($rows results)"
else
  report "FAIL  5g: with no calendar sorted, 0010 leaves every answer as 0009's  ($rows results; toggled: $toggled; first difference: $(diff "$dir/g09_1.txt" "$dir/g10_1.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' ') $(diff "$dir/g09_2.txt" "$dir/g10_2.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' ') $(diff "$dir/g09_2.txt" "$dir/g10_3.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' '))"
fi

# 0010 pasted while a calendar run is under way (the job runs every 5 minutes, and on Sync now): a calendar_store_events
# call begun under 0003's body would, after 0010's commit, build each row for 14 columns of 15, skip every event and
# empty the calendar's cache. 0010 locks calendar_sync before it changes anything, so (1) a run that holds the lease,
# its store in flight, stops it ("A calendar run is under way. …", nothing changed) and keeps its events; and (2) a run
# that begins while 0010 runs waits in calendar_begin for its commit, then reads (calendar_read_due, with sort_by_guest)
# and stores with the new functions: both events kept, none skipped. Each on a copy of 5g's household at 0009
# (hub_g09), as service_role (as hub-jobs), with a second session held open by pg_sleep, as 0009's race tests.
race10_store() { # hub-jobs' store of the Family account calendar with two events; answers "kept skipped"
  cat <<'SQL'
select (r ->> 'kept') || ' ' || (r ->> 'skipped')
from (select public.calendar_store_events(c.id, c.google_id, public.today_local() - 1, public.today_local() + 60, 'Family', 'reader', true,
        '[{"id": "piano1", "status": "confirmed", "title": "Piano", "start": {"dateTime": "2026-10-28T20:30:00Z"}, "end": {"dateTime": "2026-10-28T21:15:00Z"},
           "organizer_self": true, "updated": "2026-10-27T12:00:00Z"},
          {"id": "visit1", "status": "confirmed", "title": "Visit", "start": {"dateTime": "2026-10-30T20:00:00Z"}, "end": {"dateTime": "2026-10-30T20:30:00Z"},
           "organizer_self": true, "updated": "2026-10-27T12:00:00Z"}]'::jsonb, '[]') r
      from public.calendars c where c.label = 'Family account') x;
SQL
}
race10_state() { # schema version, hearth_tags there, the Family account calendar's cached events, and the lease held
  quiet -d "$1" -A -t -c "select concat_ws(' ', public.hub_schema_version(), to_regclass('public.hearth_tags') is not null,
                                  (select count(*) from public.google_events g join public.calendars c on c.id = g.calendar_id where c.label = 'Family account'),
                                  (select running_since is not null from public.calendar_sync))"
}
wait_lock() { # until a session on database $1 waits for a lock in a statement naming $2 (at most 10 s)
  local i
  for ((i = 0; i < 100; i++)); do
    [[ $(quiet -d postgres -A -t -c "select count(*) from pg_stat_activity where datname = '$1' and wait_event_type = 'Lock' and query like '%$2%'") -gt 0 ]] && return 0
    sleep 0.1
  done
  return 1
}
# (1) The run holds the lease (taken on the real clock, as 0010 counts it), its store's transaction open, when 0010
# is pasted.
sql -d postgres -c 'create database hub_g09_race1 template hub_g09'
before=$(catalog_of hub_g09_race1)
{ cat <<'SQL'
set role service_role;
select public.calendar_begin() ->> 'run_id' as run \gset
set hub.now = '2026-10-27 09:05 America/New_York';
begin;
SQL
  race10_store
  cat <<'SQL'
select pg_sleep(3);
commit;
select count(*) from (select public.calendar_finish(:'run'::uuid, '{"read": 1}'::jsonb)) f;
SQL
} | quiet -d hub_g09_race1 -A -t >"$dir/race10_1.log" 2>&1 &
race=$!
if wait_sleep hub_g09_race1; then out=$(quiet -d hub_g09_race1 -f $m10 2>&1); else out='the run never started'; fi
wait $race
run1=$(tr '\n' ' ' <"$dir/race10_1.log")
state1=$(race10_state hub_g09_race1)
same1=$([[ $(catalog_of hub_g09_race1) == "$before" ]] && echo same)
again=$(quiet -d hub_g09_race1 -f $m10 2>&1)
if [[ $out == *"A calendar run is under way. Try again in a minute. Nothing was changed."* && $run1 == '2 0  1 ' && $state1 == '9 f 2 f' && $same1 == same
      && -z $again && $(race10_state hub_g09_race1) == '10 t 2 f' ]]; then
  report "PASS  0010 pasted during a calendar run (it holds the lease, its store in flight): \"A calendar run is under way. Try again in a minute.\", nothing changed, the run keeps its 2 events; once it has finished, 0010 runs"
else report "FAIL  0010 pasted during a calendar run  (0010: ${out:0:150}; run: $run1; after: $state1 ${same1:-catalog changed}; again: ${again:0:150} $(race10_state hub_g09_race1))"; fi
# (2) A run begins while 0010 runs (a copy of 0010 held open before its commit).
sql -d postgres -c 'create database hub_g09_race2 template hub_g09'
sed 's/^commit;$/select pg_sleep(3);\ncommit;/' $m10 >"$dir/0010_slow.sql"
quiet -d hub_g09_race2 -A -t -f "$dir/0010_slow.sql" >"$dir/race10_2m.log" 2>&1 &   # (its pg_sleep prints an empty line)
race=$!
waited=no
if wait_sleep hub_g09_race2; then
  { cat <<'SQL'
set role service_role;
set hub.now = '2026-10-27 09:05 America/New_York';
select public.calendar_begin() ->> 'run_id' as run \gset
select count(*) || ' ' || count(*) filter (where d.sort_by_guest is false) from public.calendar_read_due(true, 10) d;
SQL
    race10_store
    echo "select count(*) from (select public.calendar_finish(:'run'::uuid, '{\"read\": 1}'::jsonb)) f;"
  } | quiet -d hub_g09_race2 -A -t >"$dir/race10_2.log" 2>&1 &
  runner=$!
  wait_lock hub_g09_race2 calendar_begin && waited=yes
  wait $runner
else echo '0010 never started' >"$dir/race10_2.log"; fi
wait $race
out=$(cat "$dir/race10_2m.log")
run2=$(tr '\n' ' ' <"$dir/race10_2.log")
if [[ -z $out && $waited == yes && $run2 =~ ^([0-9]+)\ ([0-9]+)\ 2\ 0\ 1\ $ && ${BASH_REMATCH[1]} -gt 0 && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
   && [[ $(race10_state hub_g09_race2) == '10 t 2 f' ]]; then
  report "PASS  a calendar run that begins while 0010 runs waits in calendar_begin for its commit, then reads (sort_by_guest) and stores with the new functions: 2 kept, none skipped"
else report "FAIL  a calendar run that begins while 0010 runs  (0010: ${out:0:150}; waited in calendar_begin: $waited; run: ${run2:0:200}; after: $(race10_state hub_g09_race2))"; fi

# Undo, as docs/v1.1-google-calendar.md §11.9 and 0010's header say: every switch off; 0003's google_item, google_for,
# calendars_tidy and calendar_store_events blocks again (create or replace); calendar_read_due dropped and made again from
# 0003's block, with 0003's revoke and grant; 0010's three functions, hearth_tags and the two columns dropped;
# hub_schema_version() returning 9. On a copy of a fresh install: the replaced functions are then 9's (hub_09's, grants
# and all), every other function is too (hub_schema_version aside, whose text the undo writes), and the tables' columns;
# and 0010 runs again, leaving the functions and columns as on a fresh install. On a copy of 5g's hub_g10 (its tags
# listed and matched, the guests cached): every answer is 9's (hub_g09's), also after one more read with guests (0003's
# calendar_store_events storing into google_events with its dropped column), and again after 0010 runs again.
# A database at 0010 (hub_09, with 0010), as 0010 made hub_09: a fresh install is at 12 since 0012, so 0010's undo starts
# from it, and 0011's refusals and undo are checked on copies of it (and of hub_11, hub_10 with 0011).
sql -d postgres -c 'create database hub_10 template hub_09'
if ! quiet -d hub_10 -f $m10 >"$dir/load.log" 2>&1; then report "FAIL  migration 0010 applies to hub_10  ($(tail -n 1 "$dir/load.log"))"; fi
sql -d postgres -c 'create database hub_undo_10 template hub_10'
{ echo "update public.calendars set sort_by_guest = false;"
  for f in 'private\.google_item(g public\.google_events, c public\.calendars)' 'private\.google_for(p_person uuid, p_from date, p_to date, p_grown_up boolean)' \
           'private\.calendars_tidy()' 'public\.calendar_store_events(p_calendar uuid, p_google_id text, p_from date, p_to date, p_name text,'; do
    sed -n "/^create function $f/,/^\\$\\$;\$/p" supabase/migrations/0003_google_calendar.sql | sed '1s/^create function/create or replace function/'
  done
  echo "drop function public.calendar_read_due(boolean, int);"
  sed -n '/^create function public\.calendar_read_due(p_force boolean default false, p_limit int default 10)$/,/^\$\$;$/p' supabase/migrations/0003_google_calendar.sql
  grep -E '^(revoke|grant) +execute on function public\.calendar_read_due\(boolean, int\)' supabase/migrations/0003_google_calendar.sql
  echo "drop function public.set_hearth_tag(uuid, text, uuid);"
  echo "drop function private.hearth_whose(public.google_events, public.calendars);"
  echo "drop function private.hearth_tag(text);"
  echo "drop table public.hearth_tags;"
  echo "alter table public.google_events drop column guests;"
  echo "alter table public.calendars drop column sort_by_guest;"
  echo "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 9 \$\$;"
} >"$dir/undo_0010.sql"
fns_10() { quiet -d "$1" -A -t -c "select string_agg(p.oid::regprocedure::text || ' ' || md5(p.prosrc) || ' ' || p.prosecdef || ' ' || p.provolatile::text || ' ' || array_to_string(p.proconfig, ',')
                                           || ' ' || has_function_privilege('anon', p.oid, 'execute') || ' ' || has_function_privilege('authenticated', p.oid, 'execute')
                                           || ' ' || has_function_privilege('service_role', p.oid, 'execute'), ' | ' order by p.oid::regprocedure::text)
                                    from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
                                      and p.proname in ('google_item', 'google_for', 'calendars_tidy', 'calendar_store_events', 'calendar_read_due')"; }
others_10() { quiet -d "$1" -A -t -c "select count(*) || ' ' || md5(string_agg(p.oid::regprocedure::text || md5(p.prosrc), ',' order by p.oid::regprocedure::text)) from pg_proc p
                                      where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace) and p.proname <> 'hub_schema_version'"; }
shape_10() { quiet -d "$1" -A -t -c "select string_agg(c.relname || '.' || a.attname, ',' order by c.relname, a.attname) from pg_attribute a join pg_class c on c.oid = a.attrelid
                                     where c.relname in ('calendars', 'google_events', 'hearth_tags') and c.relnamespace = 'public'::regnamespace and a.attnum > 0 and not a.attisdropped"; }
undo=$(quiet -d hub_undo_10 -f "$dir/undo_0010.sql" 2>&1)
got_undo="$(quiet -d hub_undo_10 -A -t -c "select public.hub_schema_version()") $([[ -n $(fns_10 hub_09) && $(fns_10 hub_undo_10) == "$(fns_10 hub_09)" && $(others_10 hub_undo_10) == "$(others_10 hub_09)" && $(shape_10 hub_undo_10) == "$(shape_10 hub_09)" ]] && echo same-as-0009)"
out=$(quiet -d hub_undo_10 -f $m10 2>&1)
got_again="$(quiet -d hub_undo_10 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_10) == "$(catalog_of hub_10)" && -n $(fns_10 hub_10) && $(fns_10 hub_undo_10) == "$(fns_10 hub_10)" && $(shape_10 hub_undo_10) == "$(shape_10 hub_10)" ]] && echo same-as-fresh)"
sql -d postgres -c 'create database hub_undo_10g template hub_g10'
sql -d postgres -c 'create database hub_g09_again template hub_g09'
undo_g=$(quiet -d hub_undo_10g -f "$dir/undo_0010.sql" 2>&1)
same_g hub_undo_10g >"$dir/gu_1.txt" 2>&1
g_store 3 | quiet -d hub_undo_10g >/dev/null 2>&1
g_store 3 | quiet -d hub_g09_again >/dev/null 2>&1
same_g hub_undo_10g >"$dir/gu_2.txt" 2>&1
same_g hub_g09_again >"$dir/g09_3.txt" 2>&1
again_g=$(quiet -d hub_undo_10g -f $m10 2>&1)
same_g hub_undo_10g >"$dir/gu_3.txt" 2>&1
if [[ $(wc -l <"$dir/undo_0010.sql") -gt 200 && -z $undo && $got_undo == "9 same-as-0009" && -z $out && $got_again == "10 same-as-fresh" && -z $undo_g && -z $again_g ]] \
   && grep -q ' = ' "$dir/gu_1.txt" && cmp -s "$dir/g09_2.txt" "$dir/gu_1.txt" && cmp -s "$dir/g09_3.txt" "$dir/gu_2.txt" && cmp -s "$dir/g09_3.txt" "$dir/gu_3.txt"; then
  report "PASS  migration 0010's undo: 0003's functions back, the new table, columns and functions gone, schema 9, every answer as on 9; then 0010 runs again, as on a fresh install"
else report "FAIL  migration 0010's undo  (undo: ${undo:0:150} ${undo_g:0:150}; then: $got_undo; 5g: $(diff "$dir/g09_2.txt" "$dir/gu_1.txt" | head -n 2 | cut -c 1-200 | tr '\n' ' ') $(diff "$dir/g09_3.txt" "$dir/gu_2.txt" | head -n 2 | cut -c 1-200 | tr '\n' ' '); again: ${out:0:150} ${again_g:0:150} $got_again)"; fi

# 0011 (project guests, docs/v1.4-project-guests.md) refuses to run twice, on a v1 database, without 0010 (at 0009), on
# a database set back to 10, and on a database at 0010 that isn't as 0010 left it: each says why, and changes nothing.
m11=supabase/migrations/0011_project_guests.sql
out=$(quiet -d hub_again -f $m11 2>&1)
if [[ $out == *"Project guests (migration 0011) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0011 refuses to run twice"
else report "FAIL  migration 0011 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m11 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0010 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.guests')") ]]; then
  report "PASS  migration 0011 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0011 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_09_again11 template hub_09'
before=$(catalog_of hub_09_again11)
out=$(quiet -d hub_09_again11 -f $m11 2>&1)
if [[ $out == *"Hearth people (migration 0010) isn't installed (hub_schema_version() is 9). Run 0010_hearth_people.sql first. Nothing was changed."* ]] \
   && [[ $(catalog_of hub_09_again11) == "$before" && $(quiet -d hub_09_again11 -A -t -c "select public.hub_schema_version() || ' ' || (to_regclass('public.guests') is null)") == "9 true" ]]; then
  report "PASS  migration 0011 refuses to run without 0010 (a database at 0009), and changes nothing"
else report "FAIL  migration 0011 refuses to run without 0010  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_11 template hub_10'
if ! quiet -d hub_11 -f $m11 >"$dir/load.log" 2>&1; then report "FAIL  migration 0011 applies to hub_11  ($(tail -n 1 "$dir/load.log"))"; fi
# A database at 0012 (hub_11 with 0012): a fresh install is at 22 since 0022, so 0012's undo starts from it, and 0013's
# refusals are checked on copies of it. A database at 0013 (hub_12 with 0013), for 0013's undo and 0014's refusals.
sql -d postgres -c 'create database hub_12 template hub_11'
if ! quiet -d hub_12 -f supabase/migrations/0012_coach_rewards.sql >"$dir/load.log" 2>&1; then report "FAIL  migration 0012 applies to hub_12  ($(tail -n 1 "$dir/load.log"))"; fi
sql -d postgres -c 'create database hub_13 template hub_12'
if ! quiet -d hub_13 -f supabase/migrations/0013_recipes.sql >"$dir/load.log" 2>&1; then report "FAIL  migration 0013 applies to hub_13  ($(tail -n 1 "$dir/load.log"))"; fi
sql -d postgres -c 'create database hub_set_back_10 template hub_11'
quiet -d hub_set_back_10 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 10 \$\$" >/dev/null
before=$(catalog_of hub_set_back_10)
out=$(quiet -d hub_set_back_10 -f $m11 2>&1)
if [[ $out == *"Project guests (migration 0011) is already installed, but hub_schema_version() was set back to 10. To switch it on again, make hub_schema_version() return 11 (docs/v1.4-project-guests.md §8). Nothing was changed."* ]] \
   && [[ $(catalog_of hub_set_back_10) == "$before" && $(quiet -d hub_set_back_10 -A -t -c "select public.hub_schema_version()") == 10 ]]; then
  report "PASS  migration 0011 on a database set back to 10: says so (\"set back to 10\"), and changes nothing"
else report "FAIL  migration 0011 on a database set back to 10  (${out:0:200})"; fi
n=0
for broken in 'alter table public.projects add column documents_url text' \
              'alter table public.contractors drop column website' \
              'create function public.guest_whoami() returns jsonb language sql as $$ select null::jsonb $$' \
              'create function private.is_guest_of(p uuid) returns boolean language sql as $$ select false $$'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_10_shape$n template hub_10"
  quiet -d "hub_10_shape$n" -c "$broken" >/dev/null
  before=$(catalog_of "hub_10_shape$n")
  out=$(quiet -d "hub_10_shape$n" -f $m11 2>&1)
  if [[ $out == *"This database isn't as migration 0010 left it. Nothing was changed."* ]] && [[ $(catalog_of "hub_10_shape$n") == "$before" ]] \
     && [[ $(quiet -d "hub_10_shape$n" -A -t -c "select public.hub_schema_version() || ' ' || (to_regclass('public.guests') is null)") == "10 true" ]]; then
    report "PASS  migration 0011 refuses a database at 0010 not as 0010 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0011 refuses a database at 0010 not as 0010 left it (${broken:0:90})  (${out:0:200})"; fi
done
# Undo, as 0011's header says, on a copy of a database at 0011 (hub_11) with a guest, a project of theirs and a contractor they
# added: every function, policy and column is then 10's (hub_10's), the guest gone and the contractor kept; and 0011
# runs again, leaving them as on a fresh install.
sql -d postgres -c 'create database hub_undo_11 template hub_11'
quiet -d hub_undo_11 >/dev/null 2>&1 <<'SQL'
insert into public.guests (email, name) values ('riley@example.com', 'Riley');
insert into public.project_guests (project_id, guest_email) select id, 'riley@example.com' from public.projects where name = 'Kitchen';
with c as (insert into public.contractors (name) values ('Quinn Tile') returning id)
insert into public.project_contacts (project_id, contractor_id) select p.id, c.id from public.projects p, c where p.name = 'Kitchen';
update public.projects set documents_url = 'https://drive.google.com/drive/folders/abc' where name = 'Kitchen';
SQL
{ sed -n '/^-- Undo (not needed/,/^-- 0011 can then run again/p' $m11 | sed -n '/^--   /p' | sed 's/^--   //' \
    | grep -v "^schema.sql's" | tr '\n' ' ' | sed 's/; /;\n/g'
  echo
  sed -n '/^create or replace function public\.hook_family_only_signup(event jsonb)$/,/^\$\$;$/p' supabase/schema.sql
} >"$dir/undo_0011.sql"
policies_of() { quiet -d "$1" -A -t -c "select string_agg(c.relname || ':' || y.polname || ':' || md5(coalesce(pg_get_expr(y.polqual, y.polrelid), '') || coalesce(pg_get_expr(y.polwithcheck, y.polrelid), '')), ',' order by c.relname, y.polname)
                                        from pg_policy y join pg_class c on c.oid = y.polrelid where c.relnamespace = 'public'::regnamespace"; }
columns_of() { quiet -d "$1" -A -t -c "select string_agg(c.relname || '.' || a.attname, ',' order by c.relname, a.attname) from pg_attribute a join pg_class c on c.oid = a.attrelid
                                       where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attnum > 0 and not a.attisdropped"; }
others_11() { quiet -d "$1" -A -t -c "select count(*) || ' ' || md5(string_agg(p.oid::regprocedure::text || md5(p.prosrc), ',' order by p.oid::regprocedure::text)) from pg_proc p
                                      where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace) and p.proname <> 'hub_schema_version'"; }
undo=$(quiet -d hub_undo_11 -f "$dir/undo_0011.sql" 2>&1)
got_undo="$(quiet -d hub_undo_11 -A -t -c "select public.hub_schema_version() || ' ' || (select count(*) from public.contractors where name = 'Quinn Tile')") $([[ $(others_11 hub_undo_11) == "$(others_11 hub_10)" && $(policies_of hub_undo_11) == "$(policies_of hub_10)" && $(columns_of hub_undo_11) == "$(columns_of hub_10)" ]] && echo same-as-0010)"
out=$(quiet -d hub_undo_11 -f $m11 2>&1)
got_again="$(quiet -d hub_undo_11 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_11) == "$(catalog_of hub_11)" && $(policies_of hub_undo_11) == "$(policies_of hub_11)" && $(columns_of hub_undo_11) == "$(columns_of hub_11)" ]] && echo same-as-fresh)"
if [[ $(grep -c '' "$dir/undo_0011.sql") -gt 15 && -z $undo && $got_undo == "10 1 same-as-0010" && -z $out && $got_again == "11 same-as-fresh" ]]; then
  report "PASS  migration 0011's undo: the guests, their tables, policies, functions and the documents link gone, the hook as schema.sql made it, schema 10, the directory kept; then 0011 runs again, as on a database at 0011"
else report "FAIL  migration 0011's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0012 (the coach's rewards, docs/v1.3-homework.md §22) refuses to run twice, on a v1 database, without 0011 (at 0010),
# on a database set back to 11, and on a database at 0011 that isn't as 0011 left it: each says why, and changes nothing.
m12=supabase/migrations/0012_coach_rewards.sql
out=$(quiet -d hub_again -f $m12 2>&1)
if [[ $out == *"The coach's rewards (migration 0012) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0012 refuses to run twice"
else report "FAIL  migration 0012 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m12 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0011 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.set_tutor_rewards(uuid, boolean)')") ]]; then
  report "PASS  migration 0012 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0012 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_10_again12 template hub_10'
before=$(catalog_of hub_10_again12)
out=$(quiet -d hub_10_again12 -f $m12 2>&1)
if [[ $out == *"Project guests (migration 0011) isn't installed (hub_schema_version() is 10). Run 0011_project_guests.sql first. Nothing was changed."* ]] \
   && [[ $(catalog_of hub_10_again12) == "$before" && $(quiet -d hub_10_again12 -A -t -c "select public.hub_schema_version()") == 10 ]]; then
  report "PASS  migration 0012 refuses to run without 0011 (a database at 0010), and changes nothing"
else report "FAIL  migration 0012 refuses to run without 0011  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_11 template hub'
quiet -d hub_set_back_11 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 11 \$\$" >/dev/null
before=$(catalog_of hub_set_back_11)
out=$(quiet -d hub_set_back_11 -f $m12 2>&1)
if [[ $out == *"The coach's rewards (migration 0012) is already installed, but hub_schema_version() was set back to 11. To switch it on again, make hub_schema_version() return 12 (docs/v1.3-homework.md §22.6). Nothing was changed."* ]] \
   && [[ $(catalog_of hub_set_back_11) == "$before" && $(quiet -d hub_set_back_11 -A -t -c "select public.hub_schema_version()") == 11 ]]; then
  report "PASS  migration 0012 on a database set back to 11: says so (\"set back to 11\"), and changes nothing"
else report "FAIL  migration 0012 on a database set back to 11  (${out:0:200})"; fi
n=0
for broken in 'alter function private.coach_view(uuid) rename to coach_view_v7' \
              'create function public.set_tutor_rewards(p uuid, q boolean) returns void language sql as $$ select $$' \
              'create function public.coach_reward_by_token(a text, b text, c uuid, d jsonb) returns jsonb language sql as $$ select null::jsonb $$' \
              'drop table public.coach_notes'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_11_shape$n template hub_11"
  quiet -d "hub_11_shape$n" -c "$broken" >/dev/null
  before=$(catalog_of "hub_11_shape$n")
  out=$(quiet -d "hub_11_shape$n" -f $m12 2>&1)
  if [[ $out == *"This database isn't as migration 0011 left it. Nothing was changed."* ]] && [[ $(catalog_of "hub_11_shape$n") == "$before" ]] \
     && [[ $(quiet -d "hub_11_shape$n" -A -t -c "select public.hub_schema_version()") == 11 ]]; then
    report "PASS  migration 0012 refuses a database at 0011 not as 0011 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0012 refuses a database at 0011 not as 0011 left it (${broken:0:90})  (${out:0:200})"; fi
done
# Undo, as 0012's header says, on a copy of a database at 0012 (hub_12) with the switch on for a link: every function and
# column is then 11's (hub_11's, coach_view's grants too); and 0012 runs again, leaving them as at 0012 (hub_12).
sql -d postgres -c 'create database hub_undo_12 template hub_12'
quiet -d hub_undo_12 >/dev/null 2>&1 <<'SQL'
insert into public.people (name, role, sort_order) values ('Jordan', 'kid', 9);
insert into public.homework_kids (kid_id) select id from public.people where name = 'Jordan';
insert into public.tutor_links (kid_id, label, expires_on, coach, rewards) select kid_id, 'Pat Lee, tutor', current_date + 180, true, true from public.homework_kids limit 1;
SQL
{ sed -n '/^-- Undo (not needed/,/^-- 0012 can then run again/p' $m12 | sed -n '/^--   /p' | sed 's/^--   //' | tr '\n' ' ' | sed 's/; /;\n/g'
  echo
} >"$dir/undo_0012.sql"
grants_12() { quiet -d "$1" -A -t -c "select string_agg(p.oid::regprocedure::text || ' ' || has_function_privilege('anon', p.oid, 'execute') || ' ' || has_function_privilege('authenticated', p.oid, 'execute'), ',' order by p.oid::regprocedure::text)
                                      from pg_proc p where p.pronamespace = 'private'::regnamespace and p.proname like 'coach_view%'"; }
undo=$(quiet -d hub_undo_12 -f "$dir/undo_0012.sql" 2>&1)
got_undo="$(quiet -d hub_undo_12 -A -t -c "select public.hub_schema_version() || ' ' || (select count(*) from public.tutor_links where coach)") $([[ $(others_11 hub_undo_12) == "$(others_11 hub_11)" && $(columns_of hub_undo_12) == "$(columns_of hub_11)" && $(grants_12 hub_undo_12) == "$(grants_12 hub_11)" ]] && echo same-as-0011)"
out=$(quiet -d hub_undo_12 -f $m12 2>&1)
got_again="$(quiet -d hub_undo_12 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_12) == "$(catalog_of hub_12)" && $(columns_of hub_undo_12) == "$(columns_of hub_12)" && $(grants_12 hub_undo_12) == "$(grants_12 hub_12)" ]] && echo same-as-fresh)"
if [[ $(grep -c '' "$dir/undo_0012.sql") -ge 5 && -z $undo && $got_undo == "11 1 same-as-0011" && -z $out && $got_again == "12 same-as-fresh" ]]; then
  report "PASS  migration 0012's undo: the switch, the two functions and the wrapper gone, 0007's coach view back under its name, schema 11, the link kept; then 0012 runs again, as at 0012 (hub_12)"
else report "FAIL  migration 0012's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0013 (recipes, docs/v1.2-kitchen.md §19) refuses to run twice, on a v1 database, without 0012 (at 0011), on a database set
# back to 12, and on a database at 0012 that isn't as 0012 left it: each says why, and changes nothing. Its undo leaves
# a database as at 0012 (hub_12), and 0013 then runs again, as on a fresh install.
m13=supabase/migrations/0013_recipes.sql
out=$(quiet -d hub_again -f $m13 2>&1)
if [[ $out == *"Recipes (migration 0013) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0013 refuses to run twice"
else report "FAIL  migration 0013 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m13 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0012 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regclass('public.recipes')") ]]; then
  report "PASS  migration 0013 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0013 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_11_again13 template hub_11'
before="$(catalog_of hub_11_again13) $(columns_of hub_11_again13)"
out=$(quiet -d hub_11_again13 -f $m13 2>&1)
if [[ $out == *"The coach's rewards (migration 0012) isn't installed (hub_schema_version() is 11). Run 0012_coach_rewards.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_11_again13) $(columns_of hub_11_again13)" == "$before" && $(quiet -d hub_11_again13 -A -t -c "select public.hub_schema_version()") == 11 ]]; then
  report "PASS  migration 0013 refuses to run without 0012 (a database at 0011), and changes nothing"
else report "FAIL  migration 0013 refuses to run without 0012  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_12 template hub'
quiet -d hub_set_back_12 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 12 \$\$" >/dev/null
before="$(catalog_of hub_set_back_12) $(columns_of hub_set_back_12)"
out=$(quiet -d hub_set_back_12 -f $m13 2>&1)
if [[ $out == *"Recipes (migration 0013) is already installed, but hub_schema_version() was set back to 12. To switch it on again, make hub_schema_version() return 13 (docs/v1.2-kitchen.md §19.5). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_12) $(columns_of hub_set_back_12)" == "$before" && $(quiet -d hub_set_back_12 -A -t -c "select public.hub_schema_version()") == 12 ]]; then
  report "PASS  migration 0013 on a database set back to 12: says so (\"set back to 12\"), and changes nothing"
else report "FAIL  migration 0013 on a database set back to 12  (${out:0:200})"; fi
n=0
for broken in 'alter table public.household add column recipes_folder_url text' \
              'alter table public.tutor_links drop column rewards' \
              'create function private.recipes_tidy() returns trigger language plpgsql as $$ begin return new; end $$'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_12_shape$n template hub_12"
  quiet -d "hub_12_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_12_shape$n") $(columns_of "hub_12_shape$n")"
  out=$(quiet -d "hub_12_shape$n" -f $m13 2>&1)
  if [[ $out == *"This database isn't as migration 0012 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_12_shape$n") $(columns_of "hub_12_shape$n")" == "$before" ]] \
     && [[ -z $(quiet -d "hub_12_shape$n" -A -t -c "select to_regclass('public.recipes')") ]]; then
    report "PASS  migration 0013 refuses a database at 0012 not as 0012 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0013 refuses a database at 0012 not as 0012 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_13 template hub_13'
quiet -d hub_undo_13 -c "insert into public.recipes (title, url) values ('Chickpea bowls', 'https://cooking.example.com/chickpeas')" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- 0013 can then run again/p' $m13 | sed -n '/^--   /p' | sed 's/^--   //' | tr '\n' ' ' | sed 's/; /;\n/g'
  echo
} >"$dir/undo_0013.sql"
undo=$(quiet -d hub_undo_13 -f "$dir/undo_0013.sql" 2>&1)
got_undo="$(quiet -d hub_undo_13 -A -t -c "select public.hub_schema_version()") $([[ $(others_11 hub_undo_13) == "$(others_11 hub_12)" && $(columns_of hub_undo_13) == "$(columns_of hub_12)" && $(policies_of hub_undo_13) == "$(policies_of hub_12)" ]] && echo same-as-0012)"
out=$(quiet -d hub_undo_13 -f $m13 2>&1)
got_again="$(quiet -d hub_undo_13 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_13) == "$(catalog_of hub_13)" && $(columns_of hub_undo_13) == "$(columns_of hub_13)" && $(policies_of hub_undo_13) == "$(policies_of hub_13)" ]] && echo same-as-0013)"
if [[ $(grep -c '' "$dir/undo_0013.sql") -ge 3 && -z $undo && $got_undo == "12 same-as-0012" && -z $out && $got_again == "13 same-as-0013" ]]; then
  report "PASS  migration 0013's undo (on a database at 0013): the table, its trigger function and the folder column gone, schema 12; then 0013 runs again, as at 0013 (hub_13)"
else report "FAIL  migration 0013's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0014 (My day's language switch, docs/v2-design.md §19) refuses to run twice, on a v1 database, without 0013 (at 0012),
# on a database set back to 13, and on a database at 0013 that isn't as 0013 left it: each says why, and changes nothing.
# Its undo leaves a database as at 0013 (hub_13), and 0014 then runs again, as on a fresh install.
m14=supabase/migrations/0014_day_language.sql
out=$(quiet -d hub_again -f $m14 2>&1)
if [[ $out == *"My day's language switch (migration 0014) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0014 refuses to run twice"
else report "FAIL  migration 0014 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m14 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0013 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.set_language_by_token(text, text)')") ]]; then
  report "PASS  migration 0014 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0014 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_12_again14 template hub_12'
before="$(catalog_of hub_12_again14) $(columns_of hub_12_again14)"
out=$(quiet -d hub_12_again14 -f $m14 2>&1)
if [[ $out == *"Recipes (migration 0013) isn't installed (hub_schema_version() is 12). Run 0013_recipes.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_12_again14) $(columns_of hub_12_again14)" == "$before" && $(quiet -d hub_12_again14 -A -t -c "select public.hub_schema_version()") == 12 ]]; then
  report "PASS  migration 0014 refuses to run without 0013 (a database at 0012), and changes nothing"
else report "FAIL  migration 0014 refuses to run without 0013  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_13 template hub'
quiet -d hub_set_back_13 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 13 \$\$" >/dev/null
before="$(catalog_of hub_set_back_13) $(columns_of hub_set_back_13)"
out=$(quiet -d hub_set_back_13 -f $m14 2>&1)
if [[ $out == *"My day's language switch (migration 0014) is already installed, but hub_schema_version() was set back to 13. To switch it on again, make hub_schema_version() return 14 (docs/v2-design.md §19). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_13) $(columns_of hub_set_back_13)" == "$before" && $(quiet -d hub_set_back_13 -A -t -c "select public.hub_schema_version()") == 13 ]]; then
  report "PASS  migration 0014 on a database set back to 13: says so (\"set back to 13\"), and changes nothing"
else report "FAIL  migration 0014 on a database set back to 13  (${out:0:200})"; fi
n=0
for broken in 'drop table public.recipes' \
              'alter function private.count_my_day(uuid, text) rename to count_my_day_v4' \
              'alter table public.people rename column language to lang'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_13_shape$n template hub_13"
  quiet -d "hub_13_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_13_shape$n") $(columns_of "hub_13_shape$n")"
  out=$(quiet -d "hub_13_shape$n" -f $m14 2>&1)
  if [[ $out == *"This database isn't as migration 0013 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_13_shape$n") $(columns_of "hub_13_shape$n")" == "$before" ]] \
     && [[ -z $(quiet -d "hub_13_shape$n" -A -t -c "select to_regprocedure('public.set_language_by_token(text, text)')") ]]; then
    report "PASS  migration 0014 refuses a database at 0013 not as 0013 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0014 refuses a database at 0013 not as 0013 left it (${broken:0:90})  (${out:0:200})"; fi
done
# A database at 0014 (hub_13 with 0014): a fresh install is at 22 since 0022, so 0014's undo starts from it, and 0015's
# refusals are checked on copies of it.
sql -d postgres -c 'create database hub_14 template hub_13'
if ! quiet -d hub_14 -f $m14 >"$dir/load.log" 2>&1; then report "FAIL  migration 0014 applies to hub_14  ($(tail -n 1 "$dir/load.log"))"; fi
sql -d postgres -c 'create database hub_undo_14 template hub_14'
{ sed -n '/^-- Undo (not needed/,/^-- 0014 can then run again/p' $m14 | sed -n '/^--   /p' | sed 's/^--   //' | tr '\n' ' ' | sed 's/; /;\n/g'
  echo
} >"$dir/undo_0014.sql"
undo=$(quiet -d hub_undo_14 -f "$dir/undo_0014.sql" 2>&1)
got_undo="$(quiet -d hub_undo_14 -A -t -c "select public.hub_schema_version()") $([[ $(others_11 hub_undo_14) == "$(others_11 hub_13)" && $(columns_of hub_undo_14) == "$(columns_of hub_13)" && $(policies_of hub_undo_14) == "$(policies_of hub_13)" ]] && echo same-as-0013)"
out=$(quiet -d hub_undo_14 -f $m14 2>&1)
got_again="$(quiet -d hub_undo_14 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_14) == "$(catalog_of hub_14)" && $(columns_of hub_undo_14) == "$(columns_of hub_14)" && $(policies_of hub_undo_14) == "$(policies_of hub_14)" ]] && echo same-as-0014)"
if [[ $(grep -c '' "$dir/undo_0014.sql") -ge 2 && -z $undo && $got_undo == "13 same-as-0013" && -z $out && $got_again == "14 same-as-0014" ]]; then
  report "PASS  migration 0014's undo (on a database at 0014): the function gone, schema 13; then 0014 runs again, as at 0014 (hub_14)"
else report "FAIL  migration 0014's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0015 (the school's assigned dates, docs/v1.3-homework.md §23) refuses to run twice, on a v1 database, without 0014 (at
# 0013), on a database set back to 14, and on a database at 0014 that isn't as 0014 left it: each says why, and changes
# nothing. On a database at 0014 it applies, and a link's every answer is as 0014 gave it until a parent picks 'assigned'
# (tests/db/school_assigned.test.sql).
m15=supabase/migrations/0015_school_assigned_dates.sql
out=$(quiet -d hub_again -f $m15 2>&1)
if [[ $out == *"The school's assigned dates (migration 0015) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0015 refuses to run twice"
else report "FAIL  migration 0015 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m15 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0014 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0015 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0015 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_13_again15 template hub_13'
before="$(catalog_of hub_13_again15) $(columns_of hub_13_again15)"
out=$(quiet -d hub_13_again15 -f $m15 2>&1)
if [[ $out == *"My day's language switch (migration 0014) isn't installed (hub_schema_version() is 13). Run 0014_day_language.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_13_again15) $(columns_of hub_13_again15)" == "$before" && $(quiet -d hub_13_again15 -A -t -c "select public.hub_schema_version()") == 13 ]]; then
  report "PASS  migration 0015 refuses to run without 0014 (a database at 0013), and changes nothing"
else report "FAIL  migration 0015 refuses to run without 0014  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_14 template hub'
quiet -d hub_set_back_14 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 14 \$\$" >/dev/null
before="$(catalog_of hub_set_back_14) $(columns_of hub_set_back_14)"
out=$(quiet -d hub_set_back_14 -f $m15 2>&1)
if [[ $out == *"The school's assigned dates (migration 0015) are already installed, but hub_schema_version() was set back to 14. To switch them on again, make hub_schema_version() return 15 (docs/v1.3-homework.md §23). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_14) $(columns_of hub_set_back_14)" == "$before" && $(quiet -d hub_set_back_14 -A -t -c "select public.hub_schema_version()") == 14 ]]; then
  report "PASS  migration 0015 on a database set back to 14: says so (\"set back to 14\"), and changes nothing"
else report "FAIL  migration 0015 on a database set back to 14  (${out:0:200})"; fi
n=0
for broken in 'drop function public.set_language_by_token(text, text)' \
              'drop function private.school_new(uuid)' \
              'alter table public.school_feeds drop constraint school_feeds_date_rule_check' \
              'alter table public.school_feeds drop constraint school_feeds_date_rule_check; alter table public.school_feeds add constraint school_feeds_date_rule_check check (date_rule in ('"'"'start'"'"', '"'"'end'"'"', '"'"'assigned'"'"'))'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_14_shape$n template hub_14"
  quiet -d "hub_14_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_14_shape$n") $(columns_of "hub_14_shape$n")"
  out=$(quiet -d "hub_14_shape$n" -f $m15 2>&1)
  if [[ $out == *"This database isn't as migration 0014 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_14_shape$n") $(columns_of "hub_14_shape$n")" == "$before" ]] \
     && [[ -z $(quiet -d "hub_14_shape$n" -A -t -c "select to_regprocedure('public.school_item_action(uuid, text, date)')") ]]; then
    report "PASS  migration 0015 refuses a database at 0014 not as 0014 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0015 refuses a database at 0014 not as 0014 left it (${broken:0:90})  (${out:0:200})"; fi
done
# A database at 0015 (hub_14 with 0015): a fresh install is at 22 since 0022, so 0016's refusals and undo start from it.
sql -d postgres -c 'create database hub_15 template hub_14'
m16=supabase/migrations/0016_school_redate_keeps.sql
out=$(quiet -d hub_15 -f $m15 2>&1)
sql -d postgres -c 'create database hub_16_on15 template hub_15'
out16=$(quiet -d hub_16_on15 -f $m16 2>&1)
# A database at 0016 (hub_16_on15): a fresh install is at 22 since 0022, so with 0017 it is as a fresh install, and
# 0017's refusals and undo start from it.
m17=supabase/migrations/0017_bring_tomorrow.sql
sql -d postgres -c 'create database hub_17_on16 template hub_16_on15'
out17=$(quiet -d hub_17_on16 -f $m17 2>&1)
# A database at 0017 (hub_17_on16): a fresh install is at 22 since 0022, so with 0018 it is as a fresh install, and
# 0018's refusals and undo start from it.
m18=supabase/migrations/0018_school_given_keep.sql
sql -d postgres -c 'create database hub_18_on17 template hub_17_on16'
out18=$(quiet -d hub_18_on17 -f $m18 2>&1)
# A database at 0018 (hub_18_on17): a fresh install is at 22 since 0022, so with 0019 (hub_19_on18) and 0020
# (hub_20_on19) it is as a fresh install; 0019's refusals and undo start from hub_19_on18, 0020's from hub_20_on19.
m19=supabase/migrations/0019_routine.sql
sql -d postgres -c 'create database hub_19_on18 template hub_18_on17'
out19=$(quiet -d hub_19_on18 -f $m19 2>&1)
m20=supabase/migrations/0020_family_board.sql
sql -d postgres -c 'create database hub_20_on19 template hub_19_on18'
out20=$(quiet -d hub_20_on19 -f $m20 2>&1)
m21=supabase/migrations/0021_coach.sql
sql -d postgres -c 'create database hub_21_on20 template hub_20_on19'
out21=$(quiet -d hub_21_on20 -f $m21 2>&1)
m22=supabase/migrations/0022_watch_list.sql
sql -d postgres -c 'create database hub_22_on21 template hub_21_on20'
out22=$(quiet -d hub_22_on21 -f $m22 2>&1)
m23=supabase/migrations/0023_school_marks.sql
sql -d postgres -c 'create database hub_23_on22 template hub_22_on21'
out23=$(quiet -d hub_23_on22 -f $m23 2>&1)
m24=supabase/migrations/0024_project_selections.sql
sql -d postgres -c 'create database hub_24_on23 template hub_23_on22'
out24=$(quiet -d hub_24_on23 -f $m24 2>&1)
m25=supabase/migrations/0025_weekly_sheets.sql
sql -d postgres -c 'create database hub_25_on24 template hub_24_on23'
out25=$(quiet -d hub_25_on24 -f $m25 2>&1)
m26=supabase/migrations/0026_homework_counts.sql
sql -d postgres -c 'create database hub_26_on25 template hub_25_on24'
out26=$(quiet -d hub_26_on25 -f $m26 2>&1)
m27=supabase/migrations/0027_task_calendar.sql
sql -d postgres -c 'create database hub_27_on26 template hub_26_on25'
out27=$(quiet -d hub_27_on26 -f $m27 2>&1)
m28=supabase/migrations/0028_take_points.sql
sql -d postgres -c 'create database hub_28_on27 template hub_27_on26'
out28=$(quiet -d hub_28_on27 -f $m28 2>&1)
m29=supabase/migrations/0029_due_tomorrow.sql
sql -d postgres -c 'create database hub_29_on28 template hub_28_on27'
out29=$(quiet -d hub_29_on28 -f $m29 2>&1)
m30=supabase/migrations/0030_school_auto_add.sql
sql -d postgres -c 'create database hub_30_on29 template hub_29_on28'
out30=$(quiet -d hub_30_on29 -f $m30 2>&1)
m31=supabase/migrations/0031_phone_reminders.sql
sql -d postgres -c 'create database hub_31_on30 template hub_30_on29'
out31=$(quiet -d hub_31_on30 -f $m31 2>&1)
m32=supabase/migrations/0032_school_clarity.sql
sql -d postgres -c 'create database hub_32_on31 template hub_31_on30'
out32=$(quiet -d hub_32_on31 -f $m32 2>&1)
m33=supabase/migrations/0033_tutor_take.sql
sql -d postgres -c 'create database hub_33_on32 template hub_32_on31'
out33=$(quiet -d hub_33_on32 -f $m33 2>&1)
m34=supabase/migrations/0034_task_starts.sql
sql -d postgres -c 'create database hub_34_on33 template hub_33_on32'
out34=$(quiet -d hub_34_on33 -f $m34 2>&1)
m35=supabase/migrations/0035_tutor_summary.sql
sql -d postgres -c 'create database hub_35_on34 template hub_34_on33'
out35=$(quiet -d hub_35_on34 -f $m35 2>&1)
m36=supabase/migrations/0036_school_mark_points.sql
sql -d postgres -c 'create database hub_36_on35 template hub_35_on34'
out36=$(quiet -d hub_36_on35 -f $m36 2>&1)
m37=supabase/migrations/0037_school_missing_email.sql
sql -d postgres -c 'create database hub_37_on36 template hub_36_on35'
out37=$(quiet -d hub_37_on36 -f $m37 2>&1)
m38=supabase/migrations/0038_test_prep.sql
sql -d postgres -c 'create database hub_38_on37 template hub_37_on36'
out38=$(quiet -d hub_38_on37 -f $m38 2>&1)
m39=supabase/migrations/0039_paste_grades.sql
sql -d postgres -c 'create database hub_39_on38 template hub_38_on37'
out39=$(quiet -d hub_39_on38 -f $m39 2>&1)
m40=supabase/migrations/0040_birthdays.sql
sql -d postgres -c 'create database hub_40_on39 template hub_39_on38'
out40=$(quiet -d hub_40_on39 -f $m40 2>&1)
m41=supabase/migrations/0041_birthday_gift_switch.sql
sql -d postgres -c 'create database hub_41_on40 template hub_40_on39'
out41=$(quiet -d hub_41_on40 -f $m41 2>&1)
m42=supabase/migrations/0042_missed_steps.sql
sql -d postgres -c 'create database hub_42_on41 template hub_41_on40'
out42=$(quiet -d hub_42_on41 -f $m42 2>&1)
m43=supabase/migrations/0043_calendar_owner_copy.sql
sql -d postgres -c 'create database hub_43_on42 template hub_42_on41'
out43=$(quiet -d hub_43_on42 -f $m43 2>&1)
if [[ -z $out && $(quiet -d hub_15 -A -t -c "select public.hub_schema_version()") == 15 && -z $out16 && $(quiet -d hub_16_on15 -A -t -c "select public.hub_schema_version()") == 16 \
      && -z $out17 && $(quiet -d hub_17_on16 -A -t -c "select public.hub_schema_version()") == 17 \
      && -z $out18 && $(quiet -d hub_18_on17 -A -t -c "select public.hub_schema_version()") == 18 \
      && -z $out19 && $(quiet -d hub_19_on18 -A -t -c "select public.hub_schema_version()") == 19 \
      && -z $out20 && $(quiet -d hub_20_on19 -A -t -c "select public.hub_schema_version()") == 20 \
      && -z $out21 && $(quiet -d hub_21_on20 -A -t -c "select public.hub_schema_version()") == 21 \
      && -z $out22 && $(quiet -d hub_22_on21 -A -t -c "select public.hub_schema_version()") == 22 \
      && -z $out23 && $(quiet -d hub_23_on22 -A -t -c "select public.hub_schema_version()") == 23 \
      && -z $out24 && $(quiet -d hub_24_on23 -A -t -c "select public.hub_schema_version()") == 24 \
      && -z $out25 && $(quiet -d hub_25_on24 -A -t -c "select public.hub_schema_version()") == 25 \
      && -z $out26 && $(quiet -d hub_26_on25 -A -t -c "select public.hub_schema_version()") == 26 \
      && -z $out27 && $(quiet -d hub_27_on26 -A -t -c "select public.hub_schema_version()") == 27 \
      && -z $out28 && $(quiet -d hub_28_on27 -A -t -c "select public.hub_schema_version()") == 28 \
      && -z $out29 && $(quiet -d hub_29_on28 -A -t -c "select public.hub_schema_version()") == 29 \
      && -z $out30 && $(quiet -d hub_30_on29 -A -t -c "select public.hub_schema_version()") == 30 \
      && -z $out31 && $(quiet -d hub_31_on30 -A -t -c "select public.hub_schema_version()") == 31 \
      && -z $out32 && $(quiet -d hub_32_on31 -A -t -c "select public.hub_schema_version()") == 32 \
      && -z $out33 && $(quiet -d hub_33_on32 -A -t -c "select public.hub_schema_version()") == 33 \
      && -z $out34 && $(quiet -d hub_34_on33 -A -t -c "select public.hub_schema_version()") == 34 \
      && -z $out35 && $(quiet -d hub_35_on34 -A -t -c "select public.hub_schema_version()") == 35 \
      && -z $out36 && $(quiet -d hub_36_on35 -A -t -c "select public.hub_schema_version()") == 36 \
      && -z $out37 && $(quiet -d hub_37_on36 -A -t -c "select public.hub_schema_version()") == 37 \
      && -z $out38 && $(quiet -d hub_38_on37 -A -t -c "select public.hub_schema_version()") == 38 \
      && -z $out39 && $(quiet -d hub_39_on38 -A -t -c "select public.hub_schema_version()") == 39 \
      && -z $out40 && $(quiet -d hub_40_on39 -A -t -c "select public.hub_schema_version()") == 40 \
      && -z $out41 && $(quiet -d hub_41_on40 -A -t -c "select public.hub_schema_version()") == 41 \
      && -z $out42 && $(quiet -d hub_42_on41 -A -t -c "select public.hub_schema_version()") == 42 \
      && -z $out43 && $(catalog_of hub_43_on42) == "$(catalog_of hub)" && $(columns_of hub_43_on42) == "$(columns_of hub)" && $(policies_of hub_43_on42) == "$(policies_of hub)" ]] \
   && [[ -z $(quiet -d hub_15 -A -t -c "select coalesce(to_regprocedure('public.school_item_action(uuid, text)')::text, '') || coalesce(to_regprocedure('public.school_item_by_token(text, uuid, text, int)')::text, '') || coalesce(to_regprocedure('private.school_assignment(uuid, text)')::text, '')") ]]; then
  report "PASS  migration 0015 on a database at 0014: schema 15 (the old signatures of school_item_action, school_item_by_token and school_assignment gone), then 0016 (schema 16), 0017 (schema 17), 0018 (schema 18), 0019 (schema 19), 0020 (schema 20), 0021 (schema 21), 0022 (schema 22), 0023 (schema 23), 0024 (schema 24), 0025 (schema 25), 0026 (schema 26), 0027 (schema 27), 0028 (schema 28), 0029 (schema 29), 0030 (schema 30), 0031 (schema 31), 0032 (schema 32), 0033 (schema 33), 0034 (schema 34), 0035 (schema 35), 0036 (schema 36), 0037 (schema 37), 0038 (schema 38), 0039 (schema 39), 0040 (schema 40), 0041 (schema 41), 0042 (schema 42), and with 0043 as on a fresh install"
else report "FAIL  migration 0015 on a database at 0014  (${out:0:200}; 0016: ${out16:0:200}; 0017: ${out17:0:200}; 0018: ${out18:0:200}; 0019: ${out19:0:200}; 0020: ${out20:0:200}; 0021: ${out21:0:200}; 0022: ${out22:0:200}; 0023: ${out23:0:200}; 0024: ${out24:0:200}; 0025: ${out25:0:200}; 0026: ${out26:0:200}; 0027: ${out27:0:200}; 0028: ${out28:0:200}; 0029: ${out29:0:200}; 0030: ${out30:0:200}; 0031: ${out31:0:200}; 0032: ${out32:0:200}; 0033: ${out33:0:200}; 0034: ${out34:0:200}; 0035: ${out35:0:200}; 0036: ${out36:0:200}; 0037: ${out37:0:200}; 0038: ${out38:0:200}; 0039: ${out39:0:200}; 0040: ${out40:0:200}; 0041: ${out41:0:200}; 0042: ${out42:0:200}; 0043: ${out43:0:200})"; fi

# 0016 (Change dates keeps the due dates of homework already added, docs/v1.3-homework.md §23.4) refuses to run twice,
# on a v1 database, without 0015 (at 0014), on a database set back to 15, and on a database at 0015 that isn't as 0015
# left it: each says why, and changes nothing. On a database at 0015 it applies (above: as a fresh install); what it
# changes is in tests/db/school_redate.test.sql. Its undo gives a database at 0015 again, and 0016 runs again after it.
out=$(quiet -d hub_again -f $m16 2>&1)
if [[ $out == *"Change dates keeping due dates (migration 0016) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0016 refuses to run twice"
else report "FAIL  migration 0016 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m16 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0015 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0016 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0016 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_14_again16 template hub_14'
before="$(catalog_of hub_14_again16) $(columns_of hub_14_again16)"
out=$(quiet -d hub_14_again16 -f $m16 2>&1)
if [[ $out == *"The school's assigned dates (migration 0015) aren't installed (hub_schema_version() is 14). Run 0015_school_assigned_dates.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_14_again16) $(columns_of hub_14_again16)" == "$before" && $(quiet -d hub_14_again16 -A -t -c "select public.hub_schema_version()") == 14 ]]; then
  report "PASS  migration 0016 refuses to run without 0015 (a database at 0014), and changes nothing"
else report "FAIL  migration 0016 refuses to run without 0015  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_15 template hub'
quiet -d hub_set_back_15 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 15 \$\$" >/dev/null
before="$(catalog_of hub_set_back_15) $(columns_of hub_set_back_15)"
out=$(quiet -d hub_set_back_15 -f $m16 2>&1)
if [[ $out == *"Change dates keeping due dates (migration 0016) is already installed, but hub_schema_version() was set back to 15. To switch it on again, make hub_schema_version() return 16 (docs/v1.3-homework.md §23.4). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_15) $(columns_of hub_set_back_15)" == "$before" && $(quiet -d hub_set_back_15 -A -t -c "select public.hub_schema_version()") == 15 ]]; then
  report "PASS  migration 0016 on a database set back to 15: says so (\"set back to 15\"), and changes nothing"
else report "FAIL  migration 0016 on a database set back to 15  (${out:0:200})"; fi
n=0
for broken in 'drop function public.school_item_action(uuid, text, date)' \
              'alter table public.school_feeds drop constraint school_feeds_date_rule_check; alter table public.school_feeds add constraint school_feeds_date_rule_check check (date_rule in ('"'"'start'"'"', '"'"'end'"'"'))' \
              'alter table public.school_items drop column applied'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_15_shape$n template hub_15"
  quiet -d "hub_15_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_15_shape$n") $(columns_of "hub_15_shape$n")"
  out=$(quiet -d "hub_15_shape$n" -f $m16 2>&1)
  if [[ $out == *"This database isn't as migration 0015 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_15_shape$n") $(columns_of "hub_15_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_15_shape$n" -A -t -c "select public.hub_schema_version()") == 15 ]]; then
    report "PASS  migration 0016 refuses a database at 0015 not as 0015 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0016 refuses a database at 0015 not as 0015 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_16 template hub_16_on15'
{ sed -n '/^create or replace function public.check_school_feed(p_feed uuid, p_date_rule text, p_date_shift int)/,/^\$\$;/p' $m15
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m15
} >"$dir/undo_0016.sql"
undo=$(quiet -d hub_undo_16 -f "$dir/undo_0016.sql" 2>&1)
got_undo="$(quiet -d hub_undo_16 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_16) == "$(catalog_of hub_15)" && $(columns_of hub_undo_16) == "$(columns_of hub_15)" && $(policies_of hub_undo_16) == "$(policies_of hub_15)" ]] && echo same-as-0015)"
out=$(quiet -d hub_undo_16 -f $m16 2>&1)
got_again="$(quiet -d hub_undo_16 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_16) == "$(catalog_of hub_16_on15)" && $(columns_of hub_undo_16) == "$(columns_of hub_16_on15)" && $(policies_of hub_undo_16) == "$(policies_of hub_16_on15)" ]] && echo same-as-0016)"
if [[ $(grep -c '^create or replace function public.check_school_feed' "$dir/undo_0016.sql") == 1 && $(grep -c '^create or replace function public.hub_schema_version' "$dir/undo_0016.sql") == 1 && -z $undo && $got_undo == "15 same-as-0015" && -z $out && $got_again == "16 same-as-0016" ]]; then
  report "PASS  migration 0016's undo (0015's check_school_feed and schema 15): as at 0015; then 0016 runs again, as at 0016"
else report "FAIL  migration 0016's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0017 (Bring and the Tomorrow message, docs/v2-design.md §22) refuses to run twice, on a v1 database, without 0016 (at
# 0015), on a database set back to 16, and on a database at 0016 that isn't as 0016 left it: each says why, and changes
# nothing. On a database at 0016 it applies (above: as a fresh install); what it adds is in tests/db/bring.test.sql, and
# with no Bring every answer is as on 16 (5b to 5e and 5g). Its undo, as the migration's header writes it out, gives a
# database at 0016 again, and 0017 runs again after it.
out=$(quiet -d hub_again -f $m17 2>&1)
if [[ $out == *"Bring and the Tomorrow message (migration 0017) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0017 refuses to run twice"
else report "FAIL  migration 0017 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m17 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0016 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0017 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0017 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_15_again17 template hub_15'
before="$(catalog_of hub_15_again17) $(columns_of hub_15_again17)"
out=$(quiet -d hub_15_again17 -f $m17 2>&1)
if [[ $out == *"Change dates keeping due dates (migration 0016) isn't installed (hub_schema_version() is 15). Run 0016_school_redate_keeps.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_15_again17) $(columns_of hub_15_again17)" == "$before" && $(quiet -d hub_15_again17 -A -t -c "select public.hub_schema_version()") == 15 ]]; then
  report "PASS  migration 0017 refuses to run without 0016 (a database at 0015), and changes nothing"
else report "FAIL  migration 0017 refuses to run without 0016  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_16 template hub'
quiet -d hub_set_back_16 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 16 \$\$" >/dev/null
before="$(catalog_of hub_set_back_16) $(columns_of hub_set_back_16)"
out=$(quiet -d hub_set_back_16 -f $m17 2>&1)
if [[ $out == *"Bring and the Tomorrow message (migration 0017) is already installed, but hub_schema_version() was set back to 16. To switch it on again, make hub_schema_version() return 17 (docs/v2-design.md §22). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_16) $(columns_of hub_set_back_16)" == "$before" && $(quiet -d hub_set_back_16 -A -t -c "select public.hub_schema_version()") == 16 ]]; then
  report "PASS  migration 0017 on a database set back to 16: says so (\"set back to 16\"), and changes nothing"
else report "FAIL  migration 0017 on a database set back to 16  (${out:0:200})"; fi
n=0
for broken in 'drop function public.day_text(uuid, date)' \
              'drop function private.digest_item(public.agenda_item, uuid, text, boolean, text, text)' \
              'alter table public.event_changes drop column note' \
              'alter table public.event_changes add column bring text' \
              "create function public.tomorrow_text(p_person uuid) returns text language sql stable set search_path = '' as \$\$ select null::text \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_16_shape$n template hub_16_on15"
  quiet -d "hub_16_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_16_shape$n") $(columns_of "hub_16_shape$n")"
  out=$(quiet -d "hub_16_shape$n" -f $m17 2>&1)
  if [[ $out == *"This database isn't as migration 0016 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_16_shape$n") $(columns_of "hub_16_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_16_shape$n" -A -t -c "select public.hub_schema_version()") == 16 ]]; then
    report "PASS  migration 0017 refuses a database at 0016 not as 0016 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0017 refuses a database at 0016 not as 0016 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it: its drop lines, 0002's my_day_item (written there as "create function"), 0003's
# text_line and digest_item, the delete of the days changed only for their Bring, the two drop column lines, and 0016's
# hub_schema_version. It runs on a database with a weekly event and three changed days: one only for its Bring (gone
# after the undo, so it isn't left marked changed with nothing different), one with a note and a Bring, and one
# skipped with a Bring (both kept, without the Bring).
sql -d postgres -c 'create database hub_undo_17 template hub_17_on16'
quiet -d hub_undo_17 >/dev/null <<'SQL'
insert into public.events (title, start_date, start_time, repeat, repeat_weekdays, bring) values ('Undo check', '2026-11-03', '16:00', 'weekly', '{2}', 'Book');
insert into public.event_changes (event_id, on_date, bring, note, cancelled)
select e.id, d.on_date, d.bring, d.note, d.cancelled from public.events e
cross join (values ('2026-11-10'::date, 'Form', null, false), ('2026-11-17'::date, 'Form', 'Side door', false), ('2026-11-24'::date, 'Form', null, true)) d (on_date, bring, note, cancelled)
where e.title = 'Undo check';
SQL
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m17 | sed -n 's/^--   \(drop .*;\)$/\1/p' | grep -v 'drop column'
  sed -n '/^create function private.my_day_item(a public.agenda_item, p_person uuid, p_lang text)/,/^\$\$;/p' supabase/migrations/0002_home_hub_v2.sql \
    | sed '1s/^create function/create or replace function/'
  sed -n '/^create or replace function private.text_line(a public.agenda_item, p_person uuid, p_lang text)/,/^\$\$;/p' supabase/migrations/0003_google_calendar.sql
  sed -n '/^create or replace function private.digest_item(a public.agenda_item, p_person uuid, p_lang text, p_hide boolean,/,/^\$\$;/p' supabase/migrations/0003_google_calendar.sql
  sed -n '/^-- Undo (not needed/,/^-- =====/p' $m17 | sed -n 's/^--   \(delete from .*;\|alter .* drop column .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m16
} >"$dir/undo_0017.sql"
undo=$(quiet -d hub_undo_17 -f "$dir/undo_0017.sql" 2>&1)
got_undo="$(quiet -d hub_undo_17 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_17) == "$(catalog_of hub_16_on15)" && $(columns_of hub_undo_17) == "$(columns_of hub_16_on15)" && $(policies_of hub_undo_17) == "$(policies_of hub_16_on15)" ]] && echo same-as-0016)"
days_left=$(quiet -d hub_undo_17 -A -t -c "select string_agg(c.on_date::text || ':' || coalesce(c.note, '-') || ':' || c.cancelled, ',' order by c.on_date) from public.event_changes c join public.events e on e.id = c.event_id where e.title = 'Undo check'")
out=$(quiet -d hub_undo_17 -f $m17 2>&1)
got_again="$(quiet -d hub_undo_17 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_17) == "$(catalog_of hub_17_on16)" && $(columns_of hub_undo_17) == "$(columns_of hub_17_on16)" && $(policies_of hub_undo_17) == "$(policies_of hub_17_on16)" ]] && echo same-as-0017)"
if [[ $(grep -c '^drop \|^alter \|^delete ' "$dir/undo_0017.sql") == 10 && $(grep -n '^delete \|^alter ' "$dir/undo_0017.sql" | head -n 1 | grep -c ':delete ') == 1 \
      && $(grep -c '^create or replace function private\.\(my_day_item\|text_line\|digest_item\)' "$dir/undo_0017.sql") == 3 \
      && -z $undo && $got_undo == "16 same-as-0016" && $days_left == "2026-11-17:Side door:false,2026-11-24:-:true" && -z $out && $got_again == "17 same-as-0017" ]]; then
  report "PASS  migration 0017's undo (as its header says): as at 0016, a day changed only for its Bring gone and the others kept; then 0017 runs again, as at 0017"
else report "FAIL  migration 0017's undo  (undo: ${undo:0:200}; then: $got_undo; days: $days_left; again: ${out:0:150} $got_again)"; fi

# 0018 (keeping what the school gave, docs/v1.3-homework.md §23.6) refuses to run twice, on a v1 database, without 0017
# (at 0016), on a database set back to 17, and on a database at 0017 that isn't as 0017 left it: each says why, and
# changes nothing. On a database at 0017 it applies (above: as a fresh install); what it changes is in
# tests/db/school_given.test.sql. Once, it hides what had already left New from school: an item on an 'assigned' link
# given more than 10 days ago that nobody added or hid, and nothing else. Its undo, as the migration's header writes it
# out, gives a database at 0017 again (school_store's old signature and grants back), and 0018 runs again after it.
out=$(quiet -d hub_again -f $m18 2>&1)
if [[ $out == *"Keeping what the school gave (migration 0018) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0018 refuses to run twice"
else report "FAIL  migration 0018 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m18 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0017 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0018 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0018 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_16_again18 template hub_16_on15'
before="$(catalog_of hub_16_again18) $(columns_of hub_16_again18)"
out=$(quiet -d hub_16_again18 -f $m18 2>&1)
if [[ $out == *"Bring and the Tomorrow message (migration 0017) isn't installed (hub_schema_version() is 16). Run 0017_bring_tomorrow.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_16_again18) $(columns_of hub_16_again18)" == "$before" && $(quiet -d hub_16_again18 -A -t -c "select public.hub_schema_version()") == 16 ]]; then
  report "PASS  migration 0018 refuses to run without 0017 (a database at 0016), and changes nothing"
else report "FAIL  migration 0018 refuses to run without 0017  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_17 template hub'
quiet -d hub_set_back_17 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 17 \$\$" >/dev/null
before="$(catalog_of hub_set_back_17) $(columns_of hub_set_back_17)"
out=$(quiet -d hub_set_back_17 -f $m18 2>&1)
if [[ $out == *"Keeping what the school gave (migration 0018) is already installed, but hub_schema_version() was set back to 17. To switch it on again, make hub_schema_version() return 18 (docs/v1.3-homework.md §23.6). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_17) $(columns_of hub_set_back_17)" == "$before" && $(quiet -d hub_set_back_17 -A -t -c "select public.hub_schema_version()") == 17 ]]; then
  report "PASS  migration 0018 on a database set back to 17: says so (\"set back to 17\"), and changes nothing"
else report "FAIL  migration 0018 on a database set back to 17  (${out:0:200})"; fi
n=0
for broken in 'drop function public.tomorrow_text(uuid)' \
              'drop function private.school_trim()' \
              'alter table public.school_feeds drop constraint school_feeds_date_rule_check; alter table public.school_feeds add constraint school_feeds_date_rule_check check (date_rule in ('"'"'start'"'"', '"'"'end'"'"'))' \
              'alter table public.school_items drop column hidden'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_17_shape$n template hub_17_on16"
  quiet -d "hub_17_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_17_shape$n") $(columns_of "hub_17_shape$n")"
  out=$(quiet -d "hub_17_shape$n" -f $m18 2>&1)
  if [[ $out == *"This database isn't as migration 0017 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_17_shape$n") $(columns_of "hub_17_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_17_shape$n" -A -t -c "select public.hub_schema_version()") == 17 ]]; then
    report "PASS  migration 0018 refuses a database at 0017 not as 0017 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0018 refuses a database at 0017 not as 0017 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The one-time hide, on a database at 0017 with two kids' Assignments links: one dated by the day each was given, one
# by the last day. Only the first link's item given 12 days ago that nobody added or hid is hidden.
sql -d postgres -c 'create database hub_hide_18 template hub_17_on16'
quiet -d hub_hide_18 >/dev/null <<'SQL'
with p as (select id, row_number() over (order by id) as r from public.people limit 2)
insert into public.homework_kids (kid_id) select id from p;
insert into public.school_feeds (kid_id, kind, host, url_end, date_rule, checked)
select k.kid_id, 'assignments', 'academy.school.example', 'a1b2', case when row_number() over (order by k.kid_id) = 1 then 'assigned' else 'end' end, true
from public.homework_kids k;
insert into public.school_items (feed_id, key, has_uid, title, first_day, last_day, due_date, hidden, first_seen_at, last_seen_at)
select f.id, md5(f.date_rule || x.t), false, x.t, public.today_local() - x.d, public.today_local() - x.d, public.today_local() - x.d, x.h, now(), now()
from public.school_feeds f
cross join (values ('Given 12 days ago', 12, false), ('Given 5 days ago', 5, false), ('Hidden already', 12, true)) x (t, d, h);
SQL
out=$(quiet -d hub_hide_18 -f $m18 2>&1)
got=$(quiet -d hub_hide_18 -A -t -c "select string_agg(f.date_rule || ':' || i.title || ':' || i.hidden, ',' order by f.date_rule, i.title) from public.school_items i join public.school_feeds f on f.id = i.feed_id")
if [[ -z $out && $got == "assigned:Given 12 days ago:true,assigned:Given 5 days ago:false,assigned:Hidden already:true,end:Given 12 days ago:false,end:Given 5 days ago:false,end:Hidden already:true" ]]; then
  report "PASS  migration 0018 hides once what had left New from school (an assigned link's item given 12 days ago), and nothing else"
else report "FAIL  migration 0018 hides once what had left New from school  (${out:0:200}; got $got)"; fi
sql -d postgres -c 'create database hub_undo_18 template hub_18_on17'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m18 | sed -n 's/^--   \(drop function .*;\)$/\1/p'
  sed -n '/^create or replace function public.school_store(p_run uuid, p_feed uuid, p_items jsonb, p_stop text, p_repeats int default 0)/,/^\$\$;/p' supabase/migrations/0009_school_keys.sql
  grep '^\(revoke\|grant \) execute on function public.school_store(uuid, uuid, jsonb, text, int) ' supabase/migrations/0006_homework_school.sql
  sed -n '/^create or replace function private.school_new(p_kid uuid)/,/^\$\$;/p' $m15
  sed -n '/^create or replace function public.school_feed_status(p_kid uuid)/,/^\$\$;/p' $m15
  sed -n '/^create function private.school_trim()/,/^\$\$;/p' supabase/migrations/0006_homework_school.sql | sed '1s/^create function/create or replace function/'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m17
} >"$dir/undo_0018.sql"
undo=$(quiet -d hub_undo_18 -f "$dir/undo_0018.sql" 2>&1)
got_undo="$(quiet -d hub_undo_18 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_18) == "$(catalog_of hub_17_on16)" && $(columns_of hub_undo_18) == "$(columns_of hub_17_on16)" && $(policies_of hub_undo_18) == "$(policies_of hub_17_on16)" ]] && echo same-as-0017)"
grants=$(quiet -d hub_undo_18 -A -t -c "select has_function_privilege('service_role', 'public.school_store(uuid, uuid, jsonb, text, int)', 'execute') || ' ' || has_function_privilege('anon', 'public.school_store(uuid, uuid, jsonb, text, int)', 'execute') || ' ' || has_function_privilege('authenticated', 'public.school_store(uuid, uuid, jsonb, text, int)', 'execute')")
out=$(quiet -d hub_undo_18 -f $m18 2>&1)
got_again="$(quiet -d hub_undo_18 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_18) == "$(catalog_of hub_18_on17)" && $(columns_of hub_undo_18) == "$(columns_of hub_18_on17)" && $(policies_of hub_undo_18) == "$(policies_of hub_18_on17)" ]] && echo same-as-0018)"
if [[ $(grep -c '^drop function ' "$dir/undo_0018.sql") == 2 && $(grep -c '^create or replace function ' "$dir/undo_0018.sql") == 5 && $(grep -c '^\(revoke\|grant \) execute' "$dir/undo_0018.sql") == 2 \
      && -z $undo && $got_undo == "17 same-as-0017" && $grants == "true false false" && -z $out && $got_again == "18 same-as-0018" ]]; then
  report "PASS  migration 0018's undo (as its header says): as at 0017, school_store's old signature granted to service_role only; then 0018 runs again, as at 0018"
else report "FAIL  migration 0018's undo  (undo: ${undo:0:200}; then: $got_undo; grants: $grants; again: ${out:0:150} $got_again)"; fi

# 0019 (the routine, docs/v1.3-homework.md §24) refuses to run twice, on a v1 database, without 0018 (at 0017), on a
# database set back to 18, and on a database at 0018 that isn't as 0018 left it: each says why, and changes nothing. On
# a database at 0018 it applies (above: as a fresh install); what it adds is in tests/db/routine.test.sql. Its undo, as
# the migration's header writes it out, gives a database at 0018 again (the routine points paid gone with it), and 0019
# runs again after it.
out=$(quiet -d hub_again -f $m19 2>&1)
if [[ $out == *"The routine (migration 0019) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0019 refuses to run twice"
else report "FAIL  migration 0019 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m19 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0018 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0019 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0019 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_17_again19 template hub_17_on16'
before="$(catalog_of hub_17_again19) $(columns_of hub_17_again19)"
out=$(quiet -d hub_17_again19 -f $m19 2>&1)
if [[ $out == *"Keeping what the school gave (migration 0018) isn't installed (hub_schema_version() is 17). Run 0018_school_given_keep.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_17_again19) $(columns_of hub_17_again19)" == "$before" && $(quiet -d hub_17_again19 -A -t -c "select public.hub_schema_version()") == 17 ]]; then
  report "PASS  migration 0019 refuses to run without 0018 (a database at 0017), and changes nothing"
else report "FAIL  migration 0019 refuses to run without 0018  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_18 template hub'
quiet -d hub_set_back_18 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 18 \$\$" >/dev/null
before="$(catalog_of hub_set_back_18) $(columns_of hub_set_back_18)"
out=$(quiet -d hub_set_back_18 -f $m19 2>&1)
if [[ $out == *"The routine (migration 0019) is already installed, but hub_schema_version() was set back to 18. To switch it on again, make hub_schema_version() return 19 (docs/v1.3-homework.md §24). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_18) $(columns_of hub_set_back_18)" == "$before" && $(quiet -d hub_set_back_18 -A -t -c "select public.hub_schema_version()") == 18 ]]; then
  report "PASS  migration 0019 on a database set back to 18: says so (\"set back to 18\"), and changes nothing"
else report "FAIL  migration 0019 on a database set back to 18  (${out:0:200})"; fi
n=0
for broken in 'drop function public.school_store(uuid, uuid, jsonb, text, int, date)' \
              'drop function private.homework_card(uuid, text)' \
              'alter table public.points_ledger drop constraint points_ledger_kind_check' \
              'alter table public.homework_kids add column routine_points int'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_18_shape$n template hub_18_on17"
  quiet -d "hub_18_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_18_shape$n") $(columns_of "hub_18_shape$n")"
  out=$(quiet -d "hub_18_shape$n" -f $m19 2>&1)
  if [[ $out == *"This database isn't as migration 0018 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_18_shape$n") $(columns_of "hub_18_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_18_shape$n" -A -t -c "select public.hub_schema_version()") == 18 ]]; then
    report "PASS  migration 0019 refuses a database at 0018 not as 0018 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0019 refuses a database at 0018 not as 0018 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines, 0005's get_person_day and 0018's
# hub_schema_version), on a database at 0019 with a routine, a tick and a routine entry in the ledger.
sql -d postgres -c 'create database hub_undo_19 template hub_19_on18'
quiet -d hub_undo_19 >/dev/null <<'SQL'
insert into public.homework_kids (kid_id) select id from public.people order by id limit 1;
insert into public.routine_sections (kid_id, pos, title) select kid_id, 1, 'Morning' from public.homework_kids;
insert into public.routine_items (section_id, pos, title) select id, 1, 'Make bed' from public.routine_sections;
insert into public.routine_ticks (item_id, day, at, who) select id, current_date, now(), 'x (My day)' from public.routine_items;
insert into public.points_ledger (kid_id, at, day, kind, delta, note, who, routine_section_id)
select s.kid_id, now(), current_date, 'routine', 2, 'Morning', 'x (My day)', s.id from public.routine_sections s;
SQL
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m19 | sed -n 's/^--   \(revoke .*;\|drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.get_person_day(p_token text)/,/^\$\$;/p' supabase/migrations/0005_homework.sql
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m18
} >"$dir/undo_0019.sql"
undo=$(quiet -d hub_undo_19 -f "$dir/undo_0019.sql" 2>&1)
got_undo="$(quiet -d hub_undo_19 -A -t -c "select public.hub_schema_version() || ' ' || (select count(*) from public.points_ledger where kind = 'routine')" 2>&1) $([[ $(catalog_of hub_undo_19) == "$(catalog_of hub_18_on17)" && $(columns_of hub_undo_19) == "$(columns_of hub_18_on17)" && $(policies_of hub_undo_19) == "$(policies_of hub_18_on17)" ]] && echo same-as-0018)"
out=$(quiet -d hub_undo_19 -f $m19 2>&1)
got_again="$(quiet -d hub_undo_19 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_19) == "$(catalog_of hub_19_on18)" && $(columns_of hub_undo_19) == "$(columns_of hub_19_on18)" && $(policies_of hub_undo_19) == "$(policies_of hub_19_on18)" ]] && echo same-as-0019)"
if [[ $(grep -c '^drop \|^alter \|^delete ' "$dir/undo_0019.sql") == 14 && $(grep -c '^create or replace function ' "$dir/undo_0019.sql") == 2 \
      && -z $undo && $got_undo == "18 0 same-as-0018" && -z $out && $got_again == "19 same-as-0019" ]]; then
  report "PASS  migration 0019's undo (as its header says): as at 0018, the routine and its points gone; then 0019 runs again, as at 0019"
else report "FAIL  migration 0019's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0020 (the family board, docs/v2-design.md §25) refuses to run twice, on a v1 database, without 0019 (at 0018), on a
# database set back to 19, and on a database at 0019 that isn't as 0019 left it: each says why, and changes nothing. On
# a database at 0019 it applies (above: as a fresh install); what it adds is in tests/db/board.test.sql. Its undo, as
# the migration's header writes it out, gives a database at 0019 again (the board's link gone), and 0020 runs again
# after it.
out=$(quiet -d hub_again -f $m20 2>&1)
if [[ $out == *"The family board (migration 0020) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0020 refuses to run twice"
else report "FAIL  migration 0020 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m20 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0019 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0020 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0020 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_18_again20 template hub_18_on17'
before="$(catalog_of hub_18_again20) $(columns_of hub_18_again20)"
out=$(quiet -d hub_18_again20 -f $m20 2>&1)
if [[ $out == *"The routine (migration 0019) isn't installed (hub_schema_version() is 18). Run 0019_routine.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_18_again20) $(columns_of hub_18_again20)" == "$before" && $(quiet -d hub_18_again20 -A -t -c "select public.hub_schema_version()") == 18 ]]; then
  report "PASS  migration 0020 refuses to run without 0019 (a database at 0018), and changes nothing"
else report "FAIL  migration 0020 refuses to run without 0019  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_19 template hub'
quiet -d hub_set_back_19 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 19 \$\$" >/dev/null
before="$(catalog_of hub_set_back_19) $(columns_of hub_set_back_19)"
out=$(quiet -d hub_set_back_19 -f $m20 2>&1)
if [[ $out == *"The family board (migration 0020) is already installed, but hub_schema_version() was set back to 19. To switch it on again, make hub_schema_version() return 20 (docs/v2-design.md §25). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_19) $(columns_of hub_set_back_19)" == "$before" && $(quiet -d hub_set_back_19 -A -t -c "select public.hub_schema_version()") == 19 ]]; then
  report "PASS  migration 0020 on a database set back to 19: says so (\"set back to 19\"), and changes nothing"
else report "FAIL  migration 0020 on a database set back to 19  (${out:0:200})"; fi
n=0
for broken in 'drop function private.routine_view(uuid, date)' \
              'drop function private.undo_task(uuid, uuid, text)' \
              'drop index public.points_ledger_routine_day'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_19_shape$n template hub_19_on18"
  quiet -d "hub_19_shape$n" -c "$broken" >/dev/null
  before="$(catalog_of "hub_19_shape$n") $(columns_of "hub_19_shape$n")"
  out=$(quiet -d "hub_19_shape$n" -f $m20 2>&1)
  if [[ $out == *"This database isn't as migration 0019 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_19_shape$n") $(columns_of "hub_19_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_19_shape$n" -A -t -c "select public.hub_schema_version()") == 19 ]]; then
    report "PASS  migration 0020 refuses a database at 0019 not as 0019 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0020 refuses a database at 0019 not as 0019 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop lines and 0019's hub_schema_version), on a database at 0020 with a link.
sql -d postgres -c 'create database hub_undo_20 template hub_20_on19'
quiet -d hub_undo_20 -c "insert into public.family_board (token) values (repeat('a', 32))" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m20 | sed -n 's/^--   \(revoke .*;\|drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m19
} >"$dir/undo_0020.sql"
undo=$(quiet -d hub_undo_20 -f "$dir/undo_0020.sql" 2>&1)
got_undo="$(quiet -d hub_undo_20 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_20) == "$(catalog_of hub_19_on18)" && $(columns_of hub_undo_20) == "$(columns_of hub_19_on18)" && $(policies_of hub_undo_20) == "$(policies_of hub_19_on18)" ]] && echo same-as-0019)"
out=$(quiet -d hub_undo_20 -f $m20 2>&1)
got_again="$(quiet -d hub_undo_20 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_20) == "$(catalog_of hub_20_on19)" && $(columns_of hub_undo_20) == "$(columns_of hub_20_on19)" && $(policies_of hub_undo_20) == "$(policies_of hub_20_on19)" ]] && echo same-as-0020)"
if [[ $(grep -c '^drop ' "$dir/undo_0020.sql") == 9 && $(grep -c '^create or replace function ' "$dir/undo_0020.sql") == 1 \
      && -z $undo && $got_undo == "19 same-as-0019" && -z $out && $got_again == "20 same-as-0020" ]]; then
  report "PASS  migration 0020's undo (as its header says): as at 0019, the board's link gone; then 0020 runs again, as at 0020"
else report "FAIL  migration 0020's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0021 (the coach, docs/v1.3-homework.md §25) refuses to run twice, on a v1 database, without 0020 (at 0019), on a
# database set back to 20, and on a database at 0020 that isn't as 0020 left it (a function whose check it rewrites
# changed, or a policy gone): each says why, and changes nothing. On a database at 0020 it applies (above: as a fresh
# install); what it changes is in tests/db/coach_adult.test.sql. Its undo, as the migration's header writes it out,
# gives a database at 0020 again, every function body exactly as 0020 left it, and 0021 runs again after it.
out=$(quiet -d hub_again -f $m21 2>&1)
if [[ $out == *"The coach (migration 0021) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0021 refuses to run twice"
else report "FAIL  migration 0021 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m21 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0020 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0021 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0021 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_19_again21 template hub_19_on18'
before="$(catalog_of hub_19_again21) $(columns_of hub_19_again21)"
out=$(quiet -d hub_19_again21 -f $m21 2>&1)
if [[ $out == *"The family board (migration 0020) isn't installed (hub_schema_version() is 19). Run 0020_family_board.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_19_again21) $(columns_of hub_19_again21)" == "$before" && $(quiet -d hub_19_again21 -A -t -c "select public.hub_schema_version()") == 19 ]]; then
  report "PASS  migration 0021 refuses to run without 0020 (a database at 0019), and changes nothing"
else report "FAIL  migration 0021 refuses to run without 0020  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_20 template hub'
quiet -d hub_set_back_20 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 20 \$\$" >/dev/null
before="$(catalog_of hub_set_back_20) $(columns_of hub_set_back_20)"
out=$(quiet -d hub_set_back_20 -f $m21 2>&1)
if [[ $out == *"The coach (migration 0021) is already installed, but hub_schema_version() was set back to 20. To switch it on again, make hub_schema_version() return 21 (docs/v1.3-homework.md §25). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_20) $(columns_of hub_set_back_20)" == "$before" && $(quiet -d hub_set_back_20 -A -t -c "select public.hub_schema_version()") == 20 ]]; then
  report "PASS  migration 0021 on a database set back to 20: says so (\"set back to 20\"), and changes nothing"
else report "FAIL  migration 0021 on a database set back to 20  (${out:0:200})"; fi
n=0
for broken in 'drop function public.homework_ai_draft(uuid, text)' \
              "create or replace function public.void_points(p_entry uuid, p_note text) returns jsonb language plpgsql security definer set search_path = '' as \$\$ begin return null; end \$\$" \
              'drop policy "Parents remove rewards" on public.rewards' \
              'drop function private.monday(date) cascade'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_20_shape$n template hub_20_on19"
  quiet -d "hub_20_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_20_shape$n") $(columns_of "hub_20_shape$n") $(policies_of "hub_20_shape$n")"
  out=$(quiet -d "hub_20_shape$n" -f $m21 2>&1)
  if [[ $out == *"This database isn't as migration 0020 left it. Nothing was changed."* ]] \
     && [[ "$(catalog_of "hub_20_shape$n") $(columns_of "hub_20_shape$n") $(policies_of "hub_20_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_20_shape$n" -A -t -c "select public.hub_schema_version()") == 20 ]]; then
    report "PASS  migration 0021 refuses a database at 0020 not as 0020 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0021 refuses a database at 0020 not as 0020 left it (${broken:0:90})  (${out:0:200})"; fi
done
# A database pasted in the SQL Editor keeps CRLF line ends in the function bodies: 0021 rewrites them as they are.
sql -d postgres -c 'create database hub_20_crlf template hub_20_on19'
quiet -d hub_20_crlf -c "do \$\$ declare r record; begin for r in select p.oid from pg_proc p where p.oid = 'public.void_points(uuid, text)'::regprocedure loop execute replace(pg_get_functiondef(r.oid), chr(10), chr(13) || chr(10)); end loop; end \$\$" >/dev/null
out=$(quiet -d hub_20_crlf -f $m21 2>&1)
got=$(quiet -d hub_20_crlf -A -t -c "select public.hub_schema_version() || ' ' || (select (p.prosrc like '%private.is_coach()%' and p.prosrc like '%' || chr(13) || '%') from pg_proc p where p.oid = 'public.void_points(uuid, text)'::regprocedure)")
if [[ -z $out && $got == "21 true" ]]; then
  report "PASS  migration 0021 on a database whose bodies have CRLF line ends (pasted in the SQL Editor): applies, the check rewritten, the line ends kept"
else report "FAIL  migration 0021 on a database with CRLF bodies  (${out:0:200}; $got)"; fi
# The undo, as the header writes it (its lines and 0020's hub_schema_version), on a database at 0021 with a coach.
sql -d postgres -c 'create database hub_undo_21 template hub_21_on20'
quiet -d hub_undo_21 -c "update public.people set coach = true where role = 'adult'" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m21 | sed -n 's/^--   \(drop .*;\|alter .*;\|grant .*;\|do .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m20
} >"$dir/undo_0021.sql"
undo=$(quiet -d hub_undo_21 -f "$dir/undo_0021.sql" 2>&1)
got_undo="$(quiet -d hub_undo_21 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_21) == "$(catalog_of hub_20_on19)" && $(columns_of hub_undo_21) == "$(columns_of hub_20_on19)" && $(policies_of hub_undo_21) == "$(policies_of hub_20_on19)" ]] && echo same-as-0020)"
out=$(quiet -d hub_undo_21 -f $m21 2>&1)
got_again="$(quiet -d hub_undo_21 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_21) == "$(catalog_of hub_21_on20)" && $(columns_of hub_undo_21) == "$(columns_of hub_21_on20)" && $(policies_of hub_undo_21) == "$(policies_of hub_21_on20)" ]] && echo same-as-0021)"
if [[ $(grep -c '^drop \|^alter \|^grant \|^do ' "$dir/undo_0021.sql") == 21 && $(grep -c '^create or replace function ' "$dir/undo_0021.sql") == 1 \
      && -z $undo && $got_undo == "20 same-as-0020" && -z $out && $got_again == "21 same-as-0021" ]]; then
  report "PASS  migration 0021's undo (as its header says): as at 0020, every body as 0020 left it; then 0021 runs again, as at 0021"
else report "FAIL  migration 0021's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0022 (the watch list, docs/v2-design.md §27) refuses to run twice, on a v1 database, without 0021 (at 0020), on a
# database set back to 21, and on a database at 0021 that isn't as 0021 left it: each says why, and changes nothing. On
# a database at 0021 it applies (above: as a fresh install); what it adds is in tests/db/watch.test.sql. Its undo, as
# the migration's header writes it out, gives a database at 0021 again (the list gone), and 0022 runs again after it.
out=$(quiet -d hub_again -f $m22 2>&1)
if [[ $out == *"The watch list (migration 0022) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0022 refuses to run twice"
else report "FAIL  migration 0022 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m22 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0021 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0022 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0022 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_20_again22 template hub_20_on19'
before="$(catalog_of hub_20_again22) $(columns_of hub_20_again22)"
out=$(quiet -d hub_20_again22 -f $m22 2>&1)
if [[ $out == *"The coach (migration 0021) isn't installed (hub_schema_version() is 20). Run 0021_coach.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_20_again22) $(columns_of hub_20_again22)" == "$before" && $(quiet -d hub_20_again22 -A -t -c "select public.hub_schema_version()") == 20 ]]; then
  report "PASS  migration 0022 refuses to run without 0021 (a database at 0020), and changes nothing"
else report "FAIL  migration 0022 refuses to run without 0021  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_21 template hub'
quiet -d hub_set_back_21 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 21 \$\$" >/dev/null
before="$(catalog_of hub_set_back_21) $(columns_of hub_set_back_21)"
out=$(quiet -d hub_set_back_21 -f $m22 2>&1)
if [[ $out == *"The watch list (migration 0022) is already installed, but hub_schema_version() was set back to 21. To switch it on again, make hub_schema_version() return 22 (docs/v2-design.md §27). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_21) $(columns_of hub_set_back_21)" == "$before" && $(quiet -d hub_set_back_21 -A -t -c "select public.hub_schema_version()") == 21 ]]; then
  report "PASS  migration 0022 on a database set back to 21: says so (\"set back to 21\"), and changes nothing"
else report "FAIL  migration 0022 on a database set back to 21  (${out:0:200})"; fi
n=0
for broken in 'drop function public.can_coach()' \
              'alter table public.people drop column coach' \
              'alter function public.get_person_day(text) rename to get_person_day_old' \
              'drop function private.count_my_day(uuid, text)'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_21_shape$n template hub_21_on20"
  quiet -d "hub_21_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_21_shape$n") $(columns_of "hub_21_shape$n")"
  out=$(quiet -d "hub_21_shape$n" -f $m22 2>&1)
  if [[ $out == *"This database isn't as migration 0021 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_21_shape$n") $(columns_of "hub_21_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_21_shape$n" -A -t -c "select public.hub_schema_version()") == 21 ]]; then
    report "PASS  migration 0022 refuses a database at 0021 not as 0021 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0022 refuses a database at 0021 not as 0021 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop lines and 0021's hub_schema_version), on a database at 0022 with an item.
sql -d postgres -c 'create database hub_undo_22 template hub_22_on21'
quiet -d hub_undo_22 -c "insert into public.watch_items (title) values ('A movie')" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m22 | sed -n 's/^--   \(drop .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m21
} >"$dir/undo_0022.sql"
undo=$(quiet -d hub_undo_22 -f "$dir/undo_0022.sql" 2>&1)
got_undo="$(quiet -d hub_undo_22 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_22) == "$(catalog_of hub_21_on20)" && $(columns_of hub_undo_22) == "$(columns_of hub_21_on20)" && $(policies_of hub_undo_22) == "$(policies_of hub_21_on20)" ]] && echo same-as-0021)"
out=$(quiet -d hub_undo_22 -f $m22 2>&1)
got_again="$(quiet -d hub_undo_22 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_22) == "$(catalog_of hub_22_on21)" && $(columns_of hub_undo_22) == "$(columns_of hub_22_on21)" && $(policies_of hub_undo_22) == "$(policies_of hub_22_on21)" ]] && echo same-as-0022)"
if [[ $(grep -c '^drop \|^alter \|^grant ' "$dir/undo_0022.sql") == 9 && $(grep -c '^create or replace function ' "$dir/undo_0022.sql") == 1 \
      && -z $undo && $got_undo == "21 same-as-0021" && -z $out && $got_again == "22 same-as-0022" ]]; then
  report "PASS  migration 0022's undo (as its header says): as at 0021, the list gone; then 0022 runs again, as at 0022"
else report "FAIL  migration 0022's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0023 (Missing and Graded, docs/v1.3-homework.md §26) refuses to run twice, on a v1 database, without 0022 (at 0021), on
# a database set back to 22, and on a database at 0022 that isn't as 0022 left it: each says why, and changes nothing. On
# a database at 0022 it applies (above: as a fresh install); what it adds is in tests/db/school_marks.test.sql. Its undo,
# as the migration's header writes it out, gives a database at 0022 again (the marks gone), and 0023 runs again after it.
out=$(quiet -d hub_again -f $m23 2>&1)
if [[ $out == *"Missing and Graded (migration 0023) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0023 refuses to run twice"
else report "FAIL  migration 0023 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m23 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0022 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0023 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0023 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_21_again23 template hub_21_on20'
before="$(catalog_of hub_21_again23) $(columns_of hub_21_again23)"
out=$(quiet -d hub_21_again23 -f $m23 2>&1)
if [[ $out == *"The watch list (migration 0022) isn't installed (hub_schema_version() is 21). Run 0022_watch_list.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_21_again23) $(columns_of hub_21_again23)" == "$before" && $(quiet -d hub_21_again23 -A -t -c "select public.hub_schema_version()") == 21 ]]; then
  report "PASS  migration 0023 refuses to run without 0022 (a database at 0021), and changes nothing"
else report "FAIL  migration 0023 refuses to run without 0022  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_22 template hub'
quiet -d hub_set_back_22 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 22 \$\$" >/dev/null
before="$(catalog_of hub_set_back_22) $(columns_of hub_set_back_22)"
out=$(quiet -d hub_set_back_22 -f $m23 2>&1)
if [[ $out == *"Missing and Graded (migration 0023) are already installed, but hub_schema_version() was set back to 22. To switch them on again, make hub_schema_version() return 23 (docs/v1.3-homework.md §26). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_22) $(columns_of hub_set_back_22)" == "$before" && $(quiet -d hub_set_back_22 -A -t -c "select public.hub_schema_version()") == 22 ]]; then
  report "PASS  migration 0023 on a database set back to 22: says so (\"set back to 22\"), and changes nothing"
else report "FAIL  migration 0023 on a database set back to 22  (${out:0:200})"; fi
n=0
for broken in 'drop table public.watch_items' \
              'alter table public.assignments add column grade text'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_22_shape$n template hub_22_on21"
  quiet -d "hub_22_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_22_shape$n") $(columns_of "hub_22_shape$n")"
  out=$(quiet -d "hub_22_shape$n" -f $m23 2>&1)
  if [[ $out == *"This database isn't as migration 0022 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_22_shape$n") $(columns_of "hub_22_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_22_shape$n" -A -t -c "select public.hub_schema_version()") == 22 ]]; then
    report "PASS  migration 0023 refuses a database at 0022 not as 0022 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0023 refuses a database at 0022 not as 0022 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its alter line and 0022's hub_schema_version), on a database at 0023 with a mark.
sql -d postgres -c 'create database hub_undo_23 template hub_23_on22'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m23 | sed -n 's/^--   \(drop .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m22
} >"$dir/undo_0023.sql"
undo=$(quiet -d hub_undo_23 -f "$dir/undo_0023.sql" 2>&1)
got_undo="$(quiet -d hub_undo_23 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_23) == "$(catalog_of hub_22_on21)" && $(columns_of hub_undo_23) == "$(columns_of hub_22_on21)" && $(policies_of hub_undo_23) == "$(policies_of hub_22_on21)" ]] && echo same-as-0022)"
out=$(quiet -d hub_undo_23 -f $m23 2>&1)
got_again="$(quiet -d hub_undo_23 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_23) == "$(catalog_of hub_23_on22)" && $(columns_of hub_undo_23) == "$(columns_of hub_23_on22)" && $(policies_of hub_undo_23) == "$(policies_of hub_23_on22)" ]] && echo same-as-0023)"
if [[ $(grep -c '^drop \|^alter \|^grant ' "$dir/undo_0023.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0023.sql") == 1 \
      && -z $undo && $got_undo == "22 same-as-0022" && -z $out && $got_again == "23 same-as-0023" ]]; then
  report "PASS  migration 0023's undo (as its header says): as at 0022, the marks gone; then 0023 runs again, as at 0023"
else report "FAIL  migration 0023's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0024 (selections, docs/v1.4-project-guests.md §9) refuses to run twice, on a v1 database, without 0023 (at 0022), on a
# database set back to 23, and on a database at 0023 that isn't as 0023 left it: each says why, and changes nothing. On
# a database at 0023 it applies (above: as a fresh install); what it adds is in tests/db/selections.test.sql. Its undo,
# as the migration's header writes it out, gives a database at 0023 again (the list gone), and 0024 runs again after it.
out=$(quiet -d hub_again -f $m24 2>&1)
if [[ $out == *"Selections (migration 0024) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0024 refuses to run twice"
else report "FAIL  migration 0024 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m24 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0023 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0024 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0024 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_22_again24 template hub_22_on21'
before="$(catalog_of hub_22_again24) $(columns_of hub_22_again24)"
out=$(quiet -d hub_22_again24 -f $m24 2>&1)
if [[ $out == *"Missing and Graded (migration 0023) isn't installed (hub_schema_version() is 22). Run 0023_school_marks.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_22_again24) $(columns_of hub_22_again24)" == "$before" && $(quiet -d hub_22_again24 -A -t -c "select public.hub_schema_version()") == 22 ]]; then
  report "PASS  migration 0024 refuses to run without 0023 (a database at 0022), and changes nothing"
else report "FAIL  migration 0024 refuses to run without 0023  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_23 template hub'
quiet -d hub_set_back_23 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 23 \$\$" >/dev/null
before="$(catalog_of hub_set_back_23) $(columns_of hub_set_back_23)"
out=$(quiet -d hub_set_back_23 -f $m24 2>&1)
if [[ $out == *"Selections (migration 0024) are already installed, but hub_schema_version() was set back to 23. To switch them on again, make hub_schema_version() return 24 (docs/v2-design.md §30). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_23) $(columns_of hub_set_back_23)" == "$before" && $(quiet -d hub_set_back_23 -A -t -c "select public.hub_schema_version()") == 23 ]]; then
  report "PASS  migration 0024 on a database set back to 23: says so (\"set back to 23\"), and changes nothing"
else report "FAIL  migration 0024 on a database set back to 23  (${out:0:200})"; fi
n=0
for broken in 'alter table public.assignments drop column grade, drop column school_mark' \
              "create function private.selection_tidy() returns trigger language plpgsql set search_path = '' as \$\$ begin return new; end \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_23_shape$n template hub_23_on22"
  quiet -d "hub_23_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_23_shape$n") $(columns_of "hub_23_shape$n")"
  out=$(quiet -d "hub_23_shape$n" -f $m24 2>&1)
  if [[ $out == *"This database isn't as migration 0023 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_23_shape$n") $(columns_of "hub_23_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_23_shape$n" -A -t -c "select public.hub_schema_version()") == 23 ]]; then
    report "PASS  migration 0024 refuses a database at 0023 not as 0023 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0024 refuses a database at 0023 not as 0023 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop lines and 0023's hub_schema_version), on a database at 0024 with a selection.
sql -d postgres -c 'create database hub_undo_24 template hub_24_on23'
quiet -d hub_undo_24 -c "insert into public.project_selections (project_id, item) select id, 'Cabinet knobs' from public.projects limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m24 | sed -n 's/^--   \(drop .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m23
} >"$dir/undo_0024.sql"
undo=$(quiet -d hub_undo_24 -f "$dir/undo_0024.sql" 2>&1)
got_undo="$(quiet -d hub_undo_24 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_24) == "$(catalog_of hub_23_on22)" && $(columns_of hub_undo_24) == "$(columns_of hub_23_on22)" && $(policies_of hub_undo_24) == "$(policies_of hub_23_on22)" ]] && echo same-as-0023)"
out=$(quiet -d hub_undo_24 -f $m24 2>&1)
got_again="$(quiet -d hub_undo_24 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_24) == "$(catalog_of hub_24_on23)" && $(columns_of hub_undo_24) == "$(columns_of hub_24_on23)" && $(policies_of hub_undo_24) == "$(policies_of hub_24_on23)" ]] && echo same-as-0024)"
if [[ $(grep -c '^drop \|^alter \|^grant ' "$dir/undo_0024.sql") == 2 && $(grep -c '^create or replace function ' "$dir/undo_0024.sql") == 1 \
      && -z $undo && $got_undo == "23 same-as-0023" && -z $out && $got_again == "24 same-as-0024" ]]; then
  report "PASS  migration 0024's undo (as its header says): as at 0023, the list gone; then 0024 runs again, as at 0024"
else report "FAIL  migration 0024's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0025 (the Sunday sheets, docs/v2-design.md §31) refuses to run twice, on a v1 database, without 0024 (at 0023), on a
# database set back to 24, and on a database at 0024 that isn't as 0024 left it: each says why, and changes nothing. On
# a database at 0024 it applies (above: as a fresh install); what it adds is in tests/db/weekly.test.sql. Its undo, as
# the migration's header writes it out, gives a database at 0024 again (the settings and the sent log gone), and 0025
# runs again after it.
out=$(quiet -d hub_again -f $m25 2>&1)
if [[ $out == *"The Sunday sheets (migration 0025) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0025 refuses to run twice"
else report "FAIL  migration 0025 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m25 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0024 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0025 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0025 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_23_again25 template hub_23_on22'
before="$(catalog_of hub_23_again25) $(columns_of hub_23_again25)"
out=$(quiet -d hub_23_again25 -f $m25 2>&1)
if [[ $out == *"Selections (migration 0024) aren't installed (hub_schema_version() is 23). Run 0024_project_selections.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_23_again25) $(columns_of hub_23_again25)" == "$before" && $(quiet -d hub_23_again25 -A -t -c "select public.hub_schema_version()") == 23 ]]; then
  report "PASS  migration 0025 refuses to run without 0024 (a database at 0023), and changes nothing"
else report "FAIL  migration 0025 refuses to run without 0024  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_24 template hub'
quiet -d hub_set_back_24 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 24 \$\$" >/dev/null
before="$(catalog_of hub_set_back_24) $(columns_of hub_set_back_24)"
out=$(quiet -d hub_set_back_24 -f $m25 2>&1)
if [[ $out == *"The Sunday sheets (migration 0025) are already installed, but hub_schema_version() was set back to 24. To switch them on again, make hub_schema_version() return 25 (docs/v2-design.md §31). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_24) $(columns_of hub_set_back_24)" == "$before" && $(quiet -d hub_set_back_24 -A -t -c "select public.hub_schema_version()") == 24 ]]; then
  report "PASS  migration 0025 on a database set back to 24: says so (\"set back to 24\"), and changes nothing"
else report "FAIL  migration 0025 on a database set back to 24  (${out:0:200})"; fi
n=0
for broken in 'drop table public.project_selections' \
              "create function public.weekly_due(p_limit int) returns int language sql set search_path = '' as \$\$ select 0 \$\$" \
              "alter table public.notification_log drop constraint notification_log_kind_check" \
              "alter function private.routine_school_day(date) rename to routine_school_day_old"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_24_shape$n template hub_24_on23"
  quiet -d "hub_24_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_24_shape$n") $(columns_of "hub_24_shape$n")"
  out=$(quiet -d "hub_24_shape$n" -f $m25 2>&1)
  if [[ $out == *"This database isn't as migration 0024 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_24_shape$n") $(columns_of "hub_24_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_24_shape$n" -A -t -c "select public.hub_schema_version()") == 24 ]]; then
    report "PASS  migration 0025 refuses a database at 0024 not as 0024 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0025 refuses a database at 0024 not as 0024 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines and 0024's hub_schema_version), on a database at
# 0025 with the Sunday sheets on and one sent.
sql -d postgres -c 'create database hub_undo_25 template hub_25_on24'
quiet -d hub_undo_25 -c "update public.household set weekly_at = '16:00', weekly_sheets = '[{\"who\": \"family\", \"lang\": \"en\"}]', weekly_to = array[(select id from public.people order by sort_order limit 1)];
                         insert into public.notification_log (person_id, local_date, kind, status) select id, date '2026-11-16', 'weekly', 'sent' from public.people order by sort_order limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m25 | sed -n 's/^--   \(revoke .*;\|drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m24
} >"$dir/undo_0025.sql"
undo=$(quiet -d hub_undo_25 -f "$dir/undo_0025.sql" 2>&1)
got_undo="$(quiet -d hub_undo_25 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_25) == "$(catalog_of hub_24_on23)" && $(columns_of hub_undo_25) == "$(columns_of hub_24_on23)" && $(policies_of hub_undo_25) == "$(policies_of hub_24_on23)" ]] && echo same-as-0024) $(quiet -d hub_undo_25 -A -t -c "select count(*) from public.notification_log where kind = 'weekly'" 2>&1)"
out=$(quiet -d hub_undo_25 -f $m25 2>&1)
got_again="$(quiet -d hub_undo_25 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_25) == "$(catalog_of hub_25_on24)" && $(columns_of hub_undo_25) == "$(columns_of hub_25_on24)" && $(policies_of hub_undo_25) == "$(policies_of hub_25_on24)" ]] && echo same-as-0025)"
if [[ $(grep -c '^revoke \|^drop \|^delete \|^alter ' "$dir/undo_0025.sql") == 10 && $(grep -c '^create or replace function ' "$dir/undo_0025.sql") == 1 \
      && -z $undo && $got_undo == "24 same-as-0024 0" && -z $out && $got_again == "25 same-as-0025" ]]; then
  report "PASS  migration 0025's undo (as its header says): as at 0024, the settings and the sent log gone; then 0025 runs again, as at 0025"
else report "FAIL  migration 0025's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0026 (homework counts, docs/v1.3-homework.md §27) refuses to run twice, on a v1 database, without 0025 (at 0024), on
# a database set back to 25, and on a database at 0025 that isn't as 0025 left it: each says why, and changes nothing.
# On a database at 0025 it applies (above: as a fresh install); what it adds is in tests/db/counts.test.sql. Its undo,
# as the migration's header writes it out, gives a database at 0025 again (the counts gone), and 0026 runs again after it.
out=$(quiet -d hub_again -f $m26 2>&1)
if [[ $out == *"Homework counts (migration 0026) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0026 refuses to run twice"
else report "FAIL  migration 0026 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m26 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0025 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0026 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0026 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_24_again26 template hub_24_on23'
before="$(catalog_of hub_24_again26) $(columns_of hub_24_again26)"
out=$(quiet -d hub_24_again26 -f $m26 2>&1)
if [[ $out == *"The Sunday sheets (migration 0025) aren't installed (hub_schema_version() is 24). Run 0025_weekly_sheets.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_24_again26) $(columns_of hub_24_again26)" == "$before" && $(quiet -d hub_24_again26 -A -t -c "select public.hub_schema_version()") == 24 ]]; then
  report "PASS  migration 0026 refuses to run without 0025 (a database at 0024), and changes nothing"
else report "FAIL  migration 0026 refuses to run without 0025  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_25 template hub'
quiet -d hub_set_back_25 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 25 \$\$" >/dev/null
before="$(catalog_of hub_set_back_25) $(columns_of hub_set_back_25)"
out=$(quiet -d hub_set_back_25 -f $m26 2>&1)
if [[ $out == *"Homework counts (migration 0026) are already installed, but hub_schema_version() was set back to 25. To switch them on again, make hub_schema_version() return 26 (docs/v1.3-homework.md §27). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_25) $(columns_of hub_set_back_25)" == "$before" && $(quiet -d hub_set_back_25 -A -t -c "select public.hub_schema_version()") == 25 ]]; then
  report "PASS  migration 0026 on a database set back to 25: says so (\"set back to 25\"), and changes nothing"
else report "FAIL  migration 0026 on a database set back to 25  (${out:0:200})"; fi
n=0
for broken in 'drop function public.weekly_sheet(uuid, date, text)' \
              "alter function private.homework_view_kid(uuid, text) rename to homework_view_kid_v25" \
              'alter table public.assignments add column count_done int' \
              "create function private.homework_view_kid_v25(p_kid uuid, p_lang text) returns jsonb language sql set search_path = '' as \$\$ select null::jsonb \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_25_shape$n template hub_25_on24"
  quiet -d "hub_25_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_25_shape$n") $(columns_of "hub_25_shape$n")"
  out=$(quiet -d "hub_25_shape$n" -f $m26 2>&1)
  if [[ $out == *"This database isn't as migration 0025 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_25_shape$n") $(columns_of "hub_25_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_25_shape$n" -A -t -c "select public.hub_schema_version()") == 25 ]]; then
    report "PASS  migration 0026 refuses a database at 0025 not as 0025 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0026 refuses a database at 0025 not as 0025 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop and alter lines and 0025's hub_schema_version), on a database at 0026
# with a count set and moved.
sql -d postgres -c 'create database hub_undo_26 template hub_26_on25'
quiet -d hub_undo_26 -c "insert into public.homework_kids (kid_id) select id from public.people order by sort_order limit 1 on conflict do nothing;
                         insert into public.assignments (kid_id, title, due_date, count_goal, count_done) select id, 'ALEKS topics', date '2026-11-20', 7, 5 from public.people order by sort_order limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m26 | sed -n 's/^--   \(drop .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m25
} >"$dir/undo_0026.sql"
undo=$(quiet -d hub_undo_26 -f "$dir/undo_0026.sql" 2>&1)
got_undo="$(quiet -d hub_undo_26 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_26) == "$(catalog_of hub_25_on24)" && $(columns_of hub_undo_26) == "$(columns_of hub_25_on24)" && $(policies_of hub_undo_26) == "$(policies_of hub_25_on24)" ]] && echo same-as-0025)"
out=$(quiet -d hub_undo_26 -f $m26 2>&1)
got_again="$(quiet -d hub_undo_26 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_26) == "$(catalog_of hub_26_on25)" && $(columns_of hub_undo_26) == "$(columns_of hub_26_on25)" && $(policies_of hub_undo_26) == "$(policies_of hub_26_on25)" ]] && echo same-as-0026)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0026.sql") == 6 && $(grep -c '^create or replace function ' "$dir/undo_0026.sql") == 1 \
      && -z $undo && $got_undo == "25 same-as-0025" && -z $out && $got_again == "26 same-as-0026" ]]; then
  report "PASS  migration 0026's undo (as its header says): as at 0025, the counts gone; then 0026 runs again, as at 0026"
else report "FAIL  migration 0026's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0027 (tasks on the calendar, docs/v2-design.md §33) refuses to run twice, on a v1 database, without 0026 (at 0025),
# on a database set back to 26, and on a database at 0026 that isn't as 0026 left it: each says why, and changes
# nothing. On a database at 0026 it applies (above: as a fresh install), every task already there off the Calendar;
# what it adds is in tests/db/task_calendar.test.sql. Its undo, as the migration's header writes it out, gives a
# database at 0026 again, and 0027 runs again after it.
out=$(quiet -d hub_again -f $m27 2>&1)
if [[ $out == *"Tasks on the calendar (migration 0027) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0027 refuses to run twice"
else report "FAIL  migration 0027 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m27 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0026 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0027 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0027 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_25_again27 template hub_25_on24'
before="$(catalog_of hub_25_again27) $(columns_of hub_25_again27)"
out=$(quiet -d hub_25_again27 -f $m27 2>&1)
if [[ $out == *"Homework counts (migration 0026) aren't installed (hub_schema_version() is 25). Run 0026_homework_counts.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_25_again27) $(columns_of hub_25_again27)" == "$before" && $(quiet -d hub_25_again27 -A -t -c "select public.hub_schema_version()") == 25 ]]; then
  report "PASS  migration 0027 refuses to run without 0026 (a database at 0025), and changes nothing"
else report "FAIL  migration 0027 refuses to run without 0026  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_26 template hub'
quiet -d hub_set_back_26 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 26 \$\$" >/dev/null
before="$(catalog_of hub_set_back_26) $(columns_of hub_set_back_26)"
out=$(quiet -d hub_set_back_26 -f $m27 2>&1)
if [[ $out == *"Tasks on the calendar (migration 0027) are already installed, but hub_schema_version() was set back to 26. To switch them on again, make hub_schema_version() return 27 (docs/v2-design.md §33). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_26) $(columns_of hub_set_back_26)" == "$before" && $(quiet -d hub_set_back_26 -A -t -c "select public.hub_schema_version()") == 26 ]]; then
  report "PASS  migration 0027 on a database set back to 26: says so (\"set back to 26\"), and changes nothing"
else report "FAIL  migration 0027 on a database set back to 26  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_26_shape1 template hub_26_on25'
quiet -d hub_26_shape1 -c 'drop function public.count_by_token(text, uuid, int, int)' >/dev/null 2>&1
before="$(catalog_of hub_26_shape1) $(columns_of hub_26_shape1)"
out=$(quiet -d hub_26_shape1 -f $m27 2>&1)
if [[ $out == *"This database isn't as migration 0026 left it. Nothing was changed."* ]] && [[ "$(catalog_of hub_26_shape1) $(columns_of hub_26_shape1)" == "$before" ]] \
   && [[ $(quiet -d hub_26_shape1 -A -t -c "select public.hub_schema_version()") == 26 ]]; then
  report "PASS  migration 0027 refuses a database at 0026 not as 0026 left it (no count_by_token), and changes nothing"
else report "FAIL  migration 0027 refuses a database at 0026 not as 0026 left it  (${out:0:200})"; fi
# On a database at 0026 with tasks, every task is off the Calendar after 0027.
sql -d postgres -c 'create database hub_27_tasks template hub_26_on25'
quiet -d hub_27_tasks -c "insert into public.tasks (title, due_date) values ('Call the plumber', date '2026-11-20'), ('Pick up the dry cleaning', null)" >/dev/null 2>&1
out=$(quiet -d hub_27_tasks -f $m27 2>&1)
got="$(quiet -d hub_27_tasks -A -t -c "select count(*) filter (where on_calendar) || ' of ' || count(*) from public.tasks" 2>&1)"
if [[ -z $out && $got =~ ^0\ of\ [2-9][0-9]*$ ]]; then
  report "PASS  migration 0027 on a database at 0026 with tasks: every task there starts off the Calendar ($got on it)"
else report "FAIL  migration 0027 on a database at 0026 with tasks  (${out:0:200}; $got)"; fi
# The undo, as the header writes it (its alter line and 0026's hub_schema_version), on a database at 0027 with a
# task on the Calendar.
sql -d postgres -c 'create database hub_undo_27 template hub_27_on26'
quiet -d hub_undo_27 -c "insert into public.tasks (title, due_date, on_calendar) values ('Call the plumber', date '2026-11-20', true)" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m27 | sed -n 's/^--   \(alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m26
} >"$dir/undo_0027.sql"
undo=$(quiet -d hub_undo_27 -f "$dir/undo_0027.sql" 2>&1)
got_undo="$(quiet -d hub_undo_27 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_27) == "$(catalog_of hub_26_on25)" && $(columns_of hub_undo_27) == "$(columns_of hub_26_on25)" && $(policies_of hub_undo_27) == "$(policies_of hub_26_on25)" ]] && echo same-as-0026)"
out=$(quiet -d hub_undo_27 -f $m27 2>&1)
got_again="$(quiet -d hub_undo_27 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_27) == "$(catalog_of hub_27_on26)" && $(columns_of hub_undo_27) == "$(columns_of hub_27_on26)" && $(policies_of hub_undo_27) == "$(policies_of hub_27_on26)" ]] && echo same-as-0027)"
if [[ $(grep -c '^alter ' "$dir/undo_0027.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0027.sql") == 1 \
      && -z $undo && $got_undo == "26 same-as-0026" && -z $out && $got_again == "27 same-as-0027" ]]; then
  report "PASS  migration 0027's undo (as its header says): as at 0026; then 0027 runs again, as at 0027"
else report "FAIL  migration 0027's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0028 (Take points, docs/v1.3-homework.md §28) refuses to run twice, on a v1 database, without 0027 (at 0026), on a
# database set back to 27, and on a database at 0027 that isn't as 0027 left it: each says why, and changes nothing.
# On a database at 0027 it applies (above: as a fresh install); what it adds is in tests/db/take_points.test.sql. Its
# undo, as the migration's header writes it out, gives a database at 0027 again (any points taken gone), and 0028 runs
# again after it.
out=$(quiet -d hub_again -f $m28 2>&1)
if [[ $out == *"Take points (migration 0028) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0028 refuses to run twice"
else report "FAIL  migration 0028 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m28 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0027 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0028 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0028 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_26_again28 template hub_26_on25'
before="$(catalog_of hub_26_again28) $(columns_of hub_26_again28)"
out=$(quiet -d hub_26_again28 -f $m28 2>&1)
if [[ $out == *"Tasks on the calendar (migration 0027) aren't installed (hub_schema_version() is 26). Run 0027_task_calendar.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_26_again28) $(columns_of hub_26_again28)" == "$before" && $(quiet -d hub_26_again28 -A -t -c "select public.hub_schema_version()") == 26 ]]; then
  report "PASS  migration 0028 refuses to run without 0027 (a database at 0026), and changes nothing"
else report "FAIL  migration 0028 refuses to run without 0027  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_27 template hub'
quiet -d hub_set_back_27 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 27 \$\$" >/dev/null
before="$(catalog_of hub_set_back_27) $(columns_of hub_set_back_27)"
out=$(quiet -d hub_set_back_27 -f $m28 2>&1)
if [[ $out == *"Take points (migration 0028) is already installed, but hub_schema_version() was set back to 27. To switch it on again, make hub_schema_version() return 28 (docs/v1.3-homework.md §28). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_27) $(columns_of hub_set_back_27)" == "$before" && $(quiet -d hub_set_back_27 -A -t -c "select public.hub_schema_version()") == 27 ]]; then
  report "PASS  migration 0028 on a database set back to 27: says so (\"set back to 27\"), and changes nothing"
else report "FAIL  migration 0028 on a database set back to 27  (${out:0:200})"; fi
n=0
for broken in 'alter table public.tasks drop column on_calendar' \
              "alter table public.points_ledger drop constraint points_ledger_check" \
              "alter table public.points_ledger drop constraint points_ledger_kind_check; alter table public.points_ledger add constraint points_ledger_kind_check check (kind in ('focus', 'on_time', 'milestone_done', 'milestone', 'given', 'void', 'trade'))"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_27_shape$n template hub_27_on26"
  quiet -d "hub_27_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_27_shape$n") $(columns_of "hub_27_shape$n")"
  out=$(quiet -d "hub_27_shape$n" -f $m28 2>&1)
  if [[ $out == *"This database isn't as migration 0027 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_27_shape$n") $(columns_of "hub_27_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_27_shape$n" -A -t -c "select public.hub_schema_version()") == 27 ]]; then
    report "PASS  migration 0028 refuses a database at 0027 not as 0027 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0028 refuses a database at 0027 not as 0027 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines and 0027's hub_schema_version), on a database
# at 0028 with points taken from a kid.
sql -d postgres -c 'create database hub_undo_28 template hub_28_on27'
quiet -d hub_undo_28 -c "insert into public.homework_kids (kid_id, points_on) select id, true from public.people order by sort_order limit 1 on conflict (kid_id) do update set points_on = true;
                         insert into public.points_ledger (kid_id, at, day, kind, delta, note, who) select id, now(), date '2026-11-13', 'given', 20, 'x', 'alex@example.com' from public.people order by sort_order limit 1;
                         insert into public.points_ledger (kid_id, at, day, kind, delta, note, who) select id, now(), date '2026-11-13', 'taken', -5, 'Phone at the table', 'alex@example.com' from public.people order by sort_order limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m28 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m27
} >"$dir/undo_0028.sql"
undo=$(quiet -d hub_undo_28 -f "$dir/undo_0028.sql" 2>&1)
got_undo="$(quiet -d hub_undo_28 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_28) == "$(catalog_of hub_27_on26)" && $(columns_of hub_undo_28) == "$(columns_of hub_27_on26)" && $(policies_of hub_undo_28) == "$(policies_of hub_27_on26)" ]] && echo same-as-0027) $(quiet -d hub_undo_28 -A -t -c "select count(*) from public.points_ledger where kind = 'taken'" 2>&1)"
out=$(quiet -d hub_undo_28 -f $m28 2>&1)
got_again="$(quiet -d hub_undo_28 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_28) == "$(catalog_of hub_28_on27)" && $(columns_of hub_undo_28) == "$(columns_of hub_28_on27)" && $(policies_of hub_undo_28) == "$(policies_of hub_28_on27)" ]] && echo same-as-0028)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0028.sql") == 6 && $(grep -c '^create or replace function ' "$dir/undo_0028.sql") == 1 \
      && -z $undo && $got_undo == "27 same-as-0027 0" && -z $out && $got_again == "28 same-as-0028" ]]; then
  report "PASS  migration 0028's undo (as its header says): as at 0027, the points taken gone; then 0028 runs again, as at 0028"
else report "FAIL  migration 0028's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0029 (Due tomorrow, docs/v1.3-homework.md §29) refuses to run twice, on a v1 database, without 0028 (at 0027), on a
# database set back to 28, and on a database at 0028 that isn't as 0028 left it: each says why, and changes nothing.
# On a database at 0028 it applies (above: as a fresh install); what it adds is in tests/db/due_tomorrow.test.sql. Its
# undo, as the migration's header writes it out, gives a database at 0028 again (any 'due' rows gone), and 0029 runs
# again after it.
out=$(quiet -d hub_again -f $m29 2>&1)
if [[ $out == *"Due tomorrow (migration 0029) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0029 refuses to run twice"
else report "FAIL  migration 0029 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m29 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0028 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0029 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0029 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_27_again29 template hub_27_on26'
before="$(catalog_of hub_27_again29) $(columns_of hub_27_again29)"
out=$(quiet -d hub_27_again29 -f $m29 2>&1)
if [[ $out == *"Take points (migration 0028) isn't installed (hub_schema_version() is 27). Run 0028_take_points.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_27_again29) $(columns_of hub_27_again29)" == "$before" && $(quiet -d hub_27_again29 -A -t -c "select public.hub_schema_version()") == 27 ]]; then
  report "PASS  migration 0029 refuses to run without 0028 (a database at 0027), and changes nothing"
else report "FAIL  migration 0029 refuses to run without 0028  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_28 template hub'
quiet -d hub_set_back_28 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 28 \$\$" >/dev/null
before="$(catalog_of hub_set_back_28) $(columns_of hub_set_back_28)"
out=$(quiet -d hub_set_back_28 -f $m29 2>&1)
if [[ $out == *"Due tomorrow (migration 0029) is already installed, but hub_schema_version() was set back to 28. To switch it on again, make hub_schema_version() return 29 (docs/v1.3-homework.md §29). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_28) $(columns_of hub_set_back_28)" == "$before" && $(quiet -d hub_set_back_28 -A -t -c "select public.hub_schema_version()") == 28 ]]; then
  report "PASS  migration 0029 on a database set back to 28: says so (\"set back to 28\"), and changes nothing"
else report "FAIL  migration 0029 on a database set back to 28  (${out:0:200})"; fi
n=0
for broken in 'alter table public.assignments drop column count_goal cascade' \
              "drop function public.take_points(uuid, integer, text, uuid)" \
              "alter table public.notification_log drop constraint notification_log_kind_check" \
              "create function public.due_due(p_limit int) returns int language sql set search_path = '' as \$\$ select 0 \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_28_shape$n template hub_28_on27"
  quiet -d "hub_28_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_28_shape$n") $(columns_of "hub_28_shape$n")"
  out=$(quiet -d "hub_28_shape$n" -f $m29 2>&1)
  if [[ $out == *"This database isn't as migration 0028 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_28_shape$n") $(columns_of "hub_28_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_28_shape$n" -A -t -c "select public.hub_schema_version()") == 28 ]]; then
    report "PASS  migration 0029 refuses a database at 0028 not as 0028 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0029 refuses a database at 0028 not as 0028 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines and 0028's hub_schema_version), on a database
# at 0029 that is on, with an evening's email logged.
sql -d postgres -c 'create database hub_undo_29 template hub_29_on28'
quiet -d hub_undo_29 -c "update public.household set due_at = '17:30', due_to = (select array_agg(id) from (select id from public.people order by sort_order limit 1) x);
                         insert into public.notification_log (person_id, local_date, kind, channel, status, attempts) select id, date '2026-11-13', 'due', 'email', 'sent', 1 from public.people order by sort_order limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m29 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m28
} >"$dir/undo_0029.sql"
undo=$(quiet -d hub_undo_29 -f "$dir/undo_0029.sql" 2>&1)
got_undo="$(quiet -d hub_undo_29 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_29) == "$(catalog_of hub_28_on27)" && $(columns_of hub_undo_29) == "$(columns_of hub_28_on27)" && $(policies_of hub_undo_29) == "$(policies_of hub_28_on27)" ]] && echo same-as-0028) $(quiet -d hub_undo_29 -A -t -c "select count(*) from public.notification_log where kind = 'due'" 2>&1)"
out=$(quiet -d hub_undo_29 -f $m29 2>&1)
got_again="$(quiet -d hub_undo_29 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_29) == "$(catalog_of hub_29_on28)" && $(columns_of hub_undo_29) == "$(columns_of hub_29_on28)" && $(policies_of hub_undo_29) == "$(policies_of hub_29_on28)" ]] && echo same-as-0029)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0029.sql") == 8 && $(grep -c '^create or replace function ' "$dir/undo_0029.sql") == 1 \
      && -z $undo && $got_undo == "28 same-as-0028 0" && -z $out && $got_again == "29 same-as-0029" ]]; then
  report "PASS  migration 0029's undo (as its header says): as at 0028, the 'due' rows gone; then 0029 runs again, as at 0029"
else report "FAIL  migration 0029's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0030 (Adding school items automatically, docs/v1.3-homework.md §30) refuses to run twice, on a v1 database, without
# 0029 (at 0028), on a database set back to 29, and on a database at 0029 that isn't as 0029 left it: each says why,
# and changes nothing. On a database at 0029 it applies (above: as a fresh install); what it adds is in
# tests/db/school_auto.test.sql. Its undo, as the migration's header writes it out, gives a database at 0029 again
# (school_apply and school_feed_status as 0029 left them), and 0030 runs again after it.
out=$(quiet -d hub_again -f $m30 2>&1)
if [[ $out == *"Adding school items automatically (migration 0030) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0030 refuses to run twice"
else report "FAIL  migration 0030 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m30 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0029 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0030 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0030 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_28_again30 template hub_28_on27'
before="$(catalog_of hub_28_again30) $(columns_of hub_28_again30)"
out=$(quiet -d hub_28_again30 -f $m30 2>&1)
if [[ $out == *"Due tomorrow (migration 0029) isn't installed (hub_schema_version() is 28). Run 0029_due_tomorrow.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_28_again30) $(columns_of hub_28_again30)" == "$before" && $(quiet -d hub_28_again30 -A -t -c "select public.hub_schema_version()") == 28 ]]; then
  report "PASS  migration 0030 refuses to run without 0029 (a database at 0028), and changes nothing"
else report "FAIL  migration 0030 refuses to run without 0029  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_29 template hub'
quiet -d hub_set_back_29 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 29 \$\$" >/dev/null
before="$(catalog_of hub_set_back_29) $(columns_of hub_set_back_29)"
out=$(quiet -d hub_set_back_29 -f $m30 2>&1)
if [[ $out == *"Adding school items automatically (migration 0030) is already installed, but hub_schema_version() was set back to 29. To switch it on again, make hub_schema_version() return 30 (docs/v1.3-homework.md §30). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_29) $(columns_of hub_set_back_29)" == "$before" && $(quiet -d hub_set_back_29 -A -t -c "select public.hub_schema_version()") == 29 ]]; then
  report "PASS  migration 0030 on a database set back to 29: says so (\"set back to 29\"), and changes nothing"
else report "FAIL  migration 0030 on a database set back to 29  (${out:0:200})"; fi
n=0
for broken in 'drop function public.due_list(date, text)' \
              "alter function private.school_apply(uuid) rename to school_apply_old" \
              "alter table public.school_items drop column hidden cascade" \
              "create function private.school_auto_add(p_feed uuid) returns int language sql set search_path = '' as \$\$ select 0 \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_29_shape$n template hub_29_on28"
  quiet -d "hub_29_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_29_shape$n") $(columns_of "hub_29_shape$n")"
  out=$(quiet -d "hub_29_shape$n" -f $m30 2>&1)
  if [[ $out == *"This database isn't as migration 0029 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_29_shape$n") $(columns_of "hub_29_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_29_shape$n" -A -t -c "select public.hub_schema_version()") == 29 ]]; then
    report "PASS  migration 0030 refuses a database at 0029 not as 0029 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0030 refuses a database at 0029 not as 0029 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop and alter lines and 0029's hub_schema_version), on a database at 0030
# with a link turned on.
sql -d postgres -c 'create database hub_undo_30 template hub_30_on29'
quiet -d hub_undo_30 -c "update public.school_feeds set auto_add = true" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m30 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m29
} >"$dir/undo_0030.sql"
undo=$(quiet -d hub_undo_30 -f "$dir/undo_0030.sql" 2>&1)
got_undo="$(quiet -d hub_undo_30 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_30) == "$(catalog_of hub_29_on28)" && $(columns_of hub_undo_30) == "$(columns_of hub_29_on28)" && $(policies_of hub_undo_30) == "$(policies_of hub_29_on28)" ]] && echo same-as-0029)"
out=$(quiet -d hub_undo_30 -f $m30 2>&1)
got_again="$(quiet -d hub_undo_30 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_30) == "$(catalog_of hub_30_on29)" && $(columns_of hub_undo_30) == "$(columns_of hub_30_on29)" && $(policies_of hub_undo_30) == "$(policies_of hub_30_on29)" ]] && echo same-as-0030)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0030.sql") == 8 && $(grep -c '^create or replace function ' "$dir/undo_0030.sql") == 1 \
      && -z $undo && $got_undo == "29 same-as-0029" && -z $out && $got_again == "30 same-as-0030" ]]; then
  report "PASS  migration 0030's undo (as its header says): as at 0029; then 0030 runs again, as at 0030"
else report "FAIL  migration 0030's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0031 (Phone reminders, docs/v1.3-homework.md §31) refuses to run twice, on a v1 database, without 0030 (at 0029), on a
# database set back to 30, and on a database at 0030 that isn't as 0030 left it: each says why, and changes nothing. On a
# database at 0030 it applies (above: as a fresh install); what it adds is in tests/db/push.test.sql. Its undo, as the
# migration's header writes it out, gives a database at 0030 again (the reminders' log rows gone), and 0031 runs again.
out=$(quiet -d hub_again -f $m31 2>&1)
if [[ $out == *"Phone reminders (migration 0031) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0031 refuses to run twice"
else report "FAIL  migration 0031 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m31 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0030 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0031 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0031 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_29_again31 template hub_29_on28'
before="$(catalog_of hub_29_again31) $(columns_of hub_29_again31)"
out=$(quiet -d hub_29_again31 -f $m31 2>&1)
if [[ $out == *"Adding school items automatically (migration 0030) isn't installed (hub_schema_version() is 29). Run 0030_school_auto_add.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_29_again31) $(columns_of hub_29_again31)" == "$before" && $(quiet -d hub_29_again31 -A -t -c "select public.hub_schema_version()") == 29 ]]; then
  report "PASS  migration 0031 refuses to run without 0030 (a database at 0029), and changes nothing"
else report "FAIL  migration 0031 refuses to run without 0030  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_30 template hub'
quiet -d hub_set_back_30 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 30 \$\$" >/dev/null
before="$(catalog_of hub_set_back_30) $(columns_of hub_set_back_30)"
out=$(quiet -d hub_set_back_30 -f $m31 2>&1)
if [[ $out == *"Phone reminders (migration 0031) are already installed, but hub_schema_version() was set back to 30. To switch them on again, make hub_schema_version() return 31 (docs/v1.3-homework.md §31). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_30) $(columns_of hub_set_back_30)" == "$before" && $(quiet -d hub_set_back_30 -A -t -c "select public.hub_schema_version()") == 30 ]]; then
  report "PASS  migration 0031 on a database set back to 30: says so (\"set back to 30\"), and changes nothing"
else report "FAIL  migration 0031 on a database set back to 30  (${out:0:200})"; fi
n=0
for broken in 'drop function public.set_school_auto_add(uuid, boolean)' \
              "alter function private.homework_view_kid(uuid, text) rename to homework_view_kid_old" \
              "alter table public.household add column push_at time" \
              "create function public.push_due(p_limit int) returns int language sql set search_path = '' as \$\$ select 0 \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_30_shape$n template hub_30_on29"
  quiet -d "hub_30_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_30_shape$n") $(columns_of "hub_30_shape$n")"
  out=$(quiet -d "hub_30_shape$n" -f $m31 2>&1)
  if [[ $out == *"This database isn't as migration 0030 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_30_shape$n") $(columns_of "hub_30_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_30_shape$n" -A -t -c "select public.hub_schema_version()") == 30 ]]; then
    report "PASS  migration 0031 refuses a database at 0030 not as 0030 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0031 refuses a database at 0030 not as 0030 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines and 0030's hub_schema_version), on a database at
# 0031 that is on, with a phone kept and a reminder logged.
sql -d postgres -c 'create database hub_undo_31 template hub_31_on30'
quiet -d hub_undo_31 -c "update public.household set push_at = '16:00';
                         insert into public.push_subscriptions (person_id, endpoint, p256dh, auth) select id, 'https://web.push.apple.com/QUndoTest0001', 'B' || repeat('A', 86), repeat('a', 22) from public.people order by sort_order limit 1;
                         insert into public.notification_log (person_id, local_date, kind, channel, status, attempts) select id, date '2026-11-13', 'due', 'push', 'sent', 1 from public.people order by sort_order limit 1" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m31 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m30
} >"$dir/undo_0031.sql"
undo=$(quiet -d hub_undo_31 -f "$dir/undo_0031.sql" 2>&1)
got_undo="$(quiet -d hub_undo_31 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_31) == "$(catalog_of hub_30_on29)" && $(columns_of hub_undo_31) == "$(columns_of hub_30_on29)" && $(policies_of hub_undo_31) == "$(policies_of hub_30_on29)" ]] && echo same-as-0030) $(quiet -d hub_undo_31 -A -t -c "select count(*) from public.notification_log where channel = 'push'" 2>&1)"
out=$(quiet -d hub_undo_31 -f $m31 2>&1)
got_again="$(quiet -d hub_undo_31 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_31) == "$(catalog_of hub_31_on30)" && $(columns_of hub_undo_31) == "$(columns_of hub_31_on30)" && $(policies_of hub_undo_31) == "$(policies_of hub_31_on30)" ]] && echo same-as-0031)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0031.sql") == 11 && $(grep -c '^create or replace function ' "$dir/undo_0031.sql") == 1 \
      && -z $undo && $got_undo == "30 same-as-0030 0" && -z $out && $got_again == "31 same-as-0031" ]]; then
  report "PASS  migration 0031's undo (as its header says): as at 0030, the reminders' rows gone; then 0031 runs again, as at 0031"
else report "FAIL  migration 0031's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0032 (What to do, Test and Check the portal, docs/v1.3-homework.md §32) refuses to run twice, on a v1 database,
# without 0031 (at 0030), on a database set back to 31, and on a database at 0031 that isn't as 0031 left it: each says
# why, and changes nothing. On a database at 0031 it applies (above); what it adds is in tests/db/school_clarity.test.sql.
# Its undo, as the migration's header writes it out, gives a database at 0031 again, and 0032 runs again.
out=$(quiet -d hub_again -f $m32 2>&1)
if [[ $out == *"What to do and Check the portal (migration 0032) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0032 refuses to run twice"
else report "FAIL  migration 0032 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m32 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0031 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0032 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0032 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_30_again32 template hub_30_on29'
before="$(catalog_of hub_30_again32) $(columns_of hub_30_again32)"
out=$(quiet -d hub_30_again32 -f $m32 2>&1)
if [[ $out == *"Phone reminders (migration 0031) aren't installed (hub_schema_version() is 30). Run 0031_phone_reminders.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_30_again32) $(columns_of hub_30_again32)" == "$before" && $(quiet -d hub_30_again32 -A -t -c "select public.hub_schema_version()") == 30 ]]; then
  report "PASS  migration 0032 refuses to run without 0031 (a database at 0030), and changes nothing"
else report "FAIL  migration 0032 refuses to run without 0031  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_31 template hub_32_on31'
quiet -d hub_set_back_31 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 31 \$\$" >/dev/null
before="$(catalog_of hub_set_back_31) $(columns_of hub_set_back_31)"
out=$(quiet -d hub_set_back_31 -f $m32 2>&1)
if [[ $out == *"What to do and Check the portal (migration 0032) are already installed, but hub_schema_version() was set back to 31. To switch them on again, make hub_schema_version() return 32 (docs/v1.3-homework.md §32). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_31) $(columns_of hub_set_back_31)" == "$before" && $(quiet -d hub_set_back_31 -A -t -c "select public.hub_schema_version()") == 31 ]]; then
  report "PASS  migration 0032 on a database set back to 31: says so (\"set back to 31\"), and changes nothing"
else report "FAIL  migration 0032 on a database set back to 31  (${out:0:200})"; fi
n=0
for broken in 'drop function public.push_by_token(text, text, text, text, text)' \
              "alter function private.homework_view_kid(uuid, text) rename to homework_view_kid_old" \
              "alter table public.assignments add column what text" \
              "create function private.assignment_what(p text) returns text language sql set search_path = '' as \$\$ select p \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_31_shape$n template hub_31_on30"
  quiet -d "hub_31_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_31_shape$n") $(columns_of "hub_31_shape$n")"
  out=$(quiet -d "hub_31_shape$n" -f $m32 2>&1)
  if [[ $out == *"This database isn't as migration 0031 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_31_shape$n") $(columns_of "hub_31_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_31_shape$n" -A -t -c "select public.hub_schema_version()") == 31 ]]; then
    report "PASS  migration 0032 refuses a database at 0031 not as 0031 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0032 refuses a database at 0031 not as 0031 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop and alter lines and 0031's hub_schema_version), on a database at 0032
# with a class ticked.
sql -d postgres -c 'create database hub_undo_32 template hub_32_on31'
quiet -d hub_undo_32 -c "update public.homework_kids set portal_classes = '{Spanish}'" >/dev/null 2>&1
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m32 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m31
} >"$dir/undo_0032.sql"
undo=$(quiet -d hub_undo_32 -f "$dir/undo_0032.sql" 2>&1)
got_undo="$(quiet -d hub_undo_32 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_32) == "$(catalog_of hub_31_on30)" && $(columns_of hub_undo_32) == "$(columns_of hub_31_on30)" && $(policies_of hub_undo_32) == "$(policies_of hub_31_on30)" ]] && echo same-as-0031)"
out=$(quiet -d hub_undo_32 -f $m32 2>&1)
got_again="$(quiet -d hub_undo_32 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_32) == "$(catalog_of hub_32_on31)" && $(columns_of hub_undo_32) == "$(columns_of hub_32_on31)" && $(policies_of hub_undo_32) == "$(policies_of hub_32_on31)" ]] && echo same-as-0032)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0032.sql") == 11 && $(grep -c '^create or replace function ' "$dir/undo_0032.sql") == 1 \
      && -z $undo && $got_undo == "31 same-as-0031" && -z $out && $got_again == "32 same-as-0032" ]]; then
  report "PASS  migration 0032's undo (as its header says): as at 0031; then 0032 runs again, as at 0032"
else report "FAIL  migration 0032's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0033 (Take points on the tutor link, docs/v1.3-homework.md §33) refuses to run twice, on a v1 database, without 0032
# (at 0031), on a database set back to 32, and on a database at 0032 that isn't as 0032 left it: each says why, and
# changes nothing. On a database at 0032 it applies (above: as a fresh install); what it adds is in
# tests/db/tutor_take.test.sql. Its undo, as the migration's header writes it out (with its grant line), gives a
# database at 0032 again, the tutor link's function callable as before, and 0033 runs again.
out=$(quiet -d hub_again -f $m33 2>&1)
if [[ $out == *"Take points on the tutor link (migration 0033) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0033 refuses to run twice"
else report "FAIL  migration 0033 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m33 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0032 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0033 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0033 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_31_again33 template hub_31_on30'
before="$(catalog_of hub_31_again33) $(columns_of hub_31_again33)"
out=$(quiet -d hub_31_again33 -f $m33 2>&1)
if [[ $out == *"What to do and Check the portal (migration 0032) aren't installed (hub_schema_version() is 31). Run 0032_school_clarity.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_31_again33) $(columns_of hub_31_again33)" == "$before" && $(quiet -d hub_31_again33 -A -t -c "select public.hub_schema_version()") == 31 ]]; then
  report "PASS  migration 0033 refuses to run without 0032 (a database at 0031), and changes nothing"
else report "FAIL  migration 0033 refuses to run without 0032  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_32 template hub'
quiet -d hub_set_back_32 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 32 \$\$" >/dev/null
before="$(catalog_of hub_set_back_32) $(columns_of hub_set_back_32)"
out=$(quiet -d hub_set_back_32 -f $m33 2>&1)
if [[ $out == *"Take points on the tutor link (migration 0033) is already installed, but hub_schema_version() was set back to 32. To switch it on again, make hub_schema_version() return 33 (docs/v1.3-homework.md §33). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_32) $(columns_of hub_set_back_32)" == "$before" && $(quiet -d hub_set_back_32 -A -t -c "select public.hub_schema_version()") == 32 ]]; then
  report "PASS  migration 0033 on a database set back to 32: says so (\"set back to 32\"), and changes nothing"
else report "FAIL  migration 0033 on a database set back to 32  (${out:0:200})"; fi
n=0
for broken in 'drop function private.portal_class(uuid, text)' \
              "alter function private.coach_view(uuid) rename to coach_view_old" \
              "create function private.coach_view_v32(p uuid) returns jsonb language sql set search_path = '' as \$\$ select null::jsonb \$\$" \
              "create function public.coach_reward_by_token_v32(a text, b text, c uuid, d jsonb) returns jsonb language sql set search_path = '' as \$\$ select null::jsonb \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_32_shape$n template hub_32_on31"
  quiet -d "hub_32_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_32_shape$n") $(columns_of "hub_32_shape$n")"
  out=$(quiet -d "hub_32_shape$n" -f $m33 2>&1)
  if [[ $out == *"This database isn't as migration 0032 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_32_shape$n") $(columns_of "hub_32_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_32_shape$n" -A -t -c "select public.hub_schema_version()") == 32 ]]; then
    report "PASS  migration 0033 refuses a database at 0032 not as 0032 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0033 refuses a database at 0032 not as 0032 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, alter and grant lines and 0032's hub_schema_version), on a database at
# 0033.
sql -d postgres -c 'create database hub_undo_33 template hub_33_on32'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m33 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m32
} >"$dir/undo_0033.sql"
undo=$(quiet -d hub_undo_33 -f "$dir/undo_0033.sql" 2>&1)
acl() { quiet -d "$1" -A -t -c "select has_function_privilege('anon', 'public.coach_reward_by_token(text, text, uuid, jsonb)', 'execute') || ' ' || has_function_privilege('authenticated', 'public.coach_reward_by_token(text, text, uuid, jsonb)', 'execute') || ' ' || has_function_privilege('service_role', 'public.coach_reward_by_token(text, text, uuid, jsonb)', 'execute')"; }
got_undo="$(quiet -d hub_undo_33 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_33) == "$(catalog_of hub_32_on31)" && $(columns_of hub_undo_33) == "$(columns_of hub_32_on31)" && $(policies_of hub_undo_33) == "$(policies_of hub_32_on31)" && $(acl hub_undo_33) == "$(acl hub_32_on31)" ]] && echo same-as-0032)"
out=$(quiet -d hub_undo_33 -f $m33 2>&1)
got_again="$(quiet -d hub_undo_33 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_33) == "$(catalog_of hub_33_on32)" && $(columns_of hub_undo_33) == "$(columns_of hub_33_on32)" && $(policies_of hub_undo_33) == "$(policies_of hub_33_on32)" && $(acl hub_undo_33) == "$(acl hub_33_on32)" ]] && echo same-as-0033)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0033.sql") == 5 && $(grep -c '^grant ' "$dir/undo_0033.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0033.sql") == 1 \
      && -z $undo && $got_undo == "32 same-as-0032" && -z $out && $got_again == "33 same-as-0033" ]]; then
  report "PASS  migration 0033's undo (as its header says): as at 0032, the tutor link's function callable as before; then 0033 runs again, as at 0033"
else report "FAIL  migration 0033's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0034 (Nudge, Start and the week's numbers, docs/v1.3-homework.md §34) refuses to run twice, on a v1 database, without
# 0033 (at 0032), on a database set back to 33, and on a database at 0033 that isn't as 0033 left it: each says why, and
# changes nothing. On a database at 0033 it applies (above: as a fresh install); what it adds is in
# tests/db/task_starts.test.sql. Its undo, as the migration's header writes it out (with its grant line), gives a
# database at 0033 again, My day's function callable as before, and 0034 runs again.
out=$(quiet -d hub_again -f $m34 2>&1)
if [[ $out == *"Nudge and Start (migration 0034) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0034 refuses to run twice"
else report "FAIL  migration 0034 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m34 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0033 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0034 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0034 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_32_again34 template hub_32_on31'
before="$(catalog_of hub_32_again34) $(columns_of hub_32_again34)"
out=$(quiet -d hub_32_again34 -f $m34 2>&1)
if [[ $out == *"Take points on the tutor link (migration 0033) isn't installed (hub_schema_version() is 32). Run 0033_tutor_take.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_32_again34) $(columns_of hub_32_again34)" == "$before" && $(quiet -d hub_32_again34 -A -t -c "select public.hub_schema_version()") == 32 ]]; then
  report "PASS  migration 0034 refuses to run without 0033 (a database at 0032), and changes nothing"
else report "FAIL  migration 0034 refuses to run without 0033  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_33 template hub'
quiet -d hub_set_back_33 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 33 \$\$" >/dev/null
before="$(catalog_of hub_set_back_33) $(columns_of hub_set_back_33)"
out=$(quiet -d hub_set_back_33 -f $m34 2>&1)
if [[ $out == *"Nudge and Start (migration 0034) are already installed, but hub_schema_version() was set back to 33. To switch them on again, make hub_schema_version() return 34 (docs/v1.3-homework.md §34). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_33) $(columns_of hub_set_back_33)" == "$before" && $(quiet -d hub_set_back_33 -A -t -c "select public.hub_schema_version()") == 33 ]]; then
  report "PASS  migration 0034 on a database set back to 33: says so (\"set back to 33\"), and changes nothing"
else report "FAIL  migration 0034 on a database set back to 33  (${out:0:200})"; fi
n=0
for broken in 'drop function public.coach_reward_by_token(text, text, uuid, jsonb)' \
              "alter function private.coach_view(uuid) rename to coach_view_old" \
              "alter table public.homework_kids add column pts_start int" \
              "alter table public.points_ledger drop constraint points_ledger_kind_check"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_33_shape$n template hub_33_on32"
  quiet -d "hub_33_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_33_shape$n") $(columns_of "hub_33_shape$n")"
  out=$(quiet -d "hub_33_shape$n" -f $m34 2>&1)
  if [[ $out == *"This database isn't as migration 0033 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_33_shape$n") $(columns_of "hub_33_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_33_shape$n" -A -t -c "select public.hub_schema_version()") == 33 ]]; then
    report "PASS  migration 0034 refuses a database at 0033 not as 0033 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0034 refuses a database at 0033 not as 0033 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete, alter and grant lines and 0033's hub_schema_version), on a
# database at 0034 with a nudge, a start and a start bonus.
sql -d postgres -c 'create database hub_undo_34 template hub_34_on33'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m34 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m33
} >"$dir/undo_0034.sql"
undo=$(quiet -d hub_undo_34 -f "$dir/undo_0034.sql" 2>&1)
acl34() { quiet -d "$1" -A -t -c "select has_function_privilege('anon', 'public.get_person_day(text)', 'execute') || ' ' || has_function_privilege('authenticated', 'public.get_person_day(text)', 'execute') || ' ' || has_function_privilege('service_role', 'public.get_person_day(text)', 'execute')"; }
got_undo="$(quiet -d hub_undo_34 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_34) == "$(catalog_of hub_33_on32)" && $(columns_of hub_undo_34) == "$(columns_of hub_33_on32)" && $(policies_of hub_undo_34) == "$(policies_of hub_33_on32)" && $(acl34 hub_undo_34) == "$(acl34 hub_33_on32)" ]] && echo same-as-0033)"
out=$(quiet -d hub_undo_34 -f $m34 2>&1)
got_again="$(quiet -d hub_undo_34 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_34) == "$(catalog_of hub_34_on33)" && $(columns_of hub_undo_34) == "$(columns_of hub_34_on33)" && $(policies_of hub_undo_34) == "$(policies_of hub_34_on33)" && $(acl34 hub_undo_34) == "$(acl34 hub_34_on33)" ]] && echo same-as-0034)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0034.sql") == 16 && $(grep -c '^grant ' "$dir/undo_0034.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0034.sql") == 1 \
      && -z $undo && $got_undo == "33 same-as-0033" && -z $out && $got_again == "34 same-as-0034" ]]; then
  report "PASS  migration 0034's undo (as its header says): as at 0033, My day's function callable as before; then 0034 runs again, as at 0034"
else report "FAIL  migration 0034's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0035 (the Sunday summary, docs/v1.3-homework.md §35) refuses to run twice, on a v1 database, without 0034 (at 0033),
# on a database set back to 34, and on a database at 0034 that isn't as 0034 left it: each says why, and changes
# nothing. On a database at 0034 it applies (above: as a fresh install); what it adds is in
# tests/db/tutor_summary.test.sql. Its undo, as the migration's header writes it out, gives a database at 0034 again, and
# 0035 runs again.
out=$(quiet -d hub_again -f $m35 2>&1)
if [[ $out == *"The Sunday summary (migration 0035) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0035 refuses to run twice"
else report "FAIL  migration 0035 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m35 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0034 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0035 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0035 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_33_again35 template hub_33_on32'
before="$(catalog_of hub_33_again35) $(columns_of hub_33_again35)"
out=$(quiet -d hub_33_again35 -f $m35 2>&1)
if [[ $out == *"Nudge and Start (migration 0034) aren't installed (hub_schema_version() is 33). Run 0034_task_starts.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_33_again35) $(columns_of hub_33_again35)" == "$before" && $(quiet -d hub_33_again35 -A -t -c "select public.hub_schema_version()") == 33 ]]; then
  report "PASS  migration 0035 refuses to run without 0034 (a database at 0033), and changes nothing"
else report "FAIL  migration 0035 refuses to run without 0034  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_34 template hub'
quiet -d hub_set_back_34 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 34 \$\$" >/dev/null
before="$(catalog_of hub_set_back_34) $(columns_of hub_set_back_34)"
out=$(quiet -d hub_set_back_34 -f $m35 2>&1)
if [[ $out == *"The Sunday summary (migration 0035) is already installed, but hub_schema_version() was set back to 34. To switch it on again, make hub_schema_version() return 35 (docs/v1.3-homework.md §35). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_34) $(columns_of hub_set_back_34)" == "$before" && $(quiet -d hub_set_back_34 -A -t -c "select public.hub_schema_version()") == 34 ]]; then
  report "PASS  migration 0035 on a database set back to 34: says so (\"set back to 34\"), and changes nothing"
else report "FAIL  migration 0035 on a database set back to 34  (${out:0:200})"; fi
n=0
for broken in 'drop function private.task_week(uuid, date) cascade' \
              "alter table public.tutor_links drop column coach cascade" \
              "create table public.tutor_summary_log (id int)"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_34_shape$n template hub_34_on33"
  quiet -d "hub_34_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_34_shape$n") $(columns_of "hub_34_shape$n")"
  out=$(quiet -d "hub_34_shape$n" -f $m35 2>&1)
  if [[ $out == *"This database isn't as migration 0034 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_34_shape$n") $(columns_of "hub_34_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_34_shape$n" -A -t -c "select public.hub_schema_version()") == 34 ]]; then
    report "PASS  migration 0035 refuses a database at 0034 not as 0034 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0035 refuses a database at 0034 not as 0034 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop and alter lines and 0034's hub_schema_version), on a database at 0035
# with an address and a log row.
sql -d postgres -c 'create database hub_undo_35 template hub_35_on34'
quiet -d hub_undo_35 -c "update public.tutor_links set summary_to = 'pat@example.com'" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m35 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m34
} >"$dir/undo_0035.sql"
undo=$(quiet -d hub_undo_35 -f "$dir/undo_0035.sql" 2>&1)
got_undo="$(quiet -d hub_undo_35 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_35) == "$(catalog_of hub_34_on33)" && $(columns_of hub_undo_35) == "$(columns_of hub_34_on33)" && $(policies_of hub_undo_35) == "$(policies_of hub_34_on33)" ]] && echo same-as-0034)"
out=$(quiet -d hub_undo_35 -f $m35 2>&1)
got_again="$(quiet -d hub_undo_35 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_35) == "$(catalog_of hub_35_on34)" && $(columns_of hub_undo_35) == "$(columns_of hub_35_on34)" && $(policies_of hub_undo_35) == "$(policies_of hub_35_on34)" ]] && echo same-as-0035)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0035.sql") == 7 && $(grep -c '^create or replace function ' "$dir/undo_0035.sql") == 1 \
      && -z $undo && $got_undo == "34 same-as-0034" && -z $out && $got_again == "35 same-as-0035" ]]; then
  report "PASS  migration 0035's undo (as its header says): as at 0034; then 0035 runs again, as at 0035"
else report "FAIL  migration 0035's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0036 (points from the school's marks, docs/v1.3-homework.md §36) refuses to run twice, on a v1 database, without 0035
# (at 0034), on a database set back to 35, and on a database at 0035 that isn't as 0035 left it: each says why, and
# changes nothing. On a database at 0035 it applies (above: as a fresh install); what it adds is in
# tests/db/mark_points.test.sql. Its undo, as the migration's header writes it out, gives a database at 0035 again, and
# 0036 runs again.
out=$(quiet -d hub_again -f $m36 2>&1)
if [[ $out == *"Points from the school's marks (migration 0036) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0036 refuses to run twice"
else report "FAIL  migration 0036 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m36 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0035 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0036 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0036 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_34_again36 template hub_34_on33'
before="$(catalog_of hub_34_again36) $(columns_of hub_34_again36)"
out=$(quiet -d hub_34_again36 -f $m36 2>&1)
if [[ $out == *"The Sunday summary (migration 0035) isn't installed (hub_schema_version() is 34). Run 0035_tutor_summary.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_34_again36) $(columns_of hub_34_again36)" == "$before" && $(quiet -d hub_34_again36 -A -t -c "select public.hub_schema_version()") == 34 ]]; then
  report "PASS  migration 0036 refuses to run without 0035 (a database at 0034), and changes nothing"
else report "FAIL  migration 0036 refuses to run without 0035  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_35 template hub'
quiet -d hub_set_back_35 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 35 \$\$" >/dev/null
before="$(catalog_of hub_set_back_35) $(columns_of hub_set_back_35)"
out=$(quiet -d hub_set_back_35 -f $m36 2>&1)
if [[ $out == *"Points from the school's marks (migration 0036) are already installed, but hub_schema_version() was set back to 35. To switch them on again, make hub_schema_version() return 36 (docs/v1.3-homework.md §36). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_35) $(columns_of hub_set_back_35)" == "$before" && $(quiet -d hub_set_back_35 -A -t -c "select public.hub_schema_version()") == 35 ]]; then
  report "PASS  migration 0036 on a database set back to 35: says so (\"set back to 35\"), and changes nothing"
else report "FAIL  migration 0036 on a database set back to 35  (${out:0:200})"; fi
n=0
for broken in 'drop table public.tutor_summary_log' \
              "alter table public.points_ledger drop constraint points_ledger_check" \
              "alter table public.points_ledger add column assignment_id uuid"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_35_shape$n template hub_35_on34"
  quiet -d "hub_35_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_35_shape$n") $(columns_of "hub_35_shape$n")"
  out=$(quiet -d "hub_35_shape$n" -f $m36 2>&1)
  if [[ $out == *"This database isn't as migration 0035 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_35_shape$n") $(columns_of "hub_35_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_35_shape$n" -A -t -c "select public.hub_schema_version()") == 35 ]]; then
    report "PASS  migration 0036 refuses a database at 0035 not as 0035 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0036 refuses a database at 0035 not as 0035 left it (${broken:0:90})  (${out:0:200})"; fi
done
# The undo, as the header writes it (its drop, delete and alter lines and 0035's hub_schema_version), on a database at
# 0036.
sql -d postgres -c 'create database hub_undo_36 template hub_36_on35'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m36 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m35
} >"$dir/undo_0036.sql"
undo=$(quiet -d hub_undo_36 -f "$dir/undo_0036.sql" 2>&1)
got_undo="$(quiet -d hub_undo_36 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_36) == "$(catalog_of hub_35_on34)" && $(columns_of hub_undo_36) == "$(columns_of hub_35_on34)" && $(policies_of hub_undo_36) == "$(policies_of hub_35_on34)" ]] && echo same-as-0035)"
out=$(quiet -d hub_undo_36 -f $m36 2>&1)
got_again="$(quiet -d hub_undo_36 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_36) == "$(catalog_of hub_36_on35)" && $(columns_of hub_undo_36) == "$(columns_of hub_36_on35)" && $(policies_of hub_undo_36) == "$(policies_of hub_36_on35)" ]] && echo same-as-0036)"
if [[ $(grep -c '^drop \|^delete \|^alter ' "$dir/undo_0036.sql") == 12 && $(grep -c '^create or replace function ' "$dir/undo_0036.sql") == 1 \
      && -z $undo && $got_undo == "35 same-as-0035" && -z $out && $got_again == "36 same-as-0036" ]]; then
  report "PASS  migration 0036's undo (as its header says): as at 0035; then 0036 runs again, as at 0036"
else report "FAIL  migration 0036's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0037 (the school's missing-assignment emails, docs/v1.3-homework.md §37) refuses to run twice, on a v1 database,
# without 0036 (at 0035), on a database set back to 36, and on a database at 0036 that isn't as 0036 left it: each says
# why, and changes nothing. What it adds is in tests/db/school_missing.test.sql. Its undo, as the header writes it out
# (its drop line, 0036's mark_points and hub_schema_version), gives a database at 0036 again, and 0037 runs again.
out=$(quiet -d hub_again -f $m37 2>&1)
if [[ $out == *"The school's missing-assignment emails (migration 0037) are already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0037 refuses to run twice"
else report "FAIL  migration 0037 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m37 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0036 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0037 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0037 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_35_again37 template hub_35_on34'
before="$(catalog_of hub_35_again37) $(columns_of hub_35_again37)"
out=$(quiet -d hub_35_again37 -f $m37 2>&1)
if [[ $out == *"Points from the school's marks (migration 0036) aren't installed (hub_schema_version() is 35). Run 0036_school_mark_points.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_35_again37) $(columns_of hub_35_again37)" == "$before" && $(quiet -d hub_35_again37 -A -t -c "select public.hub_schema_version()") == 35 ]]; then
  report "PASS  migration 0037 refuses to run without 0036 (a database at 0035), and changes nothing"
else report "FAIL  migration 0037 refuses to run without 0036  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_36 template hub_37_on36'
quiet -d hub_set_back_36 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 36 \$\$" >/dev/null
before="$(catalog_of hub_set_back_36) $(columns_of hub_set_back_36)"
out=$(quiet -d hub_set_back_36 -f $m37 2>&1)
if [[ $out == *"The school's missing-assignment emails (migration 0037) are already installed, but hub_schema_version() was set back to 36. To switch them on again, make hub_schema_version() return 37 (docs/v1.3-homework.md §37). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_36) $(columns_of hub_set_back_36)" == "$before" && $(quiet -d hub_set_back_36 -A -t -c "select public.hub_schema_version()") == 36 ]]; then
  report "PASS  migration 0037 on a database set back to 36: says so (\"set back to 36\"), and changes nothing"
else report "FAIL  migration 0037 on a database set back to 36  (${out:0:200})"; fi
n=0
for broken in 'drop trigger assignments_mark_points on public.assignments' \
              "drop function private.school_assignment(uuid, text, date)"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_36_shape$n template hub_36_on35"
  quiet -d "hub_36_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_36_shape$n") $(columns_of "hub_36_shape$n")"
  out=$(quiet -d "hub_36_shape$n" -f $m37 2>&1)
  if [[ $out == *"This database isn't as migration 0036 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_36_shape$n") $(columns_of "hub_36_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_36_shape$n" -A -t -c "select public.hub_schema_version()") == 36 ]]; then
    report "PASS  migration 0037 refuses a database at 0036 not as 0036 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0037 refuses a database at 0036 not as 0036 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_37 template hub_37_on36'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m37 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create function private.mark_points/,/^\$\$;/p' supabase/migrations/0036_school_mark_points.sql | sed '1s/^create function/create or replace function/'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m36
} >"$dir/undo_0037.sql"
undo=$(quiet -d hub_undo_37 -f "$dir/undo_0037.sql" 2>&1)
fn36() { quiet -d "$1" -A -t -c "select md5(prosrc) from pg_proc where oid = 'private.mark_points(uuid)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_37 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_37) == "$(catalog_of hub_36_on35)" && $(columns_of hub_undo_37) == "$(columns_of hub_36_on35)" && $(fn36 hub_undo_37) == "$(fn36 hub_36_on35)" ]] && echo same-as-0036)"
out=$(quiet -d hub_undo_37 -f $m37 2>&1)
got_again="$(quiet -d hub_undo_37 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_37) == "$(catalog_of hub_37_on36)" && $(columns_of hub_undo_37) == "$(columns_of hub_37_on36)" && $(fn36 hub_undo_37) == "$(fn36 hub_37_on36)" ]] && echo same-as-0037)"
if [[ $(grep -c '^drop ' "$dir/undo_0037.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0037.sql") == 2 \
      && -z $undo && $got_undo == "36 same-as-0036" && -z $out && $got_again == "37 same-as-0037" ]]; then
  report "PASS  migration 0037's undo (as its header says): as at 0036 (0036's mark_points back); then 0037 runs again, as at 0037"
else report "FAIL  migration 0037's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0038 (study before tests, docs/v1.3-homework.md §38) refuses to run twice, on a v1 database, without 0037 (at 0036),
# on a database set back to 37, and on a database at 0037 that isn't as 0037 left it: each says why, and changes
# nothing. What it adds is in tests/db/test_prep.test.sql. Its undo, as the header writes it out (its drop, alter lines
# and 0037's hub_schema_version), gives a database at 0037 again, and 0038 runs again.
out=$(quiet -d hub_again -f $m38 2>&1)
if [[ $out == *"Study before tests (migration 0038) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0038 refuses to run twice"
else report "FAIL  migration 0038 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m38 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0037 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0038 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0038 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_36_again38 template hub_36_on35'
before="$(catalog_of hub_36_again38) $(columns_of hub_36_again38)"
out=$(quiet -d hub_36_again38 -f $m38 2>&1)
if [[ $out == *"The school's missing-assignment emails (migration 0037) aren't installed (hub_schema_version() is 36). Run 0037_school_missing_email.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_36_again38) $(columns_of hub_36_again38)" == "$before" && $(quiet -d hub_36_again38 -A -t -c "select public.hub_schema_version()") == 36 ]]; then
  report "PASS  migration 0038 refuses to run without 0037 (a database at 0036), and changes nothing"
else report "FAIL  migration 0038 refuses to run without 0037  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_37 template hub'
quiet -d hub_set_back_37 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 37 \$\$" >/dev/null
before="$(catalog_of hub_set_back_37) $(columns_of hub_set_back_37)"
out=$(quiet -d hub_set_back_37 -f $m38 2>&1)
if [[ $out == *"Study before tests (migration 0038) is already installed, but hub_schema_version() was set back to 37. To switch it on again, make hub_schema_version() return 38 (docs/v1.3-homework.md §38). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_37) $(columns_of hub_set_back_37)" == "$before" && $(quiet -d hub_set_back_37 -A -t -c "select public.hub_schema_version()") == 37 ]]; then
  report "PASS  migration 0038 on a database set back to 37: says so (\"set back to 37\"), and changes nothing"
else report "FAIL  migration 0038 on a database set back to 37  (${out:0:200})"; fi
n=0
for broken in 'drop function public.school_missing_by_email(text, text, date, text)' \
              "alter function private.school_apply_v29(uuid) rename to school_apply_old"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_37_shape$n template hub_37_on36"
  quiet -d "hub_37_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_37_shape$n") $(columns_of "hub_37_shape$n")"
  out=$(quiet -d "hub_37_shape$n" -f $m38 2>&1)
  if [[ $out == *"This database isn't as migration 0037 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_37_shape$n") $(columns_of "hub_37_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_37_shape$n" -A -t -c "select public.hub_schema_version()") == 37 ]]; then
    report "PASS  migration 0038 refuses a database at 0037 not as 0037 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0038 refuses a database at 0037 not as 0037 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_38 template hub_38_on37'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m38 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m37
} >"$dir/undo_0038.sql"
undo=$(quiet -d hub_undo_38 -f "$dir/undo_0038.sql" 2>&1)
got_undo="$(quiet -d hub_undo_38 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_38) == "$(catalog_of hub_37_on36)" && $(columns_of hub_undo_38) == "$(columns_of hub_37_on36)" && $(policies_of hub_undo_38) == "$(policies_of hub_37_on36)" ]] && echo same-as-0037)"
out=$(quiet -d hub_undo_38 -f $m38 2>&1)
got_again="$(quiet -d hub_undo_38 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_38) == "$(catalog_of hub_38_on37)" && $(columns_of hub_undo_38) == "$(columns_of hub_38_on37)" ]] && echo same-as-0038)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0038.sql") == 7 && $(grep -c '^create or replace function ' "$dir/undo_0038.sql") == 1 \
      && -z $undo && $got_undo == "37 same-as-0037" && -z $out && $got_again == "38 same-as-0038" ]]; then
  report "PASS  migration 0038's undo (as its header says): as at 0037 (0030's school_apply back); then 0038 runs again, as at 0038"
else report "FAIL  migration 0038's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0039 (Paste grades and the weekly limit on grade bonuses, docs/v1.3-homework.md §40) refuses to run twice, on a v1
# database, without 0038 (at 0037), on a database set back to 38, and on a database at 0038 that isn't as 0038 left
# it: each says why, and changes nothing. What it adds is in tests/db/paste_grades.test.sql. Its undo, as the header
# writes it out (its drop and alter lines, 0037's mark_points and 0038's hub_schema_version), gives a database at 0038
# again, and 0039 runs again.
out=$(quiet -d hub_again -f $m39 2>&1)
if [[ $out == *"Paste grades (migration 0039) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0039 refuses to run twice"
else report "FAIL  migration 0039 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m39 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0038 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0039 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0039 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_37_again39 template hub_37_on36'
before="$(catalog_of hub_37_again39) $(columns_of hub_37_again39)"
out=$(quiet -d hub_37_again39 -f $m39 2>&1)
if [[ $out == *"Study before tests (migration 0038) isn't installed (hub_schema_version() is 37). Run 0038_test_prep.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_37_again39) $(columns_of hub_37_again39)" == "$before" && $(quiet -d hub_37_again39 -A -t -c "select public.hub_schema_version()") == 37 ]]; then
  report "PASS  migration 0039 refuses to run without 0038 (a database at 0037), and changes nothing"
else report "FAIL  migration 0039 refuses to run without 0038  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_38 template hub'
quiet -d hub_set_back_38 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 38 \$\$" >/dev/null
before="$(catalog_of hub_set_back_38) $(columns_of hub_set_back_38)"
out=$(quiet -d hub_set_back_38 -f $m39 2>&1)
if [[ $out == *"Paste grades (migration 0039) is already installed, but hub_schema_version() was set back to 38. To switch it on again, make hub_schema_version() return 39 (docs/v1.3-homework.md §40). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_38) $(columns_of hub_set_back_38)" == "$before" && $(quiet -d hub_set_back_38 -A -t -c "select public.hub_schema_version()") == 38 ]]; then
  report "PASS  migration 0039 on a database set back to 38: says so (\"set back to 38\"), and changes nothing"
else report "FAIL  migration 0039 on a database set back to 38  (${out:0:200})"; fi
n=0
for broken in 'drop function private.test_prep(uuid) cascade' \
              'drop trigger assignments_mark_points on public.assignments'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_38_shape$n template hub_38_on37"
  quiet -d "hub_38_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_38_shape$n") $(columns_of "hub_38_shape$n")"
  out=$(quiet -d "hub_38_shape$n" -f $m39 2>&1)
  if [[ $out == *"This database isn't as migration 0038 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_38_shape$n") $(columns_of "hub_38_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_38_shape$n" -A -t -c "select public.hub_schema_version()") == 38 ]]; then
    report "PASS  migration 0039 refuses a database at 0038 not as 0038 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0039 refuses a database at 0038 not as 0038 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_39 template hub_39_on38'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m39 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function private.mark_points/,/^\$\$;/p' $m37
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m38
} >"$dir/undo_0039.sql"
undo=$(quiet -d hub_undo_39 -f "$dir/undo_0039.sql" 2>&1)
fn37() { quiet -d "$1" -A -t -c "select md5(prosrc) from pg_proc where oid = 'private.mark_points(uuid)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_39 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_39) == "$(catalog_of hub_38_on37)" && $(columns_of hub_undo_39) == "$(columns_of hub_38_on37)" && $(fn37 hub_undo_39) == "$(fn37 hub_38_on37)" ]] && echo same-as-0038)"
out=$(quiet -d hub_undo_39 -f $m39 2>&1)
got_again="$(quiet -d hub_undo_39 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_39) == "$(catalog_of hub_39_on38)" && $(columns_of hub_undo_39) == "$(columns_of hub_39_on38)" && $(fn37 hub_undo_39) == "$(fn37 hub_39_on38)" ]] && echo same-as-0039)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0039.sql") == 3 && $(grep -c '^create or replace function ' "$dir/undo_0039.sql") == 2 \
      && -z $undo && $got_undo == "38 same-as-0038" && -z $out && $got_again == "39 same-as-0039" ]]; then
  report "PASS  migration 0039's undo (as its header says): as at 0038 (0037's mark_points back); then 0039 runs again, as at 0039"
else report "FAIL  migration 0039's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0040 (Birthdays, docs/v2-design.md §46) refuses to run twice, on a v1 database, without 0039 (at 0038), on a
# database set back to 39, and on a database at 0039 that isn't as 0039 left it: each says why, and changes nothing.
# What it adds is in tests/db/birthdays.test.sql. Its undo, as the header writes it out (its drop, alter and grant
# lines, and 0039's hub_schema_version), gives a database at 0039 again (0039's digest_for back), and 0040 runs again.
out=$(quiet -d hub_again -f $m40 2>&1)
if [[ $out == *"Birthdays (migration 0040) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0040 refuses to run twice"
else report "FAIL  migration 0040 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m40 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0039 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0040 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0040 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_38_again40 template hub_38_on37'
before="$(catalog_of hub_38_again40) $(columns_of hub_38_again40)"
out=$(quiet -d hub_38_again40 -f $m40 2>&1)
if [[ $out == *"Paste grades (migration 0039) isn't installed (hub_schema_version() is 38). Run 0039_paste_grades.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_38_again40) $(columns_of hub_38_again40)" == "$before" && $(quiet -d hub_38_again40 -A -t -c "select public.hub_schema_version()") == 38 ]]; then
  report "PASS  migration 0040 refuses to run without 0039 (a database at 0038), and changes nothing"
else report "FAIL  migration 0040 refuses to run without 0039  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_39 template hub'
quiet -d hub_set_back_39 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 39 \$\$" >/dev/null
before="$(catalog_of hub_set_back_39) $(columns_of hub_set_back_39)"
out=$(quiet -d hub_set_back_39 -f $m40 2>&1)
if [[ $out == *"Birthdays (migration 0040) is already installed, but hub_schema_version() was set back to 39. To switch it on again, make hub_schema_version() return 40 (docs/v2-design.md §46). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_39) $(columns_of hub_set_back_39)" == "$before" && $(quiet -d hub_set_back_39 -A -t -c "select public.hub_schema_version()") == 39 ]]; then
  report "PASS  migration 0040 on a database set back to 39: says so (\"set back to 39\"), and changes nothing"
else report "FAIL  migration 0040 on a database set back to 39  (${out:0:200})"; fi
n=0
for broken in 'drop function public.paste_grades(uuid, jsonb, boolean)' \
              'alter function public.digest_for(uuid, date) rename to digest_for_old'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_39_shape$n template hub_39_on38"
  quiet -d "hub_39_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_39_shape$n") $(columns_of "hub_39_shape$n")"
  out=$(quiet -d "hub_39_shape$n" -f $m40 2>&1)
  if [[ $out == *"This database isn't as migration 0039 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_39_shape$n") $(columns_of "hub_39_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_39_shape$n" -A -t -c "select public.hub_schema_version()") == 39 ]]; then
    report "PASS  migration 0040 refuses a database at 0039 not as 0039 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0040 refuses a database at 0039 not as 0039 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_40 template hub_40_on39'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m40 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m39
} >"$dir/undo_0040.sql"
undo=$(quiet -d hub_undo_40 -f "$dir/undo_0040.sql" 2>&1)
fn39() { quiet -d "$1" -A -t -c "select md5(prosrc) || ' ' || coalesce(array_to_string(proacl, ','), '') from pg_proc where oid = 'public.digest_for(uuid, date)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_40 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_40) == "$(catalog_of hub_39_on38)" && $(columns_of hub_undo_40) == "$(columns_of hub_39_on38)" && $(policies_of hub_undo_40) == "$(policies_of hub_39_on38)" && $(fn39 hub_undo_40) == "$(fn39 hub_39_on38)" ]] && echo same-as-0039)"
out=$(quiet -d hub_undo_40 -f $m40 2>&1)
got_again="$(quiet -d hub_undo_40 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_40) == "$(catalog_of hub_40_on39)" && $(columns_of hub_undo_40) == "$(columns_of hub_40_on39)" && $(policies_of hub_undo_40) == "$(policies_of hub_40_on39)" ]] && echo same-as-0040)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0040.sql") == 12 && $(grep -c '^create or replace function ' "$dir/undo_0040.sql") == 1 \
      && -z $undo && $got_undo == "39 same-as-0039" && -z $out && $got_again == "40 same-as-0040" ]]; then
  report "PASS  migration 0040's undo (as its header says): as at 0039 (0039's digest_for back); then 0040 runs again, as at 0040"
else report "FAIL  migration 0040's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0041 (the gift switch, docs/v2-design.md §47) refuses to run twice, on a v1 database, without 0040 (at 0039), on a
# database set back to 40, and on a database at 0040 that isn't as 0040 left it: each says why, and changes nothing.
# What it adds is in tests/db/birthday_gift.test.sql. Its undo, as the header writes it out (0040's gifts_for, the
# column's drop and 0040's hub_schema_version), gives a database at 0040 again, and 0041 runs again.
out=$(quiet -d hub_again -f $m41 2>&1)
if [[ $out == *"The gift switch (migration 0041) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0041 refuses to run twice"
else report "FAIL  migration 0041 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m41 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0040 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0041 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0041 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_39_again41 template hub_39_on38'
before="$(catalog_of hub_39_again41) $(columns_of hub_39_again41)"
out=$(quiet -d hub_39_again41 -f $m41 2>&1)
if [[ $out == *"Birthdays (migration 0040) isn't installed (hub_schema_version() is 39). Run 0040_birthdays.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_39_again41) $(columns_of hub_39_again41)" == "$before" && $(quiet -d hub_39_again41 -A -t -c "select public.hub_schema_version()") == 39 ]]; then
  report "PASS  migration 0041 refuses to run without 0040 (a database at 0039), and changes nothing"
else report "FAIL  migration 0041 refuses to run without 0040  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_40 template hub'
quiet -d hub_set_back_40 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 40 \$\$" >/dev/null
before="$(catalog_of hub_set_back_40) $(columns_of hub_set_back_40)"
out=$(quiet -d hub_set_back_40 -f $m41 2>&1)
if [[ $out == *"The gift switch (migration 0041) is already installed, but hub_schema_version() was set back to 40. To switch it on again, make hub_schema_version() return 41 (docs/v2-design.md §47). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_40) $(columns_of hub_set_back_40)" == "$before" && $(quiet -d hub_set_back_40 -A -t -c "select public.hub_schema_version()") == 40 ]]; then
  report "PASS  migration 0041 on a database set back to 40: says so (\"set back to 40\"), and changes nothing"
else report "FAIL  migration 0041 on a database set back to 40  (${out:0:200})"; fi
n=0
for broken in 'drop function public.gift_heads_up(date)' \
              'drop table public.birthday_gifts'; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_40_shape$n template hub_40_on39"
  quiet -d "hub_40_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_40_shape$n") $(columns_of "hub_40_shape$n")"
  out=$(quiet -d "hub_40_shape$n" -f $m41 2>&1)
  if [[ $out == *"This database isn't as migration 0040 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_40_shape$n") $(columns_of "hub_40_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_40_shape$n" -A -t -c "select public.hub_schema_version()") == 40 ]]; then
    report "PASS  migration 0041 refuses a database at 0040 not as 0040 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0041 refuses a database at 0040 not as 0040 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_41 template hub_41_on40'
{ sed -n '/^create function private.gifts_for/,/^\$\$;/p' $m40 | sed '1s/^create function/create or replace function/'
  sed -n '/^-- Undo (not needed/,/^-- =====/p' $m41 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m40
} >"$dir/undo_0041.sql"
undo=$(quiet -d hub_undo_41 -f "$dir/undo_0041.sql" 2>&1)
fn40() { quiet -d "$1" -A -t -c "select md5(prosrc) || ' ' || coalesce(array_to_string(proacl, ','), '') from pg_proc where oid = 'private.gifts_for(date, uuid)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_41 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_41) == "$(catalog_of hub_40_on39)" && $(columns_of hub_undo_41) == "$(columns_of hub_40_on39)" && $(fn40 hub_undo_41) == "$(fn40 hub_40_on39)" ]] && echo same-as-0040)"
out=$(quiet -d hub_undo_41 -f $m41 2>&1)
got_again="$(quiet -d hub_undo_41 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_41) == "$(catalog_of hub_41_on40)" && $(columns_of hub_undo_41) == "$(columns_of hub_41_on40)" && $(fn40 hub_undo_41) == "$(fn40 hub_41_on40)" ]] && echo same-as-0041)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0041.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0041.sql") == 2 \
      && -z $undo && $got_undo == "40 same-as-0040" && -z $out && $got_again == "41 same-as-0041" ]]; then
  report "PASS  migration 0041's undo (as its header says): as at 0040 (0040's gifts_for back); then 0041 runs again, as at 0041"
else report "FAIL  migration 0041's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0042 (missed steps, docs/v1.3-homework.md §42) refuses to run twice, on a v1 database, without 0041 (at 0040), on a
# database set back to 41, and on a database at 0041 that isn't as 0041 left it: each says why, and changes nothing.
# What it adds is in tests/db/missed_steps.test.sql. Its undo, as the header writes it out (its drop, alter and delete
# lines, and 0041's hub_schema_version), gives a database at 0041 again (0038's school_apply back), and 0042 runs again.
out=$(quiet -d hub_again -f $m42 2>&1)
if [[ $out == *"Missed steps (migration 0042) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0042 refuses to run twice"
else report "FAIL  migration 0042 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m42 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0041 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0042 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0042 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_40_again42 template hub_40_on39'
before="$(catalog_of hub_40_again42) $(columns_of hub_40_again42)"
out=$(quiet -d hub_40_again42 -f $m42 2>&1)
if [[ $out == *"The gift switch (migration 0041) isn't installed (hub_schema_version() is 40). Run 0041_birthday_gift_switch.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_40_again42) $(columns_of hub_40_again42)" == "$before" && $(quiet -d hub_40_again42 -A -t -c "select public.hub_schema_version()") == 40 ]]; then
  report "PASS  migration 0042 refuses to run without 0041 (a database at 0040), and changes nothing"
else report "FAIL  migration 0042 refuses to run without 0041  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_41 template hub'
quiet -d hub_set_back_41 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 41 \$\$" >/dev/null
before="$(catalog_of hub_set_back_41) $(columns_of hub_set_back_41)"
out=$(quiet -d hub_set_back_41 -f $m42 2>&1)
if [[ $out == *"Missed steps (migration 0042) is already installed, but hub_schema_version() was set back to 41. To switch it on again, make hub_schema_version() return 42 (docs/v1.3-homework.md §42). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_41) $(columns_of hub_set_back_41)" == "$before" && $(quiet -d hub_set_back_41 -A -t -c "select public.hub_schema_version()") == 41 ]]; then
  report "PASS  migration 0042 on a database set back to 41: says so (\"set back to 41\"), and changes nothing"
else report "FAIL  migration 0042 on a database set back to 41  (${out:0:200})"; fi
n=0
for broken in 'alter table public.birthdays drop column gift' \
              'drop function private.test_prep(uuid) cascade' \
              "alter table public.points_ledger drop constraint points_ledger_check"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_41_shape$n template hub_41_on40"
  quiet -d "hub_41_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_41_shape$n") $(columns_of "hub_41_shape$n")"
  out=$(quiet -d "hub_41_shape$n" -f $m42 2>&1)
  if [[ $out == *"This database isn't as migration 0041 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_41_shape$n") $(columns_of "hub_41_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_41_shape$n" -A -t -c "select public.hub_schema_version()") == 41 ]]; then
    report "PASS  migration 0042 refuses a database at 0041 not as 0041 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0042 refuses a database at 0041 not as 0041 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_42 template hub_42_on41'
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m42 | sed -n 's/^--   \(drop .*;\|delete .*;\|alter .*;\|grant .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m41
} >"$dir/undo_0042.sql"
undo=$(quiet -d hub_undo_42 -f "$dir/undo_0042.sql" 2>&1)
fn41() { quiet -d "$1" -A -t -c "select md5(prosrc) || ' ' || coalesce(array_to_string(proacl, ','), '') from pg_proc where oid = 'private.school_apply(uuid)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_42 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_42) == "$(catalog_of hub_41_on40)" && $(columns_of hub_undo_42) == "$(columns_of hub_41_on40)" && $(fn41 hub_undo_42) == "$(fn41 hub_41_on40)" ]] && echo same-as-0041)"
out=$(quiet -d hub_undo_42 -f $m42 2>&1)
got_again="$(quiet -d hub_undo_42 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_42) == "$(catalog_of hub_42_on41)" && $(columns_of hub_undo_42) == "$(columns_of hub_42_on41)" && $(fn41 hub_undo_42) == "$(fn41 hub_42_on41)" ]] && echo same-as-0042)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0042.sql") == 9 && $(grep -c '^delete ' "$dir/undo_0042.sql") == 1 && $(grep -c '^create or replace function ' "$dir/undo_0042.sql") == 1 \
      && -z $undo && $got_undo == "41 same-as-0041" && -z $out && $got_again == "42 same-as-0042" ]]; then
  report "PASS  migration 0042's undo (as its header says): as at 0041 (0038's school_apply back); then 0042 runs again, as at 0042"
else report "FAIL  migration 0042's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 0043 (one copy on the wall, docs/v1.1-google-calendar.md §12) refuses to run twice, on a v1 database, without 0042 (at
# 0041), on a database set back to 42, and on a database at 0042 that isn't as 0042 left it: each says why, and changes
# nothing. What it changes is in tests/db/calendar.test.sql. Its undo, as the header writes it out (its drop and alter
# lines, and 0042's hub_schema_version), gives a database at 0042 again (0003's routing back, by name), and 0043 runs again.
out=$(quiet -d hub_again -f $m43 2>&1)
if [[ $out == *"One copy on the wall (migration 0043) is already installed (hub_schema_version() is 43). Nothing was changed."* ]] \
   && [[ $(quiet -d hub_again -A -t -c "select public.hub_schema_version()") == 43 ]]; then
  report "PASS  migration 0043 refuses to run twice"
else report "FAIL  migration 0043 refuses to run twice  (${out:0:200})"; fi
out=$(quiet -d hub_v1_again -f $m43 2>&1)
if [[ $out == *"Home Hub v2 (migration 0002) isn't installed. Run 0002 to 0042 first. Nothing was changed."* ]] \
   && [[ -z $(quiet -d hub_v1_again -A -t -c "select to_regprocedure('public.hub_schema_version()')") ]]; then
  report "PASS  migration 0043 refuses to run on a v1 database (0002 isn't installed), and changes nothing"
else report "FAIL  migration 0043 refuses to run on a v1 database  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_41_again43 template hub_41_on40'
before="$(catalog_of hub_41_again43) $(columns_of hub_41_again43)"
out=$(quiet -d hub_41_again43 -f $m43 2>&1)
if [[ $out == *"Missed steps (migration 0042) isn't installed (hub_schema_version() is 41). Run 0042_missed_steps.sql first. Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_41_again43) $(columns_of hub_41_again43)" == "$before" && $(quiet -d hub_41_again43 -A -t -c "select public.hub_schema_version()") == 41 ]]; then
  report "PASS  migration 0043 refuses to run without 0042 (a database at 0041), and changes nothing"
else report "FAIL  migration 0043 refuses to run without 0042  (${out:0:200})"; fi
sql -d postgres -c 'create database hub_set_back_42 template hub'
quiet -d hub_set_back_42 -c "create or replace function public.hub_schema_version() returns int language sql immutable set search_path = '' as \$\$ select 42 \$\$" >/dev/null
before="$(catalog_of hub_set_back_42) $(columns_of hub_set_back_42)"
out=$(quiet -d hub_set_back_42 -f $m43 2>&1)
if [[ $out == *"One copy on the wall (migration 0043) is already installed, but hub_schema_version() was set back to 42. To switch it on again, make hub_schema_version() return 43 (docs/v1.1-google-calendar.md §12). Nothing was changed."* ]] \
   && [[ "$(catalog_of hub_set_back_42) $(columns_of hub_set_back_42)" == "$before" && $(quiet -d hub_set_back_42 -A -t -c "select public.hub_schema_version()") == 42 ]]; then
  report "PASS  migration 0043 on a database set back to 42: says so (\"set back to 42\"), and changes nothing"
else report "FAIL  migration 0043 on a database set back to 42  (${out:0:200})"; fi
n=0
for broken in 'drop function private.step_misses(uuid) cascade' \
              "create function private.calendar_desired_v42(date, date, text) returns int language sql set search_path = '' as \$\$ select 1 \$\$"; do
  n=$((n + 1))
  sql -d postgres -c "create database hub_42_shape$n template hub_42_on41"
  quiet -d "hub_42_shape$n" -c "$broken" >/dev/null 2>&1
  before="$(catalog_of "hub_42_shape$n") $(columns_of "hub_42_shape$n")"
  out=$(quiet -d "hub_42_shape$n" -f $m43 2>&1)
  if [[ $out == *"This database isn't as migration 0042 left it. Nothing was changed."* ]] && [[ "$(catalog_of "hub_42_shape$n") $(columns_of "hub_42_shape$n")" == "$before" ]] \
     && [[ $(quiet -d "hub_42_shape$n" -A -t -c "select public.hub_schema_version()") == 42 ]]; then
    report "PASS  migration 0043 refuses a database at 0042 not as 0042 left it (${broken:0:90}), and changes nothing"
  else report "FAIL  migration 0043 refuses a database at 0042 not as 0042 left it (${broken:0:90})  (${out:0:200})"; fi
done
sql -d postgres -c 'create database hub_undo_43 template hub_43_on42'
quiet -d hub_undo_43 -c "update public.household set calendar_copies = 'owner'" >/dev/null
{ sed -n '/^-- Undo (not needed/,/^-- =====/p' $m43 | sed -n 's/^--   \(drop .*;\|alter .*;\)$/\1/p'
  sed -n '/^create or replace function public.hub_schema_version()/,/^\$\$;/p' $m42
} >"$dir/undo_0043.sql"
undo=$(quiet -d hub_undo_43 -f "$dir/undo_0043.sql" 2>&1)
fn42() { quiet -d "$1" -A -t -c "select md5(prosrc) || ' ' || coalesce(array_to_string(proacl, ','), '') from pg_proc where oid = 'private.calendar_desired_v3(date, date, text)'::regprocedure"; }
got_undo="$(quiet -d hub_undo_43 -A -t -c "select public.hub_schema_version()" 2>&1) $([[ $(catalog_of hub_undo_43) == "$(catalog_of hub_42_on41)" && $(columns_of hub_undo_43) == "$(columns_of hub_42_on41)" && $(fn42 hub_undo_43) == "$(fn42 hub_42_on41)" ]] && echo same-as-0042)"
out=$(quiet -d hub_undo_43 -f $m43 2>&1)
got_again="$(quiet -d hub_undo_43 -A -t -c "select public.hub_schema_version()") $([[ $(catalog_of hub_undo_43) == "$(catalog_of hub)" && $(columns_of hub_undo_43) == "$(columns_of hub)" && $(fn42 hub_undo_43) == "$(fn42 hub)" ]] && echo same-as-0043)"
if [[ $(grep -c '^drop \|^alter ' "$dir/undo_0043.sql") == 3 && $(grep -c '^create or replace function ' "$dir/undo_0043.sql") == 1 \
      && -z $undo && $got_undo == "42 same-as-0042" && -z $out && $got_again == "43 same-as-0043" ]]; then
  report "PASS  migration 0043's undo (as its header says): as at 0042 (0003's routing back); then 0043 runs again, as on a fresh install"
else report "FAIL  migration 0043's undo  (undo: ${undo:0:200}; then: $got_undo; again: ${out:0:150} $got_again)"; fi

# 5. preflight.sql's promise, "nothing migration 0002 creates exists yet", covers everything the
#    migration creates that a live database could already have under the same name (which would
#    stop the migration): every table, index, sequence and type name in public, every trigger,
#    policy and column it adds to a v1 table, and every function name in public and private.
#    The objects come from comparing the database before and after migration 0002 (hub_02: later
#    migrations open with their own guard, and preflight.sql is for 0002 only).
objects() { # one line per object: "<kind> <name>", in preflight's spelling
  quiet -d "$1" -A -t <<'SQL'
select 'table public.' || c.relname from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
union all
select 'type public.' || t.typname from pg_type t
where t.typnamespace = 'public'::regnamespace and t.typtype in ('c', 'd', 'e', 'm', 'r')
  and (t.typrelid = 0 or (select c.relkind from pg_class c where c.oid = t.typrelid) = 'c')
union all
select 'relation public.' || c.relname from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind not in ('r', 'p', 'c')
union all
select 'trigger public.' || c.relname || ': ' || g.tgname from pg_trigger g join pg_class c on c.oid = g.tgrelid
where c.relnamespace = 'public'::regnamespace and not g.tgisinternal
union all
select 'policy public.' || p.tablename || ': ' || p.policyname from pg_policies p where p.schemaname = 'public'
union all
select 'column public.' || c.relname || '.' || a.attname from pg_attribute a join pg_class c on c.oid = a.attrelid
where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and a.attnum > 0 and not a.attisdropped
union all
select distinct 'function ' || n.nspname || '.' || p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public', 'private');
SQL
}
objects hub_v1 | sort -u >"$dir/before.txt"
objects hub_02 | sort -u >"$dir/after.txt"
# New objects; triggers, policies and columns only count on tables that were already there.
comm -13 "$dir/before.txt" "$dir/after.txt" | while IFS= read -r line; do
  case $line in
    trigger*|policy*) t=${line#* }; t=${t%%: *} ;;
    column*) t=${line#column }; t=${t%.*} ;;
    *) echo "$line"; continue ;;
  esac
  grep -qxF "table $t" "$dir/before.txt" && echo "$line"
done | sort -u >"$dir/created.txt"
# What preflight checks is not there yet ("named" rows list function names).
quiet -d hub_v1 -A -t -F ' | ' -f supabase/preflight.sql | sed -n 's/^\([a-z]*\) not there yet: \(.*\) | t | ok$/\1 \2/p' \
  | while IFS= read -r line; do
      case $line in
        named*) s=${line#named }; for f in ${s#*: }; do echo "function ${s%%:*}.$f"; done ;;
        *) echo "$line" ;;
      esac
    done | sort -u >"$dir/checked.txt"
missing=$(comm -23 "$dir/created.txt" "$dir/checked.txt" | tr '\n' ';')
if [[ -s $dir/created.txt && -z $missing ]]; then
  report "PASS  preflight checks every name migration 0002 creates ($(wc -l <"$dir/created.txt") objects)"
else report "FAIL  preflight checks every name migration 0002 creates  (not checked: ${missing:-nothing found})"; fi

# 6. ... and flags one that is already there: a trigger, a policy and an index made by hand on a v1 database.
sql -d postgres -c 'create database hub_clash template hub_v1'
quiet -d hub_clash >/dev/null <<'SQL'
create trigger contractors_stamp before update on public.contractors for each row execute function public.touch_updated_at();
create policy "Family can see the directory" on public.contractors for select to authenticated using (true);
create index tasks_due_idx on public.contractors (name);
SQL
got=$(quiet -d hub_clash -A -t -F ' | ' -f supabase/preflight.sql | grep ' | f | ' | sed 's/ | f | .*//' | sort | tr '\n' ';')
want='policy not there yet: public.contractors: Family can see the directory;relation not there yet: public.tasks_due_idx;trigger not there yet: public.contractors: contractors_stamp;'
if [[ $got == "$want" ]]; then report "PASS  preflight flags a trigger, policy or index name the migration would create"
else report "FAIL  preflight flags a trigger, policy or index name the migration would create  (flagged: ${got:-nothing})"; fi
out=$(quiet -d hub_clash -f supabase/migrations/0002_home_hub_v2.sql 2>&1)
if [[ $out == *"already exists"* ]]; then report "PASS  ... which really would stop the migration"
else report "FAIL  ... which really would stop the migration  (${out:0:200})"; fi

# 5b. Migration 0003 replaces six functions (hub_schema_version, item_order, text_line, digest_item,
#     person_items and digest_for). With no Google calendar set up, the email, day_text and My day
#     must come out exactly as before: same_output.sql loads a household into hub_02, a copy of it
#     gets the later migrations, and both give the same digest_for, day_text and get_person_day
#     JSON for every person and the 14 days around the Nov 1 clock change (digest_for's new
#     "calendar": null aside).
quiet -d hub_02 -f tests/db/lib.sql >/dev/null
if ! (cd tests/db && quiet -d hub_02 -f same_output.sql) >"$dir/load.log" 2>&1; then
  report "FAIL  same output: loading same_output.sql  ($(tail -n 1 "$dir/load.log"))"
else
  sql -d postgres -c 'create database hub_02_later template hub_02'
  ok=1
  for m in supabase/migrations/*.sql; do
    [[ $(basename "$m") < 0003 ]] && continue
    if ! quiet -d hub_02_later -f "$m" >"$dir/load.log" 2>&1; then
      report "FAIL  same output: migration $(basename "$m") applies to a database with data  ($(tail -n 1 "$dir/load.log"))"; ok=0
    fi
  done
  same_output() { # one line per person, day and function, sorted
    quiet -d "$1" -A -t <<'SQL'
create temp table same_out (k text, v text);
do $$
declare
  d date;
begin
  for d in select g::date from generate_series(date '2026-10-25', date '2026-11-07', interval '1 day') g loop
    perform set_config('hub.now', to_char(d, 'YYYY-MM-DD') || ' 07:00 America/New_York', false);
    insert into same_out
    select p.name || ' ' || d || ' ' || f, v
    from public.people p
    cross join lateral (
      select 'digest_for', (select case when j -> 'calendar' = 'null' then j - 'calendar' else j end
                            from (select public.digest_for(p.id, d) as j) x)::text
      union all select 'day_text', public.day_text(p.id, d)
      union all select 'get_person_day', public.get_person_day(p.day_token)::text) x (f, v);
  end loop;
end;
$$;
select k || ' = ' || coalesce(v, 'null') from same_out order by k;
SQL
  }
  same_output hub_02 >"$dir/same_02.txt" 2>&1
  same_output hub_02_later >"$dir/same_later.txt" 2>&1
  rows=$(grep -c ' = ' "$dir/same_02.txt")
  if [[ $ok -eq 1 && $rows -gt 100 ]] && cmp -s "$dir/same_02.txt" "$dir/same_later.txt"; then
    report "PASS  same output: with no Google calendar, 0003 leaves digest_for, day_text and get_person_day as 0002 made them ($rows results)"
  else
    report "FAIL  same output: with no Google calendar, 0003 leaves digest_for, day_text and get_person_day as 0002 made them  ($rows results; first difference: $(diff "$dir/same_02.txt" "$dir/same_later.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' '))"
  fi

  # 5d. Migration 0005 replaces get_person_day (the homework card). With homework off for everyone, the
  #     email, day_text and My day must come out exactly as 0004 made them: the same household at 0004
  #     (hub_04), and a copy that gets 0005 and later and then homework data for a kid whose homework is
  #     off (an assignment and its plan, a block, points, a reward and an ask, a tutor link, and one of
  #     her events linked as homework time; from 0006 a checked Assignments link with an item and a
  #     Schedule link with a class, as busy time). Compared as in 5b, with nothing stripped.
  sql -d postgres -c 'create database hub_04 template hub_02'
  ok=1
  for m in supabase/migrations/*.sql; do
    [[ $(basename "$m") < 0003 || ! $(basename "$m") < 0005 ]] && continue
    if ! quiet -d hub_04 -f "$m" >"$dir/load.log" 2>&1; then
      report "FAIL  same output at 0005: migration $(basename "$m") applies  ($(tail -n 1 "$dir/load.log"))"; ok=0
    fi
  done
  sql -d postgres -c 'create database hub_04_later template hub_04'
  for m in supabase/migrations/*.sql; do
    [[ $(basename "$m") < 0005 ]] && continue
    if ! quiet -d hub_04_later -f "$m" >"$dir/load.log" 2>&1; then
      report "FAIL  same output at 0005: migration $(basename "$m") applies to a database with data  ($(tail -n 1 "$dir/load.log"))"; ok=0
    fi
  done
  if ! quiet -d hub_04_later >"$dir/load.log" 2>&1 <<'SQL'
insert into public.homework_kids (kid_id, active) select id, false from public.people where name = 'Taylor';
insert into public.homework_times (event_id, kid_id) select e.id, p.id from public.events e, public.people p where e.title = 'Swim' and p.name = 'Taylor';
insert into public.tutor_links (kid_id, label, expires_on) select id, 'Pat Lee, tutor', '2027-05-01' from public.people where name = 'Taylor';
insert into public.assignments (id, kid_id, title, due_date, given_at, given_by)
select 'a0000000-0000-4000-8000-000000000001', id, 'Science project', '2026-11-13', '2026-10-30 20:00+00', 'alex@example.com' from public.people where name = 'Taylor';
insert into public.homework_steps (assignment_id, pos, title, minutes, day)
values ('a0000000-0000-4000-8000-000000000001', 1, 'Find 2 sources', 20, '2026-11-02'), ('a0000000-0000-4000-8000-000000000001', 2, 'Turn it in', 5, '2026-11-13');
insert into public.focus_sessions (id, kid_id, assignment_id, minutes, started_at, ends_at)
select gen_random_uuid(), id, 'a0000000-0000-4000-8000-000000000001', 20, '2026-11-02 21:30+00', '2026-11-02 21:50+00' from public.people where name = 'Taylor';
insert into public.points_ledger (kid_id, at, day, kind, delta, note, who)
select id, '2026-10-30 21:00+00', '2026-10-30', 'given', 30, 'A good start', 'alex@example.com' from public.people where name = 'Taylor';
insert into public.rewards (kid_id, title, cost) select id, 'Choose Friday''s dinner', 15 from public.people where name = 'Taylor';
insert into public.reward_asks (kid_id, reward_id, title, cost, asked_at) select kid_id, id, title, cost, '2026-10-31 15:00+00' from public.rewards;
update public.household set homework_never_send = '{"Example Academy"}', homework_ai = true;
insert into public.school_feeds (id, kid_id, kind, host, url_end, checked)
select 'f0000000-0000-4000-8000-000000000001', id, 'assignments', 'academy.school.example', 'a1b2', true from public.people where name = 'Taylor';
insert into public.school_feeds (id, kid_id, kind, host, url_end)
select 'f0000000-0000-4000-8000-000000000002', id, 'schedule', 'academy.school.example', 'c3d4' from public.people where name = 'Taylor';
insert into private.school_feed_urls (feed_id, url) values
  ('f0000000-0000-4000-8000-000000000001', 'https://academy.school.example/podium/feed/iCal.aspx?z=Q1w2E3r4T5y6a1b2'),
  ('f0000000-0000-4000-8000-000000000002', 'https://academy.school.example/podium/feed/iCal.aspx?z=S1s2S3s4S5s6c3d4');
insert into public.school_items (feed_id, key, has_uid, title, subject, first_day, last_day, due_date, first_seen_at, last_seen_at)
values ('f0000000-0000-4000-8000-000000000001', md5('uid:a-1'), true, 'Lab report', 'Biology', '2026-11-05', '2026-11-05', '2026-11-05', now(), now());
insert into public.school_items (feed_id, key, has_uid, title, starts_at, ends_at, first_seen_at, last_seen_at)
values ('f0000000-0000-4000-8000-000000000002', md5('uid:s-1'), true, 'Orchestra rehearsal', '2026-11-03 21:00+00', '2026-11-03 21:45+00', now(), now());
SQL
  then report "FAIL  same output at 0005: loading homework data  ($(tail -n 1 "$dir/load.log"))"; ok=0; fi
  same_output hub_04 >"$dir/same_04.txt" 2>&1
  same_output hub_04_later >"$dir/same_05.txt" 2>&1
  rows=$(grep -c ' = ' "$dir/same_04.txt")
  if [[ $ok -eq 1 && $rows -gt 100 && $(quiet -d hub_04_later -A -t -c "select count(*) from public.homework_steps") == 2 ]] \
     && cmp -s "$dir/same_04.txt" "$dir/same_05.txt"; then
    report "PASS  same output: with homework off, 0005 leaves digest_for, day_text and get_person_day as 0004 made them ($rows results)"
  else
    report "FAIL  same output: with homework off, 0005 leaves digest_for, day_text and get_person_day as 0004 made them  ($rows results; first difference: $(diff "$dir/same_04.txt" "$dir/same_05.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' '))"
  fi
  # ... and turning homework on for her gives her My day exactly one more key, homework, and nothing else changes.
  got=$(quiet -d hub_04_later -A -t <<'SQL' 2>&1
set hub.now = '2026-11-02 15:00 America/New_York';
create temp table before as select p.name, public.get_person_day(p.day_token) as d, public.day_text(p.id, '2026-11-02') as t from public.people p;
update public.homework_kids set active = true;
-- From 0034 (§34.3) her own open tasks also carry Start's mark (can_start, or started): left out here.
create function pg_temp.no_marks(d jsonb) returns jsonb language sql immutable as $f$
  select case when jsonb_typeof(d -> 'days') = 'array' then jsonb_set(d, '{days}', (select coalesce(jsonb_agg(
           case when jsonb_typeof(dy -> 'items') = 'array' then jsonb_set(dy, '{items}', (select coalesce(jsonb_agg(it - 'can_start' - 'started' order by n), '[]')
                from jsonb_array_elements(dy -> 'items') with ordinality i (it, n))) else dy end order by dn), '[]')
           from jsonb_array_elements(d -> 'days') with ordinality x (dy, dn))) else d end
$f$;
create function pg_temp.no_marks_late(d jsonb) returns jsonb language sql immutable as $f$
  select case when jsonb_typeof(d -> 'late') = 'array' then jsonb_set(d, '{late}', (select coalesce(jsonb_agg(it - 'can_start' - 'started' order by n), '[]')
           from jsonb_array_elements(d -> 'late') with ordinality i (it, n))) else d end
$f$;
select string_agg(b.name || ' ' || (pg_temp.no_marks_late(pg_temp.no_marks(public.get_person_day(p.day_token))) - 'homework' = b.d) || ' ' || (public.get_person_day(p.day_token) ? 'homework')
                  || ' ' || (public.day_text(p.id, '2026-11-02') is not distinct from b.t), ', ' order by b.name)
from before b join public.people p on p.name = b.name where p.active;
SQL
)
  if [[ $got == "Alex true false true, Jordan true false true, Morgan true false true, Sam true false true, Taylor true true true" ]]; then
    report "PASS  same output: homework on for Taylor adds only her card to My day (and from 0034 Start's marks on her own tasks; no other key, no one else, no change to her texts)"
  else report "FAIL  same output: homework on for Taylor adds only her card to My day  (${got:0:300})"; fi

  # 5e. Migration 0006 wraps his view, Pat's and the card (0005's bodies are now *_v5) and replaces
  #     free_minutes. With homework on and no school link they must answer exactly as 0005 made them:
  #     the same household at 0005 (hub_05) with homework on for Taylor (her homework time, a given plan
  #     with a milestone, points, three rewards, one instant, Pat's link; a block paid when its ring ran
  #     out and not yet answered, an instant reward cashed and an ask waiting), and a copy that gets 0006
  #     and later. get_person_day for everyone, homework_by_token and tutor_view_by_token (the list, the
  #     assignment, its AI part) at three times, compared with nothing stripped.
  sql -d postgres -c 'create database hub_05 template hub_02'
  ok=1
  for m in supabase/migrations/*.sql; do
    [[ $(basename "$m") < 0003 || ! $(basename "$m") < 0006 ]] && continue
    if ! quiet -d hub_05 -f "$m" >"$dir/load.log" 2>&1; then
      report "FAIL  same output at 0006: migration $(basename "$m") applies  ($(tail -n 1 "$dir/load.log"))"; ok=0
    fi
  done
  if ! quiet -d hub_05 >"$dir/load.log" 2>&1 <<'SQL'
set hub.now = '2026-11-02 09:00 America/New_York';
select set_config('request.jwt.claims', '{"role": "authenticated", "email": "alex@example.com"}', false);
insert into public.homework_kids (kid_id, focus_minutes) select id, 20 from public.people where name = 'Taylor';
select public.add_homework_time((select id from public.people where name = 'Taylor'), '{1,2,3,4}', '16:30', '17:15');
insert into public.tutor_links (kid_id, token, label, expires_on)
select id, 'ab000000000000000000000000000cd1', 'Pat Lee, tutor', '2027-05-01' from public.people where name = 'Taylor';
insert into public.assignments (id, kid_id, title, due_date, given_at, given_by)
select 'a0000000-0000-4000-8000-000000000005', id, 'Science project', '2026-11-13', '2026-10-30 20:00+00', 'alex@example.com'
from public.people where name = 'Taylor';
insert into public.homework_steps (id, assignment_id, pos, kind, title, minutes, day) values
  ('b0000000-0000-4000-8000-000000000051', 'a0000000-0000-4000-8000-000000000005', 1, 'step', 'Find 2 sources', 20, '2026-11-02'),
  ('b0000000-0000-4000-8000-000000000052', 'a0000000-0000-4000-8000-000000000005', 2, 'milestone', 'Outline checked', 15, '2026-11-03'),
  ('b0000000-0000-4000-8000-000000000053', 'a0000000-0000-4000-8000-000000000005', 3, 'turn_in', 'Turn it in', 5, '2026-11-13');
insert into public.rewards (kid_id, title, cost, instant, sort_order)
select p.id, v.t, v.c, v.i, v.o from public.people p,
  (values ('Game time now', 15, true, 1), ('Choose Friday''s dinner', 60, false, 2), ('A new book', 150, false, 3)) v (t, c, i, o)
where p.name = 'Taylor';
insert into public.points_ledger (kid_id, at, day, kind, delta, note, who)
select id, '2026-10-30 21:00+00', '2026-10-30', 'given', 100, 'A good start', 'alex@example.com' from public.people where name = 'Taylor';
select set_config('request.jwt.claims', '', false);
-- Taylor's side, through her token: a block whose ring ran out (End 'time', paid, her answer still to
-- come), then an instant reward cashed and an ask.
set hub.now = '2026-11-02 16:30 America/New_York';
select public.focus_by_token(p.day_token, 'start', 'c0000000-0000-4000-8000-000000000051', 20, 'b0000000-0000-4000-8000-000000000051')
from public.people p where p.name = 'Taylor';
set hub.now = '2026-11-02 16:51 America/New_York';
select public.focus_by_token(p.day_token, 'end', 'c0000000-0000-4000-8000-000000000051', null, null, null, null, 'time')
from public.people p where p.name = 'Taylor';
select public.reward_by_token(p.day_token, 'cash', (select r.id from public.rewards r where r.title = 'Game time now'), null,
                              'c0000000-0000-4000-8000-000000000052', 15)
from public.people p where p.name = 'Taylor';
select public.reward_by_token(p.day_token, 'ask', (select r.id from public.rewards r where r.title = 'Choose Friday''s dinner'), null,
                              'c0000000-0000-4000-8000-000000000053')
from public.people p where p.name = 'Taylor';
SQL
  then report "FAIL  same output at 0006: loading homework data  ($(grep -m 1 ERROR "$dir/load.log" || tail -n 1 "$dir/load.log"))"; ok=0; fi
  sql -d postgres -c 'create database hub_05_later template hub_05'
  for m in supabase/migrations/*.sql; do
    [[ $(basename "$m") < 0006 ]] && continue
    if ! quiet -d hub_05_later -f "$m" >"$dir/load.log" 2>&1; then
      report "FAIL  same output at 0006: migration $(basename "$m") applies to a database with homework  ($(tail -n 1 "$dir/load.log"))"; ok=0
    fi
  done
  same_homework() { # one line per time and answer, sorted
    quiet -d "$1" -A -t <<'SQL'
create temp table same_hw (k text, v text);
do $$
declare
  t   text;
  tok text := (select p.day_token from public.people p where p.name = 'Taylor');
  pat text := 'ab000000000000000000000000000cd1';
  a   uuid := 'a0000000-0000-4000-8000-000000000005';
begin
  foreach t in array array['2026-11-02 16:55 America/New_York', '2026-11-03 16:40 America/New_York',
                           '2026-11-05 09:00 America/New_York'] loop
    perform set_config('hub.now', t, false);
    insert into same_hw select t || ' get_person_day ' || p.name, public.get_person_day(p.day_token)::text from public.people p;
    insert into same_hw values
      (t || ' homework_by_token', public.homework_by_token(tok)::text),
      (t || ' tutor_view_by_token list', public.tutor_view_by_token(pat)::text),
      (t || ' tutor_view_by_token assignment', public.tutor_view_by_token(pat, a)::text),
      (t || ' tutor_view_by_token ai', public.tutor_view_by_token(pat, a, 'ai')::text);
  end loop;
end;
$$;
select k || ' = ' || coalesce(v, 'null') from same_hw order by k;
SQL
  }
  same_homework hub_05 >"$dir/same_hw_05.txt" 2>&1
  same_homework hub_05_later >"$dir/same_hw_06.txt" 2>&1
  # From 0034 (§34.3) her own open tasks on her My day also carry Start's mark (can_start, or started): left out here.
  sed -i -E 's/"can_start": true, //g; s/, "can_start": true//g; s/"started": "[0-9:]+", //g; s/, "started": "[0-9:]+"//g' "$dir/same_hw_06.txt"
  rows=$(grep -c ' = ' "$dir/same_hw_05.txt")
  # Not vacuous: her card at 4:55 has the paid block's answer still due and the next-reward bar, and her
  # view and Pat's answer.
  card=$(grep -F '2026-11-02 16:55 America/New_York get_person_day Taylor = ' "$dir/same_hw_05.txt")
  if [[ $ok -eq 1 && $rows -ge 30 && $card == *'"answer_due": true'* && $card == *'"goal": {'* && $card == *'"instant": true'* ]] \
     && ! grep -q -E 'homework_by_token = null|tutor_view_by_token [a-z]+ = null' "$dir/same_hw_05.txt" \
     && cmp -s "$dir/same_hw_05.txt" "$dir/same_hw_06.txt"; then
    report "PASS  same output: with homework on, no school link and the coach view off, 0006 and 0007 leave get_person_day, his view and Pat's as 0005 made them ($rows results)"
  else
    report "FAIL  same output: with homework on, no school link and the coach view off, 0006 and 0007 leave get_person_day, his view and Pat's as 0005 made them  ($rows results; first difference: $(diff "$dir/same_hw_05.txt" "$dir/same_hw_06.txt" | head -n 3 | cut -c 1-400 | tr '\n' ' '))"
  fi

  # 5f. Migration 0007 replaces the wrapper of Pat's view (private.homework_view_tutor) to add one key, coach:
  #     true, for a link with the coach view on. 0007 leaves it off on every link, so 5e above holds with 0007
  #     applied; and on hub_05_later, turning it on for Pat's link adds exactly that key to his list and his
  #     assignment's answer, and her homework view's me gains coach: "Pat" (0007 replaces its wrapper too, so her
  #     screen can say who sees her points); nothing else changes: not the AI poll, not anyone's My day.
  got=$(quiet -d hub_05_later -A -t <<'SQL' 2>&1
set hub.now = '2026-11-03 16:40 America/New_York';
create temp table before as
select public.tutor_view_by_token('ab000000000000000000000000000cd1') as l,
       public.tutor_view_by_token('ab000000000000000000000000000cd1', 'a0000000-0000-4000-8000-000000000005') as a,
       public.tutor_view_by_token('ab000000000000000000000000000cd1', 'a0000000-0000-4000-8000-000000000005', 'ai') as ai,
       public.homework_by_token((select p.day_token from public.people p where p.name = 'Taylor')) as h,
       (select jsonb_agg(public.get_person_day(p.day_token) order by p.name) from public.people p) as d,
       public.coach_view_by_token('ab000000000000000000000000000cd1') as c;
update public.tutor_links set coach = true;
select concat_ws(' ',
  b.c is null,
  public.tutor_view_by_token('ab000000000000000000000000000cd1') = b.l || '{"coach": true}',
  public.tutor_view_by_token('ab000000000000000000000000000cd1', 'a0000000-0000-4000-8000-000000000005') = b.a || '{"coach": true}',
  public.tutor_view_by_token('ab000000000000000000000000000cd1', 'a0000000-0000-4000-8000-000000000005', 'ai') = b.ai,
  public.homework_by_token((select p.day_token from public.people p where p.name = 'Taylor')) = jsonb_set(b.h, '{me,coach}', '"Pat"'),
  (select jsonb_agg(public.get_person_day(p.day_token) order by p.name) from public.people p) = b.d,
  public.coach_view_by_token('ab000000000000000000000000000cd1') ->> 'kid')
from before b;
SQL
)
  if [[ $got == "t t t t t t Taylor" ]]; then
    report "PASS  same output: the coach view on for Pat's link adds only coach: true to his view and the coach's name to hers, and changes nothing else"
  else report "FAIL  same output: the coach view on for Pat's link adds only coach: true to his view  (${got:0:300})"; fi
fi

# 5c. Migration 0004 wraps private.calendar_desired (0003's body is now calendar_desired_v3) and
#     replaces calendar_plan. With no meal planned, every event on the wall must come out exactly
#     as before ("same wall"): calendar_fixtures.sql's household (with a writing Family calendar)
#     goes into a database at 0003, a copy of it gets 0004 and later, and both give the same
#     calendar_desired, calendar_plan and calendar_preview for every calendar at three times
#     (Oct 27, and 07:00 and 23:30 on Nov 1, the clock change), column by column with nothing
#     stripped; the first plan is recorded as written in between, so the later plans weigh links
#     too. Then a dinner added to the copy gives exactly one more desired row, of kind 'meal', on
#     the Family calendar.
sql -d postgres -c 'create database hub_03 template hub_v1'
ok=1
for m in supabase/migrations/*.sql; do
  [[ $(basename "$m") < 0004 ]] || continue
  if ! quiet -d hub_03 -f "$m" >"$dir/load.log" 2>&1; then
    report "FAIL  same wall: migration $(basename "$m") applies  ($(tail -n 1 "$dir/load.log"))"; ok=0
  fi
done
quiet -d hub_03 -f tests/db/lib.sql >/dev/null
if ! (cd tests/db && quiet -d hub_03 -f roles.sql -f calendar_fixtures.sql) >"$dir/load.log" 2>&1; then
  report "FAIL  same wall: loading calendar_fixtures.sql  ($(tail -n 1 "$dir/load.log"))"; ok=0
fi
sql -d postgres -c 'create database hub_03_later template hub_03'
for m in supabase/migrations/*.sql; do
  [[ $(basename "$m") < 0004 ]] && continue
  if ! quiet -d hub_03_later -f "$m" >"$dir/load.log" 2>&1; then
    report "FAIL  same wall: migration $(basename "$m") applies to a database with calendars  ($(tail -n 1 "$dir/load.log"))"; ok=0
  fi
done
same_wall() { # one line per row of each function at each time, sorted
  quiet -d "$1" -A -t <<'SQL'
create temp table same_wall (k text, v text);
do $$
declare
  t text;
begin
  foreach t in array array['2026-10-27 09:00 America/New_York', '2026-11-01 07:00 America/New_York',
                           '2026-11-01 23:30 America/New_York'] loop
    perform set_config('hub.now', t, false);
    insert into same_wall
    select t || ' desired ' || d.google_calendar || ' ' || d.base_id, d::text
    from private.calendar_desired(public.today_local() - 1, public.today_local() + 60, 'https://hub.example.com/') d;
    insert into same_wall
    select t || ' plan ' || lpad(p.ordinality::text, 4, '0'), p::text
    from public.calendar_plan('https://hub.example.com/', 1000) with ordinality p;
    perform set_config('request.jwt.claims', '{"role": "authenticated", "email": "alex@example.com"}', false);
    insert into same_wall
    select t || ' preview ' || c.label || ' ' || lpad(v.ordinality::text, 4, '0'), v::text
    from public.calendars c
    cross join lateral public.calendar_preview(c.id) with ordinality v;
    perform set_config('request.jwt.claims', '', false);
    -- Google took everything the first plan offered (as hub-jobs records it).
    if t like '2026-10-27%' then
      perform public.calendar_record((select jsonb_agg(to_jsonb(p) || jsonb_build_object(
                                        'ok', true, 'google_hash', 'g-' || p.event_id, 'google_updated', '2026-10-27T13:00:00Z'))
                                      from public.calendar_plan('https://hub.example.com/', 1000) p));
    end if;
  end loop;
end;
$$;
select k || ' = ' || coalesce(v, 'null') from same_wall order by k;
SQL
}
same_wall hub_03 >"$dir/wall_03.txt" 2>&1
same_wall hub_03_later >"$dir/wall_later.txt" 2>&1
rows=$(grep -c ' = ' "$dir/wall_03.txt")
kinds=$(grep -c -E ' (desired|plan|preview) ' "$dir/wall_03.txt")
if [[ $ok -eq 1 && $rows -gt 100 && $rows -eq $kinds ]] && grep -q ' plan ' "$dir/wall_03.txt" && grep -q ' preview ' "$dir/wall_03.txt" \
   && cmp -s "$dir/wall_03.txt" "$dir/wall_later.txt"; then
  report "PASS  same wall: with no meal, 0004 leaves calendar_desired, calendar_plan and calendar_preview as 0003 made them ($rows results)"
else
  report "FAIL  same wall: with no meal, 0004 leaves calendar_desired, calendar_plan and calendar_preview as 0003 made them  ($rows results; first difference: $(diff "$dir/wall_03.txt" "$dir/wall_later.txt" | head -n 3 | cut -c 1-300 | tr '\n' ' '))"
fi
got=$(quiet -d hub_03_later -A -t <<'SQL' 2>&1
set hub.now = '2026-10-27 09:00 America/New_York';
create temp table before as
  select * from private.calendar_desired(public.today_local() - 1, public.today_local() + 60, 'https://hub.example.com/');
insert into public.meals (day, kind, title, cook_id) values ('2026-10-28', 'cook', 'Tacos', (select id from public.people where name = 'Sam'));
select (select count(*) from private.calendar_desired(public.today_local() - 1, public.today_local() + 60, 'https://hub.example.com/'))
         - (select count(*) from before)
       || ' ' || (select string_agg(c.label || ' ' || d.item_kind || ' ' || d.title, ', ')
                  from private.calendar_desired(public.today_local() - 1, public.today_local() + 60, 'https://hub.example.com/') d
                  join public.calendars c on c.id = d.calendar_id
                  where (d.google_calendar, d.base_id) not in (select b.google_calendar, b.base_id from before b))
       || ' ' || (select count(*) from before b
                  where not exists (select 1 from private.calendar_desired(public.today_local() - 1, public.today_local() + 60,
                                                                           'https://hub.example.com/') d
                                    where d::text = b::text));
SQL
)
if [[ $got == "1 Family meal Dinner: Tacos (Sam) 0" ]]; then
  report "PASS  same wall: a dinner adds exactly one desired row, of kind 'meal', on the Family calendar"
else report "FAIL  same wall: a dinner adds exactly one desired row, of kind 'meal', on the Family calendar  (got ${got:0:300})"; fi

# 7. Each test file gets a fresh copy, with the helpers in schema "test".
quiet -d hub -f tests/db/lib.sql >/dev/null
for f in tests/db/*.test.sql; do
  name=$(basename "$f" .test.sql)
  echo "-- $name"
  sql -d postgres -c "create database \"t_$name\" template hub"
  out=$(cd tests/db && sql -d "t_$name" -f "$(basename "$f")" 2>&1 >/dev/null)
  status=$?
  while IFS= read -r line; do
    case $line in
      *"NOTICE:  PASS  "*|*"NOTICE:  FAIL  "*) report "${line#*NOTICE:  }" ;;
      *ERROR:*) report "FAIL  $name stopped: ${line#psql:}" ;;
      '') ;;
      *) echo "   $line" ;;
    esac
  done <<<"$out"
  [[ $status -ne 0 && $out != *ERROR:* ]] && report "FAIL  $name: psql exited with status $status"
done

echo "== database: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
