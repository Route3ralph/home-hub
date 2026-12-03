-- Missed steps (migration 0042, docs/v1.3-homework.md §42): once an assignment's due date has passed, each of its steps
-- that still has no tick costs homework_kids.pts_step_miss points (3), at most pts_step_miss_max (15) for one
-- assignment, never more than his free points. Counted once (assignments.miss_at), on the hourly school read
-- (private.school_apply) or private.step_misses itself. Nothing for points off, homework off, the values at 0, an
-- assignment marked done or dropped, or anything already due when 0042 ran.
-- The household is fixtures.sql's: Alex (admin), Sam (adult), Taylor (a kid). Everything is made up.
\ir roles.sql
\ir fixtures.sql

:as_owner
select set_config('hub.now', ((date '2026-11-10' + time '07:00') at time zone private.tz())::text, false);
create function pg_temp.run(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ' ' || sqlerrm;
end;
$$;
grant execute on function pg_temp.run(text) to anon, authenticated, service_role;
create function pg_temp.balance() returns int language sql stable security definer as $$
  select coalesce(sum(delta), 0)::int from public.points_ledger where kid_id = test.person('Taylor')
$$;
grant execute on function pg_temp.balance() to anon, authenticated, service_role;
create function pg_temp.misses() returns text language sql stable security definer as $$
  select coalesce(string_agg(l.delta || ' ' || l.note || ' ' || l.who || ' ' || l.day, ' | ' order by l.note), '-')
  from public.points_ledger l where l.kid_id = test.person('Taylor') and l.kind = 'step_miss'
$$;
grant execute on function pg_temp.misses() to anon, authenticated, service_role;

select test.is(hub_schema_version(), 42, 'hub_schema_version is 42');

-- ---------------------------------------------------------------------
-- The values, the mark, the checks and the grants
-- ---------------------------------------------------------------------
:as_admin
select save_homework_kid(test.person('Taylor'), true);
:as_owner
select test.is((select pts_step_miss || ' ' || pts_step_miss_max from homework_kids where kid_id = test.person('Taylor')), '3 15',
               'pts_step_miss is 3 and pts_step_miss_max 15 by default');
select test.is(pg_temp.run($$update homework_kids set pts_step_miss = 21 where kid_id = test.person('Taylor')$$),
               '23514 new row for relation "homework_kids" violates check constraint "homework_kids_pts_step_miss_check"', '... 0 to 20');
select test.is(pg_temp.run($$update homework_kids set pts_step_miss_max = 101 where kid_id = test.person('Taylor')$$),
               '23514 new row for relation "homework_kids" violates check constraint "homework_kids_pts_step_miss_max_check"', '... and 0 to 100');
select test.ok(has_column_privilege('authenticated', 'public.homework_kids', 'pts_step_miss', 'update')
               and has_column_privilege('authenticated', 'public.homework_kids', 'pts_step_miss_max', 'update')
               and not has_column_privilege('anon', 'public.homework_kids', 'pts_step_miss', 'update')
               and not has_column_privilege('authenticated', 'public.assignments', 'miss_at', 'update'),
               'a parent changes the values (column grants; the policy decides who); nobody writes miss_at from the browser');
select test.ok(not has_function_privilege('authenticated', 'private.step_misses(uuid)', 'execute')
               and not has_function_privilege('anon', 'private.step_misses(uuid)', 'execute')
               and not has_function_privilege('authenticated', 'private.school_apply(uuid)', 'execute')
               and not has_function_privilege('anon', 'private.school_apply(uuid)', 'execute'),
               'private.step_misses and school_apply: nobody calls them directly');
select test.is((select string_agg(distinct array_to_string(p.proconfig, ','), ' ') from pg_proc p
                where p.oid in ('private.step_misses(uuid)'::regprocedure, 'private.school_apply(uuid)'::regprocedure)),
               'search_path=""', 'both functions: an empty search_path');
select test.is(pg_temp.run($$insert into points_ledger (kid_id, at, day, kind, delta, note, who) values (test.person('Taylor'), now(), '2026-11-10', 'step_miss', 5, 'x', 'x')$$),
               '23514 new row for relation "points_ledger" violates check constraint "points_ledger_check"', 'a ''step_miss'' row is never positive');

-- ---------------------------------------------------------------------
-- Points off: marked, nothing taken
-- ---------------------------------------------------------------------
insert into points_ledger (kid_id, at, day, kind, delta, note, who)
values (test.person('Taylor'), now(), '2026-11-01', 'given', 100, 'Great week', 'alex@example.com');
insert into assignments (id, kid_id, title, subject, due_date, status) values
  ('c0000000-0000-4000-8000-000000000001', test.person('Taylor'), 'Rock Test', 'Science', '2026-11-09', 'open');
insert into homework_steps (assignment_id, pos, kind, title, minutes, day, source, done_at, done_by) values
  ('c0000000-0000-4000-8000-000000000001', 1, 'step', 'List the topics', 10, '2026-11-06', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000001', 2, 'step', 'Study list', 10, '2026-11-07', 'typed', null, null);
update homework_kids set points_on = false where kid_id = test.person('Taylor');
select test.is(private.step_misses(test.person('Taylor')), 0, 'points off: nothing is taken');
select test.ok((select miss_at is not null from assignments where id = 'c0000000-0000-4000-8000-000000000001'),
               '... but the assignment is marked, so turning points on later never charges it back in time');

-- ---------------------------------------------------------------------
-- Points on: 3 a step, 15 at most, once
-- ---------------------------------------------------------------------
update homework_kids set points_on = true where kid_id = test.person('Taylor');
insert into assignments (id, kid_id, title, subject, due_date, status) values
  ('c0000000-0000-4000-8000-000000000002', test.person('Taylor'), 'Map Quiz', 'History', '2026-11-09', 'open'),
  ('c0000000-0000-4000-8000-000000000003', test.person('Taylor'), 'Unit 5 Test', 'Math', '2026-11-08', 'done'),
  ('c0000000-0000-4000-8000-000000000004', test.person('Taylor'), 'Essay', 'English', '2026-11-09', 'dropped'),
  ('c0000000-0000-4000-8000-000000000005', test.person('Taylor'), 'Lab report', 'Science', '2026-11-10', 'open'),
  ('c0000000-0000-4000-8000-000000000006', test.person('Taylor'), 'Reading log', 'English', '2026-11-09', 'open'),
  ('c0000000-0000-4000-8000-000000000007', test.person('Taylor'), 'Worksheet', 'Math', '2026-11-09', 'open'),
  ('c0000000-0000-4000-8000-000000000011', test.person('Taylor'), 'Unit 6 Test', 'Math', '2026-11-09', 'open');
insert into homework_steps (assignment_id, pos, kind, title, minutes, day, source, done_at, done_by) values
  -- Map Quiz: 2 not ticked, 1 ticked.
  ('c0000000-0000-4000-8000-000000000002', 1, 'step', 'Learn the capitals', 10, '2026-11-07', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000002', 2, 'step', 'Practice map', 10, '2026-11-08', 'typed', now(), 'kid'),
  ('c0000000-0000-4000-8000-000000000002', 4, 'turn_in', 'Take the quiz', 5, '2026-11-09', 'typed', null, null),
  -- Unit 5 Test (marked done, steps not ticked): never.
  ('c0000000-0000-4000-8000-000000000003', 1, 'step', 'Part a', 10, '2026-11-03', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000003', 2, 'step', 'Part b', 10, '2026-11-04', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000003', 3, 'step', 'Part c', 10, '2026-11-05', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000003', 4, 'step', 'Part d', 10, '2026-11-06', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000003', 5, 'step', 'Part e', 10, '2026-11-07', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000003', 6, 'step', 'Part f', 10, '2026-11-08', 'typed', null, null),
  -- Unit 6 Test (open): 6 steps not ticked, capped at 15.
  ('c0000000-0000-4000-8000-000000000011', 1, 'step', 'Part a', 10, '2026-11-03', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000011', 2, 'step', 'Part b', 10, '2026-11-04', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000011', 3, 'step', 'Part c', 10, '2026-11-05', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000011', 4, 'step', 'Part d', 10, '2026-11-06', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000011', 5, 'step', 'Part e', 10, '2026-11-07', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000011', 6, 'step', 'Part f', 10, '2026-11-08', 'typed', null, null),
  -- Essay (dropped) and Lab report (due today): never.
  ('c0000000-0000-4000-8000-000000000004', 1, 'step', 'Draft', 10, '2026-11-08', 'typed', null, null),
  ('c0000000-0000-4000-8000-000000000005', 1, 'step', 'Write up', 10, '2026-11-09', 'typed', null, null),
  -- Reading log: every step ticked. Worksheet: one step left.
  ('c0000000-0000-4000-8000-000000000006', 1, 'step', 'Read', 10, '2026-11-08', 'typed', now(), 'kid'),
  ('c0000000-0000-4000-8000-000000000007', 1, 'step', 'Do it', 10, '2026-11-08', 'typed', null, null);
select test.is(private.step_misses(test.person('Taylor')), 6 + 15 + 3, 'it takes 3 a step left unticked, 15 at most an assignment: 6 + 15 + 3');
select test.is(pg_temp.misses(),
               '-6 Not ticked by the due date: Map Quiz (2 steps) Home Hub 2026-11-10'
               || ' | -15 Not ticked by the due date: Unit 6 Test (6 steps) Home Hub 2026-11-10'
               || ' | -3 Not ticked by the due date: Worksheet (1 step) Home Hub 2026-11-10',
               '... one line each, by Home Hub, today: the steps with no tick (a turn-in counts); not the one marked done, the dropped one, the one due today, the one all ticked or the one marked while points were off');
select test.ok((select bool_and(l.assignment_id is not null) from points_ledger l where l.kind = 'step_miss'), '... each line carries its assignment');
select test.is(pg_temp.balance(), 100 - 24, '... 76 left');
select test.is(private.step_misses(test.person('Taylor')), 0, 'counted once: run again, nothing more');
update homework_steps set done_at = null, done_by = null where assignment_id = 'c0000000-0000-4000-8000-000000000006';
select test.is(private.step_misses(test.person('Taylor')), 0, '... even when a tick is taken back after the due date');

-- ---------------------------------------------------------------------
-- The next morning, on the hourly read; never below his free points
-- ---------------------------------------------------------------------
select set_config('hub.now', ((date '2026-11-11' + time '07:00') at time zone private.tz())::text, false);
insert into rewards (id, kid_id, title, cost) values ('d0000000-0000-4000-8000-000000000001', test.person('Taylor'), 'Movie night', 75);
insert into reward_asks (kid_id, reward_id, title, cost, status, asked_at)
values (test.person('Taylor'), 'd0000000-0000-4000-8000-000000000001', 'Movie night', 75, 'waiting', now());
insert into school_feeds (id, kid_id, kind, host, url_end) values
  ('f0000000-0000-4000-8000-000000000001', test.person('Taylor'), 'assignments', 'school.example', 'a1b2');
select private.school_apply('f0000000-0000-4000-8000-000000000001');
select test.is((select delta || ' ' || note from points_ledger where kind = 'step_miss' and assignment_id = 'c0000000-0000-4000-8000-000000000005'),
               '-1 Not ticked by the due date: Lab report (1 step)',
               'the hourly read charges the assignment due yesterday, at most his free points (76 less the 75 his ask holds: 1, not 3)');
select test.is(pg_temp.balance(), 75, '... his balance never goes below what his waiting ask holds');
insert into assignments (id, kid_id, title, subject, due_date, status) values
  ('c0000000-0000-4000-8000-000000000008', test.person('Taylor'), 'Poem', 'English', '2026-11-10', 'open');
insert into homework_steps (assignment_id, pos, kind, title, minutes, day, source) values
  ('c0000000-0000-4000-8000-000000000008', 1, 'step', 'Write it', 10, '2026-11-09', 'typed');
select test.is(private.step_misses(test.person('Taylor')), 0, 'no free points: nothing taken');
select test.ok((select miss_at is not null from assignments where id = 'c0000000-0000-4000-8000-000000000008'), '... and it is marked counted all the same');

-- ---------------------------------------------------------------------
-- The values at 0, and homework off
-- ---------------------------------------------------------------------
delete from reward_asks where kid_id = test.person('Taylor');
select set_config('hub.now', ((date '2026-11-12' + time '07:00') at time zone private.tz())::text, false);
update homework_kids set pts_step_miss = 0 where kid_id = test.person('Taylor');
insert into assignments (id, kid_id, title, subject, due_date, status) values
  ('c0000000-0000-4000-8000-000000000009', test.person('Taylor'), 'Quiz 9', 'Math', '2026-11-11', 'open');
insert into homework_steps (assignment_id, pos, kind, title, minutes, day, source) values
  ('c0000000-0000-4000-8000-000000000009', 1, 'step', 'Review', 10, '2026-11-10', 'typed');
select test.is(private.step_misses(test.person('Taylor')), 0, 'points off for each step set to 0: nothing taken');
update homework_kids set pts_step_miss = 3, active = false where kid_id = test.person('Taylor');
insert into assignments (id, kid_id, title, subject, due_date, status) values
  ('c0000000-0000-4000-8000-000000000010', test.person('Taylor'), 'Quiz 10', 'Math', '2026-11-11', 'open');
insert into homework_steps (assignment_id, pos, kind, title, minutes, day, source) values
  ('c0000000-0000-4000-8000-000000000010', 1, 'step', 'Review', 10, '2026-11-10', 'typed');
select test.is(private.step_misses(test.person('Taylor')), 0, 'homework off: nothing taken');
select test.is(private.step_misses(test.person('Alex')), 0, 'someone without homework: 0');

-- ---------------------------------------------------------------------
-- His My day shows the line
-- ---------------------------------------------------------------------
update homework_kids set active = true where kid_id = test.person('Taylor');
:as_anon
select test.ok((select bool_or(x ->> 'kind' = 'step_miss' and (x ->> 'delta')::int = -3)
                from jsonb_array_elements(homework_by_token(test.token('Taylor')) -> 'recent') x),
               'his My day''s recent points include the step_miss lines');
