// Browser tests for the Homework page (assets/modules/homework.js; docs/v1.3-homework.md §9.1, §9.2,
// §4, §5, §8, §14), without the AI parts (PR B): the heading and the kid line; the first visit
// (homework on for a kid, his homework time prefilled Mon–Thu 4:30–5:15, three rewards in three
// sizes); To approve (his ask with his balance and this week's sources: Yes, Not now with a word; a
// suggestion priced); To check (Looks done with a note and its Undo, Not yet needing a note); To talk
// about; Questions and notes (Answer; the answers and coach's notes of the last 7 days with who gave
// them, qa_log too); Assignments and lessons (+ Assignment and + Lesson with the Live Text hint, "added
// by Jordan", Quick, No plan yet, the bars, Done (30 days)); an assignment (its fields, the teacher's
// text with its lines, a starter plan placed by the database with every step's "done looks like" and
// no step longer than his first length, the editor: edit, milestone on and off, move, delete, Place
// again, Doesn't fit; Give Jordan this plan; a stale save reloads; a moved due date places the steps
// after it again; Mark done, Drop); This week (the strip with busy titles, focused minutes, pace, his
// blocks); Points and rewards (Give points, Void, a reward added); the switches (homework on, points
// and their values with both caps, homework time, Pat's link: Copy · WhatsApp · Text · New link · Off
// · Extend; Erase asks for ERASE); Sam sees everything with no buttons; a hostile title and text drawn
// as text; nothing about the AI on an assignment while it is off (the AI parts, PR B, are homework-ai.test.js's);
// phones and desktops, light and dark. Also: a ledger past the API's 1,000
// rows read page by page; Not now's word at most 120; a Yes on an ask answered elsewhere says so; a
// moved due date placed again from the plan as it is now (Jordan's changes kept, a change during the
// save refused once and read again, a step ticked early sent without a day); a focus read never wipes
// what is being typed in the rewards, link and points-values forms, nor the homework time's day chips.
// From 0006 (schema 6; docs/v1.3-homework.md §11, §12), the School links row of the switches: the three feeds
// (Assignments, Schedule, Games/Practices) with their status (last read, items, the last error in words), Add link,
// Replace and Remove, the plain how-to-copy steps; the link checked before it is sent (webcal:// sent as https://),
// a refusal said in the form; the link never shown back, kept in the page, stored or logged; "from school" on an
// assignment; no row and no request on schema 5 or for Sam; a failed status read; a phone.
// From 0007 (schema 7; docs/v1.3-homework.md §20.5), on each tutor link the coach view's switch (off by default, with
// what it shows in plain words; set_tutor_coach) and the coach's notes for the parents (coach_notes, read only on 7 and
// only by the parents; Done with coach_note_done, the done ones of the last 30 days folded); none of it on schema 6 or
// for Sam; a phone.
// The timelines (no migration; docs/v1.3-homework.md §21): "Next 3 weeks" between Assignments and lessons and This week
// (plan.js overview: a row per open assignment by due date, each a link to its page, its bar from the first step day or
// today to the due date with the done share, milestones as diamonds, the due date a flag, overdue ones late, one due past
// the 3 weeks an arrow; nothing when nothing is open), and on an assignment its chart above the plan editor (plan.js chart:
// a row per phase, each step on its day with its minutes, done ones filled, earlier ones not done behind, today's line,
// days without homework time shaded; none for a plan on one day or no plan; drawn again after a save); Sam sees both; a
// hostile title as text; 390px and 1280px, light and dark, with no sideways page scroll (screenshots to TIMELINE_SHOTS).
//
// mock.js has the tables and the signed-in functions (withHomework, homeworkRpc) with the migration's
// rules and shapes. The other v2 pages are small stubs. The household's clock is Thu Nov 5 2026,
// 3:10pm in New York; the device's is elsewhere (Jan 15, in Los Angeles), so anything using the
// device's date shows the wrong day. "Pat Lee" is also the made-up electrician in makeDb(): the tutor
// is only ever looked for inside the tutor link's row and the lines that name the link.
// Run alone with: node tests/e2e/homework.test.js
const { chromium } = require('playwright');
const { createHash } = require('crypto');
const { makeDb, install, signIn, SUPA, withHomework, homeworkRpc, foodRpc, hwKidRow, tutorLinkRow, assignmentRow, stepRow, sessionRow,
  rewardRow, askRow, ledgerRow, withSchool, withSchoolCheck, withSchoolAssigned, withSchoolAuto, schoolRpc, schoolFeedRow, schoolItemRow, schoolUrlOf, withCoach, coachRpc, coachNoteRow, withCoachRewards } = require('./mock');
const { serve } = require('./server');

let BASE = '';
const SHOTS = __dirname + '/shots/';
const results = [];
const check = (name, ok, detail) => results.push(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  (${String(detail).slice(0, 300)})` : ''}`);
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': 'GET,POST,PATCH,DELETE,OPTIONS', 'access-control-expose-headers': '*' };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

// ---- Fixtures (fictional people, 555-01xx numbers, example.com)
const T = '2026-10-24T16:00:00.000000+00:00';
const TODAY = '2026-11-05';   // a Thursday; the household's clock says 3:10pm in New York
const DEVICE = new Date('2026-01-15T05:00:00Z');
const ID = {
  alex: 'f00d0000-0000-4000-8000-000000000011', sam: 'f00d0000-0000-4000-8000-000000000012',
  jordan: 'f00d0000-0000-4000-8000-000000000013', taylor: 'f00d0000-0000-4000-8000-000000000014',
  morgan: 'f00d0000-0000-4000-8000-000000000015',
};
const token = (id) => createHash('md5').update(id).digest('hex');
const person = (id, name, role, color, sort, extra) => Object.assign({
  id, name, role, email: null, email_verified_at: null, phone: null, color, language: 'en',
  day_token: token(id), digest_enabled: false, digest_time: null, digest_day: 'today', digest_scope: 'mine',
  sort_order: sort, active: true, created_at: T, updated_at: T,
}, extra);
const addDays = (iso, n) => new Date(Date.parse(`${iso}T00:00:00Z`) + n * 86400000).toISOString().slice(0, 10);
// An instant on a household day ('HH:MM' in New York: daylight time until Nov 1, standard after), as Postgres writes it.
const at = (day, hm) => {
  const [h, m] = hm.split(':').map(Number);
  const d = new Date(Date.UTC(+day.slice(0, 4), +day.slice(5, 7) - 1, +day.slice(8), h + (day >= '2026-11-01' ? 5 : 4), m));
  return `${d.toISOString().slice(0, 19)}.123456+00:00`;
};
const PAT = 'Pat Lee, tutor (tutor link)';
const KID = 'Jordan Example (My day)';

function baseDb() {
  const db = makeDb();
  db.people = [
    person(ID.alex, 'Alex Example', 'parent', '#2563eb', 1, { email: 'alex@example.com', email_verified_at: T }),
    person(ID.morgan, 'Morgan Example', 'parent', '#9333ea', 2),
    person(ID.sam, 'Sam Example', 'adult', '#db2777', 3, { email: 'sam@example.com' }),
    person(ID.jordan, 'Jordan Example', 'kid', '#16a34a', 4),
    person(ID.taylor, 'Taylor Example', 'helper', '#ca8a04', 5, { phone: '(201) 555-0104', language: 'es' }),
  ];
  db.household = [{ id: true, tz: 'America/New_York', digest_time: '06:30:00', days_off: [], pets_owner_id: null, house_owner_id: null, updated_at: T, updated_by: null }];
  db.clock = { local_date: TODAY, local_time: '15:10:00', tz: 'America/New_York' };
  return withHomework(db);
}
const ev = (o) => Object.assign({
  id: crypto.randomUUID(), title: '', notes: null, location: null, start_date: '2026-10-05', end_date: null, start_time: null, end_time: null, ends_next_day: false,
  responsible_id: null, participant_ids: [], contractor_id: null, private: false, repeat: 'weekly', repeat_every: 1, repeat_weekdays: [],
  repeat_until: null, skip_days_off: true, created_by: 'alex@example.com', updated_by: 'alex@example.com', created_at: T, updated_at: T,
}, o);

// Jordan with homework on, his homework time (Mon–Thu 4:30–5:15, Sun 5:00–5:45), piano on Tuesdays at
// 5:00 (busy), Pat's link, four assignments and a lesson in every state, rewards and a suggestion, his
// ask, a week of points (balance 118: this week +31 focus and on time, +20 milestones checked by Pat)
// and his blocks (pace 1.2 over the five done steps that had blocks once the outline is sent back).
function fullDb() {
  const db = baseDb();
  db.homework_kids.push(hwKidRow({ kid_id: ID.jordan, updated_at: T }));
  const hw1 = ev({ title: 'Homework', start_time: '16:30:00', end_time: '17:15:00', responsible_id: ID.jordan, repeat_weekdays: [1, 2, 3, 4] });
  const hw2 = ev({ title: 'Homework', start_date: '2026-10-04', start_time: '17:00:00', end_time: '17:45:00', responsible_id: ID.jordan, repeat_weekdays: [7] });
  const piano = ev({ title: 'Piano', start_date: '2026-10-06', start_time: '17:00:00', end_time: '17:45:00', responsible_id: ID.jordan, repeat_weekdays: [2] });
  db.events.push(hw1, hw2, piano);
  db.homework_times.push({ event_id: hw1.id, kid_id: ID.jordan }, { event_id: hw2.id, kid_id: ID.jordan });
  db.tutor_links.push(tutorLinkRow({ id: 'a1110000-0000-4000-8000-000000000001', kid_id: ID.jordan, token: 'ab'.repeat(16), expires_on: '2027-04-30',
    last_used_at: at('2026-11-01', '16:05') }));
  const A = (o) => { const a = assignmentRow(Object.assign({ kid_id: ID.jordan, created_by: 'alex@example.com' }, o)); db.assignments.push(a); return a; };
  const S = (a, pos, o) => { const s = stepRow(Object.assign({ assignment_id: a.id, pos, source: 'template' }, o)); db.homework_steps.push(s); return s; };
  const sci = A({ id: 'a5c10000-0000-4000-8000-000000000001', title: 'Science project: river poster', subject: 'Science', due_date: '2026-11-13',
    details: 'Make a poster about a river.\nShow its source, its mouth and one animal that lives in it.\n\nInclude 2 sources.',
    stretch: 'Which part of the river would you most like to show in detail?', given_at: at('2026-11-01', '18:00'), given_by: PAT, plan_rev: 7, added_by: 'tutor' });
  const s1 = S(sci, 1, { kind: 'start', title: 'Copy the requirements into your notes', done_looks_like: 'the requirements in your notes', minutes: 10, day: '2026-11-02', done_at: at('2026-11-02', '16:42'), done_by: KID });
  const s2 = S(sci, 2, { title: 'Find 2 sources and save their links', done_looks_like: '2 links in your notes', minutes: 20, day: '2026-11-03', done_at: at('2026-11-03', '16:58'), done_by: KID });
  const s3 = S(sci, 3, { kind: 'milestone', title: 'Outline with 3 main points', done_looks_like: 'an outline you can show', minutes: 20, day: '2026-11-04', done_at: at('2026-11-04', '16:52'), done_by: KID });
  S(sci, 4, { kind: 'milestone', title: 'Full draft', done_looks_like: 'a whole draft', minutes: 20, day: '2026-11-02' });
  S(sci, 5, { title: 'Draft the first half', done_looks_like: 'the first half written', minutes: 20, day: TODAY, question: 'Does the poster need a title?', question_at: at('2026-11-04', '18:10') });
  S(sci, 6, { title: 'Draft the second half', done_looks_like: 'the second half written', minutes: 20, day: '2026-11-09' });
  S(sci, 7, { kind: 'check', title: 'Check it against the instructions', done_looks_like: 'each requirement ticked off', minutes: 20, day: '2026-11-10' });
  S(sci, 8, { kind: 'turn_in', title: 'Turn it in', done_looks_like: 'handed in', minutes: 5, day: '2026-11-13' });
  const math = A({ id: 'a5c10000-0000-4000-8000-000000000002', title: 'Worksheet 5.1', subject: 'Math', due_date: '2026-11-06', added_by: 'kid', created_by: KID,
    given_at: at('2026-11-04', '16:20'), given_by: KID, plan_rev: 1 });
  S(math, 1, { title: 'Worksheet 5.1', minutes: 15, day: TODAY, source: 'typed' });
  A({ id: 'a5c10000-0000-4000-8000-000000000003', kind: 'lesson', title: 'Fractions practice', subject: 'Math', due_date: '2026-11-09' });
  const hist = A({ id: 'a5c10000-0000-4000-8000-000000000004', title: 'History timeline', subject: 'History', due_date: '2026-11-11',
    given_at: at('2026-10-30', '17:00'), given_by: 'alex@example.com', plan_rev: 4 });
  S(hist, 1, { kind: 'milestone', title: 'Timeline sketch', minutes: 20, day: '2026-11-03', done_at: at('2026-11-03', '16:40'), done_by: KID,
    checked_at: at('2026-11-03', '18:00'), checked_by: PAT, coach_note: 'Clear sketch. The dates are easy to follow.', coach_note_by: 'tutor', coach_note_at: at('2026-11-03', '18:00') });
  S(hist, 2, { title: 'Read chapter 2', minutes: 20, day: '2026-11-10', question: 'Which pages?', question_at: at('2026-11-02', '17:00'), answer: 'Pages 40 to 52.',
    answer_by: PAT, answer_at: at('2026-11-02', '18:10'),
    qa_log: [{ question: 'Is it due Friday?', asked_at: at('2026-10-30', '16:00'), answer: 'No, next Wednesday.', answered_at: at('2026-10-30', '19:00'), answered_by: 'alex@example.com', by: 'family' }] });
  S(hist, 3, { title: 'Write the captions', minutes: 20, day: '2026-11-10', question: 'Short or long captions?', question_at: at('2026-10-24', '17:00'), answer: 'Short ones.',
    answer_by: PAT, answer_at: at('2026-10-25', '18:00') });   // answered 11 days ago: not under Questions and notes
  S(hist, 4, { kind: 'turn_in', title: 'Turn it in', minutes: 5, day: '2026-11-11' });
  const spell = A({ id: 'a5c10000-0000-4000-8000-000000000005', title: 'Spelling list', subject: 'English', due_date: '2026-10-29', status: 'done', done_at: at('2026-10-28', '17:30'),
    given_at: at('2026-10-25', '17:00'), given_by: 'alex@example.com', plan_rev: 3 });
  const w1 = S(spell, 1, { title: 'Learn words 1 to 10', minutes: 20, day: '2026-10-26', done_at: at('2026-10-27', '17:00'), done_by: KID });
  const w2 = S(spell, 2, { title: 'Learn words 11 to 20', minutes: 20, day: '2026-10-28', done_at: at('2026-10-28', '17:30'), done_by: KID });
  const w3 = S(spell, 3, { title: 'Practice the spelling test', minutes: 20, day: '2026-10-28', done_at: at('2026-10-28', '17:50'), done_by: KID });
  A({ title: 'Book report', subject: 'English', due_date: '2026-09-25', status: 'done', done_at: at('2026-09-24', '17:00') });   // over 30 days: not shown
  // Rewards: three sizes and a bigger one, and his suggestion.
  const R = (o) => { const r = rewardRow(Object.assign({ kid_id: ID.jordan }, o)); db.rewards.push(r); return r; };
  R({ title: '15 minutes of extra game time', cost: 15, sort_order: 1 });
  R({ title: 'Choose Friday\'s dinner', cost: 60, sort_order: 2 });
  const movie = R({ title: 'Pick the movie', cost: 100, sort_order: 3 });
  R({ title: 'A new book', cost: 150, sort_order: 4 });
  R({ id: 'eeee0000-0000-4000-8000-000000000001', title: 'Skip one chore', cost: null, active: false, suggested: true, sort_order: 5 });
  db.reward_asks.push(askRow({ id: 'a5c00000-0000-4000-8000-000000000001', kid_id: ID.jordan, reward_id: movie.id, title: 'Pick the movie', cost: 100, asked_at: at('2026-11-04', '19:00') }));
  // Points: 67 before this week; this week +31 focus and on time, +20 for Timeline sketch (Pat).
  const L = (day, kind, delta, o) => db.points_ledger.push(ledgerRow(Object.assign({ kid_id: ID.jordan, at: at(day, '17:00'), day, kind, delta }, o)));
  L('2026-10-20', 'given', 60, { id: 'eeee0000-0000-4000-8000-000000000010', note: 'Starting points', who: 'alex@example.com' });
  L('2026-10-27', 'focus', 4, { note: 'Learn words 1 to 10' });
  L('2026-10-28', 'focus', 3, { note: 'Learn words 11 to 20' });
  L('2026-11-02', 'focus', 2, { note: 'Copy the requirements into your notes' });
  L('2026-11-02', 'on_time', 5);
  L('2026-11-02', 'focus', 4, { note: 'Find 2 sources and save their links' });
  L('2026-11-03', 'focus', 4, { note: 'Find 2 sources and save their links' });
  L('2026-11-03', 'on_time', 5);
  L('2026-11-03', 'milestone', 20, { note: 'Timeline sketch', who: PAT });
  L('2026-11-04', 'focus', 4, { id: 'eeee0000-0000-4000-8000-000000000011', note: 'Outline with 3 main points' });
  L('2026-11-04', 'on_time', 5);
  L(TODAY, 'focus', 2, { at: at(TODAY, '15:05'), note: 'Worksheet 5.1' });
  // Blocks: this week 10 + 20 + 20 + 20 + 9 minutes; last week 20 + 10 + 24 + 20.
  const B = (day, hm, minutes, o) => db.focus_sessions.push(sessionRow(Object.assign({ kid_id: ID.jordan, minutes, started_at: at(day, hm), ended_at: at(day, hm),
    result: 'done', seen_minutes: minutes }, o)));
  B('2026-10-26', '16:30', 20, { assignment_id: spell.id, step_id: w1.id, result: 'more' });
  B('2026-10-27', '16:30', 10, { assignment_id: spell.id, step_id: w1.id });
  B('2026-10-28', '16:30', 25, { assignment_id: spell.id, step_id: w2.id, seen_minutes: 24 });
  B('2026-10-28', '17:00', 20, { assignment_id: spell.id, step_id: w3.id });
  B('2026-11-02', '16:31', 10, { assignment_id: sci.id, step_id: s1.id, on_time: true });
  B('2026-11-02', '16:45', 20, { assignment_id: sci.id, step_id: s2.id, result: 'more', note: 'found 2 sources' });
  B('2026-11-03', '16:35', 20, { assignment_id: sci.id, step_id: s2.id, with_whom: 'tutor' });
  B('2026-11-04', '16:32', 20, { assignment_id: sci.id, step_id: s3.id });
  B(TODAY, '15:00', 10, { assignment_id: math.id, result: 'stopped', seen_minutes: 9 });
  return db;
}

// ---- Stub pages: the same register() contract as the real ones (the Calendar's records openEventForm)
const STUBS = {
  today: { nav: { label: 'Today', order: 10, href: '#/', primary: true }, root: true },
  calendar: { nav: { label: 'Calendar', order: 20, primary: true }, provides: 'openEventForm' },
  tasks: { nav: { label: 'Tasks', order: 30, primary: true }, provides: 'openTaskForm' },
  food: { nav: { label: 'Food', order: 35, primary: true }, min: 4 },
  directory: { nav: { label: 'Directory', order: 50 } },
  people: { nav: { label: 'Family', order: 60 } },
  settings: { nav: { label: 'Settings', order: 70 } },
};
const stubModule = (name, s) => `;(function () {
  var provides = {};
  ${s.provides ? `provides[${JSON.stringify(s.provides)}] = function (defaults) {
    (window.__added = window.__added || []).push({ page: ${JSON.stringify(name)}, defaults: defaults });
  };` : ''}
  HomeHub.register({
    name: ${JSON.stringify(name)}, schema: { min: ${s.min || 2}, max: 99 }, nav: ${JSON.stringify(s.nav)},
    match: function (parts) { return parts[0] === ${JSON.stringify(name)}${s.root ? ' || !parts.length' : ''} ? {} : null; },
    render: function (main) { main.innerHTML = '<h1 id="stub">${s.nav.label}</h1>'; },
    provides: provides,
  });
})();`;

const RPC = Object.assign({
  hub_schema_version: () => 5,
  clock: (db) => Object.assign({}, db.clock),
  mark_signed_in: () => null,
}, foodRpc, homeworkRpc);

const emailOf = (req) => {
  const tok = (req.headers()['authorization'] || '').replace(/^Bearer\s+/i, '');
  try { return JSON.parse(Buffer.from(tok.split('.')[1], 'base64url').toString()).email || null; } catch (e) { return null; }
};

(async () => {
  require('fs').mkdirSync(SHOTS, { recursive: true });
  const server = await serve();
  BASE = server.base;
  const browser = await chromium.launch();
  const errors = [];
  const phone = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true };

  // A signed-in page on #/homework (or opts.path).
  async function open(opts = {}) {
    const db = opts.db || fullDb();
    const context = await browser.newContext(Object.assign({ viewport: { width: 1280, height: 900 }, timezoneId: 'America/Los_Angeles' }, opts.ctx));
    await context.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: BASE });
    await signIn(context, opts.email || 'alex@example.com');
    const page = await context.newPage();
    await page.clock.install({ time: DEVICE });
    page.on('pageerror', (e) => errors.push(`${opts.label}: ${e.message}`));
    page.on('console', (m) => {
      if (m.type() !== 'error') return;
      if (opts.allowConsole && opts.allowConsole.test(m.text())) return;
      errors.push(`${opts.label} console: ${m.text()}`);
    });
    page.on('dialog', (d) => {
      (db.dialogs = db.dialogs || []).push(d.message());
      if (db.confirm === false) return d.dismiss();
      return d.type() === 'prompt' ? d.accept(db.promptText == null ? '' : db.promptText) : d.accept();
    });
    const log = [];
    await install(page, db, log, { rpc: opts.rpc || RPC });
    await page.route(`${SUPA}/rest/v1/rpc/whoami`, (route) => {
      const req = route.request();
      if (req.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: CORS });
      const m = db.members.find((x) => x.email === emailOf(req));
      const p = m && db.people.find((x) => x.email === m.email);
      const body = m ? Object.assign({}, m, { person: p ? { id: p.id, name: p.name, role: p.role, language: p.language, color: p.color } : null }) : null;
      return route.fulfill({ status: 200, headers: { ...CORS, 'content-type': 'application/json' }, body: JSON.stringify(body) });
    });
    // Writes to the homework tables, then the mock answers.
    db.writes = [];
    await page.route((url) => url.host === 'test.supabase.co' && /^\/rest\/v1\/(homework_kids|homework_times|assignments|rewards|tutor_links|homework_steps)$/.test(url.pathname), (route) => {
      const req = route.request();
      if (['PATCH', 'POST', 'DELETE'].includes(req.method())) {
        const url = new URL(req.url());
        db.writes.push({ table: url.pathname.split('/').pop(), method: req.method(), query: decodeURIComponent(url.search), body: JSON.parse(req.postData() || 'null') });
      }
      return route.fallback();
    });
    for (const [name, s] of Object.entries(STUBS)) {
      await page.route(`**/assets/modules/${name}.js*`, (route) => route.fulfill({ contentType: 'application/javascript', body: stubModule(name, s) }));
    }
    await page.goto(BASE + (opts.path || '/#/homework'));
    await until(page, () => !!document.querySelector('.hw-head, .hw-a'), 6000);
    await until(page, () => !document.querySelector('#main .loading'), 4000);
    await sleep(opts.wait || 200);
    return { page, db, log, context };
  }

  // Wait (in real time, from Node, so a paused page clock doesn't matter) until fn() is true in the page.
  async function until(page, fn, ms = 4000, arg) {
    const end = Date.now() + ms;
    for (;;) {
      if (await page.evaluate(fn, arg).catch(() => false)) return true;
      if (Date.now() > end) return false;
      await sleep(40);
    }
  }
  const text = (page, sel) => page.$eval(sel, (e) => e.innerText.trim()).catch(() => '');
  const texts = (page, sel) => page.$$eval(sel, (es) => es.map((e) => e.innerText.replace(/\s+/g, ' ').trim()));
  const tc = (page, sel) => page.$eval(sel, (e) => e.textContent.replace(/\s+/g, ' ').trim()).catch(() => '');
  const toasts = (page) => page.$$eval('.toasts .toast', (es) => es.map((e) => e.textContent.replace(/\s+/g, ' ').trim()));
  const lastToast = async (page) => (await toasts(page)).slice(-1)[0] || '';
  const calls = (db, name) => (db.rpcCalls || []).filter((c) => c.name === name);
  const lastCall = (db, name) => calls(db, name).slice(-1)[0] || {};
  const writes = (db, table, method) => (db.writes || []).filter((w) => w.table === table && (!method || w.method === method));
  const noSideScroll = (page) => page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth);
  const secs = (page) => page.$$eval('#main section.hw-sec', (ss) => ss.map((s) => s.dataset.sec));
  const go = async (page, hash) => { await page.evaluate((h) => { location.hash = h; }, hash); await until(page, () => !document.querySelector('#main .loading')); await sleep(250); };
  const settle = (page) => until(page, () => !document.querySelector('#main [aria-busy="true"]')).then(() => sleep(250));
  const dialogOpen = (page) => page.evaluate(() => document.getElementById('formDialog').open);
  const ED = '[data-ref="editor"]';
  const SCI = 'a5c10000-0000-4000-8000-000000000001';

  // =====================================================================
  // 1. The first visit: homework on, homework time, three rewards
  // =====================================================================
  let { page, db, log } = await open({ label: 'first', db: baseDb() });
  check('heading: "Homework", with "Plans, focus sessions and points"', (await text(page, '#main h1')) === 'Homework' && (await text(page, '.hw-head .meta')) === 'Plans, focus sessions and points');
  check('the Homework tab is current (a tab between Food and Projects on a desktop)', (await page.getAttribute('.tabs a[data-tab="homework"]', 'aria-current')) === 'page'
    && same(await page.$$eval('.tabs a', (as) => as.map((a) => a.textContent)), ['Today', 'Calendar', 'Tasks', 'Food', 'Homework', 'Projects', 'Directory', 'Family', 'Settings']),
    JSON.stringify(await page.$$eval('.tabs a', (as) => as.map((a) => a.textContent))));
  check('nobody has homework yet: one button per kid on the list (not Taylor, a helper)', same(await texts(page, '.hw-setup [data-act="turn-on"]'), ['Turn on homework for Jordan']), JSON.stringify(await texts(page, '.hw-setup button')));
  check('first visit: no sections yet, and no week read', !(await secs(page)).length && !calls(db, 'homework_week').length, JSON.stringify(await secs(page)));
  await page.click('[data-act="turn-on"]');
  await settle(page);
  check('Turn on: save_homework_kid with Jordan and on', same(lastCall(db, 'save_homework_kid').body, { p_kid: ID.jordan, p_active: true }) && db.homework_kids.length === 1);
  const timeForm = await page.$eval('.hw-setup form[data-form="time"]', (f) => ({ days: [...f.querySelectorAll('[data-wd]')].map((b) => [b.textContent, b.getAttribute('aria-pressed')]),
    from: f.elements.from.value, to: f.elements.to.value })).catch(() => null);
  check('then his homework time, prefilled Mon–Thu 4:30–5:15', !!timeForm && same(timeForm.days.map((d) => d[1] === 'true'), [true, true, true, true, false, false, false])
    && same(timeForm.days.map((d) => d[0]), ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) && timeForm.from === '16:30' && timeForm.to === '17:15', JSON.stringify(timeForm));
  // A window focus (back from checking the school's timetable) after only the day chips were tapped: no
  // read, the chips stay as tapped (a chip tap is no input event, so it marks the form as being typed in).
  const chipReads = log.length;
  await page.click('.hw-setup form[data-form="time"] [data-wd="1"]');
  await page.click('.hw-setup form[data-form="time"] [data-wd="5"]');
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await sleep(400);
  const chipsNow = await page.$$eval('.hw-setup form[data-form="time"] [data-wd]', (bs) => bs.map((b) => b.getAttribute('aria-pressed') === 'true')).catch(() => []);
  check('a window focus after the day chips are tapped: no read, the chips stay (Tue–Fri)', same(chipsNow, [false, true, true, true, true, false, false])
    && !log.slice(chipReads).some((l) => /^GET \/rest\/v1\/homework_kids/.test(l)), JSON.stringify([chipsNow, log.slice(chipReads)]));
  for (let d = 1; d <= 7; d++) {   // back to Mon–Thu, from whatever the chips show
    const sel = `.hw-setup form[data-form="time"] [data-wd="${d}"]`;
    if (((await page.getAttribute(sel, 'aria-pressed')) === 'true') !== (d <= 4)) await page.click(sel);
  }
  await page.click('.hw-setup form[data-form="time"] [data-wd="4"]');
  await page.click('.hw-setup form[data-form="time"] [data-wd="4"]');
  await page.click('.hw-setup form[data-form="time"] button[type="submit"]');
  await settle(page);
  check('Add: add_homework_time with ISO weekdays 1–4 (Monday is 1), 16:30 and 17:15', same(lastCall(db, 'add_homework_time').body, { p_kid: ID.jordan, p_weekdays: [1, 2, 3, 4], p_start: '16:30', p_end: '17:15' })
    && db.events.length === 1 && db.homework_times.length === 1, JSON.stringify(lastCall(db, 'add_homework_time').body));
  const rw = await page.$$eval('.hw-setup form[data-form="rewards"] .hw-rw', (rs) => rs.map((r) => [r.querySelector('[name="title"]').placeholder, r.querySelector('[name="cost"]').value])).catch(() => []);
  // The owner changed the sizes: an instant one he gets after one block (about 15), one a week (about 200), a bigger one (about 500).
  const rwInstant = await page.$$eval('.hw-setup form[data-form="rewards"] .hw-rw [name="instant"]', (is) => is.map((i) => i.checked)).catch(() => []);
  check('then "Add 3 rewards" in three sizes (about 15, instant; 200; 500)', same(rw.map((r) => r[1]), ['15', '200', '500']) && rw.every((r) => r[0].length > 3)
    && same(rwInstant, [true, false, false]), JSON.stringify([rw, rwInstant]));
  const titles = ['15 minutes of extra game time', 'Choose Friday\'s dinner', 'A new book'];
  for (let i = 0; i < 3; i++) await page.fill(`.hw-setup form[data-form="rewards"] .hw-rw:nth-child(${i + 1}) [name="title"]`, titles[i]);
  // A window focus (back from asking Jordan what he'd like) while they are being typed: no read, nothing lost.
  const typedReads = log.length;
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await sleep(400);
  const kept = await page.$$eval('.hw-setup form[data-form="rewards"] [name="title"]', (is) => is.map((i) => i.value)).catch(() => []);
  check('a window focus while the rewards are typed: no read, the titles stay', same(kept, titles) && !log.slice(typedReads).some((l) => /^GET \/rest\/v1\/homework_kids/.test(l)),
    JSON.stringify([kept, log.slice(typedReads)]));
  await page.click('.hw-setup form[data-form="rewards"] button[type="submit"]');
  await settle(page);
  const rpost = writes(db, 'rewards', 'POST')[0] || {};
  check('Add rewards: one insert of three, his, priced, on, the first instant, in order',
    same(rpost.body, titles.map((title, i) => ({ kid_id: ID.jordan, title, cost: [15, 200, 500][i], active: true, instant: i === 0, sort_order: i + 1 }))), JSON.stringify(rpost.body));
  check('the setup is done: no setup card; the kid line names his homework time', !(await page.$('.hw-setup'))
    && (await tc(page, '.hw-kidline')) === 'Jordan · 0 points · Homework time Mon–Thu 4:30–5:15pm ›', await tc(page, '.hw-kidline'));
  check('now the sections: Assignments and lessons, This week, Points and rewards, Switches', same(await secs(page), ['assignments', 'week', 'points', 'switches']), JSON.stringify(await secs(page)));
  check('the week is read for 56 days from today (homework_week)', same(lastCall(db, 'homework_week').body, { p_kid: ID.jordan, p_from: TODAY, p_days: 56 }), JSON.stringify(lastCall(db, 'homework_week').body));
  await page.context().close();
  // Sam on the first visit: nothing to tap.
  ({ page, db } = await open({ label: 'first-sam', db: baseDb(), email: 'sam@example.com' }));
  check('Sam on the first visit: "Homework isn\'t on for anyone yet. A parent turns it on here." and no buttons',
    (await tc(page, '.hw-setup')) === 'Homework isn\'t on for anyone yet. A parent turns it on here.' && !(await page.$('#main .hw-setup button')), await tc(page, '.hw-setup'));
  await page.context().close();

  // =====================================================================
  // 2. The page: the kid line and the sections in order
  // =====================================================================
  ({ page, db, log } = await open({ label: 'full' }));
  check('the kid line: "Jordan · 118 points · Homework time Mon–Thu 4:30–5:15pm, Sun 5:00–5:45pm ›"',
    (await tc(page, '.hw-kidline')) === 'Jordan · 118 points · Homework time Mon–Thu 4:30–5:15pm, Sun 5:00–5:45pm ›', await tc(page, '.hw-kidline'));
  check('one kid: no kid picker', !(await page.$('select[name="kid"]')));
  // The timelines (§21) add Next 3 weeks between Assignments and lessons and This week, while an assignment is open.
  check('the sections in order: To approve · To check · To talk about · Questions and notes · Assignments and lessons · Next 3 weeks · This week · Points and rewards · Switches',
    same(await secs(page), ['approve', 'check', 'talk', 'qa', 'assignments', 'timeline', 'week', 'points', 'switches']), JSON.stringify(await secs(page)));
  const heads = await page.$$eval('#main section.hw-sec > .sec-head > span:first-child', (es) => es.map((e) => e.textContent));
  check('section headings', same(heads, ['To approve', 'To check', 'To talk about', 'Questions and notes', 'Assignments and lessons', 'Next 3 weeks', 'This week', 'Points and rewards',
    'Switches']), JSON.stringify(heads));
  const reads = log.filter((l) => /^GET \/rest\/v1\//.test(l)).map((l) => decodeURIComponent(l.split('?')[0].replace('GET /rest/v1/', '')));
  // PR B: a parent's page also reads the household (the AI planner's switch and words) and the AI runs (this month's,
  // and the last Test) for the switches card's AI row; Sam's reads no AI runs (homework-ai.test.js).
  check('reads: the homework tables, the events of his homework time, and (PR B, a parent) the household and the AI runs', ['homework_kids', 'homework_times', 'tutor_links', 'assignments',
    'homework_steps', 'focus_sessions', 'points_ledger', 'rewards', 'reward_asks', 'events', 'household', 'ai_runs'].every((t) => reads.includes(t)), JSON.stringify(reads));

  // ---------- To approve
  check('To approve: "Pick the movie · 100 · asked yesterday · balance 118 (this week: +31 focus and on time, +20 milestones checked by Pat)"',
    (await tc(page, '.hw-ask .hw-ask-line')) === 'Pick the movie · 100 · asked yesterday · balance 118 (this week: +31 focus and on time, +20 milestones checked by Pat)',
    await tc(page, '.hw-ask .hw-ask-line'));
  check('his suggestion: "Suggested by Jordan: "Skip one chore"" with Price it', (await tc(page, '.hw-sugg .hw-sugg-line')) === 'Suggested by Jordan: “Skip one chore”'
    && !!(await page.$('.hw-sugg [data-act="price"]')), await tc(page, '.hw-sugg'));
  // Not now's word is at most 120 characters, as decide_reward and reward_asks.note allow (a note on a step may be 160).
  await page.click('.hw-ask [data-act="not-now"]');
  check('Not now: the word box takes at most 120 characters, as decide_reward does', (await page.getAttribute('.hw-ask form.hw-note [name="text"]', 'maxlength')) === '120',
    await page.getAttribute('.hw-ask form.hw-note [name="text"]', 'maxlength'));
  await page.$eval('.hw-ask form.hw-note [name="text"]', (e) => { e.value = 'A'.repeat(121); });
  await page.click('.hw-ask form.hw-note button[type="submit"]');
  await sleep(150);
  check('... and a 121-character word says "That\'s too long." under the box, with no call; the ask still waits', !calls(db, 'decide_reward').length
    && (await tc(page, '.hw-ask form.hw-note .form-error')) === 'That\'s too long.' && db.reward_asks[0].status === 'waiting',
    JSON.stringify([calls(db, 'decide_reward').length, await tc(page, '.hw-ask form.hw-note .form-error'), await lastToast(page)]));
  await page.click('.hw-ask form.hw-note [data-act="cancel-note"]');
  await page.click('.hw-ask [data-act="not-now"]');
  await page.fill('.hw-ask form.hw-note [name="text"]', 'Not on a school night');
  await page.click('.hw-ask form.hw-note button[type="submit"]');
  await settle(page);
  check('Not now with a word: decide_reward(ask, false, the word)', same(lastCall(db, 'decide_reward').body, { p_ask: 'a5c00000-0000-4000-8000-000000000001', p_approve: false, p_note: 'Not on a school night' })
    && db.reward_asks[0].status === 'declined' && !(await page.$('.hw-ask')), JSON.stringify(lastCall(db, 'decide_reward').body));
  db.reward_asks[0].status = 'waiting';
  db.reward_asks[0].note = null;
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await until(page, () => !!document.querySelector('.hw-ask'));
  // Morgan answers Not now on her phone; this page still shows the ask. Yes here: the database keeps her
  // answer (as it is, no error), and the toast says so, not "Yes".
  Object.assign(db.reward_asks[0], { status: 'declined', decided_at: at(TODAY, '15:09'), decided_by: 'morgan@example.com' });
  await page.click('.hw-ask [data-act="yes"]');
  await settle(page);
  check('Yes on an ask already answered Not now elsewhere: "Already answered Not now: Pick the movie", no trade, the ask goes',
    (await lastToast(page)) === 'Already answered Not now: Pick the movie' && !db.points_ledger.some((l) => l.kind === 'trade') && !(await page.$('.hw-ask')),
    JSON.stringify([await toasts(page), db.reward_asks[0].status]));
  Object.assign(db.reward_asks[0], { status: 'waiting', decided_at: null, decided_by: null });
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await until(page, () => !!document.querySelector('.hw-ask'));
  // Morgan said Yes on her phone; Not now here keeps her Yes (no decline, no second trade), and says so.
  // He cancelled it while this page still showed it: Yes or Not now says so and writes nothing.
  for (const [status, act, by, want] of [
    ['approved', 'not-now', 'morgan@example.com', 'Already approved: Pick the movie'],
    ['cancelled', 'yes', null, 'Jordan cancelled that ask: Pick the movie'],
    ['cancelled', 'not-now', null, 'Jordan cancelled that ask: Pick the movie'],
  ]) {
    Object.assign(db.reward_asks[0], { status, decided_at: at(TODAY, '15:09'), decided_by: by });
    const rows = db.points_ledger.length;
    await page.click(`.hw-ask [data-act="${act}"]`);
    if (act === 'not-now') await page.click('.hw-ask form.hw-note button[type="submit"]');
    await settle(page);
    check(`${act === 'yes' ? 'Yes' : 'Not now'} on an ask already ${status} elsewhere: "${want}", nothing written, the ask goes`,
      (await lastToast(page)) === want && db.points_ledger.length === rows && db.reward_asks[0].status === status && !(await page.$('.hw-ask')),
      JSON.stringify([await toasts(page), db.points_ledger.length - rows, db.reward_asks[0].status]));
    Object.assign(db.reward_asks[0], { status: 'waiting', decided_at: null, decided_by: null });
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await until(page, () => !!document.querySelector('.hw-ask'));
  }
  await page.click('.hw-ask [data-act="yes"]');
  await settle(page);
  check('Yes: decide_reward(ask, true); the trade comes off his balance', same(lastCall(db, 'decide_reward').body, { p_ask: 'a5c00000-0000-4000-8000-000000000001', p_approve: true })
    && db.points_ledger.some((l) => l.kind === 'trade' && l.delta === -100) && (await tc(page, '.hw-kidline')).startsWith('Jordan · 18 points'), await tc(page, '.hw-kidline'));
  check('Yes: a toast says so', /Pick the movie/.test(await lastToast(page)), await lastToast(page));
  await page.click('.hw-sugg [data-act="price"]');
  await page.fill('.hw-sugg form.hw-price [name="cost"]', '40');
  await page.click('.hw-sugg form.hw-price button[type="submit"]');
  await settle(page);
  const priced = writes(db, 'rewards', 'PATCH').slice(-1)[0] || {};
  check('Price it: the suggestion gets its price and is on', same(priced.body, { cost: 40, active: true }) && /id=eq\.eeee0000-0000-4000-8000-000000000001/.test(priced.query)
    && !(await page.$('.hw-sugg')), JSON.stringify(priced));

  // ---------- To check
  check('To check: "◆ Outline with 3 main points · Science project: river poster · ticked yesterday"', (await tc(page, '.hw-check .hw-check-line')) === 'Outline with 3 main points · Science project: river poster · ticked yesterday',
    await tc(page, '.hw-check'));
  await page.click('.hw-check [data-act="not-yet"]');
  await page.click('.hw-check form.hw-note button[type="submit"]');
  await sleep(150);
  check('Not yet needs a note: "Say what\'s missing." and no call', (await tc(page, '.hw-check form.hw-note .form-error')) === 'Say what\'s missing.' && !calls(db, 'homework_step').length,
    await tc(page, '.hw-check form.hw-note .form-error'));
  await page.click('.hw-check form.hw-note [data-act="cancel-note"]');
  await page.click('.hw-check [data-act="looks-done"]');
  await page.fill('.hw-check form.hw-note [name="text"]', 'Clear outline. The third point is the strongest.');
  await page.click('.hw-check form.hw-note button[type="submit"]');
  await settle(page);
  check('Looks done with a note: homework_step(check, the note); +20 paid', same(lastCall(db, 'homework_step').body, { p_step: db.homework_steps[2].id, p_action: 'check', p_text: 'Clear outline. The third point is the strongest.' })
    && db.points_ledger.some((l) => l.kind === 'milestone' && l.note === 'Outline with 3 main points' && l.delta === 20) && !(await page.$('.hw-check')), JSON.stringify(lastCall(db, 'homework_step').body));
  check('Looks done: "Checked: Outline with 3 main points" with Undo', (await lastToast(page)) === 'Checked: Outline with 3 main pointsUndo', await lastToast(page));
  await page.click('.toast-action .toast-btn');
  await settle(page);
  check('Undo: homework_step(uncheck); it is back under To check, the points gone', lastCall(db, 'homework_step').body.p_action === 'uncheck' && !!(await page.$('.hw-check'))
    && !db.points_ledger.some((l) => l.kind === 'milestone' && l.note === 'Outline with 3 main points'), JSON.stringify(lastCall(db, 'homework_step').body));
  await page.click('.hw-check [data-act="not-yet"]');
  await page.fill('.hw-check form.hw-note [name="text"]', 'Add a source for the second point.');
  await page.click('.hw-check form.hw-note button[type="submit"]');
  await settle(page);
  check('Not yet with a note: homework_step(not_yet, the note); unticked, nothing paid', same(lastCall(db, 'homework_step').body, { p_step: db.homework_steps[2].id, p_action: 'not_yet', p_text: 'Add a source for the second point.' })
    && !db.homework_steps[2].done_at && !(await page.$('.hw-check')), JSON.stringify(lastCall(db, 'homework_step').body));

  // ---------- To talk about
  check('To talk about: "Science project: river poster · “Full draft” was planned for Mon · Re-plan didn\'t reach it", to the assignment',
    (await tc(page, '.hw-talk')) === 'Science project: river poster · “Full draft” was planned for Mon · Re-plan didn\'t reach it ›' && (await page.getAttribute('.hw-talk', 'href')) === `#/homework/${SCI}`,
    await tc(page, '.hw-talk'));

  // ---------- Questions and notes
  const qa = await texts(page, '[data-sec="qa"] li');
  check('Questions and notes: the open question with Answer; Pat\'s answer and note, a parent\'s earlier answer (qa_log), the note sent back and the one before it, with who and when; nothing older than 7 days',
    same(qa.slice().sort(), [
      'Science project: river poster · “Does the poster need a title?” · asked yesterday 6:10pm Answer',
      'History timeline · Answered by Pat Lee, tutor · Mon 6:10pm: “Pages 40 to 52.” Clear',
      'History timeline · Pat\'s note on Timeline sketch · Tue 6:00pm: “Clear sketch. The dates are easy to follow.” Clear',
      'History timeline · Answered by you · Fri 7:00pm: “No, next Wednesday.” (earlier)',
      'Science project: river poster · Your note on Outline with 3 main points · today 3:10pm: “Add a source for the second point.” Clear',
      'Science project: river poster · A parent\'s note on Outline with 3 main points · today 3:10pm: “Clear outline. The third point is the strongest.” (earlier)',
    ].sort()) && qa[0].endsWith('Answer'), JSON.stringify(qa));
  await page.click('[data-sec="qa"] [data-act="answer"]');
  await page.fill('[data-sec="qa"] form.hw-note [name="text"]', 'Yes, a short title at the top.');
  await page.click('[data-sec="qa"] form.hw-note button[type="submit"]');
  await settle(page);
  check('Answer: homework_step(answer, the text); the answer shows by you', same(lastCall(db, 'homework_step').body, { p_step: db.homework_steps[4].id, p_action: 'answer', p_text: 'Yes, a short title at the top.' })
    && (await texts(page, '[data-sec="qa"] li')).some((l) => l.startsWith('Science project: river poster · Answered by you · today 3:10pm: “Yes, a short title at the top.”')),
    JSON.stringify(await texts(page, '[data-sec="qa"] li')));
  const pat = (await page.$$('[data-sec="qa"] li')).length;
  await page.click('[data-sec="qa"] li:has-text("Pages 40 to 52") [data-act="clear"]');
  await settle(page);
  const cleared = await texts(page, '[data-sec="qa"] li');
  check('Clear Pat\'s answer: homework_step(clear, answer); kept in qa_log and shown as cleared; the question is open again, to answer',
    same(lastCall(db, 'homework_step').body, { p_step: db.homework_steps.find((s) => s.title === 'Read chapter 2').id, p_action: 'clear', p_text: 'answer' })
    && cleared.includes('History timeline · Answered by Pat Lee, tutor · Mon 6:10pm: “Pages 40 to 52.” (cleared)')
    && cleared.includes('History timeline · “Which pages?” · asked Mon 5:00pm Answer') && cleared.length === pat + 1, JSON.stringify(cleared));

  // ---------- Assignments and lessons
  const arows = await texts(page, '[data-sec="assignments"] > .hw-arows > li .hw-arow');
  check('assignments by due date: given (n of m, given by), Quick (added by Jordan), a lesson with no plan, given by a parent',
    same(arows, [
      'Worksheet 5.1 Math · due tomorrow · added by Jordan Quick · 15 min',
      'Fractions practice Math · lesson · do by Mon No plan yet ›',
      'History timeline History · due Wed 1 of 4 · Given by you',
      'Science project: river poster Science · due Fri Nov 13 · added by Pat 2 of 8 · Given by Pat Lee, tutor',
    ]), JSON.stringify(arows));
  check('a given plan shows its two bars', (await page.$$('[data-sec="assignments"] > .hw-arows > li .plan-bars')).length === 3);
  check('Done (30 days) is folded, with the Spelling list and not the 41-day-old one', (await page.$eval('details.hw-done', (d) => !d.open)) && same(await page.$$eval('details.hw-done li .hw-arow-title', (es) => es.map((e) => e.textContent)), ['Spelling list']),
    JSON.stringify(await page.$$eval('details.hw-done li .hw-arow-title', (es) => es.map((e) => e.textContent))));

  // ---------- This week
  const week = await page.$$eval('[data-sec="week"] .plan-wday', (ds) => ds.map((d) => d.textContent.replace(/\s+/g, ' ').trim()));
  check('This week: seven days from today, with busy titles (Piano on Tuesday)', week.length === 7 && week[0].startsWith('Thu') && week[5].includes('Piano 5:00pm') && week[1].startsWith('Fri') && week[1].includes('—'),
    JSON.stringify(week));
  check('focused this week against last week, and the pace', (await tc(page, '[data-sec="week"] .hw-focused')) === '1 h 19 focused this week (last week 1 h 14) · Steps take about 1.2× the planned time',
    await tc(page, '[data-sec="week"] .hw-focused'));
  const blocks = await texts(page, '[data-sec="week"] .hw-blocks li');
  check('his blocks this week: day and time, length, with whom, result, his note',
    same(blocks.slice(0, 3), ['Today 3:00pm · 10 min · Stopped · Worksheet 5.1 ›', 'Yesterday 4:32pm · 20 min · Step done · Outline with 3 main points ›',
      'Tue 4:35pm · 20 min · with Pat · Step done · Find 2 sources and save their links ›'])
    && blocks.includes('Mon 4:45pm · 20 min · More to do · Find 2 sources and save their links · “found 2 sources” ›') && blocks.length === 5, JSON.stringify(blocks));

  // ---------- Points and rewards
  check('points: "18 · today +2 of 60 · milestones this week 20 of 160" (the owner\'s caps)', (await tc(page, '.hw-points-line')) === '18 · today +2 of 60 · milestones this week 20 of 160', await tc(page, '.hw-points-line'));
  check('the rewards in order, with the off one marked', same(await texts(page, '.hw-rewards li .hw-rw-line'), ['15 minutes of extra game time · 15', 'Choose Friday\'s dinner · 60', 'Skip one chore · 40', 'Pick the movie · 100', 'A new book · 150'])
    || same(await texts(page, '.hw-rewards li .hw-rw-line'), ['15 minutes of extra game time · 15', 'Choose Friday\'s dinner · 60', 'Pick the movie · 100', 'A new book · 150', 'Skip one chore · 40']),
    JSON.stringify(await texts(page, '.hw-rewards li .hw-rw-line')));
  const recent = await texts(page, '.hw-ledger li .hw-ledger-line');
  check('recent: the last 10 entries, newest first', recent.length === 10 && recent[0] === '−100 Pick the movie · today' && recent.includes('+2 Focus · Worksheet 5.1 · today'), JSON.stringify(recent));
  await page.click('[data-act="give"]');
  await page.fill('#formDialog form.hw-give [name="points"]', '10');
  await page.fill('#formDialog form.hw-give [name="note"]', 'Great session with Pat');
  await page.click('#formDialog form.hw-give button[type="submit"]');
  await settle(page);
  const gave = lastCall(db, 'give_points').body || {};
  check('Give points: give_points(kid, 10, the note, a new key)', gave.p_kid === ID.jordan && gave.p_points === 10 && gave.p_note === 'Great session with Pat' && UUID.test(gave.p_key || '')
    && !(await dialogOpen(page)) && (await tc(page, '.hw-points-line')).startsWith('28 ·'), JSON.stringify(gave));
  await page.click('.hw-ledger li:has-text("Outline with 3 main points") [data-act="void"]');
  await page.fill('#formDialog form.hw-void [name="note"]', 'Block left running while away');
  await page.click('#formDialog form.hw-void button[type="submit"]');
  await settle(page);
  check('Void: void_points(entry, the reason); −4 shown as "Void: …"', same(lastCall(db, 'void_points').body, { p_entry: 'eeee0000-0000-4000-8000-000000000011', p_note: 'Block left running while away' })
    && (await texts(page, '.hw-ledger li .hw-ledger-line'))[0] === '−4 Void: Block left running while away · today', JSON.stringify(await texts(page, '.hw-ledger li .hw-ledger-line')));
  await page.click('[data-act="add-reward"]');
  await page.fill('#formDialog form.hw-reward [name="title"]', 'Stay up 30 minutes later');
  await page.fill('#formDialog form.hw-reward [name="cost"]', '80');
  await page.click('#formDialog form.hw-reward button[type="submit"]');
  await settle(page);
  const radd = writes(db, 'rewards', 'POST').slice(-1)[0] || {};
  check('+ Reward: one insert, his, priced, on, not instant, last in order', same(radd.body, { kid_id: ID.jordan, title: 'Stay up 30 minutes later', cost: 80, active: true, instant: false, sort_order: 6 }), JSON.stringify(radd.body));
  // An instant reward (the owner's "immediate gratification"): he cashes it on the spot, no ask; the parents see it.
  await page.click('[data-act="add-reward"]');
  check('the reward dialog: "Instant: he gets it on the spot, no ask", with his limit a day', /Instant: he gets it on the spot, no ask \(you see it on Today; at most 2 a day\)/.test(await tc(page, '#formDialog form.hw-reward')),
    await tc(page, '#formDialog form.hw-reward'));
  await page.fill('#formDialog form.hw-reward [name="title"]', 'Ten minutes of music');
  await page.fill('#formDialog form.hw-reward [name="cost"]', '12');
  await page.check('#formDialog form.hw-reward [name="instant"]');
  await page.click('#formDialog form.hw-reward button[type="submit"]');
  await settle(page);
  const rinst = writes(db, 'rewards', 'POST').slice(-1)[0] || {};
  check('+ Reward, instant: one insert with instant on, and the list marks it', same(rinst.body, { kid_id: ID.jordan, title: 'Ten minutes of music', cost: 12, active: true, instant: true, sort_order: 7 })
    && (await texts(page, '.hw-rewards li .hw-rw-line')).includes('Ten minutes of music · 12 · instant'), JSON.stringify([rinst.body, await texts(page, '.hw-rewards li .hw-rw-line')]));
  // He cashed it in on his My day (decided by him at once): Recent says so, beside a milestone's first half. (Their
  // times are after the seeded 3:05pm block and apart from each other: rows at one time are ordered by their random ids.)
  const cashedAsk = 'a5c00000-0000-4000-8000-0000000000c1';
  db.reward_asks.push(askRow({ id: cashedAsk, kid_id: ID.jordan, title: 'Ten minutes of music', cost: 12, status: 'cashed', asked_at: at(TODAY, '15:07'),
    decided_at: at(TODAY, '15:07'), decided_by: 'Jordan (My day)' }));
  db.points_ledger.push(ledgerRow({ kid_id: ID.jordan, at: at(TODAY, '15:06'), day: TODAY, kind: 'milestone_done', delta: 20, note: 'Timeline draft', who: 'Jordan (My day)' }),
    ledgerRow({ kid_id: ID.jordan, at: at(TODAY, '15:07'), day: TODAY, kind: 'trade', delta: -12, ask_id: cashedAsk, note: 'Ten minutes of music', who: 'Jordan (My day)' }));
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await settle(page);
  check('Recent: "−12 Ten minutes of music (instant, cashed in by Jordan)" and "+20 Ticked: Timeline draft" (half a milestone, at his tick)',
    ((l) => { const i = l.indexOf('−12 Ten minutes of music (instant, cashed in by Jordan) · today'); return i >= 0 && l[i + 1] === '+20 Ticked: Timeline draft · today'; })(await texts(page, '.hw-ledger li .hw-ledger-line')),
    JSON.stringify(await texts(page, '.hw-ledger li .hw-ledger-line')));
  check('the points line counts both halves of milestones this week', /milestones this week 40 of 160/.test(await tc(page, '.hw-points-line')), await tc(page, '.hw-points-line'));

  // ---------- Switches
  const linkMeta = await tc(page, '.hw-link .hw-link-meta');
  check('Pat\'s link: its label, "English · Ends Apr 30 · Last used Sun 4:05pm"', (await tc(page, '.hw-link .hw-link-label')) === 'Pat Lee, tutor' && linkMeta === 'English · Ends Apr 30 · Last used Sun 4:05pm', linkMeta);
  const link = `${BASE}/day.html?h=${'ab'.repeat(16)}`;
  const msg = `Hi Pat, here is Jordan's homework page. It shows only his homework. Please open it on your own phone or computer:\n${link}`;
  check('WhatsApp and Text carry the message with the link', (await page.getAttribute('.hw-link a[data-via="whatsapp"]', 'href')) === `https://wa.me/?text=${encodeURIComponent(msg)}`
    && (await page.getAttribute('.hw-link a[data-via="sms"]', 'href')) === `sms:?&body=${encodeURIComponent(msg)}`, await page.getAttribute('.hw-link a[data-via="whatsapp"]', 'href'));
  await page.click('.hw-link [data-act="copy-link"]');
  await sleep(200);
  check('Copy: the link on the clipboard, and a toast', (await page.evaluate(() => navigator.clipboard.readText())) === link && /Copied/.test(await lastToast(page)), await lastToast(page));
  await page.click('.hw-link [data-act="extend"]');
  await settle(page);
  check('Extend 180 days: save_tutor_link with the end date 180 days later', same(lastCall(db, 'save_tutor_link').body, { p_link: 'a1110000-0000-4000-8000-000000000001', p_kid: ID.jordan,
    p_label: 'Pat Lee, tutor', p_language: 'en', p_expires_on: '2027-10-27', p_can_ai: true, p_active: true }), JSON.stringify(lastCall(db, 'save_tutor_link').body));
  await page.click('.hw-link [data-act="new-token"]');
  await settle(page);
  check('New link: asks first, then new_tutor_token; the old address stops', /stops working/.test((db.dialogs || []).slice(-1)[0] || '') && same(lastCall(db, 'new_tutor_token').body, { p_link: 'a1110000-0000-4000-8000-000000000001' })
    && db.tutor_links[0].token !== 'ab'.repeat(16) && (await page.getAttribute('.hw-link a[data-via="sms"]', 'href')).includes(db.tutor_links[0].token), (db.dialogs || []).slice(-1)[0]);
  await page.click('.hw-link [data-act="link-off"]');
  await settle(page);
  check('Off: save_tutor_link with p_active false; the row says Off', lastCall(db, 'save_tutor_link').body.p_active === false && /Off/.test(await tc(page, '.hw-link .hw-link-meta'))
    && !!(await page.$('.hw-link [data-act="link-on"]')), await tc(page, '.hw-link .hw-link-meta'));
  // A link that has ended (Oct 30) can still be turned off and renamed: its own end date is kept, and it stays ended.
  {
    const edb = fullDb();
    edb.tutor_links[0].expires_on = '2026-10-30';
    const e = await open({ label: 'ended link', db: edb });
    await e.page.click('.hw-link [data-act="link-off"]');
    await settle(e.page);
    check('an ended link: Off sends its own end date and the row says "Off · Ended Oct 30"', lastCall(e.db, 'save_tutor_link').body.p_expires_on === '2026-10-30'
      && e.db.tutor_links[0].active === false && /Off · Ended Oct 30/.test(await tc(e.page, '.hw-link .hw-link-meta')),
      `${await tc(e.page, '.hw-link .hw-link-meta')} ${JSON.stringify(await toasts(e.page))}`);
    await e.page.click('.hw-link [data-act="edit-link"]');
    await e.page.fill('form[data-form="link"] [name="label"]', 'Pat Lee, old tutor');
    await e.page.click('form[data-form="link"] button[type="submit"]');
    await settle(e.page);
    check('... and a new name is saved, still ending Oct 30', e.db.tutor_links[0].label === 'Pat Lee, old tutor' && e.db.tutor_links[0].expires_on === '2026-10-30'
      && e.db.tutor_links[0].active === false && (await tc(e.page, '.hw-link .hw-link-label')) === 'Pat Lee, old tutor', JSON.stringify(await toasts(e.page)));
    await e.context.close();
  }
  // A window focus while a new link's name and a points value are being typed: no read, both kept; after
  // Cancel, a focus reads again.
  let weekReads = calls(db, 'homework_week').length;
  await page.click('[data-act="add-link"]');
  await page.fill('form[data-form="link"] [name="label"]', 'Morgan Example, tutor');
  await page.fill('form[data-form="values"] [name="pts_on_time"]', '7');
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await sleep(400);
  check('a window focus while a link\'s name and a points value are typed: no read, both kept', calls(db, 'homework_week').length === weekReads
    && (await page.inputValue('form[data-form="link"] [name="label"]').catch(() => '')) === 'Morgan Example, tutor'
    && (await page.inputValue('form[data-form="values"] [name="pts_on_time"]').catch(() => '')) === '7', `reads ${weekReads}->${calls(db, 'homework_week').length}`);
  await page.click('form[data-form="link"] [data-act="cancel-note"]');
  weekReads = calls(db, 'homework_week').length;
  await page.evaluate(() => window.dispatchEvent(new Event('focus')));
  await settle(page);
  check('... after Cancel, a window focus reads again', calls(db, 'homework_week').length === weekReads + 1 && (await page.inputValue('form[data-form="values"] [name="pts_on_time"]')) === '10',
    `reads ${weekReads}->${calls(db, 'homework_week').length}`);
  // Points values and both caps, saved with the updated_at check.
  await page.fill('form[data-form="values"] [name="pts_day_cap"]', '25');
  await page.fill('form[data-form="values"] [name="pts_milestone_week"]', '60');
  await page.click('form[data-form="values"] button[type="submit"]');
  await settle(page);
  const vals = writes(db, 'homework_kids', 'PATCH').slice(-1)[0] || {};
  check('points values: the daily cap and the weekly milestone cap saved, with the updated_at check (and the instant rewards a day)',
    same(vals.body, { pts_focus: 1, pts_on_time: 10, pts_milestone: 40, pts_day_cap: 25, pts_milestone_week: 60, instant_day: 2, focus_minutes: 10 })
    && /kid_id=eq\./.test(vals.query) && /updated_at=eq\./.test(vals.query) && db.homework_kids[0].pts_day_cap === 25, JSON.stringify(vals));
  check('the parents keep "of 25" in the points line', /today \+2 of 25 · milestones this week 40 of 60/.test(await tc(page, '.hw-points-line')), await tc(page, '.hw-points-line'));
  // Someone else changed it a moment ago: refused, said, and read again.
  db.homework_kids[0].updated_at = '2026-11-05T20:11:00.000000+00:00';
  await page.fill('form[data-form="values"] [name="pts_day_cap"]', '30');
  await page.click('form[data-form="values"] button[type="submit"]');
  await settle(page);
  check('a save on an old copy is refused and says so', db.homework_kids[0].pts_day_cap === 25 && /someone else changed/i.test(await lastToast(page)), await lastToast(page));
  // Homework time: Change opens the Calendar's own event form.
  await page.click('[data-act="change-time"]');
  await sleep(150);
  const added = await page.evaluate(() => window.__added || []);
  check('homework time: Change opens the Calendar\'s event form for that event', added.length === 1 && added[0].page === 'calendar' && added[0].defaults.id === db.homework_times[0].event_id, JSON.stringify(added));
  // Erase asks for ERASE.
  await page.click('[data-act="erase"]');
  await page.fill('#formDialog form.hw-erase [name="confirm"]', 'erase');
  await page.click('#formDialog form.hw-erase button[type="submit"]');
  await sleep(150);
  check('Erase: "erase" isn\'t ERASE: nothing called', !calls(db, 'erase_homework').length && (await tc(page, '#formDialog .form-error')) === 'Type ERASE to erase.', await tc(page, '#formDialog .form-error'));
  check('Erase says what it deletes and that the homework-time events stay', /assignments/.test(await tc(page, '#formDialog form.hw-erase')) && /stay on the calendar/.test(await tc(page, '#formDialog form.hw-erase')));
  await page.fill('#formDialog form.hw-erase [name="confirm"]', 'ERASE');
  await page.click('#formDialog form.hw-erase button[type="submit"]');
  await settle(page);
  check('Erase with ERASE: erase_homework(kid, ERASE); back to the first visit', same(lastCall(db, 'erase_homework').body, { p_kid: ID.jordan, p_confirm: 'ERASE' }) && !db.homework_kids.length
    && same(await texts(page, '.hw-setup [data-act="turn-on"]'), ['Turn on homework for Jordan']) && db.events.length === 3, JSON.stringify(lastCall(db, 'erase_homework').body));
  check('nothing on the page mentions the AI (that comes with PR B)', !/\bAI\b|Claude|Anthropic/.test(await text(page, 'body')));
  await page.context().close();

  // A ledger past the API's 1,000 rows (he never loses a row: about two school years of homework): 1,200
  // older +1s before this week's. The kid line, To approve and the points line count every row; Recent
  // is still the newest ten.
  {
    const long = fullDb();
    long.points_ledger.unshift(...Array.from({ length: 1200 }, (x, i) => { const day = addDays('2025-01-06', Math.floor(i / 4));
      return ledgerRow({ kid_id: ID.jordan, at: at(day, `1${6 + (i % 4)}:00`), day, kind: 'focus', delta: 1, note: 'Old block' }); }));
    ({ page, db, log } = await open({ label: 'long', db: long }));
    const pages = log.filter((l) => /^GET \/rest\/v1\/points_ledger\?/.test(l)).map(decodeURIComponent);
    check('1,212 ledger rows (past the API\'s 1,000): "Jordan · 1318 points", "balance 1318 (this week: +31 focus and on time, +20 milestones checked by Pat)", "1318 ·", Recent the newest',
      (await tc(page, '.hw-kidline')).startsWith('Jordan · 1318 points ·')
      && (await tc(page, '.hw-ask .hw-ask-line')) === 'Pick the movie · 100 · asked yesterday · balance 1318 (this week: +31 focus and on time, +20 milestones checked by Pat)'
      && (await tc(page, '.hw-points-line')).startsWith('1318 ·') && (await texts(page, '.hw-ledger li .hw-ledger-line'))[0] === '+2 Focus · Worksheet 5.1 · today',
      JSON.stringify([await tc(page, '.hw-kidline'), await tc(page, '.hw-ask .hw-ask-line'), await tc(page, '.hw-points-line'), (await texts(page, '.hw-ledger li .hw-ledger-line'))[0]]));
    check('... read a page at a time, oldest first, until an empty page', same(pages.map((l) => l.replace(/^GET \/rest\/v1\/points_ledger\?/, '')),
      [0, 1000, 1212].map((n) => `select=*&kid_id=eq.${ID.jordan}&order=at.asc,id.asc&offset=${n}&limit=1000`)), JSON.stringify(pages.map((l) => l.replace(/^.*\?/, ''))));
    await page.context().close();
  }

  // =====================================================================
  // 3. Homework off, points off
  // =====================================================================
  const off = fullDb();
  ({ page, db } = await open({ label: 'off', db: off }));
  await page.click('[data-row="kid"] input[data-act="kid-on"]');
  await settle(page);
  check('homework off: save_homework_kid(kid, false); his card goes, nothing deleted', same(lastCall(db, 'save_homework_kid').body, { p_kid: ID.jordan, p_active: false })
    && db.homework_kids[0].active === false && db.assignments.length === 6 && /Homework is off for Jordan/.test(await text(page, '#main')), await text(page, '.hw-kidline'));
  await page.click('[data-row="kid"] input[data-act="kid-on"]');
  await settle(page);
  await page.click('[data-row="points"] input[data-act="points-on"]');
  await settle(page);
  const pts = writes(db, 'homework_kids', 'PATCH').slice(-1)[0] || {};
  check('points off: points_on false (updated_at check); the points section says so, no Give points', same(pts.body, { points_on: false }) && /updated_at=eq\./.test(pts.query)
    && /Points are off for Jordan/.test(await tc(page, '[data-sec="points"]')) && !(await page.$('[data-act="give"]')), JSON.stringify(pts));
  await page.context().close();

  // =====================================================================
  // 4. Adding an assignment and a lesson; an assignment's page; the plan editor
  // =====================================================================
  // The stale save below is answered 400 (P0001), as PostgREST answers a raised error.
  ({ page, db } = await open({ label: 'add', allowConsole: /status of 400/ }));
  await page.click('[data-act="add-assignment"]');
  await sleep(150);
  check('+ Assignment: a form with the Live Text hint', (await tc(page, '#formDialog h3')) === 'New assignment'
    && (await tc(page, '#formDialog .hw-livetext')) === 'To use a photo of the sheet, copy its text with your phone\'s Live Text and paste it here. Photos aren\'t sent anywhere.');
  await page.click('#formDialog button[type="submit"]');
  await sleep(150);
  check('a title is needed', (await tc(page, '#formDialog .form-error')) === 'Give it a title.' && !writes(db, 'assignments', 'POST').length);
  await page.fill('#formDialog [name="title"]', 'Essay: a place I love');
  await page.fill('#formDialog [name="subject"]', 'English');
  await page.fill('#formDialog [name="due_date"]', '2026-11-20');
  await page.fill('#formDialog [name="details"]', 'Write 500 words.\nDescribe a place you love.\n\n\nUse three senses.');
  await page.click('#formDialog button[type="submit"]');
  await until(page, () => /^#\/homework\/[0-9a-f-]{36}$/.test(location.hash) && !!document.querySelector('.hw-a'));
  await settle(page);
  const apost = writes(db, 'assignments', 'POST')[0] || {};
  const newId = db.assignments.slice(-1)[0].id;
  check('Save: one insert for Jordan (kind, title, class, due date, the text with its lines; no stretch)', same(apost.body, { kid_id: ID.jordan, kind: 'assignment', title: 'Essay: a place I love',
    subject: 'English', due_date: '2026-11-20', details: 'Write 500 words.\nDescribe a place you love.\n\nUse three senses.', stretch: null }), JSON.stringify(apost.body));
  check('then its own page: #/homework/<id>, its title, "English · due Fri Nov 20 · Open"', (await page.evaluate(() => location.hash)) === `#/homework/${newId}`
    && (await text(page, '.hw-a h1')) === 'Essay: a place I love' && (await tc(page, '.hw-a .hw-a-meta')) === 'English · due Fri Nov 20 · Open', await tc(page, '.hw-a .hw-a-meta'));
  check('the teacher\'s text keeps its lines', (await page.inputValue('form.hw-afields [name="details"]')) === 'Write 500 words.\nDescribe a place you love.\n\nUse three senses.');
  check('no plan yet: the editor offers the starter plans', !!(await page.$(`${ED} .plan-editor`)) && (await tc(page, `${ED} .plan-empty`)).startsWith('No steps yet'));
  check('no plan yet: no chart above the editor', !(await page.$('.hw-a .plan-tl-chart')) && (await page.$eval('.hw-a [data-ref="chart"]', (e) => e.innerHTML).catch(() => null)) === '');
  await page.click(`${ED} [data-act="starter"]`);
  check('the starter plan its title suggests is marked (an essay)', await page.$eval(`${ED} [data-starter="essay"]`, (b) => b.classList.contains('is-guess')));
  await page.click(`${ED} [data-starter="essay"]`);
  await settle(page);
  const sp = lastCall(db, 'save_homework_plan').body || {};
  check('a starter plan: save_homework_plan(rev 0, not given) with nine template steps, no days, each with a "done looks like" and no longer than his first length',
    sp.p_assignment === newId && sp.p_rev === 0 && sp.p_give === false && sp.p_steps.length === 9 && sp.p_steps.every((s) => s.day === null && s.source === 'template' && s.done_looks_like && s.minutes <= 20),
    JSON.stringify(sp).slice(0, 300));
  const placedDays = db.homework_steps.filter((s) => s.assignment_id === newId).map((s) => s.day);
  check('the database placed them: every step on a homework day, none on Friday or Saturday, the turn-in on the due date',
    placedDays.length === 9 && placedDays.every((d) => d >= TODAY) && placedDays[8] === '2026-11-20' && placedDays.slice(0, 8).every((d) => ![5, 6].includes(new Date(`${d}T00:00:00Z`).getUTCDay())),
    JSON.stringify(placedDays));
  check('the editor shows them with their days, and fits', (await page.$$(`${ED} .plan-step`)).length === 9 && /Fits/.test(await tc(page, `${ED} .plan-ed-fit`)), await tc(page, `${ED} .plan-ed-fit`));
  check('... and its chart above the editor: a step block for each of the nine, the turn-in on the due date', (await page.$$('.hw-a [data-ref="chart"] .plan-tl-step')).length === 9
    && (await page.$$eval('.hw-a [data-ref="chart"] .plan-tl-hday.is-due', (es) => es.length)) === 1 && !!(await page.$('.hw-a [data-ref="chart"] .plan-tl-step.k-turn_in')));
  // Edit a step: a new title.
  await page.click(`${ED} .plan-step[data-i="2"] [data-act="more"]`);
  await page.fill(`${ED} .plan-step-edit [name="title"]`, 'Find 2 photos of the place');
  await page.click(`${ED} [data-act="save"]`);
  await settle(page);
  let saved = lastCall(db, 'save_homework_plan').body;
  check('edit: the whole plan is saved, the changed step "typed", the rest as they were', saved.p_rev === 1 && saved.p_steps[2].title === 'Find 2 photos of the place' && saved.p_steps[2].source === 'typed'
    && saved.p_steps[0].source === 'template' && saved.p_steps.every((s) => UUID.test(s.id) || /^[0-9a-f-]{36}$/.test(s.id)), JSON.stringify(saved.p_steps[2]));
  // Milestone on and off.
  await page.click(`${ED} .plan-step[data-i="1"] [data-act="more"]`);
  await page.selectOption(`${ED} .plan-step-edit [name="kind"]`, 'milestone');
  await page.click(`${ED} [data-act="save"]`);
  await settle(page);
  check('milestone on: saved with kind milestone', lastCall(db, 'save_homework_plan').body.p_steps[1].kind === 'milestone' && db.homework_steps.find((s) => s.assignment_id === newId && s.pos === 2).kind === 'milestone');
  await page.click(`${ED} .plan-step[data-i="1"] [data-act="more"]`);
  await page.selectOption(`${ED} .plan-step-edit [name="kind"]`, 'step');
  await page.click(`${ED} [data-act="save"]`);
  await settle(page);
  check('milestone off: saved with kind step', lastCall(db, 'save_homework_plan').body.p_steps[1].kind === 'step');
  // Move and delete.
  const order0 = db.homework_steps.filter((s) => s.assignment_id === newId).sort((a, b) => a.pos - b.pos).map((s) => s.title);
  await page.click(`${ED} .plan-step[data-i="4"] [data-act="more"]`);
  await page.click(`${ED} .plan-step-edit [data-act="up"]`);
  await page.click(`${ED} .plan-step-edit [data-act="delete"]`);
  await page.click(`${ED} [data-act="save"]`);
  await settle(page);
  const order1 = db.homework_steps.filter((s) => s.assignment_id === newId).sort((a, b) => a.pos - b.pos).map((s) => s.title);
  check('move up, then delete: eight steps, that one gone', order1.length === 8 && !order1.includes(order0[4]) && order1[3] === order0[3], JSON.stringify(order1));
  // Place again: the steps not done without days.
  await page.click(`${ED} [data-act="place"]`);
  await settle(page);
  saved = lastCall(db, 'save_homework_plan').body;
  check('Place again: every step not done is sent without a day', saved.p_steps.every((s) => s.day === null), JSON.stringify(saved.p_steps.map((s) => s.day)));
  // Give Jordan this plan.
  await page.click(`${ED} [data-act="give"]`);
  await settle(page);
  check('Give Jordan this plan: p_give true; "On Jordan\'s My day since today · by you"', lastCall(db, 'save_homework_plan').body.p_give === true && !!db.assignments.find((a) => a.id === newId).given_at
    && (await tc(page, `${ED} .plan-given`)) === 'On Jordan\'s My day since today · by you', await tc(page, `${ED} .plan-given`));
  // A stale save: Pat changed the plan meanwhile.
  const a1 = db.assignments.find((a) => a.id === newId);
  db.homework_steps.push(stepRow({ assignment_id: newId, pos: 9, title: 'Read it aloud once', minutes: 10, day: '2026-11-17', source: 'typed' }));
  db.homework_steps.find((s) => s.assignment_id === newId && s.kind === 'turn_in').pos = 10;
  a1.plan_rev += 1;
  await page.click(`${ED} .plan-step[data-i="0"] [data-act="more"]`);
  await page.fill(`${ED} .plan-step-edit [name="title"]`, 'Copy the instructions into your notes');
  await page.click(`${ED} [data-act="save"]`);
  await settle(page);
  check('a save on an old copy: refused, read again, "Changed since you opened it: here it is now."', (await tc(page, `${ED} .plan-msg`)) === 'Changed since you opened it: here it is now.'
    && (await texts(page, `${ED} .plan-step .plan-step-title`)).includes('Read it aloud once') && !db.homework_steps.some((s) => s.title === 'Copy the instructions into your notes'),
    await tc(page, `${ED} .plan-msg`));
  // Doesn't fit: a long plan due tomorrow.
  await page.fill('form.hw-afields [name="due_date"]', '2026-11-06');
  await page.click('form.hw-afields button[type="submit"]');
  await settle(page);
  const ap = writes(db, 'assignments', 'PATCH').slice(-1)[0] || {};
  saved = lastCall(db, 'save_homework_plan').body;
  check('a moved due date: only the changed field is saved, then the steps now after the last work day are placed again',
    same(ap.body, { due_date: '2026-11-06' }) && saved.p_steps.filter((s) => s.day === null).length > 0 && /steps? moved: due date changed/.test((await toasts(page)).join(' | ')),
    JSON.stringify([ap.body, (await toasts(page)).join(' | ')]));
  check('Doesn\'t fit: the editor says so', /Doesn't fit: add homework time, drop a step or talk to the teacher\./.test(await tc(page, `${ED} .plan-ed-fit`)), await tc(page, `${ED} .plan-ed-fit`));
  // Mark done, then Drop and Delete on a lesson.
  await page.click('[data-act="mark-done"]');
  await settle(page);
  check('Mark done: status done', same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { status: 'done' }) && db.assignments.find((a) => a.id === newId).status === 'done'
    && /Done/.test(await tc(page, '.hw-a .hw-a-meta')));
  await page.click('[data-act="reopen"]');
  await settle(page);
  check('Open again: status open', same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { status: 'open' }) && db.assignments.find((a) => a.id === newId).status === 'open');
  await go(page, '#/homework');
  await page.click('[data-act="add-lesson"]');
  await sleep(150);
  check('+ Lesson: "New lesson", "Do by" and instructions', (await tc(page, '#formDialog h3')) === 'New lesson' && /Do by/.test(await tc(page, '#formDialog')) && /Instructions for Jordan/.test(await tc(page, '#formDialog')));
  await page.fill('#formDialog [name="title"]', 'Fractions practice 2');
  await page.fill('#formDialog [name="due_date"]', '2026-11-12');
  await page.click('#formDialog button[type="submit"]');
  await until(page, () => /^#\/homework\/[0-9a-f-]{36}$/.test(location.hash) && !!document.querySelector('.hw-a'));
  await settle(page);
  const lesson = db.assignments.slice(-1)[0];
  check('a lesson: kind lesson; its page says "do by"', lesson.kind === 'lesson' && /do by Thu Nov 12/.test(await tc(page, '.hw-a .hw-a-meta')), await tc(page, '.hw-a .hw-a-meta'));
  await page.click('[data-act="copy-week"]');
  await settle(page);
  const copy = writes(db, 'assignments', 'POST').slice(-1)[0] || {};
  check('Copy to next week: a copy seven days later', copy.body && copy.body.title === 'Fractions practice 2' && copy.body.due_date === '2026-11-19' && copy.body.kind === 'lesson', JSON.stringify(copy.body));
  await page.click('[data-act="drop"]');
  await settle(page);
  check('Drop: status dropped', same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { status: 'dropped' }));
  await page.click('[data-act="delete-assignment"]');
  await until(page, () => location.hash === '#/homework');
  await settle(page);
  check('Delete: asks first, then deletes it, back to the list', writes(db, 'assignments', 'DELETE').length === 1 && !db.assignments.some((a) => a.id === lesson.id) && /Delete/.test((db.dialogs || []).slice(-1)[0] || ''));
  await page.context().close();

  // The Science project's page: its steps, questions and notes, and its blocks.
  ({ page, db } = await open({ label: 'sci', path: `/#/homework/${SCI}` }));
  check('an assignment: "Science · due Fri Nov 13 · added by Pat · Open"', (await tc(page, '.hw-a .hw-a-meta')) === 'Science · due Fri Nov 13 · added by Pat · Open', await tc(page, '.hw-a .hw-a-meta'));
  check('its stretch question, in its field', (await page.inputValue('form.hw-afields [name="stretch"]')) === 'Which part of the river would you most like to show in detail?');
  check('the editor: given by Pat Lee, tutor (the link\'s label)', /On Jordan's My day since Sun · by Pat Lee, tutor/.test(await tc(page, `${ED} .plan-given`)), await tc(page, `${ED} .plan-given`));
  check('its questions and notes, step by step', same(await texts(page, '.hw-a-qa li'), ['Draft the first half Jordan asked: “Does the poster need a title?” Answer']), JSON.stringify(await texts(page, '.hw-a-qa li')));
  await page.click('.hw-a-qa [data-act="answer"]');
  check('Answer on the assignment: the answer box opens, focused', await page.evaluate(() => document.activeElement && document.activeElement.matches('.hw-a-qa form.hw-note [name="text"]')));
  await page.fill('.hw-a-qa form.hw-note [name="text"]', 'Yes, at the top.');
  await page.click('.hw-a-qa form.hw-note button[type="submit"]');
  await settle(page);
  check('Answer on the assignment: homework_step(answer); shown under the step, by you', same(lastCall(db, 'homework_step').body, { p_step: db.homework_steps[4].id, p_action: 'answer', p_text: 'Yes, at the top.' })
    && /You · Thu Nov 5 3:10pm: “Yes, at the top.”/.test(await tc(page, '.hw-a-qa')) && !(await page.$('.hw-a-qa [data-act="answer"]')), await tc(page, '.hw-a-qa'));
  const ablocks = await texts(page, '.hw-a-blocks li');
  check('its blocks: day, length, with whom, result, his note', ablocks.length === 4 && ablocks.includes('Tue Nov 3 4:35pm · 20 min · with Pat · Step done · Find 2 sources and save their links'), JSON.stringify(ablocks));
  check('the page shows no AI part', !/\bAI\b|Claude|Anthropic/.test(await text(page, 'body')));
  await page.context().close();

  // A moved due date places again from the plan as it is now, not the page's copy: while the date is
  // being typed, Jordan makes a step smaller and moves one with Not today on his phone (plan_rev 7 → 9).
  // His new step and his move are kept; only the steps the new date leaves behind are placed again.
  ({ page, db } = await open({ label: 'sci-due', path: `/#/homework/${SCI}` }));
  {
    const sci = db.assignments.find((a) => a.id === SCI);
    const mine = () => db.homework_steps.filter((s) => s.assignment_id === SCI).sort((a, b) => a.pos - b.pos);
    await page.fill('form.hw-afields [name="due_date"]', '2026-11-12');
    const first = mine().find((s) => s.title === 'Draft the first half');
    mine().filter((s) => s.pos >= first.pos).forEach((s) => { s.pos += 1; });
    db.homework_steps.push(stepRow({ assignment_id: SCI, pos: first.pos - 1, title: 'Write the first sentence', minutes: 10, day: TODAY, source: 'typed', updated_by: KID }));
    Object.assign(mine().find((s) => s.title === 'Draft the second half'), { day: '2026-11-10', moved_from: '2026-11-09' });
    sci.plan_rev += 2;
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));   // held back: the fields are being edited
    await page.click('form.hw-afields button[type="submit"]');
    await settle(page);
    const sent = lastCall(db, 'save_homework_plan').body || {};
    const after = mine();
    check('a moved due date after Jordan changed the plan: sent with plan_rev 9 and his new step; his step and his Not today kept; only the turn-in placed again',
      sent.p_rev === 9 && (sent.p_steps || []).some((x) => x.title === 'Write the first sentence') && after.some((x) => x.title === 'Write the first sentence')
      && after.find((x) => x.title === 'Draft the second half').day === '2026-11-10' && after.find((x) => x.kind === 'turn_in').day === '2026-11-12'
      && /1 step moved: due date changed/.test((await toasts(page)).join(' | ')),
      JSON.stringify([sent.p_rev, (await toasts(page)).join(' | '), after.map((x) => `${x.title}@${x.day}`)]));
  }
  await page.context().close();
  // ... and a change made between that read and the save (plan_rev moves on once more) is refused once,
  // read again and kept: never undone.
  ({ page, db } = await open({ label: 'sci-race', path: `/#/homework/${SCI}`, allowConsole: /status of 400/ }));
  {
    const sci = db.assignments.find((a) => a.id === SCI);
    let raced = false;
    await page.route('**/rest/v1/rpc/save_homework_plan', async (route) => {
      if (route.request().method() === 'POST' && !raced) {
        raced = true;
        const last = db.homework_steps.filter((s) => s.assignment_id === SCI).sort((a, b) => a.pos - b.pos).slice(-1)[0];
        last.pos += 1;
        db.homework_steps.push(stepRow({ assignment_id: SCI, pos: last.pos - 1, title: 'Read it aloud once', minutes: 10, day: '2026-11-09', source: 'typed', updated_by: PAT }));
        sci.plan_rev += 1;
      }
      return route.fallback();
    });
    await page.fill('form.hw-afields [name="due_date"]', '2026-11-12');
    await page.click('form.hw-afields button[type="submit"]');
    await settle(page);
    const saves = calls(db, 'save_homework_plan');
    check('a change landing during the save: refused once (plan_rev), read again, saved with it kept',
      saves.length === 2 && saves[1].body.p_rev === 8 && saves[1].body.p_steps.some((x) => x.title === 'Read it aloud once')
      && db.homework_steps.some((x) => x.assignment_id === SCI && x.title === 'Read it aloud once')
      && db.homework_steps.find((x) => x.assignment_id === SCI && x.kind === 'turn_in').day === '2026-11-12' && /steps? moved: due date changed/.test((await toasts(page)).join(' | ')),
      JSON.stringify([saves.map((c) => c.body.p_rev), (await toasts(page)).join(' | ')]));
  }
  await page.context().close();
  // A step ticked early, then a due date moved before its day: the done step goes without a day (the
  // database keeps it as it is), so the plan can still be saved, from the fields and from the editor.
  {
    const d = fullDb();
    Object.assign(d.homework_steps.find((x) => x.title === 'Draft the second half'), { done_at: at(TODAY, '15:00'), done_by: KID });   // its day: Mon Nov 9
    ({ page, db } = await open({ label: 'early-tick', db: d, path: `/#/homework/${SCI}` }));
    const doneIds = new Set(db.homework_steps.filter((x) => x.assignment_id === SCI && x.done_at).map((x) => x.id));
    await page.fill('form.hw-afields [name="due_date"]', '2026-11-08');
    await page.click('form.hw-afields button[type="submit"]');
    await settle(page);
    const sent = (lastCall(db, 'save_homework_plan').body || {}).p_steps || [];
    const open2 = db.homework_steps.filter((x) => x.assignment_id === SCI && !x.done_at);
    check('a due date moved before a step ticked early: done steps sent without a day; "2 steps moved: due date changed"; nothing open after Sun Nov 8',
      sent.length === 8 && sent.filter((x) => doneIds.has(x.id)).every((x) => x.day === null) && (await toasts(page)).some((x) => x === '2 steps moved: due date changed')
      && open2.every((x) => x.day <= '2026-11-08') && db.homework_steps.find((x) => x.title === 'Draft the second half').day === '2026-11-09',
      JSON.stringify([(await toasts(page)).join(' | '), open2.map((x) => x.day)]));
    const before = calls(db, 'save_homework_plan').length;
    await page.click(`${ED} [data-act="place"]`);
    await settle(page);
    const placed = lastCall(db, 'save_homework_plan').body || {};
    check('... and the editor\'s Place again saves too, its done steps without a day', calls(db, 'save_homework_plan').length === before + 1 && !(await tc(page, `${ED} .plan-msg`))
      && (placed.p_steps || []).filter((x) => doneIds.has(x.id)).length === 4 && placed.p_steps.every((x) => x.day === null), await tc(page, `${ED} .plan-msg`));
    await page.context().close();
  }

  // =====================================================================
  // 5. Sam reads it all, with no buttons
  // =====================================================================
  ({ page, db, log } = await open({ label: 'sam', email: 'sam@example.com' }));
  check('Sam: the same sections, but no tutor links (they are the parents\' only)', same(await secs(page), ['approve', 'check', 'talk', 'qa', 'assignments', 'timeline', 'week', 'points', 'switches'])
    && !(await page.$('.hw-link')), JSON.stringify(await secs(page)));
  check('Sam: Next 3 weeks, each open assignment a link to its page', same(await page.$$eval('[data-sec="timeline"] .plan-tl-row a.plan-tl-name', (as) => as.map((a) => a.getAttribute('href'))),
    ['a5c10000-0000-4000-8000-000000000002', 'a5c10000-0000-4000-8000-000000000003', 'a5c10000-0000-4000-8000-000000000004', SCI].map((id) => `#/homework/${id}`)));
  const samButtons = await page.$$eval('#main button:not([disabled]), #main input:not([disabled]), #main select:not([disabled])', (es) => es.map((e) => e.dataset.act || e.name || e.className));
  check('Sam: no button anywhere on the page (Done (30 days) is a fold, not a button)', samButtons.length === 0, JSON.stringify(samButtons));
  check('Sam: the switches say "Only parents can change these."', /Only parents can change these\./.test(await tc(page, '[data-sec="switches"]')));
  check('Sam: his ask, still with the balance', /balance 118/.test(await tc(page, '.hw-ask')));
  await go(page, `#/homework/${SCI}`);
  check('Sam on an assignment: the teacher\'s text as text, the steps listed, no editor and no fields', !(await page.$('.plan-editor')) && !(await page.$('form.hw-afields'))
    && (await page.$$('.hw-steps-ro li')).length === 8 && (await text(page, '.hw-a-text')).startsWith('Make a poster about a river.\nShow its source'), await text(page, '.hw-a-text'));
  check('Sam on an assignment: its chart above the steps', !!(await page.$('.hw-a [data-ref="chart"] .plan-tl-chart'))
    && await page.evaluate(() => !!(document.querySelector('[data-ref="chart"]').compareDocumentPosition(document.querySelector('.hw-steps-ro')) & Node.DOCUMENT_POSITION_FOLLOWING)));
  await page.context().close();

  // =====================================================================
  // 5b. The coach (0021, docs/v1.3-homework.md §25): Sam, an adult whose box a parent ticked, gets the parents' buttons
  //     for the kids (assignments, the plan editor, To approve, To check, Answer, points and rewards, the routine but its
  //     points); the switches, homework time, tutor links, the AI row, school links and Erase stay the parents'.
  // =====================================================================
  {
    const { withCoachAdult, coachAdultRpc } = require('./mock');
    const RPC21 = Object.assign({}, RPC, { hub_schema_version: () => 21, routine_status: () => ({ points: 0, sections: [], today: null }) }, schoolRpc, coachAdultRpc);
    const enabled = (page) => page.$$eval('#main button:not([disabled]), #main input:not([disabled]), #main select:not([disabled])', (es) => es.map((e) => e.dataset.act || e.name || e.className));
    // Schema 21, the box off: as before, read only; can_coach asked.
    ({ page, db } = await open({ label: 'coach-off', db: withCoachAdult(fullDb()), rpc: RPC21, email: 'sam@example.com' }));
    check('coach, box off (schema 21): Sam still has no button, and the page asked can_coach', (await enabled(page)).length === 0 && calls(db, 'can_coach').length >= 1,
      JSON.stringify(await enabled(page)));
    await page.context().close();
    // Schema 20: can_coach isn't asked at all.
    ({ page, db } = await open({ label: 'coach-20', db: fullDb(), rpc: Object.assign({}, RPC, { hub_schema_version: () => 20, routine_status: () => ({ points: 0, sections: [], today: null }) }), email: 'sam@example.com' }));
    check('coach, schema 20: no can_coach call, no button', calls(db, 'can_coach').length === 0 && (await enabled(page)).length === 0);
    await page.context().close();
    // The box on.
    const cdb = withCoachAdult(withSchool(fullDb()));
    cdb.people.find((p) => p.id === ID.sam).coach = true;
    const cfa = schoolFeedRow({ kid_id: ID.jordan, kind: 'assignments', url_end: 'a1b2', last_ok_at: at(TODAY, '10:23'), last_count: 1, checked: true });
    cdb.school_feeds.push(cfa);
    cdb.school_items.push(schoolItemRow({ feed_id: cfa.id, title: 'Map of the river', subject: 'Science', due_date: '2026-11-12' }));
    ({ page, db } = await open({ label: 'coach-on', db: cdb, rpc: RPC21, email: 'sam@example.com' }));
    const acts = await enabled(page);
    check('the coach: + Assignment, + Lesson, Give points, + Reward, Yes and Not now on his ask, Answer, Looks done, the routine',
      ['add-assignment', 'add-lesson', 'give', 'add-reward', 'yes', 'not-now', 'answer', 'routine-edit'].every((a) => acts.includes(a)), JSON.stringify(acts));
    check('the coach: the switches stay the parents\' (homework on and points disabled), "Only parents change the other switches."',
      !!(await page.$('[data-act="kid-on"][disabled]')) && !!(await page.$('[data-act="points-on"][disabled]'))
      && /Only parents change the other switches\./.test(await tc(page, '[data-sec="switches"]')), await tc(page, '[data-sec="switches"]'));
    check('the coach: no tutor links, no AI row, no school links, no Erase, no points values, no homework time to change',
      !(await page.$('.hw-link')) && !(await page.$('[data-row="links"]')) && !(await page.$('[data-row="erase"]')) && !(await page.$('form[data-form="values"]'))
      && !(await page.$('[data-act="change-time"]')) && !(await page.$('.hw-timelink')));
    check('the coach: his New from school with Add to homework and Hide, and nothing of the links themselves',
      /New from school for Jordan \(1\)/.test(await tc(page, '[data-row="school"]')) && !!(await page.$('[data-row="school"] [data-act="school-item"][data-do="add"]'))
      && !(await page.$('[data-row="school"] .hw-feeds')) && !(await page.$('[data-act="school-now"]')), await tc(page, '[data-row="school"]'));
    await page.click('.hw-ask [data-act="yes"]');
    await settle(page);
    check('the coach says Yes to his ask: decide_reward, as Sam', same(calls(db, 'decide_reward').map((c) => [c.body.p_approve, c.email]), [[true, 'sam@example.com']]),
      JSON.stringify(calls(db, 'decide_reward')));
    await page.click('[data-act="routine-edit"]');
    await sleep(200);
    check('the coach writes the routine, its points field locked: "Only a parent changes the points."', !!(await page.$('input[name="rt_points"][disabled]'))
      && /Only a parent changes the points\./.test(await tc(page, '[data-row="routine"]')), await tc(page, '[data-row="routine"]'));
    await go(page, `#/homework/${SCI}`);
    check('the coach on an assignment: the plan editor and the fields, as a parent has', !!(await page.$('.plan-editor')) && !!(await page.$('form.hw-afields'))
      && !(await page.$('.hw-steps-ro')));
    await page.context().close();
  }

  // =====================================================================
  // 5c. Missing and Graded (0023, docs/v1.3-homework.md §26): on an assignment's page a parent or the coach marks it as the
  //     school's portal says, Missing, or Graded with an optional grade; the list shows it. Only on 23.
  // =====================================================================
  {
    const { withCoachAdult, coachAdultRpc } = require('./mock');
    const base = { routine_status: () => ({ points: 0, sections: [], today: null }) };
    const RPC22m = Object.assign({}, RPC, base, { hub_schema_version: () => 22 }, schoolRpc, coachAdultRpc);
    const RPC23 = Object.assign({}, RPC, base, { hub_schema_version: () => 23 }, schoolRpc, coachAdultRpc);
    const markBtns = (page) => page.$$eval('.hw-a-acts button', (bs) => bs.map((b) => b.dataset.act).filter((a) => /mark-missing|mark-graded|clear-mark/.test(a)));
    // Schema 22: no buttons, no columns asked for.
    ({ page, db, log } = await open({ label: 'marks-22', db: withCoachAdult(withCoach(withSchool(fullDb()))), rpc: RPC22m, path: `/#/homework/${SCI}` }));
    check('marks, schema 22: no Missing or Graded on an assignment', (await markBtns(page)).length === 0, JSON.stringify(await markBtns(page)));
    check('... and the page doesn\'t ask for school_mark', !log.some((l) => /school_mark/.test(l)), JSON.stringify(log.filter((l) => /assignments/.test(l)).slice(0, 2)));
    await page.context().close();
    // Schema 23, a parent.
    const mdb = withCoachAdult(withCoach(withSchool(fullDb())));
    mdb.schoolMarks = true;
    ({ page, db } = await open({ label: 'marks-23', db: mdb, rpc: RPC23, path: `/#/homework/${SCI}` }));
    check('marks, schema 23: Missing and Graded…, no Clear mark while unmarked', same(await markBtns(page), ['mark-missing', 'mark-graded']), JSON.stringify(await markBtns(page)));
    await page.click('[data-act="mark-missing"]');
    await settle(page);
    check('Missing: one update of the two columns, grade null', same(writes(db, 'assignments', 'PATCH').map((w) => w.body), [{ school_mark: 'missing', grade: null }]),
      JSON.stringify(writes(db, 'assignments')));
    check('... "Marked missing: …", the meta says Missing, and Missing gives way to Clear mark',
      (await lastToast(page)) === 'Marked missing: Science project: river poster' && /· Missing$/.test(await tc(page, '.hw-a-meta'))
      && same(await markBtns(page), ['mark-graded', 'clear-mark']), `${await lastToast(page)} | ${await tc(page, '.hw-a-meta')} | ${JSON.stringify(await markBtns(page))}`);
    db.promptText = '  B+  ';
    await page.click('[data-act="mark-graded"]');
    await settle(page);
    check('Graded…: asks for the grade, sends it cleaned', /The grade, as the school shows it/.test((db.dialogs || []).slice(-1)[0] || '')
      && same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { school_mark: 'graded', grade: 'B+' }), JSON.stringify(writes(db, 'assignments').slice(-1)));
    check('... "Graded (B+): …", the meta says "Graded: B+", the button reads Change grade…',
      (await lastToast(page)) === 'Graded (B+): Science project: river poster' && /· Graded: B\+$/.test(await tc(page, '.hw-a-meta'))
      && /Change grade…/.test(await tc(page, '[data-act="mark-graded"]')), `${await lastToast(page)} | ${await tc(page, '.hw-a-meta')}`);
    db.confirm = false;
    await page.click('[data-act="mark-graded"]');
    await settle(page);
    db.confirm = true;
    check('Change grade… cancelled: nothing sent', writes(db, 'assignments', 'PATCH').length === 2);
    db.promptText = '1234567890123456789012';
    await page.click('[data-act="mark-graded"]');
    await settle(page);
    check('a grade over 20 characters: "That grade is too long", nothing sent', /That grade is too long/.test(await lastToast(page)) && writes(db, 'assignments', 'PATCH').length === 2,
      await lastToast(page));
    db.promptText = '';
    await go(page, '#/homework');
    check('the list: the row says "Graded: B+"', (await texts(page, '.hw-arow .hw-mark-graded')).includes('Graded: B+'), JSON.stringify(await texts(page, '.hw-mark')));
    await go(page, `#/homework/${SCI}`);
    await page.click('[data-act="clear-mark"]');
    await settle(page);
    check('Clear mark: both columns null, "Mark cleared: …", the list without a mark',
      same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { school_mark: null, grade: null }) && (await lastToast(page)) === 'Mark cleared: Science project: river poster'
      && !/Missing|Graded/.test(await tc(page, '.hw-a-meta')), `${await lastToast(page)} | ${await tc(page, '.hw-a-meta')}`);
    db.promptText = '';
    await page.click('[data-act="mark-graded"]');
    await settle(page);
    check('Graded… with the grade left empty: "Graded" alone', same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { school_mark: 'graded', grade: null })
      && (await lastToast(page)) === 'Graded: Science project: river poster' && /· Graded$/.test(await tc(page, '.hw-a-meta')), await lastToast(page));
    await page.context().close();
    // Schema 23, Sam: not the coach, no buttons; the coach, the buttons.
    const sdb = withCoachAdult(withCoach(withSchool(fullDb())));
    sdb.schoolMarks = true;
    ({ page, db } = await open({ label: 'marks-sam', db: sdb, rpc: RPC23, email: 'sam@example.com', path: `/#/homework/${SCI}` }));
    check('marks, Sam (not the coach): no Missing or Graded', (await markBtns(page)).length === 0);
    await page.context().close();
    const cdb = withCoachAdult(withCoach(withSchool(fullDb())));
    cdb.schoolMarks = true;
    cdb.people.find((p) => p.id === ID.sam).coach = true;
    ({ page, db } = await open({ label: 'marks-coach', db: cdb, rpc: RPC23, email: 'sam@example.com', path: `/#/homework/${SCI}` }));
    check('marks, the coach: Missing and Graded…', same(await markBtns(page), ['mark-missing', 'mark-graded']), JSON.stringify(await markBtns(page)));
    await page.click('[data-act="mark-missing"]');
    await settle(page);
    check('... and he marks it missing, as Sam', db.assignments.find((a) => a.id === SCI).school_mark === 'missing' && db.assignments.find((a) => a.id === SCI).updated_by === 'sam@example.com');
    await page.context().close();
  }

  // =====================================================================
  // 5d. A count (0026, docs/v1.3-homework.md §27): on an assignment's page a parent or the coach sets how many ("7"), moves
  //     it −1 / +1 (only from the count the page showed), changes it or takes it off; reaching it is done (the trigger);
  //     the list says "2 of 7". Only on 26.
  // =====================================================================
  {
    const { withCoachAdult, coachAdultRpc } = require('./mock');
    const base = { routine_status: () => ({ points: 0, sections: [], today: null }) };
    const RPC25c = Object.assign({}, RPC, base, { hub_schema_version: () => 25 }, schoolRpc, coachAdultRpc);
    const RPC26 = Object.assign({}, RPC, base, { hub_schema_version: () => 26 }, schoolRpc, coachAdultRpc);
    const countBtns = (page) => page.$$eval('.hw-count-acts button', (bs) => bs.map((b) => `${b.dataset.act}${b.disabled ? ' (off)' : ''}`));
    const sci = (db) => db.assignments.find((a) => a.id === SCI);
    // Schema 25: no Count…, no columns asked for.
    ({ page, db, log } = await open({ label: 'count-25', db: withCoachAdult(withCoach(withSchool(fullDb()))), rpc: RPC25c, path: `/#/homework/${SCI}` }));
    check('count, schema 25: no Count… on an assignment', (await countBtns(page)).length === 0, JSON.stringify(await countBtns(page)));
    check('... and the page doesn\'t ask for count_goal', !log.some((l) => /count_goal/.test(l)), JSON.stringify(log.filter((l) => /assignments/.test(l)).slice(0, 2)));
    await page.context().close();
    // Schema 26, a parent.
    const kdb = withCoachAdult(withCoach(withSchool(fullDb())));
    kdb.schoolMarks = true;
    kdb.counts = true;
    ({ page, db } = await open({ label: 'count-26', db: kdb, rpc: RPC26, path: `/#/homework/${SCI}` }));
    check('count, schema 26: Count… while there is none', same(await countBtns(page), ['set-count']), JSON.stringify(await countBtns(page)));
    db.promptText = 'seven';
    await page.click('[data-act="set-count"]');
    await settle(page);
    check('Count… with a word: "Type a whole number from 1 to 200.", nothing sent', /Type a whole number from 1 to 200/.test(await lastToast(page))
      && !writes(db, 'assignments', 'PATCH').length, await lastToast(page));
    db.promptText = ' 7 ';
    await page.click('[data-act="set-count"]');
    await settle(page);
    check('Count… 7: asks how many, one update of the two columns, "Count set: 0 of 7"', /How many to do\?/.test((db.dialogs || []).slice(-1)[0] || '')
      && same(writes(db, 'assignments', 'PATCH').map((w) => w.body), [{ count_goal: 7, count_done: 0 }]) && (await lastToast(page)) === 'Count set: 0 of 7',
      `${await lastToast(page)} ${JSON.stringify(writes(db, 'assignments'))}`);
    check('... "0 of 7 done", −1 off, +1, Change count…, Take count off', (await tc(page, '.hw-count-big')) === '0 of 7 done'
      && same(await countBtns(page), ['count-minus (off)', 'count-plus', 'set-count', 'clear-count']), JSON.stringify(await countBtns(page)));
    await page.click('[data-act="count-plus"]');
    await settle(page);
    await page.click('[data-act="count-plus"]');
    await settle(page);
    check('+1 twice: "2 of 7 done", each from the count shown', (await tc(page, '.hw-count-big')) === '2 of 7 done' && sci(db).count_done === 2
      && same(writes(db, 'assignments', 'PATCH').slice(-2).map((w) => w.body), [{ count_done: 1 }, { count_done: 2 }])
      && /count_done=eq\.1/.test(writes(db, 'assignments', 'PATCH').slice(-1)[0].query || writes(db, 'assignments', 'PATCH').slice(-1)[0].url || ''),
      JSON.stringify(writes(db, 'assignments', 'PATCH').slice(-1)));
    // His +1 on My day meanwhile: the page's next +1 is from an old count, and changes nothing.
    sci(db).count_done = 3;
    await page.click('[data-act="count-plus"]');
    await settle(page);
    check('+1 behind his own +1: "the count changed meanwhile", nothing changed', /the count changed meanwhile/.test(await lastToast(page)) && sci(db).count_done === 3, await lastToast(page));
    await go(page, '#/homework');
    check('the list: the row says "3 of 7"', (await texts(page, '.hw-arow .hw-count')).includes('3 of 7'), JSON.stringify(await texts(page, '.hw-mark')));
    await go(page, `#/homework/${SCI}`);
    db.promptText = '4';
    await page.click('[data-act="set-count"]');
    await settle(page);
    check('Change count… to 4: "Count set: 3 of 4"', (await lastToast(page)) === 'Count set: 3 of 4' && same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { count_goal: 4, count_done: 3 }));
    await page.click('[data-act="count-plus"]');
    await settle(page);
    check('+1 to 4 of 4: "4 of 4: done", the assignment done, +1 off', (await lastToast(page)) === '4 of 4: done' && sci(db).status === 'done'
      && (await tc(page, '.hw-count-big')) === '4 of 4 done' && (await countBtns(page)).includes('count-plus (off)'), `${await lastToast(page)} ${sci(db).status}`);
    await page.click('[data-act="count-minus"]');
    await settle(page);
    check('−1: "3 of 4", open again', (await lastToast(page)) === '3 of 4' && sci(db).status === 'open', `${await lastToast(page)} ${sci(db).status}`);
    db.confirm = false;
    await page.click('[data-act="clear-count"]');
    await settle(page);
    db.confirm = true;
    check('Take count off, cancelled: nothing sent', sci(db).count_goal === 4);
    await page.click('[data-act="clear-count"]');
    await settle(page);
    check('Take count off: both columns back (null, 0), "Count taken off: …", Count… again', same(writes(db, 'assignments', 'PATCH').slice(-1)[0].body, { count_goal: null, count_done: 0 })
      && (await lastToast(page)) === 'Count taken off: Science project: river poster' && same(await countBtns(page), ['set-count']), await lastToast(page));
    check('a count: no sideways scroll at this size', await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth));
    await page.context().close();
    // Sam (not the coach): no buttons; the coach: the buttons.
    const sdb = withCoachAdult(withCoach(withSchool(fullDb())));
    sdb.counts = true;
    ({ page, db } = await open({ label: 'count-sam', db: sdb, rpc: RPC26, email: 'sam@example.com', path: `/#/homework/${SCI}` }));
    check('count, Sam (not the coach): no Count…', (await countBtns(page)).length === 0);
    await page.context().close();
    const cdb = withCoachAdult(withCoach(withSchool(fullDb())));
    cdb.counts = true;
    cdb.people.find((p) => p.id === ID.sam).coach = true;
    ({ page, db } = await open({ label: 'count-coach', db: cdb, rpc: RPC26, email: 'sam@example.com', path: `/#/homework/${SCI}` }));
    check('count, the coach: Count…', same(await countBtns(page), ['set-count']), JSON.stringify(await countBtns(page)));
    await page.context().close();
  }

  // =====================================================================
  // 5e. Take points (0028, docs/v1.3-homework.md §28): beside Give points on 28, for a parent and the coach; the dialog
  //     says how many are free; take_points with a reason and a new key; "−5 Taken · reason" in Recent; more than
  //     free refused in the database's words. On 27: no button.
  // =====================================================================
  {
    const { withCoachAdult, coachAdultRpc } = require('./mock');
    const base = { routine_status: () => ({ points: 0, sections: [], today: null }) };
    const RPC27t = Object.assign({}, RPC, base, { hub_schema_version: () => 27 }, schoolRpc, coachAdultRpc);
    const RPC28 = Object.assign({}, RPC, base, { hub_schema_version: () => 28 }, schoolRpc, coachAdultRpc);
    ({ page, db } = await open({ label: 'take-27', db: withCoachAdult(withCoach(withSchool(fullDb()))), rpc: RPC27t, path: '/#/homework' }));
    await page.waitForSelector('[data-act="give"]');
    check('take points, schema 27: Give points, no Take points', !(await page.$('[data-act="take"]')));
    await page.context().close();
    const tdb = withCoachAdult(withCoach(withSchool(fullDb())));
    tdb.schoolMarks = true;
    tdb.counts = true;
    tdb.take = true;
    ({ page, db } = await open({ label: 'take-28', db: tdb, rpc: RPC28, path: '/#/homework', allowConsole: /status of 400/ }));
    await page.waitForSelector('[data-act="take"]');
    const bal = db.points_ledger.filter((l) => l.kid_id === ID.jordan).reduce((n, l) => n + l.delta, 0);
    const held = db.reward_asks.filter((x) => x.kid_id === ID.jordan && x.status === 'waiting').reduce((n, x) => n + x.cost, 0);
    const free = bal - held;
    check('take points, schema 28: Take points beside Give points', same(await page.$$eval('[data-sec="points"] .hw-adds button', (bs) => bs.map((b) => b.dataset.act)), ['give', 'take', 'add-reward']),
      JSON.stringify(await page.$$eval('[data-sec="points"] .hw-adds button', (bs) => bs.map((b) => b.dataset.act))));
    await page.click('[data-act="take"]');
    check('the dialog: "Take points from Jordan", the free points and where the reason shows', (await tc(page, '#formDialog form.hw-take h3, #formDialog form.hw-take .d-title')).includes('Take points from Jordan')
      || /Take points from Jordan/.test(await tc(page, '#formDialog form.hw-take')));
    check(`... "${free} points are free to take"`, (await tc(page, '#formDialog form.hw-take')).includes(`${free} points are free to take`) && /He sees the reason on his My day/.test(await tc(page, '#formDialog form.hw-take')),
      await tc(page, '#formDialog form.hw-take'));
    await page.fill('#formDialog form.hw-take [name="points"]', '5');
    await page.click('#formDialog form.hw-take button[type="submit"]');
    await settle(page);
    check('no reason: "Say why the points come off.", no call', (await tc(page, '#formDialog form.hw-take .form-error')) === 'Say why the points come off.' && !calls(db, 'take_points').length);
    await page.fill('#formDialog form.hw-take [name="note"]', 'Phone at the dinner table');
    await page.click('#formDialog form.hw-take button[type="submit"]');
    await settle(page);
    const took = lastCall(db, 'take_points').body || {};
    check('Take: take_points(kid, 5, the reason, a new key); the dialog closes; "−5 for Jordan"', took.p_kid === ID.jordan && took.p_points === 5 && took.p_note === 'Phone at the dinner table'
      && UUID.test(took.p_key || '') && !(await dialogOpen(page)) && (await lastToast(page)) === '−5 for Jordan', JSON.stringify(took));
    check('... Recent: "−5 Taken · Phone at the dinner table · today", and the balance 5 less', (await texts(page, '.hw-ledger li .hw-ledger-line'))[0] === '−5 Taken · Phone at the dinner table · today'
      && (await tc(page, '.hw-points-line')).startsWith(`${bal - 5} ·`), JSON.stringify((await texts(page, '.hw-ledger li .hw-ledger-line')).slice(0, 2)));
    check('... no Void on a taken entry (Give points puts points back)', !(await page.$('.hw-ledger li:first-child [data-act="void"]')));
    await page.click('[data-act="take"]');
    await page.fill('#formDialog form.hw-take [name="points"]', String(Math.min(200, free - 5 + 1)));
    await page.fill('#formDialog form.hw-take [name="note"]', 'Too many');
    await page.click('#formDialog form.hw-take button[type="submit"]');
    await settle(page);
    const err = await tc(page, '#formDialog form.hw-take .form-error');
    check('more than his free points: refused in the database\'s words, nothing taken', /are free to take|no free points/.test(err) && (await dialogOpen(page))
      && db.points_ledger.filter((l) => l.kind === 'taken').length === 1, err);
    await page.context().close();
    // The coach has it too.
    const cdb = withCoachAdult(withCoach(withSchool(fullDb())));
    cdb.take = true;
    cdb.people.find((p) => p.id === ID.sam).coach = true;
    ({ page, db } = await open({ label: 'take-coach', db: cdb, rpc: RPC28, email: 'sam@example.com', path: '/#/homework' }));
    await page.waitForSelector('[data-act="give"]');
    check('take points: the coach has Take points too', !!(await page.$('[data-act="take"]')));
    await page.context().close();
  }

  // =====================================================================
  // 6. A hostile title and text are drawn as text; two kids
  // =====================================================================
  const evil = fullDb();
  evil.people.push(person('f00d0000-0000-4000-8000-000000000016', 'Riley Example', 'kid', '#0891b2', 6));
  evil.homework_kids.push(hwKidRow({ kid_id: 'f00d0000-0000-4000-8000-000000000016' }));
  const bad = assignmentRow({ kid_id: ID.jordan, title: '<img src=x onerror="window.__pwned=1">', subject: '<b>Art</b>', due_date: '2026-11-10',
    details: '<script>window.__pwned=2</script>\n<a href="javascript:alert(1)">rubric</a>', stretch: '"><img src=x onerror=window.__pwned=3>' });
  evil.assignments.push(bad);
  evil.homework_steps.push(stepRow({ assignment_id: bad.id, title: '<i>step</i>', day: '2026-11-09', question: '<img src=y onerror=window.__pwned=4>', question_at: at(TODAY, '14:00') }));
  ({ page, db } = await open({ label: 'evil', db: evil }));
  check('a hostile title, class and question show as text', (await texts(page, '.hw-arow-title')).includes('<img src=x onerror="window.__pwned=1">')
    && (await tc(page, '[data-sec="qa"]')).includes('<img src=y onerror=window.__pwned=4>') && !(await page.evaluate(() => window.__pwned)));
  check('... and in Next 3 weeks: the title and class as text, no element made from them', (await texts(page, '[data-sec="timeline"] .plan-tl-title')).includes('<img src=x onerror="window.__pwned=1">')
    && (await texts(page, '[data-sec="timeline"] .plan-tl-sub')).some((t) => t.startsWith('<b>Art</b> · ')) && !(await page.$('[data-sec="timeline"] img, [data-sec="timeline"] b'))
    && !(await page.evaluate(() => window.__pwned)), JSON.stringify(await texts(page, '[data-sec="timeline"] .plan-tl-sub')));
  check('two kids: a kid picker, Jordan first', same(await page.$$eval('select[name="kid"] option', (os) => os.map((o) => o.textContent)), ['Jordan', 'Riley']));
  await go(page, `#/homework/${bad.id}`);
  check('a hostile teacher\'s text and stretch question stay text in their fields', (await page.inputValue('form.hw-afields [name="details"]')).startsWith('<script>')
    && !(await page.evaluate(() => window.__pwned)) && !(await page.$('.hw-a a[href^="javascript"]')));
  await go(page, '#/homework');
  await page.selectOption('select[name="kid"]', 'f00d0000-0000-4000-8000-000000000016');
  await settle(page);
  check('picking Riley shows his homework', (await tc(page, '.hw-kidline')).startsWith('Riley · 0 points · No homework time set'), await tc(page, '.hw-kidline'));
  await go(page, `#/homework/${SCI}`);
  check('Jordan\'s assignment opened while Riley is picked: it opens, as Jordan\'s', (await text(page, '.hw-a h1')) === 'Science project: river poster');
  await go(page, '#/homework');
  check('and the list is Jordan\'s again', (await tc(page, '.hw-kidline')).startsWith('Jordan ·') && (await page.inputValue('select[name="kid"]')) === ID.jordan);
  await page.context().close();

  // =====================================================================
  // 7. A failed read; an unknown assignment
  // =====================================================================
  const failing = fullDb();
  failing.hwFail = { homework_week: { __status: 500, body: { code: 'XX000', message: 'Database restarting', details: null, hint: null } } };
  ({ page, db } = await open({ label: 'fail', db: failing, allowConsole: /status of 500/ }));
  check('the week can\'t be read: the page still draws, This week says so', /couldn't be loaded/.test(await tc(page, '[data-sec="week"]')) && !!(await page.$('.hw-ask')), await tc(page, '[data-sec="week"]'));
  await go(page, '#/homework/a5c10000-0000-4000-8000-0000000000ff');
  check('an unknown assignment: says so, with the way back', /isn't on the list/.test(await tc(page, '.hw-a')) && !!(await page.$('.hw-a a.back')), await tc(page, '.hw-a'));
  await page.context().close();

  // =====================================================================
  // 8. Phones and desktops, light and dark
  // =====================================================================
  for (const [size, ctxOpts] of [['phone', phone], ['desktop', { viewport: { width: 1280, height: 900 } }]]) {
    for (const scheme of ['light', 'dark']) {
      ({ page } = await open({ label: `shot-${size}-${scheme}`, ctx: Object.assign({ colorScheme: scheme }, ctxOpts) }));
      check(`${size} (${scheme}): no sideways scroll`, await noSideScroll(page));
      if (size === 'phone') {
        const small = await page.$$eval('#main button, #main a.btn, #main .hw-arow, #main select, #main input[type="checkbox"]',
          (els) => els.filter((e) => e.offsetParent).map((e) => { const t = e.matches('input[type="checkbox"]') ? e.closest('label') : e; const r = t.getBoundingClientRect(); return [e.dataset.act || e.className, Math.round(r.width), Math.round(r.height)]; })
            .filter(([, wd, ht]) => wd < 44 || ht < 44));
        check(`phone (${scheme}): every tap target is at least 44px`, !small.length, JSON.stringify(small.slice(0, 5)));
        check(`phone (${scheme}): Homework is under More, not in the bottom bar`, !(await page.$('.bottombar a[data-tab="homework"]')));
      }
      await page.evaluate(() => { document.activeElement.blur(); window.scrollTo(0, 0); });
      await page.screenshot({ path: SHOTS + `homework-${size}-${scheme}.png`, fullPage: true });
      if (scheme === 'light') {
        await go(page, `#/homework/${SCI}`);
        check(`${size}: an assignment has no sideways scroll`, await noSideScroll(page));
        await page.screenshot({ path: SHOTS + `homework-${size}-assignment.png`, fullPage: true });
      }
      await page.context().close();
    }
  }

  // =====================================================================
  // 9. School links (schema 6, 0006; docs/v1.3-homework.md §11, §12.8)
  // =====================================================================
  // The made-up school's host is academy.school.example (the database's .myschoolapp.com, replaced in tests).
  const RPC6 = Object.assign({}, RPC, { hub_schema_version: () => 6 }, schoolRpc);
  const SECRET = 'SECRETMARKER7f3a';
  const LINK = (z) => `academy.school.example/podium/feed/iCal.aspx?z=${z}`;
  const FEED = (f) => `[data-row="school"] .hw-feed[data-feed="${f}"]`;
  const LAB = 'a5c10000-0000-4000-8000-000000000006';
  const schoolDb = () => {
    const d = withSchool(fullDb());
    d.assignments.push(assignmentRow({ id: LAB, kid_id: ID.jordan, added_by: 'school', title: 'Lab report', subject: 'Biology',
      due_date: '2026-11-20', created_by: 'Jordan Example (My day)', updated_by: 'Jordan Example (My day)' }));
    return d;
  };
  const pageKeeps = async (page) => page.evaluate(() => {
    const all = [document.documentElement.outerHTML, location.href, document.title, [...document.querySelectorAll('input, textarea')].map((i) => i.value).join(' ')];
    try { all.push(JSON.stringify(Object.assign({}, localStorage)), JSON.stringify(Object.assign({}, sessionStorage))); } catch (e) { all.push('storage?'); }
    return all.join('\n');
  });
  {
    // Schema 5: no row, no request.
    ({ page, db } = await open({ label: 'school-5', db: withSchool(fullDb()) }));
    check('schema 5: no School links row and no school_feed_status request', !(await page.$('[data-row="school"]')) && !calls(db, 'school_feed_status').length
      && !!(await page.$('[data-row="links"]')), JSON.stringify(calls(db, 'school_feed_status')));
    await page.context().close();
  }
  {
    // The refused links below come back as 400 (22023), which Chrome logs.
    ({ page, db } = await open({ label: 'school', db: schoolDb(), rpc: RPC6, allowConsole: /status of 400/ }));
    const said = [];
    page.on('console', (m) => said.push(m.text()));
    check('schema 6: school_feed_status read once, for Jordan', same(calls(db, 'school_feed_status').map((c) => c.body), [{ p_kid: ID.jordan }]),
      JSON.stringify(calls(db, 'school_feed_status').map((c) => c.body)));
    // PR B puts the AI planner's row between the tutor links and the school links.
    check('School links: a row of the switches, after the tutor links and the AI planner, before Erase', same(await page.$$eval('[data-sec="switches"] .hw-switch-row', (rs) => rs.map((r) => r.dataset.row)),
      ['kid', 'points', 'time', 'links', 'ai', 'school', 'erase']), JSON.stringify(await page.$$eval('[data-sec="switches"] .hw-switch-row', (rs) => rs.map((r) => r.dataset.row))));
    check('School links: what it does, and that a link is never shown again', /Home Hub reads them every hour/.test(await tc(page, '[data-row="school"] .hw-switch-line'))
      && /never shown again/.test(await tc(page, '[data-row="school"] .hw-switch-line')), await tc(page, '[data-row="school"] .hw-switch-line'));
    check('the three links, each "Not added" with Add link: Assignments, Schedule, Games/Practices; no Check now, no date check',
      same(await texts(page, '[data-row="school"] .hw-feed .hw-feed-name'), ['Assignments', 'Schedule', 'Games/Practices'])
      && same(await texts(page, '[data-row="school"] .hw-feed .hw-feed-state'), ['Not added', 'Not added', 'Not added'])
      && same(await texts(page, '[data-row="school"] .hw-feed button'), ['Add link', 'Add link', 'Add link'])
      && !(await page.$('[data-act="school-now"]')) && !(await page.$('[data-ref="school-check"]')), await tc(page, '[data-row="school"]'));
    check('each link says what it becomes: his homework, marked from school; busy time',
      same(await texts(page, '[data-row="school"] .hw-feed .hw-feed-what'), ['Jordan\'s assignments, as homework marked "from school"', 'His classes, as busy time', 'Games and practices, as busy time']),
      JSON.stringify(await texts(page, '[data-row="school"] .hw-feed .hw-feed-what')));
    const how = await tc(page, '[data-row="school"] details.hw-school-how');
    check('How to copy a link: folded, the plain steps on a parent\'s own login (the feed button, WebCal Feed for External Calendar, Individual Filter Feeds, Copy Link Address), the 2 months and 12 months, up to an hour',
      !(await page.$eval('[data-row="school"] details.hw-school-how', (d) => d.open)) && (await tc(page, '[data-row="school"] details.hw-school-how summary')) === 'How to copy a link'
      && /your own parent login/.test(how) && /Jordan's Calendars/.test(how) && /WebCal Feed for External Calendar/.test(how) && /Individual Filter Feeds/.test(how)
      && /right-click Assignments and choose Copy Link Address/.test(how) && /Check now, and check the dates/.test(how) && /past 2 months and the next 12/.test(how)
      && /up to an hour/.test(how) && /anyone who has it can read/.test(how) && (await page.$$('[data-row="school"] details.hw-school-how ol li')).length === 5, how);
    check('"from school" on an assignment made from school', (await texts(page, '.hw-arows .hw-arow-sub')).includes('Biology · due Fri Nov 20 · from school'), JSON.stringify(await texts(page, '.hw-arows .hw-arow-sub')));

    // ---- Add link: the form, the checks before anything is sent, a refusal from the database
    await page.click('[data-row="school"] details.hw-school-how summary');
    await page.click(`${FEED('assignments')} [data-act="school-add"]`);
    check('the how-to, opened, stays open when Add link opens the box beside it', await page.$eval('[data-row="school"] details.hw-school-how', (d) => d.open).catch(() => false));
    const input = `${FEED('assignments')} form[data-form="school"] input[name="url"]`;
    const attrs = await page.$eval(input, (i) => ({ type: i.type, ac: i.getAttribute('autocomplete'), cap: i.getAttribute('autocapitalize'), sp: i.getAttribute('spellcheck'), max: i.maxLength,
      focus: document.activeElement === i, label: i.closest('label').querySelector('span').textContent })).catch(() => null);
    check('Add link: a box for the link (a url field, no autocomplete, no autocapitalize, no spellcheck, at most 500), focused',
      !!attrs && attrs.type === 'url' && attrs.ac === 'off' && attrs.cap === 'off' && attrs.sp === 'false' && attrs.max === 500 && attrs.focus && attrs.label === 'Paste the Assignments link', JSON.stringify(attrs));
    const formErr = `${FEED('assignments')} form[data-form="school"] .form-error`;
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await sleep(150);
    check('an empty box: "Paste the link first." and nothing sent', (await tc(page, formErr)) === 'Paste the link first.' && !calls(db, 'set_school_feed').length, await tc(page, formErr));
    await page.fill(input, `http://${LINK(SECRET)}`);
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await sleep(150);
    check('an http:// link: refused on the page, nothing sent', /^That isn't a calendar feed link/.test(await tc(page, formErr)) && !calls(db, 'set_school_feed').length, await tc(page, formErr));
    // A window focus while the link is in the box: no read, the box kept.
    const reads = calls(db, 'school_feed_status').length;
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await sleep(400);
    check('a window focus while a link is in the box: no read, the box kept', calls(db, 'school_feed_status').length === reads && (await page.inputValue(input).catch(() => '')) === `http://${LINK(SECRET)}`);
    await page.fill(input, `https://calendar.example.com/podium/feed/iCal.aspx?z=${SECRET}`);
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await until(page, () => !document.querySelector('#main [aria-busy="true"]') && !!document.querySelector('[data-row="school"] form[data-form="school"] .form-error:not([hidden])'));
    check('a link on another host: the database refuses it in its own words, and the form says so (still open, nothing saved)',
      calls(db, 'set_school_feed').length === 1 && (await tc(page, formErr)) === "That isn't a school calendar link. Copy it from the calendar's feed button: it starts with webcal:// or https:// and has /podium/feed/iCal.aspx?z= in it."
      && !!(await page.$(input)) && !db.school_feeds.length, await tc(page, formErr));

    // ---- Saved: webcal:// sent as https://; never shown back
    await page.fill(input, `  webcal://${LINK(SECRET)}  `);
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await settle(page);
    const feedA = () => db.school_feeds.find((f) => f.kind === 'assignments');
    check('Save: set_school_feed(kid, assignments, the link with webcal:// as https://, trimmed)', same(lastCall(db, 'set_school_feed').body,
      { p_kid: ID.jordan, p_kind: 'assignments', p_url: `https://${LINK(SECRET)}` }) && db.school_feeds.length === 1 && schoolUrlOf(db, feedA().id) === `https://${LINK(SECRET)}`,
    JSON.stringify(lastCall(db, 'set_school_feed').body));
    check('... "Assignments link saved. Home Hub reads it within the hour.", the status read again', (await lastToast(page)) === 'Assignments link saved. Home Hub reads it within the hour.'
      && calls(db, 'school_feed_status').length === reads + 1, await lastToast(page));
    check('... the link: "Added · first read within the hour", its host and last 4 characters ("academy.school.example …f3a" style), Replace, Pause and Remove; no box',
      (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Added · first read within the hour' && (await tc(page, `${FEED('assignments')} .hw-feed-link`)) === 'academy.school.example …7f3a'
      && same(await texts(page, `${FEED('assignments')} button`), ['Replace', 'Pause', 'Remove']) && !(await page.$(input)), await tc(page, FEED('assignments')));
    check('... Check now, and "Check the dates" waiting for the first read', !!(await page.$('[data-row="school"] [data-act="school-now"]'))
      && /Once the Assignments link is read, its next 5 items show here/.test(await tc(page, '[data-ref="school-check"]'))
      && /nothing from it reaches Jordan or Pat/.test(await tc(page, '[data-ref="school-check"]')) && !(await page.$('[data-ref="school-check"] button')), await tc(page, '[data-ref="school-check"]'));
    check('the link is never shown back: not in the page, its boxes, its address, its storage, a toast or the console', !(await pageKeeps(page)).includes(SECRET) && !(await pageKeeps(page)).includes('storage?')
      && !(await toasts(page)).some((x) => x.includes(SECRET)) && !said.some((x) => x.includes(SECRET)), said.filter((x) => x.includes(SECRET)).join(' | ') || 'in the page');

    // ---- Check now: hub-jobs' school action, as the parent; what it read
    db.schoolRead = (d, f) => {
      if (f.kind !== 'assignments' || d.school_items.length) return;
      const I = (o) => d.school_items.push(schoolItemRow(Object.assign({ feed_id: f.id }, o)));
      I({ id: '5c100000-0000-4000-8000-000000000001', title: 'Read chapter 5', subject: 'History', first_day: '2026-11-02', last_day: '2026-11-06', due_date: '2026-11-06' });
      I({ id: '5c100000-0000-4000-8000-000000000002', title: 'Lab report', subject: 'Biology', first_day: '2026-11-13', last_day: '2026-11-20', due_date: '2026-11-20' });
      I({ id: '5c100000-0000-4000-8000-000000000003', title: 'Map quiz', subject: 'Geography', first_day: '2026-11-09', last_day: '2026-11-09', due_date: '2026-11-09' });
    };
    await page.click('[data-row="school"] [data-act="school-now"]');
    await settle(page);
    const job = (db.functionCalls || []).filter((c) => c.path === '/functions/v1/hub-jobs');
    check('Check now: hub-jobs {action: school} as Alex, then the status read again', job.length === 1 && same(job[0].body, { action: 'school' }) && job[0].email === 'alex@example.com'
      && calls(db, 'school_feed_status').length === reads + 2, JSON.stringify(job));
    check('... "Checked 1 link · 3 items"; the link "Last read today 3:10pm · 3 items"', (await lastToast(page)) === 'Checked 1 link · 3 items'
      && (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Last read today 3:10pm · 3 items', `${await lastToast(page)} | ${await tc(page, `${FEED('assignments')} .hw-feed-state`)}`);

    // ---- The first-import check
    const chk = '[data-ref="school-check"]';
    check('Check the dates: the next items, soonest first, with Looks right, Use the first date and One day off; until then nothing for him',
      same(await texts(page, `${chk} .hw-school-items li`), ['History · Read chapter 5 · due Fri Nov 6', 'Geography · Map quiz · due Mon Nov 9', 'Biology · Lab report · due Fri Nov 20'])
      && same(await texts(page, `${chk} button`), ['Looks right', 'Use the first date', 'One day off']) && /Is this what Blackbaud shows\?/.test(await tc(page, chk))
      && !(await page.$('[data-keep="new"]')), await tc(page, chk));
    await page.click(`${chk} [data-act="school-off"]`);
    check('One day off: "Blackbaud shows each one:" A day earlier, A day later', same(await texts(page, `${chk} button`), ['Looks right', 'Use the first date', 'A day earlier', 'A day later'])
      && /Blackbaud shows each one:/.test(await tc(page, chk)) && !calls(db, 'check_school_feed').length, await tc(page, chk));
    await page.click(`${chk} button:text-is("A day earlier")`);
    await settle(page);
    check('A day earlier: check_school_feed(the link, end, -1); "Dates checked. Jordan\'s New from school shows them now."', same(lastCall(db, 'check_school_feed').body,
      { p_feed: feedA().id, p_date_rule: 'end', p_date_shift: -1 }) && (await lastToast(page)) === "Dates checked. Jordan's New from school shows them now."
      && !(await page.$(chk)) && feedA().checked, JSON.stringify(lastCall(db, 'check_school_feed').body));

    // ---- What is new for him: Add to homework, Hide; Show what he hid
    const nw = '[data-row="school"] details[data-keep="new"]';
    const folded = !(await page.$eval(nw, (d) => d.open));
    await page.click(`${nw} summary`);
    check('New from school for Jordan (3), folded: each item a day earlier now, with Add to homework and Hide', (await tc(page, `${nw} summary`)) === 'New from school for Jordan (3)'
      && folded && same(await texts(page, `${nw} .hw-school-row > span:first-child`), ['History · Read chapter 5 · due Thu Nov 5', 'Geography · Map quiz · due Sun Nov 8', 'Biology · Lab report · due Thu Nov 19'])
      && same(await texts(page, `${nw} .hw-school-row:first-child button`), ['Add to homework', 'Hide']), await tc(page, nw));
    await page.click(`${nw} [data-item="5c100000-0000-4000-8000-000000000003"][data-do="hide"]`);
    await settle(page);
    check('Hide: school_item_action(item, hide); "Hidden from Jordan\'s list: Map quiz"; the fold stays open', same(lastCall(db, 'school_item_action').body,
      { p_item: '5c100000-0000-4000-8000-000000000003', p_action: 'hide' }) && (await lastToast(page)) === "Hidden from Jordan's list: Map quiz"
      && (await page.$eval(nw, (d) => d.open)) && (await tc(page, `${nw} summary`)) === 'New from school for Jordan (2)', await lastToast(page));
    const hid = '[data-row="school"] details[data-keep="hidden"]';
    check('... Hidden from Jordan\'s list (1), with Show', (await tc(page, `${hid} summary`)) === "Hidden from Jordan's list (1)"
      && same(await page.$$eval(`${hid} button`, (bs) => bs.map((b) => b.textContent)), ['Show']));
    await page.click(`${hid} summary`);
    await page.click(`${hid} [data-do="show"]`);
    await settle(page);
    check('Show: school_item_action(item, show); "Back on Jordan\'s New from school: Map quiz"', same(lastCall(db, 'school_item_action').body,
      { p_item: '5c100000-0000-4000-8000-000000000003', p_action: 'show' }) && (await lastToast(page)) === "Back on Jordan's New from school: Map quiz" && !(await page.$(hid)));
    await page.click(`${nw} [data-item="5c100000-0000-4000-8000-000000000001"][data-do="add"]`);
    await settle(page);
    const made = db.assignments.find((a) => a.title === 'Read chapter 5');
    check('Add to homework: school_item_action(item, add); an assignment from school, due Thu Nov 5, by Alex; "On Jordan\'s homework: Read chapter 5"',
      same(lastCall(db, 'school_item_action').body, { p_item: '5c100000-0000-4000-8000-000000000001', p_action: 'add' }) && !!made && made.added_by === 'school'
      && made.due_date === '2026-11-05' && made.created_by === 'alex@example.com' && (await lastToast(page)) === "On Jordan's homework: Read chapter 5"
      && (await texts(page, '.hw-arows .hw-arow-sub')).some((x) => /^History · due today · from school/.test(x)), JSON.stringify(await texts(page, '.hw-arows .hw-arow-sub')));

    // ---- The school moves one, and takes another off its site: marked on the assignment, never moved or deleted
    const labItem = db.school_items.find((i) => i.id === '5c100000-0000-4000-8000-000000000002');
    Object.assign(labItem, { assignment_id: LAB, made_at: T, applied: { title: 'Lab report', subject: 'Biology', due_date: '2026-11-20', details: null }, due_date: '2026-11-23' });
    db.school_items.find((i) => i.assignment_id === made.id).gone_at = T;
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await settle(page);
    check('moved and gone: "Lab report: the school moved its due date from Fri Nov 20 to Mon Nov 23…", "Read chapter 5 is no longer on the school site", each opening its assignment',
      same(await texts(page, '[data-row="school"] .hw-school-marks a'), ['Lab report: the school moved its due date from Fri Nov 20 to Mon Nov 23. Open it to place it again ›',
        'Read chapter 5 is no longer on the school site ›'])
      && same(await page.$$eval('[data-row="school"] .hw-school-marks a', (as) => as.map((a) => a.getAttribute('href'))), [`#/homework/${LAB}`, `#/homework/${made.id}`]),
    await tc(page, '[data-row="school"] .hw-school-marks'));
    check('... and on the assignments: "the school moved it to Mon Nov 23", "no longer on the school site"', (await texts(page, '.hw-arows .hw-arow-sub')).includes('Biology · due Fri Nov 20 · from school · the school moved it to Mon Nov 23')
      && (await texts(page, '.hw-arows .hw-arow-sub')).some((x) => /^History · due today · from school · no longer on the school site/.test(x)), JSON.stringify(await texts(page, '.hw-arows .hw-arow-sub')));

    // ---- What the hourly read left: each stop in words, stale, repeating events
    Object.assign(feedA(), { last_ok_at: at(TODAY, '10:23'), last_count: 23 });
    const stops = [
      ['sign_in', 'Blackbaud answered with a sign-in page: the link may have been replaced. Copy it again and use Replace.'],
      ['timeout', 'The school\'s site took too long to answer. Home Hub tries again within the hour.'],
      ['gone', 'Blackbaud doesn\'t know this link any more. Copy it again and use Replace.'],
      ['too_many', 'It holds more than Home Hub can use, so nothing was changed.'],
      ['empty', 'It came back empty (a new school year?), so nothing was changed.'],
      ['error', 'The last read didn\'t work. Home Hub tries again within the hour.'],
    ];
    for (const [code, words] of stops) {
      feedA().last_stop = code;
      await page.evaluate(() => window.dispatchEvent(new Event('focus')));
      await settle(page);
      check(`the last read stopped with ${code}: "${words}", and the last good read still shown`, (await tc(page, `${FEED('assignments')} .hw-feed-error`)) === words
        && (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Last read today 10:23am · 23 items', await tc(page, FEED('assignments')));
    }
    Object.assign(feedA(), { last_ok_at: null, last_count: null, last_stop: 'unreachable' });
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await settle(page);
    check('never read, and the first read failed: "Added · not read yet" and the stop in words', (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Added · not read yet'
      && (await tc(page, `${FEED('assignments')} .hw-feed-error`)) === 'The school\'s site couldn\'t be reached. Home Hub tries again within the hour.', await tc(page, FEED('assignments')));
    Object.assign(feedA(), { last_ok_at: at(TODAY, '11:23'), last_count: 1, last_stop: null, next_at: at(TODAY, '12:13'), last_repeats: 2 });
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await settle(page);
    check('a link not read for over 2 hours past due: stale, "…Run supabase/cron.sql again (see the README)."; repeating events counted',
      (await tc(page, `${FEED('assignments')} .hw-feed-stale`)) === 'Not read for over 3 hours: the hourly read may have stopped. Run supabase/cron.sql again (see the README).'
      && (await tc(page, `${FEED('assignments')} .hw-feed-repeats`)) === '2 repeating events: Home Hub uses only the first date of each.', await tc(page, FEED('assignments')));
    Object.assign(feedA(), { next_at: at(TODAY, '15:00'), last_repeats: 0 });

    // ---- Pause and Resume
    await page.click(`${FEED('assignments')} [data-act="school-pause"]`);
    await settle(page);
    check('Pause: pause_school_feed(the link, true); "Paused · Last read today 11:23am · 1 item", with Resume', same(lastCall(db, 'pause_school_feed').body, { p_feed: feedA().id, p_paused: true })
      && (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Paused · Last read today 11:23am · 1 item'
      && same(await texts(page, `${FEED('assignments')} button`), ['Replace', 'Resume', 'Remove']) && /paused/.test(await lastToast(page)), await tc(page, FEED('assignments')));
    await page.click(`${FEED('assignments')} [data-act="school-resume"]`);
    await settle(page);
    check('Resume: pause_school_feed(the link, false)', same(lastCall(db, 'pause_school_feed').body, { p_feed: feedA().id, p_paused: false }) && !feedA().paused
      && (await lastToast(page)) === 'Assignments link resumed. Home Hub reads it within the hour.', await lastToast(page));

    // ---- Replace
    await page.click(`${FEED('assignments')} [data-act="school-replace"]`);
    check('Replace: an empty box, "Paste the new Assignments link"', (await page.inputValue(input).catch(() => 'none')) === ''
      && (await tc(page, `${FEED('assignments')} form[data-form="school"] label span`)) === 'Paste the new Assignments link', await tc(page, FEED('assignments')));
    await page.fill(input, `https://${LINK(`${SECRET}2`)}`);
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await settle(page);
    check('Replace: set_school_feed with the new link; "Assignments link replaced. Home Hub reads it within the hour."; the same link row, its items kept',
      same(lastCall(db, 'set_school_feed').body, { p_kid: ID.jordan, p_kind: 'assignments', p_url: `https://${LINK(`${SECRET}2`)}` })
      && (await lastToast(page)) === 'Assignments link replaced. Home Hub reads it within the hour.' && db.school_feeds.length === 1 && db.school_items.length === 3
      && (await tc(page, `${FEED('assignments')} .hw-feed-link`)) === 'academy.school.example …f3a2' && !(await page.content()).includes(SECRET), await lastToast(page));
    // Cancel closes the box.
    await page.click(`${FEED('schedule')} [data-act="school-add"]`);
    await page.fill(`${FEED('schedule')} input[name="url"]`, `https://${LINK('X')}`);
    await page.click(`${FEED('schedule')} [data-act="cancel-note"]`);
    check('Cancel: the box goes, nothing sent', !(await page.$(`${FEED('schedule')} form`)) && calls(db, 'set_school_feed').length === 3);
    // Schedule: busy time.
    await page.click(`${FEED('schedule')} [data-act="school-add"]`);
    check('Add link on Schedule: "Paste the Schedule link"', (await tc(page, `${FEED('schedule')} form[data-form="school"] label span`)) === 'Paste the Schedule link');
    await page.fill(`${FEED('schedule')} input[name="url"]`, `https://${LINK('SCHEDULEZ')}`);
    await page.click(`${FEED('schedule')} form[data-form="school"] button[type="submit"]`);
    await settle(page);
    check('Schedule saved: set_school_feed with p_kind schedule; "Schedule link saved…"', lastCall(db, 'set_school_feed').body.p_kind === 'schedule'
      && (await lastToast(page)) === 'Schedule link saved. Home Hub reads it within the hour.' && (await tc(page, `${FEED('schedule')} .hw-feed-state`)) === 'Added · first read within the hour');

    // ---- Remove: asks first
    db.confirm = false;
    await page.click(`${FEED('assignments')} [data-act="school-remove"]`);
    await sleep(200);
    check('Remove asks first: "Remove the Assignments link? …"; No → nothing sent', (db.dialogs || []).slice(-1)[0] === 'Remove the Assignments link? Home Hub stops reading it. Assignments already on Jordan\'s homework stay; the rest of what it brought goes.'
      && calls(db, 'set_school_feed').length === 4, (db.dialogs || []).slice(-1)[0]);
    db.confirm = true;
    await page.click(`${FEED('assignments')} [data-act="school-remove"]`);
    await settle(page);
    check('Remove: set_school_feed(kid, assignments, null); "Assignments link removed"; Not added again, his assignments from school kept',
      same(lastCall(db, 'set_school_feed').body, { p_kid: ID.jordan, p_kind: 'assignments', p_url: null })
      && (await lastToast(page)) === 'Assignments link removed' && (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Not added'
      && db.school_feeds.filter((f) => !f.removed_at).map((f) => f.kind).join() === 'schedule' && !!db.assignments.find((a) => a.id === made.id) && !(await page.$('[data-keep="new"]')), await lastToast(page));
    const removed = db.school_feeds.find((f) => f.kind === 'assignments');
    check('... the link\'s row stays, marked removed, with only the items made assignments (so adding it again doesn\'t bring them back as new)',
      !!removed && !!removed.removed_at && !schoolUrlOf(db, removed.id) && db.school_items.filter((i) => i.feed_id === removed.id).length > 0
      && db.school_items.filter((i) => i.feed_id === removed.id).every((i) => !!i.made_at), db.school_items.filter((i) => i.feed_id === (removed || {}).id));
    check('nothing on the page or in the console ever carried a link', !(await page.content()).includes(SECRET) && !(await page.content()).includes('SCHEDULEZ')
      && !said.some((x) => x.includes(SECRET) || x.includes('SCHEDULEZ')));
    await page.context().close();
  }
  {
    // Check now when the hourly read holds the lease, and when every link was read a moment ago.
    const d = schoolDb();
    d.school_feeds.push(schoolFeedRow({ kid_id: ID.jordan, kind: 'games', host: 'academy.school.example', url_end: 'g4m3', last_try_at: at(TODAY, '15:09'),
      last_ok_at: at(TODAY, '15:09'), last_count: 4 }));
    ({ page, db } = await open({ label: 'school-now', db: d, rpc: RPC6 }));
    await page.click('[data-row="school"] [data-act="school-now"]');
    await settle(page);
    check('Check now with each link read in the last minute: "Nothing to read: each link was read in the last minute."', (await lastToast(page)) === 'Nothing to read: each link was read in the last minute.', await lastToast(page));
    db.schoolReply = { ok: false, stop: 'busy' };
    await page.click('[data-row="school"] [data-act="school-now"]');
    await settle(page);
    check('... while the hourly read runs: "The hourly read is running right now. Try again in a minute."', (await lastToast(page)) === 'The hourly read is running right now. Try again in a minute.', await lastToast(page));
    check('Games/Practices read: no date check (only the Assignments link has dates)', !(await page.$('[data-ref="school-check"]')) && (await tc(page, `${FEED('games')} .hw-feed-state`)) === 'Last read today 3:09pm · 4 items');
    await page.context().close();
  }
  {
    // Sam: no row and no request, on schema 6 (the database lets him read the status; the page shows School links to the parents, as the tutor links).
    ({ page, db } = await open({ label: 'school-sam', db: schoolDb(), rpc: RPC6, email: 'sam@example.com' }));
    check('Sam (schema 6): no School links row and no school_feed_status request', !(await page.$('[data-row="school"]')) && !calls(db, 'school_feed_status').length
      && !!(await page.$('[data-sec="switches"]')));
    await page.context().close();
  }
  {
    // A failed status read: the row says so, the rest of the page draws.
    const f = schoolDb();
    f.schoolFail = { school_feed_status: { __status: 500, body: { code: 'XX000', message: 'Database restarting', details: null, hint: null } } };
    ({ page, db } = await open({ label: 'school-fail', db: f, rpc: RPC6, allowConsole: /status of 500/ }));
    check('school_feed_status fails: "School links couldn\'t be loaded." with Try again; no links; the rest draws', /School links couldn't be loaded\./.test(await tc(page, '[data-row="school"]'))
      && !(await page.$('[data-row="school"] .hw-feed')) && !!(await page.$('[data-row="school"] [data-act="retry"]')) && !!(await page.$('.hw-ask')), await tc(page, '[data-row="school"]'));
    delete db.schoolFail;
    await page.click('[data-row="school"] [data-act="retry"]');
    await settle(page);
    check('... Try again reads it again', (await page.$$('[data-row="school"] .hw-feed')).length === 3);
    await page.context().close();
  }
  {
    // A phone: no sideways scroll, 44px targets in the row, the how-to and the date check open.
    const p = schoolDb();
    const fa = schoolFeedRow({ kid_id: ID.jordan, kind: 'assignments', url_end: 'a1b2', last_ok_at: at(TODAY, '10:23'), last_count: 23, last_stop: 'sign_in' });
    p.school_feeds.push(fa);
    p.school_items.push(schoolItemRow({ feed_id: fa.id, title: 'A very long assignment title from the school site that runs on and on', subject: 'English', due_date: '2026-11-12' }));
    ({ page } = await open({ label: 'school-phone', db: p, rpc: RPC6, ctx: phone }));
    await page.click('[data-row="school"] details.hw-school-how summary');
    await page.click('[data-ref="school-check"] [data-act="school-off"]');
    await page.click(`${FEED('schedule')} [data-act="school-add"]`);
    check('phone: School links with no sideways scroll', await noSideScroll(page));
    const small = await page.$$eval('[data-row="school"] button, [data-row="school"] summary, [data-row="school"] input',
      (els) => els.filter((e) => e.offsetParent).map((e) => { const r = e.getBoundingClientRect(); return [e.dataset.act || e.tagName, Math.round(r.width), Math.round(r.height)]; })
        .filter(([, wd, ht]) => wd < 44 || ht < 44));
    check('phone: every tap target in School links is at least 44px', !small.length, JSON.stringify(small));
    await page.locator('[data-row="school"]').screenshot({ path: SHOTS + 'homework-phone-school.png' });
    await page.context().close();
  }

  // =====================================================================
  // 10. The coach view (schema 7, 0007; docs/v1.3-homework.md §20.5): each tutor link's switch, and the coach's notes
  // =====================================================================
  const RPC7 = Object.assign({}, RPC6, { hub_schema_version: () => 7 }, coachRpc);
  const LINK1 = 'a1110000-0000-4000-8000-000000000001';
  const N1 = 'c0ac0000-0000-4000-8000-000000000001';
  const N2 = 'c0ac0000-0000-4000-8000-000000000002';
  const N3 = 'c0ac0000-0000-4000-8000-000000000003';
  const coachDb = () => {
    const d = withCoach(withSchool(fullDb()));
    d.coach_notes.push(
      coachNoteRow({ id: N1, link_id: LINK1, note: 'Suggest lowering the on-time bonus.\nHe starts on time anyway.', created_at: at('2026-11-04', '18:30') }),
      coachNoteRow({ id: N2, link_id: LINK1, note: 'Great week of starts.', created_at: at('2026-10-30', '18:00'), done_at: at('2026-10-31', '09:00'), done_by: 'alex@example.com' }),
      coachNoteRow({ id: N3, link_id: LINK1, note: 'An old note.', created_at: at('2026-09-20', '18:00'), done_at: at('2026-09-21', '09:00'), done_by: 'alex@example.com' }),
    );
    return d;
  };
  const coachReads = (log) => log.filter((l) => /^GET \/rest\/v1\/coach_notes/.test(l));
  {
    // Schema 6: no switch, and coach_notes isn't asked for (it isn't there yet).
    ({ page, db, log } = await open({ label: 'coach-6', db: withSchool(fullDb()), rpc: RPC6 }));
    check('schema 6: no coach switch, no coach notes, and no coach_notes read', !(await page.$('[data-act="link-coach"]')) && !(await page.$('.hw-coach-notes'))
      && !coachReads(log).length && !!(await page.$('.hw-link')), JSON.stringify(coachReads(log)));
    await page.context().close();
  }
  {
    ({ page, db, log } = await open({ label: 'coach', db: coachDb(), rpc: RPC7 }));
    check('schema 7: coach_notes read once, for his links', coachReads(log).length === 1 && coachReads(log)[0].includes(LINK1), JSON.stringify(coachReads(log)));
    check('the switch: "Coach view" on the link, off', (await tc(page, '.hw-link .hw-link-coach .hw-switch')) === 'Coach view'
      && (await page.$eval('.hw-link [data-act="link-coach"]', (x) => x.checked === false)), await tc(page, '.hw-link .hw-link-coach'));
    check('... with exactly what it shows, in plain words', (await tc(page, '.hw-link .hw-link-coach .hw-switch-line'))
      === "Also shows Pat Jordan's points and rewards (this week's and last week's points, and the last 30 days), his focus sessions, his own calendar "
      + '(the next 14 days and the last 7) and his daily tasks, read-only, and lets Pat leave you a note here. Private items and health tasks show as '
      + '“Private item”. Never the rest of the family: no one '
      + "else's events, tasks or names, no dinners, shopping list or contacts.", await tc(page, '.hw-link .hw-link-coach .hw-switch-line'));
    check('the coach\'s notes under the link: the open one with Done, its lines kept', same(await texts(page, '.hw-coach-notes > ul > li .hw-coach-note'),
      ['Yesterday 6:30pm · “Suggest lowering the on-time bonus. He starts on time anyway.”'])
      && (await page.$$('.hw-coach-notes > ul > li [data-act="coach-done"]')).length === 1
      && (await tc(page, '.hw-coach-notes > .hw-coach-head')) === 'Notes from Pat Lee, tutor (1)', `${await tc(page, '.hw-coach-notes')}`);
    check('... the done one of the last 30 days folded under Earlier notes, the older one not at all', (await tc(page, '.hw-coach-notes details summary')) === 'Earlier notes (1)'
      && same(await page.$$eval('.hw-coach-notes details li', (ls) => ls.map((l) => l.textContent.replace(/\s+/g, ' ').trim())), ['Fri 6:00pm · “Great week of starts.” · Done'])
      && !(await page.content()).includes('An old note.'), await tc(page, '.hw-coach-notes details'));
    await page.click('.hw-link [data-act="link-coach"]');
    await settle(page);
    check('turning it on: set_tutor_coach with the link and true; the switch on; a toast', same(lastCall(db, 'set_tutor_coach').body, { p_link: LINK1, p_coach: true })
      && db.tutor_links[0].coach === true && (await page.$eval('.hw-link [data-act="link-coach"]', (x) => x.checked))
      && (await lastToast(page)) === 'Coach view on for Pat Lee, tutor', `${JSON.stringify(lastCall(db, 'set_tutor_coach').body)} ${await lastToast(page)}`);
    await page.click('.hw-coach-notes [data-act="coach-done"]');
    await settle(page);
    check('Done: coach_note_done with the note; it moves under Earlier notes', same(lastCall(db, 'coach_note_done').body, { p_note: N1 })
      && !(await page.$('.hw-coach-notes > ul > li')) && (await tc(page, '.hw-coach-notes details summary')) === 'Earlier notes (2)', await tc(page, '.hw-coach-notes'));
    await page.click('.hw-link [data-act="link-coach"]');
    await settle(page);
    check('turning it off: set_tutor_coach with false; "Coach view off for Pat Lee, tutor"', same(lastCall(db, 'set_tutor_coach').body, { p_link: LINK1, p_coach: false })
      && db.tutor_links[0].coach === false && (await lastToast(page)) === 'Coach view off for Pat Lee, tutor', await lastToast(page));
    await page.context().close();
  }
  {
    // 0012 (docs/v1.3-homework.md §22.5): Can manage rewards, under a link whose coach view is on, only on schema 12.
    const d7 = coachDb();
    d7.tutor_links[0].coach = true;
    ({ page, db } = await open({ label: 'rewards-7', db: d7, rpc: RPC7 }));
    check('schema 7, coach view on: no Can manage rewards', !(await page.$('[data-act="link-rewards"]')) && !!(await page.$('[data-act="link-coach"]')));
    await page.context().close();
    const RPC12 = Object.assign({}, RPC7, { hub_schema_version: () => 12 });
    ({ page, db } = await open({ label: 'rewards-12', db: withCoachRewards(coachDb()), rpc: RPC12 }));
    check('schema 12, coach view off: no Can manage rewards', !(await page.$('[data-act="link-rewards"]')));
    await page.click('.hw-link [data-act="link-coach"]');
    await settle(page);
    check('coach view on: Can manage rewards appears under it, off, with what it allows in plain words',
      !!(await page.$('.hw-link [data-act="link-rewards"]')) && (await page.$eval('.hw-link [data-act="link-rewards"]', (x) => x.checked === false))
      && (await page.$$eval('.hw-link .hw-link-coach .hw-switch-line', (xs) => xs.map((x) => x.textContent.replace(/\s+/g, ' ').trim())))[1]
        === "Lets Pat say Yes or Not now to Jordan's asks, add, change, price and take rewards off his list, give points with a note (at most 200 a week from tutor links) "
        + "and void points with a reason, as you can. Each change shows as Pat's.", await tc(page, '.hw-link .hw-link-coach'));
    await page.click('.hw-link [data-act="link-rewards"]');
    await settle(page);
    check('turning it on: set_tutor_rewards with the link and true; the switch on; a toast', same(lastCall(db, 'set_tutor_rewards').body, { p_link: LINK1, p_on: true })
      && db.tutor_links[0].rewards === true && (await page.$eval('.hw-link [data-act="link-rewards"]', (x) => x.checked))
      && (await lastToast(page)) === 'Can manage rewards on for Pat Lee, tutor', `${JSON.stringify(lastCall(db, 'set_tutor_rewards').body)} ${await lastToast(page)}`);
    await page.click('.hw-link [data-act="link-rewards"]');
    await settle(page);
    check('turning it off: set_tutor_rewards with false', same(lastCall(db, 'set_tutor_rewards').body, { p_link: LINK1, p_on: false }) && db.tutor_links[0].rewards === false
      && (await lastToast(page)) === 'Can manage rewards off for Pat Lee, tutor', await lastToast(page));
    await page.context().close();
  }
  {
    // A phone: no sideways scroll, and the switch and Done are big enough to tap.
    ({ page, db } = await open({ label: 'coach-phone', db: coachDb(), rpc: RPC7, ctx: phone }));
    await page.click('.hw-coach-notes details summary');
    check('phone: the coach switch and notes with no sideways scroll', await noSideScroll(page));
    const small = await page.$$eval('.hw-link-coach .hw-switch, .hw-coach-notes button, .hw-coach-notes summary',
      (els) => els.filter((e) => e.offsetParent).map((e) => { const r = e.getBoundingClientRect(); return [e.dataset.act || e.tagName, Math.round(r.width), Math.round(r.height)]; })
        .filter(([, wd, ht]) => ht < 44));
    check('phone: the switch, Done and the fold are at least 44px tall', !small.length, JSON.stringify(small));
    await page.locator('.hw-link').screenshot({ path: SHOTS + 'homework-phone-coach.png' });
    await page.context().close();
  }
  {
    // Sam: no links panel and no coach_notes read (the notes are the parents').
    ({ page, db, log } = await open({ label: 'coach-sam', db: coachDb(), rpc: RPC7, email: 'sam@example.com' }));
    check('Sam (schema 7): no coach switch, no notes and no coach_notes read', !(await page.$('[data-act="link-coach"]')) && !(await page.$('.hw-coach-notes'))
      && !coachReads(log).length && !!(await page.$('[data-sec="switches"]')), JSON.stringify(coachReads(log)));
    await page.context().close();
  }

  // =====================================================================
  // 11. The first-import check when nothing is due yet (schema 8, 0008; docs/v1.3-homework.md §11.2 step 7, §12.8)
  // =====================================================================
  // Jordan's Assignments link, not checked yet; today is Thu Nov 5. On 6 and 7 the check holds only items due from today,
  // so the page tells an empty one apart by the link's status: not read yet, read with nothing in it, read with every item
  // past. From 0008 the latest past ones fill it, each "was due …". The page reads both, with no version gate.
  const RPC8 = Object.assign({}, RPC7, { hub_schema_version: () => 8 });
  const CHK = '[data-ref="school-check"]';
  const FA = '5c2f0000-0000-4000-8000-000000000001';
  const PAST = [['2026-10-26', 'Poem recital', 'English'], ['2026-10-27', 'Fractions worksheet', 'Math'], ['2026-10-28', 'Vocabulary list', 'Spanish'],
    ['2026-10-29', 'Lab safety quiz', 'Biology'], ['2026-10-30', 'Book report', 'English'], ['2026-11-03', 'Map of Europe', 'Geography']];
  const TO_COME = [['2026-11-05', 'Read chapter 5', 'History'], ['2026-11-09', 'Map quiz', 'Geography'], ['2026-11-10', 'Essay outline', 'English'],
    ['2026-11-12', 'Unit test', 'Math'], ['2026-11-13', 'Lab report', 'Biology'], ['2026-11-16', 'Poster', 'Art'], ['2026-11-18', 'Oral report', 'Spanish']];
  // His Assignments link (read today at 10:23am with these items, or not read yet when items is null); v8: 0008's check.
  const checkDb = (v8, items) => {
    const d = withCoach(schoolDb());
    if (v8) withSchoolCheck(d);
    const read = items ? at(TODAY, '10:23') : null;
    d.school_feeds.push(schoolFeedRow({ id: FA, kid_id: ID.jordan, kind: 'assignments', url_end: 'a1b2', last_try_at: read, last_ok_at: read,
      last_count: items ? items.length : null }));
    (items || []).forEach(([due, title, subject], n) => d.school_items.push(schoolItemRow({ id: `5c2f1000-0000-4000-8000-${String(n + 1).padStart(12, '0')}`,
      feed_id: FA, title, subject, due_date: due })));
    return d;
  };
  const UNTIL = 'Until you answer, nothing from it reaches Jordan or Pat.';
  const checkLine = async (page) => tc(page, `${CHK} .hw-switch-line`);
  {
    // Schema 7 (0006's check): the three empty checks, each with no buttons.
    ({ page, db } = await open({ label: 'check-7', db: checkDb(false, null), rpc: RPC7 }));
    check('schema 7, the Assignments link not read yet: "Once the Assignments link is read, its next 5 items show here…" (as before), no buttons',
      (await checkLine(page)) === `Once the Assignments link is read, its next 5 items show here, to check against Blackbaud. ${UNTIL}`
      && !(await page.$(`${CHK} button`)), await tc(page, CHK));
    await page.click('[data-row="school"] [data-act="school-now"]');
    await settle(page);
    check('... Check now reads it with nothing in it: "…was read today 3:10pm and held no assignments due from 2 weeks ago on. The next ones show here once the school posts some…", no buttons',
      (await lastToast(page)) === 'Checked 1 link · 0 items' && same(calls(db, 'school_feed_status').slice(-1)[0].body, { p_kid: ID.jordan })
      && (await checkLine(page)) === `The Assignments link was read today 3:10pm and held no assignments due from 2 weeks ago on. The next ones show here once the school posts some, to check against Blackbaud. ${UNTIL}`
      && !(await page.$(`${CHK} button`)), `${await lastToast(page)} | ${await tc(page, CHK)}`);
    // The next read brings six assignments, every one due before today: 0006's check is empty.
    PAST.forEach(([due, title, subject], n) => db.school_items.push(schoolItemRow({ id: `5c2f1000-0000-4000-8000-${String(n + 1).padStart(12, '0')}`, feed_id: FA, title, subject, due_date: due })));
    Object.assign(db.school_feeds[0], { last_ok_at: at(TODAY, '15:10'), last_count: 6 });
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await settle(page);
    check('... read with 6 items, every one past (the check empty, as 0006 answers it): "…was read today 3:10pm: all 6 of its assignments are already past. The next ones show here once the school posts one due today or later…", no buttons',
      (await checkLine(page)) === `The Assignments link was read today 3:10pm: all 6 of its assignments are already past. The next ones show here once the school posts one due today or later, to check against Blackbaud. ${UNTIL}`
      && !(await page.$(`${CHK} button`)) && !(await page.$(`${CHK} li`)), await tc(page, CHK));
    db.school_feeds[0].last_count = 1;
    await page.evaluate(() => window.dispatchEvent(new Event('focus')));
    await settle(page);
    check('... and with 1: "its one assignment is already past"', (await checkLine(page)) === `The Assignments link was read today 3:10pm: its one assignment is already past. The next ones show here once the school posts one due today or later, to check against Blackbaud. ${UNTIL}`,
      await checkLine(page));
    await page.context().close();
  }
  {
    // Schema 8: every item past, so the five latest, "was due …", in date order; Looks right as before.
    ({ page, db } = await open({ label: 'check-8-past', db: checkDb(true, PAST), rpc: RPC8 }));
    check('schema 8, every item past: Check the dates with the five latest, in date order, each "was due …"', same(await texts(page, `${CHK} .hw-school-items li`),
      ['Math · Fractions worksheet · was due Tue Oct 27', 'Spanish · Vocabulary list · was due Wed Oct 28', 'Biology · Lab safety quiz · was due Thu Oct 29',
        'English · Book report · was due Fri Oct 30', 'Geography · Map of Europe · was due Tue Nov 3']), JSON.stringify(await texts(page, `${CHK} .hw-school-items li`)));
    check('... it says plainly nothing is due yet, so these are the latest ones, and asks if these are the dates Blackbaud shows (it still lists past assignments)',
      (await checkLine(page)) === 'Nothing is due yet, so these are the latest ones. Are these the dates Blackbaud shows? It still lists past assignments. Until you answer, nothing from the Assignments link reaches Jordan or Pat.',
      await checkLine(page));
    check('... Looks right, Use the first date and One day off; nothing for him yet', same(await texts(page, `${CHK} button`), ['Looks right', 'Use the first date', 'One day off'])
      && !(await page.$('[data-keep="new"]')), await tc(page, CHK));
    await page.locator('[data-row="school"]').screenshot({ path: SHOTS + 'homework-school-past.png' });
    await page.click(`${CHK} [data-act="school-dates"][data-rule="end"][data-shift="0"]`);
    await settle(page);
    check('Looks right: check_school_feed(the link, end, 0) as before; the box goes; "Dates checked. Jordan\'s New from school shows the next ones once the school posts them."',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'end', p_date_shift: 0 }) && calls(db, 'check_school_feed').length === 1
      && db.school_feeds[0].checked && !(await page.$(CHK)) && (await lastToast(page)) === "Dates checked. Jordan's New from school shows the next ones once the school posts them."
      && !(await page.$('[data-keep="new"]')), `${JSON.stringify(lastCall(db, 'check_school_feed').body)} | ${await lastToast(page)}`);
    await page.context().close();
  }
  {
    // Schema 8: two to come (one today) and six past: those two and the three latest past, in date order.
    ({ page, db } = await open({ label: 'check-8-two', db: checkDb(true, PAST.concat(TO_COME.slice(0, 2))), rpc: RPC8 }));
    check('schema 8, two to come: the three latest past ("was due") and the two ("due"), in date order', same(await texts(page, `${CHK} .hw-school-items li`),
      ['Biology · Lab safety quiz · was due Thu Oct 29', 'English · Book report · was due Fri Oct 30', 'Geography · Map of Europe · was due Tue Nov 3',
        'History · Read chapter 5 · due Thu Nov 5', 'Geography · Map quiz · due Mon Nov 9']), JSON.stringify(await texts(page, `${CHK} .hw-school-items li`)));
    check('... "Only 2 are still to come, so the latest past ones fill in. Are these the dates Blackbaud shows?…"',
      (await checkLine(page)) === 'Only 2 are still to come, so the latest past ones fill in. Are these the dates Blackbaud shows? It still lists past assignments. Until you answer, nothing from the Assignments link reaches Jordan or Pat.',
      await checkLine(page));
    await page.click(`${CHK} [data-act="school-off"]`);
    await page.click(`${CHK} button:text-is("A day later")`);
    await settle(page);
    check('One day off, A day later: check_school_feed(the link, end, 1) as before; "Dates checked. Jordan\'s New from school shows them now."; the two on his New from school',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'end', p_date_shift: 1 }) && !(await page.$(CHK))
      && (await lastToast(page)) === "Dates checked. Jordan's New from school shows them now." && (await tc(page, '[data-keep="new"] summary')) === 'New from school for Jordan (2)',
    `${JSON.stringify(lastCall(db, 'check_school_feed').body)} | ${await lastToast(page)}`);
    await page.context().close();
  }
  {
    // Schema 8: one to come.
    ({ page } = await open({ label: 'check-8-one', db: checkDb(true, PAST.concat(TO_COME.slice(1, 2))), rpc: RPC8 }));
    check('schema 8, one to come: "Only 1 is still to come…", and the four latest past', (await checkLine(page)).startsWith('Only 1 is still to come, so the latest past ones fill in.')
      && same((await texts(page, `${CHK} .hw-school-items li`)).map((x) => /was due/.test(x)), [true, true, true, true, false]), `${await checkLine(page)} | ${await texts(page, `${CHK} li`)}`);
    await page.context().close();
  }
  {
    // Schema 8: seven to come and six past: the five earliest to come, exactly as before.
    ({ page } = await open({ label: 'check-8-seven', db: checkDb(true, PAST.concat(TO_COME)), rpc: RPC8 }));
    check('schema 8, seven to come: the five earliest, "due …", and "Is this what Blackbaud shows?" as on 6 and 7', same(await texts(page, `${CHK} .hw-school-items li`),
      ['History · Read chapter 5 · due Thu Nov 5', 'Geography · Map quiz · due Mon Nov 9', 'English · Essay outline · due Tue Nov 10', 'Math · Unit test · due Thu Nov 12',
        'Biology · Lab report · due Fri Nov 13'])
      && (await checkLine(page)) === 'Is this what Blackbaud shows? Until you answer, nothing from the Assignments link reaches Jordan or Pat.'
      && same(await texts(page, `${CHK} button`), ['Looks right', 'Use the first date', 'One day off']), `${await checkLine(page)} | ${await texts(page, `${CHK} li`)}`);
    await page.context().close();
  }
  {
    // Schema 8: not read yet, and read with nothing in it.
    ({ page } = await open({ label: 'check-8-empty', db: checkDb(true, null), rpc: RPC8 }));
    const notRead = await checkLine(page);
    await page.context().close();
    ({ page } = await open({ label: 'check-8-none', db: checkDb(true, []), rpc: RPC8 }));
    check('schema 8: not read yet, and read with nothing in it (today 10:23am), say so as on 7',
      notRead === `Once the Assignments link is read, its next 5 items show here, to check against Blackbaud. ${UNTIL}`
      && (await checkLine(page)) === `The Assignments link was read today 10:23am and held no assignments due from 2 weeks ago on. The next ones show here once the school posts some, to check against Blackbaud. ${UNTIL}`,
      `${notRead} | ${await checkLine(page)}`);
    await page.context().close();
  }
  {
    // A phone: the past check with no sideways scroll.
    ({ page } = await open({ label: 'check-8-phone', db: checkDb(true, PAST), rpc: RPC8, ctx: phone }));
    check('phone: the past check with no sideways scroll', (await texts(page, `${CHK} .hw-school-items li`)).length === 5 && await noSideScroll(page));
    await page.locator('[data-row="school"]').screenshot({ path: SHOTS + 'homework-phone-school-past.png' });
    await page.context().close();
  }
  // ---- After the review: the toast after an answer, a paused or broken link's empty check, and a link added again
  {
    // Schema 8, every item past, the latest due yesterday (Wed Nov 4): One day off, A day later moves that one to today, so
    // it is on his New from school, and the toast says so (it is chosen from the answer, not from the check before it).
    ({ page, db } = await open({ label: 'check-8-later', db: checkDb(true, [['2026-10-30', 'Book report', 'English'], ['2026-11-03', 'Map of Europe', 'Geography'],
      ['2026-11-04', 'Lab safety quiz', 'Biology']]), rpc: RPC8 }));
    check('schema 8, every item past, the latest due yesterday: three "was due" lines', same((await texts(page, `${CHK} .hw-school-items li`)).map((x) => /was due/.test(x)), [true, true, true]),
      JSON.stringify(await texts(page, `${CHK} .hw-school-items li`)));
    await page.click(`${CHK} [data-act="school-off"]`);
    await page.click(`${CHK} button:text-is("A day later")`);
    await settle(page);
    check('... One day off, A day later: check_school_feed(the link, end, 1); yesterday\'s is due today, on his New from school (1), and the toast "…shows them now."',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'end', p_date_shift: 1 }) && (await tc(page, '[data-keep="new"] summary')) === 'New from school for Jordan (1)'
      && (await lastToast(page)) === "Dates checked. Jordan's New from school shows them now.", `${await tc(page, '[data-keep="new"] summary')} | ${await lastToast(page)}`);
    await page.context().close();
  }
  {
    // Schema 7 (0006's check: only the one due today): One day off, A day earlier moves it to yesterday, so nothing is on
    // his New from school, and the toast says the next ones show once the school posts them.
    ({ page, db } = await open({ label: 'check-7-earlier', db: checkDb(false, PAST.concat([['2026-11-05', 'Read chapter 5', 'History']])), rpc: RPC7 }));
    check('schema 7, one due today: the check is that one, "due Thu Nov 5"', same(await texts(page, `${CHK} .hw-school-items li`), ['History · Read chapter 5 · due Thu Nov 5']),
      JSON.stringify(await texts(page, `${CHK} .hw-school-items li`)));
    await page.click(`${CHK} [data-act="school-off"]`);
    await page.click(`${CHK} button:text-is("A day earlier")`);
    await settle(page);
    check('... One day off, A day earlier: check_school_feed(the link, end, -1); nothing on his New from school, and the toast "…shows the next ones once the school posts them."',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'end', p_date_shift: -1 }) && !(await page.$('[data-keep="new"]')) && !(await page.$(CHK))
      && (await lastToast(page)) === "Dates checked. Jordan's New from school shows the next ones once the school posts them.", await lastToast(page));
    await page.context().close();
  }
  {
    // A paused link isn't read, so an empty check doesn't promise the next ones: it says to resume it. Pause and Resume on
    // the page change the words.
    const PAUSED = (what) => `It is paused, and Home Hub doesn't read it until you resume it; then the next ones show here once the school posts ${what}, to check against Blackbaud.`;
    const d = checkDb(true, []);
    d.school_feeds[0].paused = true;
    ({ page, db } = await open({ label: 'check-8-paused', db: d, rpc: RPC8 }));
    check('schema 8, paused, read with nothing in it: "…held no assignments due from 2 weeks ago on. It is paused, and Home Hub doesn\'t read it until you resume it; then the next ones show here once the school posts some…"',
      (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Paused · Last read today 10:23am · 0 items'
      && (await checkLine(page)) === `The Assignments link was read today 10:23am and held no assignments due from 2 weeks ago on. ${PAUSED('some')} ${UNTIL}`, await checkLine(page));
    await page.click(`${FEED('assignments')} [data-act="school-resume"]`);
    await settle(page);
    check('... Resume: "The next ones show here once the school posts some…" again', !db.school_feeds[0].paused
      && (await checkLine(page)) === `The Assignments link was read today 10:23am and held no assignments due from 2 weeks ago on. The next ones show here once the school posts some, to check against Blackbaud. ${UNTIL}`,
      await checkLine(page));
    await page.click(`${FEED('assignments')} [data-act="school-pause"]`);
    await settle(page);
    check('... and Pause: the paused words', db.school_feeds[0].paused
      && (await checkLine(page)) === `The Assignments link was read today 10:23am and held no assignments due from 2 weeks ago on. ${PAUSED('some')} ${UNTIL}`, await checkLine(page));
    await page.context().close();
    // Schema 7, paused, every item past (0006's check empty).
    const d7 = checkDb(false, PAST);
    d7.school_feeds[0].paused = true;
    ({ page } = await open({ label: 'check-7-paused', db: d7, rpc: RPC7 }));
    check('schema 7, paused, every item past: "…all 6 of its assignments are already past. It is paused, and Home Hub doesn\'t read it until you resume it; then … one due today or later…"',
      (await checkLine(page)) === `The Assignments link was read today 10:23am: all 6 of its assignments are already past. ${PAUSED('one due today or later')} ${UNTIL}`, await checkLine(page));
    await page.context().close();
  }
  {
    // A link whose last read stopped on something only Replace mends (the stop's own words say "use Replace") isn't read
    // again with any luck: the empty check sends the parent to Replace. A stop Home Hub tries again keeps the old words.
    const REPLACE = (what) => `Its last read didn't work: copy the link again and use Replace; then the next ones show here once the school posts ${what}, to check against Blackbaud.`;
    const stopped = (v8, items, stop) => {
      const d = checkDb(v8, items);
      Object.assign(d.school_feeds[0], { last_stop: stop, fails: 1, last_try_at: at(TODAY, '14:23') });
      return d;
    };
    ({ page } = await open({ label: 'check-8-gone', db: stopped(true, [], 'gone'), rpc: RPC8 }));
    check('schema 8, read with nothing in it, then stopped on "gone": the row says "…use Replace", and the box "…Its last read didn\'t work: copy the link again and use Replace; then … posts some…"',
      (await tc(page, `${FEED('assignments')} .hw-feed-error`)) === 'Blackbaud doesn\'t know this link any more. Copy it again and use Replace.'
      && (await checkLine(page)) === `The Assignments link was read today 10:23am and held no assignments due from 2 weeks ago on. ${REPLACE('some')} ${UNTIL}`, await checkLine(page));
    await page.context().close();
    ({ page } = await open({ label: 'check-7-sign-in', db: stopped(false, PAST, 'sign_in'), rpc: RPC7 }));
    check('schema 7, every item past, then stopped on "sign_in": "…all 6 of its assignments are already past. Its last read didn\'t work: copy the link again and use Replace; then … one due today or later…"',
      (await checkLine(page)) === `The Assignments link was read today 10:23am: all 6 of its assignments are already past. ${REPLACE('one due today or later')} ${UNTIL}`, await checkLine(page));
    await page.context().close();
    const told = [];
    for (const stop of ['bad_link', 'redirect', 'refused', 'not_calendar', 'timeout', 'unreachable', 'down', 'http', 'too_big', 'too_many', 'empty', 'error']) {
      ({ page } = await open({ label: `check-8-${stop}`, db: stopped(true, [], stop), rpc: RPC8 }));
      told.push([stop, /use Replace; then/.test(await checkLine(page))]);
      await page.context().close();
    }
    check('... the stops whose words say "use Replace" (bad_link, redirect, refused, not_calendar) send the parent to Replace; the ones Home Hub tries again keep "The next ones show here…"',
      same(told, [['bad_link', true], ['redirect', true], ['refused', true], ['not_calendar', true], ['timeout', false], ['unreachable', false], ['down', false], ['http', false],
        ['too_big', false], ['too_many', false], ['empty', false], ['error', false]]), JSON.stringify(told));
  }
  {
    // Schema 8: Remove, then Add link again before the new link is read. Remove kept only the item made homework (the lab
    // report, since taken off the school site), so the check is empty. 0008 starts the row as a new link, not read yet:
    // the box says "Once the Assignments link is read…" and the row "Added · first read within the hour", never the old
    // link's last read ("all 2 of its assignments are already past").
    const d = checkDb(true, [['2026-11-03', 'Lab report', 'Biology'], ['2026-11-09', 'Map quiz', 'Geography']]);
    Object.assign(d.school_feeds[0], { checked: true, last_repeats: 0 });
    Object.assign(d.school_items[0], { made_at: at('2026-11-02', '18:00'), assignment_id: LAB, gone_at: at(TODAY, '10:23') });
    ({ page, db } = await open({ label: 'check-8-readd', db: d, rpc: RPC8 }));
    check('schema 8, a checked link read today 10:23am with 2 items: no check, "Last read today 10:23am · 2 items"', !(await page.$(CHK))
      && (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Last read today 10:23am · 2 items', await tc(page, FEED('assignments')));
    await page.click(`${FEED('assignments')} [data-act="school-remove"]`);
    await settle(page);
    check('... Remove: "Not added"; the row kept for the lab report made homework', (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Not added'
      && !!db.school_feeds[0].removed_at && same(db.school_items.filter((i) => i.feed_id === FA).map((i) => i.title), ['Lab report']), await tc(page, FEED('assignments')));
    await page.click(`${FEED('assignments')} [data-act="school-add"]`);
    await page.fill(`${FEED('assignments')} form[data-form="school"] input[name="url"]`, `webcal://${LINK('N1n2N3n4N5n6')}`);
    await page.click(`${FEED('assignments')} form[data-form="school"] button[type="submit"]`);
    await settle(page);
    check('... Add link again: set_school_feed as before, the same row, its last read gone (not read yet)', same(lastCall(db, 'set_school_feed').body,
      { p_kid: ID.jordan, p_kind: 'assignments', p_url: `https://${LINK('N1n2N3n4N5n6')}` }) && db.school_feeds.length === 1 && db.school_feeds[0].id === FA
      && !db.school_feeds[0].removed_at && same([db.school_feeds[0].last_try_at, db.school_feeds[0].last_ok_at, db.school_feeds[0].last_count, db.school_feeds[0].last_repeats], [null, null, null, null]),
    JSON.stringify(db.school_feeds[0]));
    check('... "Added · first read within the hour", and Check the dates "Once the Assignments link is read, its next 5 items show here…" (not the old link\'s last read), no buttons',
      (await tc(page, `${FEED('assignments')} .hw-feed-state`)) === 'Added · first read within the hour'
      && (await checkLine(page)) === `Once the Assignments link is read, its next 5 items show here, to check against Blackbaud. ${UNTIL}` && !(await page.$(`${CHK} button`)),
      `${await tc(page, `${FEED('assignments')} .hw-feed-state`)} | ${await checkLine(page)}`);
    await page.context().close();
  }

  // =====================================================================
  // 12. The timelines (no migration; docs/v1.3-homework.md §21): Next 3 weeks on the list, an assignment's chart
  // =====================================================================
  // Today is Thu Nov 5. timelineDb() is fullDb() and four more of Jordan's: the two-week essay (given, its plan from
  // Monday, two milestones), the book list (due Tuesday, still open: late), the cell model (due Dec 4, past the 3
  // weeks; its plan not given yet) and a dropped map (not drawn). His homework time is Mon–Thu and Sun.
  const ESSAY = 'a5c10000-0000-4000-8000-000000000011';
  const BOOKS = 'a5c10000-0000-4000-8000-000000000012';
  const CELL = 'a5c10000-0000-4000-8000-000000000013';
  const MATH = 'a5c10000-0000-4000-8000-000000000002';
  const FRACTIONS = 'a5c10000-0000-4000-8000-000000000003';
  const HIST = 'a5c10000-0000-4000-8000-000000000004';
  const timelineDb = () => {
    const d = fullDb();
    const A = (o) => { const a = assignmentRow(Object.assign({ kid_id: ID.jordan, created_by: 'alex@example.com' }, o)); d.assignments.push(a); return a; };
    const S = (a, pos, o) => d.homework_steps.push(stepRow(Object.assign({ assignment_id: a.id, pos, source: 'template' }, o)));
    const essay = A({ id: ESSAY, title: 'Essay: a river\'s journey', subject: 'English', due_date: '2026-11-20', given_at: at(TODAY, '09:00'), given_by: 'alex@example.com', plan_rev: 2 });
    S(essay, 1, { kind: 'start', title: 'Copy the requirements into your notes', minutes: 10, day: '2026-11-09' });
    S(essay, 2, { kind: 'milestone', title: 'Outline', minutes: 20, day: '2026-11-10' });
    S(essay, 3, { title: 'Draft the first half', minutes: 20, day: '2026-11-11' });
    S(essay, 4, { title: 'Draft the second half', minutes: 20, day: '2026-11-12' });
    S(essay, 5, { kind: 'milestone', title: 'Full draft', minutes: 20, day: '2026-11-16' });
    S(essay, 6, { kind: 'check', title: 'Check it against the instructions', minutes: 15, day: '2026-11-17' });
    S(essay, 7, { kind: 'turn_in', title: 'Turn it in', minutes: 5, day: '2026-11-20' });
    const books = A({ id: BOOKS, title: 'Book list', subject: 'English', due_date: '2026-11-03', given_at: at('2026-10-30', '17:00'), given_by: 'alex@example.com', plan_rev: 1 });
    S(books, 1, { title: 'Write down 5 books', minutes: 20, day: '2026-11-02', source: 'typed' });
    const cell = A({ id: CELL, title: 'Model of a cell', subject: 'Science', due_date: '2026-12-04', plan_rev: 1 });
    S(cell, 1, { kind: 'start', title: 'Read the instructions', minutes: 10, day: '2026-11-23' });
    S(cell, 2, { kind: 'milestone', title: 'Cell drawn', minutes: 20, day: '2026-11-30' });
    S(cell, 3, { kind: 'check', title: 'Check the labels', minutes: 15, day: '2026-12-02' });
    S(cell, 4, { kind: 'turn_in', title: 'Turn it in', minutes: 5, day: '2026-12-04' });
    A({ title: 'Map of the town', subject: 'Geography', due_date: '2026-11-12', status: 'dropped', updated_at: at('2026-11-04', '18:00') });
    return d;
  };
  // What the page drew in a timeline (sel): its head of days and its rows.
  const readTl = (page, sel) => page.evaluate((sel) => {
    const root = document.querySelector(sel);
    if (!root) return null;
    const txt = (el, s) => { const x = el && (s ? el.querySelector(s) : el); return x ? x.textContent.replace(/\s+/g, ' ').trim() : null; };
    const col = (el) => (el ? el.style.gridColumn || null : null);
    const flags = (el) => ['is-done', 'is-behind', 'is-late', 'is-past'].filter((c) => el.classList.contains(c)).map((c) => ` ${c.slice(3)}`).join('');
    const head = Array.from(root.querySelectorAll('.plan-tl-hday'));
    const idx = (cls) => head.map((d, i) => (d.classList.contains(cls) ? i : -1)).filter((i) => i >= 0);
    return {
      label: root.getAttribute('aria-label'), days: head.map((d) => `${txt(d, '.plan-tl-letter')}${txt(d, '.plan-tl-date')}`), month: txt(head[0], '.plan-tl-month'),
      today: idx('is-today'), mon: idx('is-mon'), off: idx('is-off'), due: idx('is-due'), key: txt(root, '.plan-tl-key'),
      rows: Array.from(root.querySelectorAll('.plan-tl-row')).map((r) => {
        const a = r.querySelector('a.plan-tl-name');
        const bar = r.querySelector('.plan-tl-bar');
        const fill = r.querySelector('.plan-tl-fill');
        return {
          id: r.dataset.id || null, late: r.classList.contains('is-late'), href: a ? a.getAttribute('href') : null, title: txt(r, '.plan-tl-title'), sub: txt(r, '.plan-tl-sub'),
          sr: txt(r, '.plan-tl-name > .sr-only'), bar: bar ? `${col(bar)}${flags(bar)}` : null, fill: fill ? fill.style.width : null,
          ms: Array.from(r.querySelectorAll('.plan-tl-ms')).map((m) => `${col(m)}${flags(m)}`), due: col(r.querySelector('.plan-tl-due')),
          arrow: !!r.querySelector('.plan-tl-track > .plan-tl-arrow'), today: col(r.querySelector('.plan-tl-cell.is-today')),
          steps: Array.from(r.querySelectorAll('.plan-tl-step')).map((x) => `${col(x.closest('.plan-tl-slot'))}:${txt(x, '.plan-tl-min')}${flags(x)}`),
          stepSr: Array.from(r.querySelectorAll('.plan-tl-step .sr-only')).map((x) => txt(x)),
        };
      }),
    };
  }, sel);
  const TL = '[data-sec="timeline"] .plan-tl-overview';
  const CHART = '.hw-a [data-ref="chart"] .plan-tl-chart';
  const TL_SHOTS = `${(process.env.TIMELINE_SHOTS || SHOTS).replace(/\/+$/, '')}/`;
  require('fs').mkdirSync(TL_SHOTS, { recursive: true });
  {
    ({ page, db, log } = await open({ label: 'timeline', db: timelineDb() }));
    check('timelines: Next 3 weeks between Assignments and lessons and This week, its heading "Next 3 weeks"',
      same(await secs(page), ['approve', 'check', 'talk', 'qa', 'assignments', 'timeline', 'week', 'points', 'switches'])
      && (await tc(page, '[data-sec="timeline"] > .sec-head')) === 'Next 3 weeks', JSON.stringify([await secs(page), await tc(page, '[data-sec="timeline"] > .sec-head')]));
    const tlPick = () => page.$eval('[data-sec="timeline"] select[name="tl-range"]', (x) => ({ value: x.value, options: [...x.options].map((o) => o.textContent), label: x.getAttribute('aria-label') })).catch(() => null);
    check('a parent picks how far Next 3 weeks reaches: 3 days · a week · 2 weeks · 3 weeks, on 3 weeks', same(await tlPick(),
      { value: '21', options: ['Next 3 days', 'Next week', 'Next 2 weeks', 'Next 3 weeks'], label: 'How far ahead' }), JSON.stringify(await tlPick()));
    const ov = await readTl(page, TL);
    check('the overview: 21 days from today, "Open assignments, Thu Nov 5 to Wed Nov 25", Nov on the first, today\'s column first, each week from its Monday',
      !!ov && ov.label === 'Open assignments, Thu Nov 5 to Wed Nov 25' && ov.days.length === 21 && ov.days[0] === 'T5' && ov.days[4] === 'M9' && ov.days[20] === 'W25'
      && ov.month === 'Nov' && same(ov.today, [0]) && same(ov.mon, [4, 11, 18]) && ov.key === 'milestone due date today', JSON.stringify(ov && [ov.label, ov.days, ov.month, ov.today, ov.mon, ov.key]));
    const rows = ov ? ov.rows : [];
    const row = (id) => rows.find((r) => r.id === id) || {};
    check('a row per open assignment and lesson, by due date (not the done, the dropped or the old ones), each a link to its page',
      same(rows.map((r) => r.title), ['Book list', 'Worksheet 5.1', 'Fractions practice', 'History timeline', 'Science project: river poster', 'Essay: a river\'s journey', 'Model of a cell'])
      && same(rows.map((r) => r.href), [BOOKS, MATH, FRACTIONS, HIST, SCI, ESSAY, CELL].map((id) => `#/homework/${id}`)) && rows.every((r) => r.today === '1'),
      JSON.stringify(rows.map((r) => [r.title, r.href, r.today])));
    const essay = row(ESSAY);
    check('the two-week essay: its bar from its first step day (Mon) to its due date, nothing done yet, its two milestones as diamonds on their days, the due date a flag',
      essay.bar === '5 / 17' && essay.fill === '0%' && same(essay.ms, ['6', '12']) && essay.due === '16' && !essay.arrow && !essay.late
      && essay.sub === 'English · 0 of 7 · due Fri Nov 20', JSON.stringify(essay));
    check('... and its label for screen readers: "Essay: a river\'s journey · steps from Mon Nov 9 · milestone Outline Tue Nov 10 · milestone Full draft Mon Nov 16 · due Fri Nov 20 · 0 of 7 steps done"',
      essay.sr === 'Essay: a river\'s journey · steps from Mon Nov 9 · milestone Outline Tue Nov 10 · milestone Full draft Mon Nov 16 · due Fri Nov 20 · 0 of 7 steps done', essay.sr);
    const sci = row(SCI);
    check('the science project: from today (its first step was Monday) to Fri Nov 13, 3 of 8 done filled; Outline done before today not drawn, Full draft (Mon, not done) behind on today',
      sci.bar === '1 / 10' && sci.fill === '37.5%' && same(sci.ms, ['1 behind']) && sci.due === '9' && sci.sub === 'Science · 3 of 8 · due Fri Nov 13'
      && sci.sr === 'Science project: river poster · steps from Thu Nov 5 · milestone Outline with 3 main points done · milestone Full draft Mon Nov 2 · due Fri Nov 13 · 3 of 8 steps done', JSON.stringify(sci));
    const books = row(BOOKS);
    check('the book list, due Tuesday and still open: marked late (on today\'s column, no flag)', books.late && books.bar === '1 / 2 late' && books.due === null
      && books.sub === 'English · 0 of 1 · late · due Tue Nov 3' && books.sr === 'Book list · late · due Tue Nov 3 · 0 of 1 steps done', JSON.stringify(books));
    const cell = row(CELL);
    check('the cell model, due Dec 4 (past the 3 weeks): its bar from its first step day to the edge, an arrow, "due Fri Dec 4"; its milestone past the days not drawn',
      cell.bar === '19 / 22 past' && cell.arrow && cell.due === null && !cell.ms.length && cell.sub === 'Science · 0 of 4 · due Fri Dec 4', JSON.stringify(cell));
    const les = row(FRACTIONS);
    const hist = row(HIST);
    check('the lesson without a plan: "no plan yet", from today to its do-by day; the history timeline 1 of 4 with its checked milestone (before today) not drawn',
      les.bar === '1 / 6' && les.fill === null && les.due === '5' && les.sub === 'Math · no plan yet · do by Mon Nov 9' && hist.bar === '1 / 8' && hist.fill === '25%' && !hist.ms.length
      && hist.due === '7' && hist.sub === 'History · 1 of 4 · due Wed Nov 11', JSON.stringify([les, hist]));
    // No request of its own: the steps of every assignment in the page's one batched read, no request (REST or RPC) that
    // names one open assignment, and no token function.
    const OPEN = [BOOKS, MATH, FRACTIONS, HIST, SCI, ESSAY, CELL];
    const stepReads = log.filter((l) => l.startsWith('GET /rest/v1/homework_steps?'));
    const perOne = log.filter((l) => OPEN.some((id) => l.includes(`eq.${id}`)))
      .concat((db.rpcCalls || []).filter((c) => OPEN.some((id) => JSON.stringify(c.body || null).includes(id))).map((c) => `rpc/${c.name}`));
    check('the timeline is read from what the page already reads (no other request): the steps in one read for every assignment, no request for one of them, no token function',
      stepReads.length === 1 && stepReads[0].includes('assignment_id=in.') && !perOne.length && !log.some((l) => /rpc\/(homework_by_token|tutor_view_by_token)/.test(l)),
      JSON.stringify({ stepReads: stepReads.length, perOne: perOne.slice(0, 3) }));
    // A row's link opens the assignment, with its chart above the editor.
    await page.click(`${TL} .plan-tl-row[data-id="${ESSAY}"] a.plan-tl-name`);
    await until(page, (id) => location.hash === `#/homework/${id}` && !!document.querySelector('.hw-a[data-id]'), 4000, ESSAY);
    await settle(page);
    const ch = await readTl(page, CHART);
    check('a row\'s link opens its assignment: the chart above the plan editor', (await page.evaluate(() => location.hash)) === `#/homework/${ESSAY}` && !!ch
      && await page.evaluate(() => !!(document.querySelector('[data-ref="chart"]').compareDocumentPosition(document.querySelector('[data-ref="editor"]')) & Node.DOCUMENT_POSITION_FOLLOWING)),
      await page.evaluate(() => location.hash));
    check('the essay\'s chart: today (before its first step) to the due date, 16 days; Mondays; Fri and Sat without homework time shaded; the due day marked',
      !!ch && ch.label === 'Plan by day, Thu Nov 5 to Fri Nov 20' && ch.days.length === 16 && same(ch.today, [0]) && same(ch.mon, [4, 11]) && same(ch.off, [1, 2, 8, 9, 15])
      && same(ch.due, [15]) && ch.key === 'done from earlier milestone turn in no homework time', JSON.stringify(ch && [ch.label, ch.days.length, ch.today, ch.mon, ch.off, ch.due, ch.key]));
    check('... a row per phase: the steps up to each milestone, then Check and turn in, each with its steps and minutes; each step a block on its day with its minutes',
      !!ch && same(ch.rows.map((r) => [r.title, r.sub, r.steps]), [['Outline', '2 steps · 30 min', ['5:10', '6:20']], ['Full draft', '3 steps · 1 h', ['7:20', '8:20', '12:20']],
        ['Check and turn in', '2 steps · 20 min', ['13:15', '16:5']]]) && ch.rows.every((r) => r.today === '1'), JSON.stringify(ch && ch.rows.map((r) => [r.title, r.sub, r.steps, r.today])));
    check('... each block says what it is for screen readers', !!ch && same(ch.rows[0].stepSr, ['Copy the requirements into your notes · start · Mon Nov 9 · 10 min', 'Outline · milestone · Tue Nov 10 · 20 min']),
      JSON.stringify(ch && ch.rows[0].stepSr));
    // A save in the editor draws the chart again: the second half moved to Sunday.
    await page.selectOption(`${ED} .plan-step[data-i="3"] select[name="day"]`, '2026-11-15');
    await page.click(`${ED} [data-act="save"]`);
    await settle(page);
    const moved = await readTl(page, CHART);
    check('a save moves the block: "Draft the second half" on Sunday (the plan as saved, read again)', (lastCall(db, 'save_homework_plan').body.p_steps || [])[3].day === '2026-11-15'
      && !!moved && same(moved.rows[1].steps, ['7:20', '11:20', '12:20']), JSON.stringify(moved && moved.rows[1].steps));
    // The science project: from its first step (Monday, before today) to its due date; done steps filled; Full draft behind.
    await go(page, `#/homework/${SCI}`);
    const sc = await readTl(page, CHART);
    check('the science project\'s chart: Mon Nov 2 to Fri Nov 13, today the 4th day, its done steps filled, Full draft (Monday, not done) "from earlier"',
      !!sc && sc.label === 'Plan by day, Mon Nov 2 to Fri Nov 13' && sc.days.length === 12 && same(sc.today, [3]) && same(sc.off, [4, 5, 11])
      && same(sc.rows.map((r) => [r.title, r.sub, r.steps]), [['Outline with 3 main points', '3 steps · 50 min', ['1:10 done', '2:20 done', '3:20 done']],
        ['Full draft', '1 step · 20 min', ['1:20 behind']], ['Check and turn in', '4 steps · 1 h 05', ['4:20', '8:20', '9:20', '12:5']]])
      && same(sc.rows[1].stepSr, ['Full draft · milestone · Mon Nov 2 · 20 min · from earlier']), JSON.stringify(sc && [sc.label, sc.today, sc.off, sc.rows.map((r) => [r.title, r.sub, r.steps, r.stepSr])]));
    // No chart for a plan on one day, or no plan.
    await go(page, `#/homework/${MATH}`);
    const oneDay = !(await page.$(CHART)) && !!(await page.$(`${ED} .plan-editor`));
    await go(page, `#/homework/${FRACTIONS}`);
    check('no chart for a plan on one day (the worksheet) or no plan (the lesson)', oneDay && !(await page.$(CHART)) && !!(await page.$(`${ED} .plan-editor`)));
    await page.context().close();
  }
  {
    // A class name of 38 characters (the school's feed and the form allow 40): at 1280px it wraps inside the name column,
    // never into the days.
    const long = timelineDb();
    long.assignments.find((a) => a.id === ESSAY).subject = 'English Language Arts 7 Honors Section';
    ({ page } = await open({ label: 'timeline-long-class', db: long }));
    const spill = await page.evaluate((sel) => Array.from(document.querySelectorAll(`${sel} .plan-tl-row`)).map((r) => {
      const right = r.querySelector('.plan-tl-name').getBoundingClientRect().right;
      const ends = Array.from(r.querySelectorAll('.plan-tl-sub > span')).flatMap((x) => Array.from(x.getClientRects()).map((b) => b.right));
      return { id: r.dataset.id, right, over: ends.filter((x) => x > right + 0.5) };
    }), TL);
    const essayRow = spill.find((r) => r.id === ESSAY) || {};
    check('a class name of 38 characters at 1280px: it wraps inside the name column (no part of any row\'s line runs into the days)',
      spill.length === 7 && spill.every((r) => !r.over.length) && (await page.$eval(`${TL} .plan-tl-row[data-id="${ESSAY}"] .plan-tl-sub`, (e) => e.textContent)).startsWith('English Language Arts 7 Honors Section'),
      JSON.stringify(essayRow));
    await page.context().close();
  }
  {
    // Nothing open: no Next 3 weeks at all.
    const none = fullDb();
    none.assignments.filter((a) => a.status === 'open').forEach((a) => Object.assign(a, { status: 'done', done_at: at(TODAY, '10:00') }));
    ({ page, db } = await open({ label: 'timeline-none', db: none }));
    const left = await secs(page);
    check('nothing open: no Next 3 weeks (the done ones folded under Assignments and lessons, then This week)', !(await page.$('[data-sec="timeline"]')) && !(await page.$('.plan-tl'))
      && !left.includes('timeline') && left.indexOf('week') === left.indexOf('assignments') + 1 && !!(await page.$('[data-sec="assignments"] details.hw-done')), JSON.stringify(left));
    await page.context().close();
  }
  // Phones and desktops, light and dark: no sideways page scroll (a chart wider than its box scrolls inside it).
  for (const [w, ctxOpts] of [[390, phone], [1280, { viewport: { width: 1280, height: 900 } }]]) {
    for (const scheme of ['light', 'dark']) {
      ({ page } = await open({ label: `timeline-${w}-${scheme}`, db: timelineDb(), ctx: Object.assign({ colorScheme: scheme }, ctxOpts) }));
      const lay = await page.evaluate((sel) => {
        const r = document.querySelector(`${sel} .plan-tl-row`);
        const n = r.querySelector('.plan-tl-name').getBoundingClientRect();
        const t = r.querySelector('.plan-tl-track').getBoundingClientRect();
        const box = document.querySelector(`${sel} .plan-tl-scroll`);
        return { beside: n.right <= t.left, over: n.bottom <= t.top + 1, links: Array.from(document.querySelectorAll(`${sel} a.plan-tl-name`)).every((a) => a.getBoundingClientRect().height >= 44),
          fits: box.scrollWidth <= box.clientWidth + 1 };
      }, TL);
      check(`timelines ${w}px (${scheme}): Next 3 weeks with no sideways page scroll, ${w < 540 ? 'each name over its days' : 'each name beside its days'}, the 3 weeks inside the card, each link at least 44px tall`,
        await noSideScroll(page) && (w < 540 ? lay.over : lay.beside) && lay.fits && lay.links, JSON.stringify(lay));
      await page.evaluate(() => { document.activeElement.blur(); window.scrollTo(0, 0); });
      await page.locator('[data-sec="timeline"]').screenshot({ path: `${TL_SHOTS}homework-next-3-weeks-${w}-${scheme}.png` });
      await go(page, `#/homework/${ESSAY}`);
      const box = await page.evaluate((sel) => { const b = document.querySelector(`${sel} .plan-tl-scroll`); return b ? { sw: b.scrollWidth, cw: b.clientWidth, ox: getComputedStyle(b).overflowX } : null; }, CHART);
      check(`timelines ${w}px (${scheme}): the essay's chart with no sideways page scroll (it scrolls inside its own box when wider)`, await noSideScroll(page) && !!box
        && (box.sw <= box.cw + 1 || box.ox === 'auto'), JSON.stringify(box));
      // It opens on what's next: its due day (Fri Nov 20) and every step in view, though 16 days are wider than a phone's box;
      // the box scrolls by keyboard.
      const seen = await page.evaluate((sel) => {
        const b = document.querySelector(`${sel} .plan-tl-scroll`);
        const r = b.getBoundingClientRect();
        const inside = (el) => { const x = el.getBoundingClientRect(); return x.left >= r.left - 0.5 && x.right <= r.right + 0.5; };
        return { due: inside(b.querySelector('.plan-tl-hday.is-due')), steps: Array.from(b.querySelectorAll('.plan-tl-step')).every(inside), at: b.scrollLeft,
          tab: b.getAttribute('tabindex'), label: b.getAttribute('aria-label') };
      }, CHART);
      check(`timelines ${w}px (${scheme}): the essay's chart opens with its due day and every step in view; its box scrolls by keyboard (tabindex 0, labelled)`,
        seen.due && seen.steps && seen.tab === '0' && seen.label === 'Plan by day, Thu Nov 5 to Fri Nov 20', JSON.stringify(seen));
      await page.evaluate(() => { document.activeElement.blur(); window.scrollTo(0, 0); });
      await page.locator('.hw-a [data-ref="chart"]').screenshot({ path: `${TL_SHOTS}homework-chart-${w}-${scheme}.png` });
      await page.screenshot({ path: `${TL_SHOTS}homework-assignment-${w}-${scheme}.png`, fullPage: true });
      await go(page, '#/homework');
      await page.screenshot({ path: `${TL_SHOTS}homework-list-${w}-${scheme}.png`, fullPage: true });
      await page.context().close();
    }
  }

  // Next 3 weeks' range: a parent's choice, remembered on this device (no migration)
  {
    ({ page, db, log } = await open({ label: 'timeline-range', db: timelineDb() }));
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '7');
    await sleep(200);
    let ov7 = await readTl(page, TL);
    check('Next week: the heading follows, 7 days from today, late ones still there; remembered on this device',
      (await page.$eval('[data-sec="timeline"] > .sec-head', (h) => h.textContent.trim())) === 'Next week' && !!ov7 && ov7.days.length === 7 && ov7.days[6] === 'W11'
      && ov7.label === 'Open assignments, Thu Nov 5 to Wed Nov 11' && ov7.rows.some((r) => r.id === BOOKS && r.late)
      && (await page.evaluate(() => localStorage.getItem('hh.hw.tl_days'))) === '7', JSON.stringify(ov7 && [ov7.label, ov7.days]));
    await page.reload();
    await page.waitForSelector(TL);
    ov7 = await readTl(page, TL);
    check('... still Next week after a reload', (await page.$eval('[data-sec="timeline"] > .sec-head', (h) => h.textContent.trim())) === 'Next week' && ov7.days.length === 7
      && (await page.inputValue('[data-sec="timeline"] select[name="tl-range"]')) === '7', JSON.stringify(ov7 && ov7.days));
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '3');
    await sleep(200);
    const ov3 = await readTl(page, TL);
    check('Next 3 days: Thu Nov 5 to Sat Nov 7', (await page.$eval('[data-sec="timeline"] > .sec-head', (h) => h.textContent.trim())) === 'Next 3 days'
      && !!ov3 && ov3.days.length === 3 && ov3.label === 'Open assignments, Thu Nov 5 to Sat Nov 7', JSON.stringify(ov3 && [ov3.label, ov3.days]));
    // Only what the 3 days hold (the owner, 4 Nov: "when I filter to 3 days it still shows over a month").
    const more3 = await page.$eval('[data-sec="timeline"] .plan-tl-more', (x) => x.textContent.trim()).catch(() => null);
    check('... only what the 3 days hold: due by Sat Nov 7 (the late book list too) or a step not done planned by then; the rest counted under the rows',
      same(ov3.rows.map((r) => r.title), ['Book list', 'Worksheet 5.1', 'Science project: river poster']) && more3 === '4 more due after Sat Nov 7',
      JSON.stringify([ov3.rows.map((r) => r.title), more3]));
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '14');
    await sleep(200);
    const ov14 = await readTl(page, TL);
    check('Next 2 weeks: 14 days', (await page.$eval('[data-sec="timeline"] > .sec-head', (h) => h.textContent.trim())) === 'Next 2 weeks' && !!ov14 && ov14.days.length === 14, JSON.stringify(ov14 && ov14.days));
    await page.context().close();
    ({ page, db, log } = await open({ label: 'timeline-range-sam', db: timelineDb(), email: 'sam@example.com' }));
    check('Sam: Next 3 weeks with no picker', (await page.$eval('[data-sec="timeline"] > .sec-head', (h) => h.textContent.trim())) === 'Next 3 weeks'
      && !(await page.$('[data-sec="timeline"] select')));
    await page.context().close();
  }

  // Bars or Days (docs/v1.3-homework.md §41, no migration): the same days as columns, today first, remembered on this device
  {
    const readDays = (page) => page.evaluate(() => {
      const root = document.querySelector('[data-sec="timeline"] .hw-days');
      if (!root) return null;
      const t = (x) => x.textContent.replace(/\s+/g, ' ').trim();
      return {
        week: root.classList.contains('is-week'), label: root.getAttribute('aria-label'),
        cols: [...root.querySelectorAll(':scope > .hw-dy')].map((c) => ({
          h: t(c.querySelector('.hw-dy-h')), today: c.classList.contains('is-today'), earlier: c.classList.contains('is-earlier'),
          items: [...c.querySelectorAll('.hw-dy-item')].map((a) => `${t(a.querySelector('.hw-dy-t'))}${a.classList.contains('is-late') ? ' [late]' : ''}${a.classList.contains('is-done') ? ' [done]' : ''}`),
          hrefs: [...c.querySelectorAll('.hw-dy-item')].map((a) => a.getAttribute('href')), none: !!c.querySelector('.hw-dy-none'),
        })),
      };
    });
    const views = (page) => page.$$eval('[data-sec="timeline"] .hw-tl-view', (bs) => bs.map((b) => `${b.textContent.trim()}:${b.getAttribute('aria-pressed')}`));
    ({ page, db, log } = await open({ label: 'timeline-days', db: timelineDb() }));
    check('on Next 3 weeks (the default): the bars, with no Bars | Days (Days is offered on Next week only)', !(await page.$('.hw-tl-views')) && !!(await page.$(TL)) && !(await page.$('.hw-days')),
      JSON.stringify(await views(page)));
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '7');
    await sleep(200);
    check('Next week: Bars | Days beside the range, on Bars; the bars as before', same(await views(page), ['Bars:true', 'Days:false']) && !!(await page.$(TL)) && !(await page.$('.hw-days')),
      JSON.stringify(await views(page)));
    await page.click('[data-sec="timeline"] [data-act="tl-view"][data-view="days"]');
    await sleep(200);
    let dv = await readDays(page);
    const heads = dv ? dv.cols.map((c) => c.h) : [];
    check('Days on Next week: no bars; an Earlier column, then 7 days from today, "Today · Thu Nov 5", "Tomorrow · Fri Nov 6", then Sat Nov 7 to Wed Nov 11',
      !!dv && !(await page.$(TL)) && dv.week && dv.label === 'Day by day' && same(await views(page), ['Bars:false', 'Days:true'])
      && same(heads, ['Earlier, not done', 'Today · Thu Nov 5', 'Tomorrow · Fri Nov 6', 'Sat Nov 7', 'Sun Nov 8', 'Mon Nov 9', 'Tue Nov 10', 'Wed Nov 11'])
      && dv.cols[0].earlier && dv.cols[1].today && dv.cols.filter((c) => c.today).length === 1, JSON.stringify(heads));
    const colOf = (h) => (dv.cols.find((c) => c.h === h) || {});
    check('Earlier: the late book list ("Was due Tue") and its step not done, in red, each a link to the book list',
      same(colOf('Earlier, not done').items.slice(0, 2), ['Was due Tue: Book list [late]', 'Write down 5 books 20 min [late]'])
      && colOf('Earlier, not done').hrefs.slice(0, 2).every((h) => h === `#/homework/${BOOKS}`), JSON.stringify(colOf('Earlier, not done')));
    check('the essay\'s steps on their days, each with its minutes and a link to the essay',
      colOf('Mon Nov 9').items.includes('Copy the requirements into your notes 10 min') && colOf('Tue Nov 10').items.includes('Outline 20 min')
      && colOf('Wed Nov 11').items.includes('Draft the first half 20 min') && colOf('Mon Nov 9').hrefs.includes(`#/homework/${ESSAY}`),
      JSON.stringify([colOf('Mon Nov 9'), colOf('Tue Nov 10'), colOf('Wed Nov 11')]));
    check('nothing past Wed Nov 11 (the essay\'s Fri Nov 20 turn-in is not here); an empty day says "Nothing"',
      !dv.cols.some((c) => c.hrefs.some((h, i) => h === `#/homework/${ESSAY}` && c.items[i].startsWith('Turn it in'))) && dv.cols.filter((c) => c.items.length === 0).every((c) => c.none),
      JSON.stringify(dv.cols.map((c) => [c.h, c.items.length, c.none])));
    check('... a due item reads "Due: <title>" on its day', dv.cols.slice(1).every((c) => c.items.filter((x) => x.startsWith('Due')).every((x) => /^Due: /.test(x))),
      JSON.stringify(dv.cols.map((c) => c.items)));
    check('remembered on this device', (await page.evaluate(() => localStorage.getItem('hh.hw.tl_view'))) === 'days');
    const wide = await page.evaluate(() => { const r = document.querySelector('.hw-days'); const cs = [...r.children].map((c) => c.getBoundingClientRect());
      return { all: cs.every((b) => b.right <= r.getBoundingClientRect().right + 1), oneRow: cs.every((b) => Math.abs(b.top - cs[0].top) < 2), page: document.documentElement.scrollWidth <= innerWidth }; });
    check('on a wide screen the whole week shows at once, side by side, no sideways scroll', wide.all && wide.oneRow && wide.page, JSON.stringify(wide));
    await page.screenshot({ path: `${TL_SHOTS}homework-days-1280.png`, fullPage: true });
    await page.reload();
    await page.waitForSelector('.hw-days');
    check('... still Days after a reload', same(await views(page), ['Bars:false', 'Days:true']));
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '14');
    await sleep(200);
    check('Next 2 weeks: back to the bars, the switch gone, Days still saved', !(await page.$('.hw-tl-views')) && !(await page.$('.hw-days')) && !!(await page.$(TL))
      && (await page.evaluate(() => localStorage.getItem('hh.hw.tl_view'))) === 'days');
    await page.selectOption('[data-sec="timeline"] select[name="tl-range"]', '7');
    await sleep(200);
    check('... and Next week again: Days, as left', !!(await page.$('.hw-days')) && same(await views(page), ['Bars:false', 'Days:true']));
    await page.context().close();

    ({ page, db, log } = await open({ label: 'timeline-days-phone', db: timelineDb(), ctx: { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true } }));
    await page.evaluate(() => { localStorage.setItem('hh.hw.tl_view', 'days'); localStorage.setItem('hh.hw.tl_days', '7'); });
    await page.reload();
    await page.waitForSelector('.hw-days');
    await sleep(200);
    const phone = await page.evaluate(() => {
      const r = document.querySelector('.hw-days');
      const box = r.getBoundingClientRect();
      const cs = [...r.children].map((c) => c.getBoundingClientRect());
      const shown = cs.filter((b) => b.left >= box.left - 1 && b.right <= box.right + 1).length;
      return { shown, scrolls: r.scrollWidth > r.clientWidth + 10, snap: getComputedStyle(r).scrollSnapType, page: document.documentElement.scrollWidth <= innerWidth,
        cols: cs.length };
    });
    check('on a phone: three columns across, the rest a swipe away (they snap), no sideways page scroll', phone.shown === 3 && phone.scrolls && /x/.test(phone.snap)
      && phone.page && phone.cols === 8, JSON.stringify(phone));
    await page.$eval('.hw-days', (r) => { r.scrollLeft = r.scrollWidth; });
    await sleep(200);
    const end = await page.evaluate(() => { const r = document.querySelector('.hw-days'); const last = r.lastElementChild.getBoundingClientRect(); const box = r.getBoundingClientRect();
      return { h: r.lastElementChild.querySelector('.hw-dy-h').textContent, in: last.right <= box.right + 1 && last.left >= box.left - 1 }; });
    check('... swiped to the end, Wed Nov 11 is in view', end.h === 'Wed Nov 11' && end.in, JSON.stringify(end));
    await page.$eval('.hw-days', (r) => { r.scrollLeft = 0; });
    for (const scheme of ['light', 'dark']) {
      await page.emulateMedia({ colorScheme: scheme });
      await sleep(100);
      await page.locator('[data-sec="timeline"]').screenshot({ path: `${TL_SHOTS}homework-days-390-${scheme}.png` });
    }
    await page.context().close();

    ({ page, db, log } = await open({ label: 'timeline-days-sam', db: timelineDb(), email: 'sam@example.com' }));
    await page.evaluate(() => localStorage.setItem('hh.hw.tl_view', 'days'));
    await page.reload();
    await page.waitForSelector(TL);
    check('Sam: the bars, with no Bars | Days (like the range, a parent\'s or the coach\'s), even with Days saved on the device',
      !(await page.$('.hw-tl-views')) && !(await page.$('.hw-days')) && !!(await page.$(TL)));
    await page.context().close();
  }

  // =====================================================================
  // 13. Print (no migration): his open assignments by due date, their steps to tick; English or Spanish; parents only
  // =====================================================================
  {
    ({ page, db, log } = await open({ label: 'print' }));
    await page.evaluate(() => { window.__printed = 0; window.print = () => { window.__printed += 1; }; });
    await page.click('[data-sec="assignments"] [data-act="print"]');
    await page.waitForSelector('#formDialog[open] select[name="range"]');
    const form = await page.evaluate(() => { const f = document.querySelector('#formDialog form'); return { range: f.elements.range.value, lang: f.elements.lang.value, details: f.elements.details.checked }; });
    check('print: the form opens on the next 2 weeks, in his language (English), without the teacher\'s text', same(form, { range: 'soon', lang: 'en', details: false }), JSON.stringify(form));
    await page.click('#formDialog button[type="submit"]');
    await page.waitForFunction(() => window.__printed === 1);
    const en = await page.evaluate(() => {
      const s = document.getElementById('print-sheet');
      return { printing: document.body.classList.contains('printing'), lang: s.lang, title: s.querySelector('h1').textContent, when: s.querySelector('.ps-head p').textContent,
        names: [...s.querySelectorAll('.ps-assign h2')].map((h) => h.textContent), subs: [...s.querySelectorAll('.ps-sub')].map((p) => p.textContent),
        sciSteps: [...s.querySelectorAll('.ps-assign')][3].querySelectorAll('.ps-item').length, sciDone: [...s.querySelectorAll('.ps-assign')][3].querySelectorAll('.ps-done').length,
        lesson: [...s.querySelectorAll('.ps-assign')][1].querySelector('.ps-empty') ? [...s.querySelectorAll('.ps-assign')][1].querySelector('.ps-empty').textContent : '',
        text: s.innerText.replace(/\s+/g, ' '), page: document.getElementById('print-page').textContent };
    });
    check('print: Jordan\'s open work due by Wed Nov 18, by due date: Worksheet 5.1, Fractions practice (a lesson), History timeline, the river poster; nothing done',
      en.printing && en.lang === 'en' && en.title === 'Jordan\'s homework' && en.when === 'Due by Wed Nov 18'
        && same(en.names, ['Worksheet 5.1', 'Fractions practice', 'History timeline', 'Science project: river poster']) && !/Spelling list|Book report/.test(en.text)
        && !/landscape/.test(en.page), JSON.stringify(en));
    check('print: each with its class and due day ("Math · Do by Mon Nov 9 · Lesson" for the lesson)',
      same(en.subs, ['Math · Due Fri Nov 6', 'Math · Do by Mon Nov 9 · Lesson', 'History · Due Wed Nov 11', 'Science · Due Fri Nov 13']), JSON.stringify(en.subs));
    check('print: a given plan\'s steps as boxes with their days (8 for the poster, 3 ticked); a plan not given reads "Being planned"; the teacher\'s text left out',
      en.sciSteps === 8 && en.sciDone === 3 && en.lesson === 'Being planned: no steps yet.' && !/Make a poster about a river/.test(en.text)
        && /Thu Nov 5 Draft the first half 20 min/.test(en.text), en.text);
    await page.evaluate(() => window.dispatchEvent(new Event('afterprint')));
    const printed = async (range, n) => {
      await page.click('[data-sec="assignments"] [data-act="print"]');
      await page.waitForSelector('#formDialog[open] select[name="range"]');
      await page.selectOption('#formDialog select[name="range"]', range);
      await page.click('#formDialog button[type="submit"]');
      await page.waitForFunction((n) => window.__printed === n, n);
      const r = await page.evaluate(() => { const s = document.getElementById('print-sheet'); return { when: s.querySelector('.ps-head p').textContent, names: [...s.querySelectorAll('.ps-assign h2')].map((h) => h.textContent) }; });
      await page.evaluate(() => window.dispatchEvent(new Event('afterprint')));
      return r;
    };
    await page.click('[data-sec="assignments"] [data-act="print"]');
    await page.waitForSelector('#formDialog[open] select[name="range"]');
    const ranges = await page.$$eval('#formDialog select[name="range"] option', (os) => os.map((o) => [o.value, o.textContent]));
    check('print: Which offers 3 days, a week, 2 weeks, 3 weeks (each with any late) and everything open', same(ranges, [['d3', 'Due in the next 3 days (and any late)'],
      ['w1', 'Due in the next week (and any late)'], ['soon', 'Due in the next 2 weeks (and any late)'], ['w3', 'Due in the next 3 weeks (and any late)'], ['all', 'Everything open']]), JSON.stringify(ranges));
    await page.keyboard.press('Escape');
    await sleep(200);
    const p3 = await printed('d3', 2);
    check('print: the next 3 days: due by Sat Nov 7 (Worksheet 5.1 only)', p3.when === 'Due by Sat Nov 7' && same(p3.names, ['Worksheet 5.1']), JSON.stringify(p3));
    const p7 = await printed('w1', 3);
    check('print: the next week: due by Wed Nov 11', p7.when === 'Due by Wed Nov 11' && same(p7.names, ['Worksheet 5.1', 'Fractions practice', 'History timeline']), JSON.stringify(p7));
    const p21 = await printed('w3', 4);
    check('print: the next 3 weeks: due by Wed Nov 25', p21.when === 'Due by Wed Nov 25' && same(p21.names, ['Worksheet 5.1', 'Fractions practice', 'History timeline', 'Science project: river poster']), JSON.stringify(p21));

    await page.click('[data-sec="assignments"] [data-act="print"]');
    await page.waitForSelector('#formDialog[open] select[name="range"]');
    await page.selectOption('#formDialog select[name="range"]', 'all');
    await page.selectOption('#formDialog select[name="lang"]', 'es');
    await page.check('#formDialog input[name="details"]');
    await page.click('#formDialog button[type="submit"]');
    await page.waitForFunction(() => window.__printed === 5);
    const es = await page.evaluate(() => {
      const s = document.getElementById('print-sheet');
      return { lang: s.lang, title: s.querySelector('h1').textContent, when: s.querySelector('.ps-head p').textContent,
        details: [...s.querySelectorAll('.ps-details')].map((p) => p.textContent), subs: [...s.querySelectorAll('.ps-sub')].map((p) => p.textContent) };
    });
    check('print: in Spanish, everything open, with the teacher\'s text and its lines',
      es.lang === 'es' && es.title === 'Tareas de Jordan' && es.when === 'Todo lo pendiente' && es.subs[0] === 'Math · Entrega: vie 6 nov'
        && es.details.some((d) => d.startsWith('Make a poster about a river.\nShow its source')), JSON.stringify(es));
    await page.context().close();
    ({ page, db, log } = await open({ label: 'print-sam', email: 'sam@example.com' }));
    check('print: not for Sam (the page has no buttons for the other grown-ups)', !(await page.$('[data-act="print"]')));
    await page.context().close();
  }

  // =====================================================================
  // 14. The school's assigned dates (schema 15, 0015; docs/v1.3-homework.md §23): "The day it was assigned" on the
  // check and on Change dates; New from school's items dated the day each was assigned; Add asks for the due date
  // =====================================================================
  {
    const RPC14 = Object.assign({}, RPC8, { hub_schema_version: () => 14 });
    const RPC15 = Object.assign({}, RPC8, { hub_schema_version: () => 15 });
    const GIVEN = [['2026-10-24', 'Map of the rivers', 'Geography'], ['2026-10-29', 'Equations worksheet', 'Math'], ['2026-11-03', 'Letter to the teacher', 'History'],
      ['2026-11-05', 'Character slides', 'English']];
    const givenDb = (v15, checked) => {
      const d = checkDb(true, GIVEN);
      if (v15) withSchoolAssigned(d);
      if (checked) Object.assign(d.school_feeds[0], { checked: true, date_rule: checked });
      return d;
    };
    // Schema 14: the check and a checked link as before (no third answer, no Change dates).
    ({ page, db } = await open({ label: 'assigned-14', db: givenDb(false, null), rpc: RPC14 }));
    check('schema 14: the check offers Looks right, Use the first date and One day off (no "The day it was assigned")',
      same(await texts(page, `${CHK} button`), ['Looks right', 'Use the first date', 'One day off']), JSON.stringify(await texts(page, `${CHK} button`)));
    await page.context().close();
    ({ page, db } = await open({ label: 'assigned-14-checked', db: givenDb(false, 'end'), rpc: RPC14 }));
    check('schema 14: a checked link has no Change dates, and no dates line', !(await page.$('[data-act="school-redate"]')) && !(await page.$('.hw-feed-dates')),
      await tc(page, FEED('assignments')));
    await page.context().close();

    // Schema 15: "The day it was assigned".
    ({ page, db } = await open({ label: 'assigned-15', db: givenDb(true, null), rpc: RPC15, allowConsole: /status of 400/ }));
    check('schema 15: the check offers "The day it was assigned" too', same(await texts(page, `${CHK} button`), ['Looks right', 'Use the first date', 'The day it was assigned', 'One day off']),
      JSON.stringify(await texts(page, `${CHK} button`)));
    await page.click(`${CHK} [data-act="school-dates"][data-rule="assigned"]`);
    await settle(page);
    check('The day it was assigned: check_school_feed(the link, assigned, 0); the box goes; the toast says to add each with its due date',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'assigned', p_date_shift: 0 }) && !(await page.$(CHK))
      && (await lastToast(page)) === 'Dates checked: the day each was assigned. Add one to Jordan\'s homework with its due date.',
      `${JSON.stringify(lastCall(db, 'check_school_feed').body)} | ${await lastToast(page)}`);
    check('... the Assignments link says how its dates are read, with Change dates',
      (await tc(page, `${FEED('assignments')} .hw-feed-dates`)) === 'Dates: the day each was assigned. You give the due date when you add one.'
      && !!(await page.$(`${FEED('assignments')} [data-act="school-redate"]`)), await tc(page, FEED('assignments')));
    await page.click('[data-keep="new"] summary');
    check('New from school: what was assigned from 10 days ago on (not the map, 12 days ago), each "assigned …"',
      same(await texts(page, '[data-keep="new"] .hw-school-row > span:first-child'),
        ['Math · Equations worksheet · assigned Thu Oct 29', 'History · Letter to the teacher · assigned Tue Nov 3', 'English · Character slides · assigned Thu Nov 5']),
      JSON.stringify(await texts(page, '[data-keep="new"] .hw-school-row > span:first-child')));
    const row = (t) => `[data-keep="new"] .hw-school-row:has-text("${t}")`;
    await page.click(`${row('Letter to the teacher')} [data-do="add"]`);
    const due = `${row('Letter to the teacher')} form[data-form="schooldue"] input[name="due"]`;
    const box = await page.$eval(due, (i) => ({ type: i.type, min: i.min, max: i.max, focus: document.activeElement === i, label: i.closest('label').querySelector('span').textContent })).catch(() => null);
    check('Add on one dated the day it was assigned: a due-date box (from that day to 4 months on), focused, and nothing sent yet',
      !!box && box.type === 'date' && box.min === '2026-11-03' && box.max === '2027-03-05' && box.focus && box.label === 'Due date (assigned Tue Nov 3)'
      && !calls(db, 'school_item_action').length, JSON.stringify(box));
    const err = `${row('Letter to the teacher')} form[data-form="schooldue"] .form-error`;
    await page.click(`${row('Letter to the teacher')} form[data-form="schooldue"] button[type="submit"]`);
    await sleep(150);
    check('... empty: "Choose the due date." and nothing sent', (await tc(page, err)) === 'Choose the due date.' && !calls(db, 'school_item_action').length, await tc(page, err));
    await page.fill(due, '2026-11-02');
    await page.click(`${row('Letter to the teacher')} form[data-form="schooldue"] button[type="submit"]`);
    await sleep(150);
    check('... before the day it was assigned: said, and nothing sent', (await tc(page, err)) === 'Choose a due date from the day it was assigned to 4 months from today.'
      && !calls(db, 'school_item_action').length, await tc(page, err));
    await page.fill(due, '2026-11-10');
    await page.click(`${row('Letter to the teacher')} form[data-form="schooldue"] button[type="submit"]`);
    await settle(page);
    const made = db.assignments.find((a) => a.title === 'Letter to the teacher');
    check('... a week on: school_item_action(the item, add, p_due 2026-11-10); on his homework, due Tue Nov 10; it leaves New from school',
      same(lastCall(db, 'school_item_action').body, { p_item: db.school_items.find((i) => i.title === 'Letter to the teacher').id, p_action: 'add', p_due: '2026-11-10' })
      && !!made && made.due_date === '2026-11-10' && made.added_by === 'school' && (await lastToast(page)) === 'On Jordan\'s homework, due Tue Nov 10: Letter to the teacher'
      && !(await page.$(row('Letter to the teacher'))), `${JSON.stringify(lastCall(db, 'school_item_action').body)} | ${await lastToast(page)}`);
    // Hide needs no date.
    await page.click(`${row('Character slides')} [data-do="hide"]`);
    await settle(page);
    check('Hide: school_item_action(the item, hide), no due date', same(lastCall(db, 'school_item_action').body, { p_item: db.school_items.find((i) => i.title === 'Character slides').id, p_action: 'hide' }),
      JSON.stringify(lastCall(db, 'school_item_action').body));
    // Change dates: the same answers, without the items; Cancel; then Looks right (end).
    await page.click(`${FEED('assignments')} [data-act="school-redate"]`);
    check('Change dates: the answers again (with "The day it was assigned"), what it reads now, and Cancel',
      same(await texts(page, `${CHK} button`), ['Looks right', 'Use the first date', 'The day it was assigned', 'One day off', 'Cancel'])
      && /^Dates: the day each was assigned\. You give the due date when you add one\. If Blackbaud's Assignment Center shows other due dates/.test(await checkLine(page))
      && !(await page.$(`${CHK} .hw-school-items`)) && !(await page.$(`${FEED('assignments')} [data-act="school-redate"]`)), `${await tc(page, CHK)}`);
    await page.click(`${CHK} [data-act="school-redate"]`);
    check('... Cancel closes it, nothing sent', !(await page.$(CHK)) && calls(db, 'check_school_feed').length === 1);
    await page.click(`${FEED('assignments')} [data-act="school-redate"]`);
    await page.click(`${CHK} [data-act="school-dates"][data-rule="end"][data-shift="0"]`);
    await settle(page);
    check('... Looks right: check_school_feed(the link, end, 0); his homework added keeps its due date',
      same(lastCall(db, 'check_school_feed').body, { p_feed: FA, p_date_rule: 'end', p_date_shift: 0 }) && db.assignments.find((a) => a.title === 'Letter to the teacher').due_date === '2026-11-10'
      && (await tc(page, `${FEED('assignments')} .hw-feed-dates`)) === 'Due dates: each item\'s last day.', `${JSON.stringify(lastCall(db, 'check_school_feed').body)} | ${await tc(page, FEED('assignments'))}`);
    await page.context().close();
  }

  // =====================================================================
  // 15. Paste due dates (pages only; docs/v1.3-homework.md §23.5): Blackbaud's Assignment Center in Month view, by due
  // date, pasted over New from school; read in the browser, nothing sent until Add; each found one ticked unless the
  // school shows it done; a weekly title pairs newest with newest; Add is school_item_action(add, p_due) for each ticked
  // =====================================================================
  {
    const RPC15 = Object.assign({}, RPC8, { hub_schema_version: () => 15 });
    const WAIT = [['2026-10-29', 'Equations worksheet', 'Math'], ['2026-10-30', 'Quiz review', 'Math'], ['2026-11-02', 'Vocabulary practice', 'English'],
      ['2026-11-03', 'Letter to the teacher', 'History'], ['2026-11-05', 'Character slides', 'English']];
    const pasteDb = (rule) => {
      const d = checkDb(true, WAIT);
      withSchoolAssigned(d);
      Object.assign(d.school_feeds[0], { checked: true, date_rule: rule || 'assigned' });
      // Last week's Vocabulary practice, hidden: it owns the earlier of the two Vocabulary dates on the page.
      d.school_items.push(schoolItemRow({ id: '5c2f1000-0000-4000-8000-000000000099', feed_id: FA, title: 'Vocabulary practice', subject: 'English', due_date: '2026-10-26', hidden: true }));
      return d;
    };
    // The page as a browser copies it (made-up classes and titles): the filters, then November 2026 in Month view.
    const day = (n, items) => [String(n)].concat(...(items || []).map(([time, title, cls, status]) => [time, title, cls, '100 pts. | Preparation | Assignment', status]));
    const MONTH = (head, days) => ['Skip to Main Content', 'Assignments', 'Display assignments by', 'Assigned date', 'Due date', 'Classes', 'Select allClear all',
      ' English 6 - A ( 12 )', ' Math 6 - B ( 9 )', 'Status', '* Completed', '* To do', ' Hide filters', ' Today', head, 'MonthWeekDay', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
      .concat(days).join('\n');
    const NOV = [].concat(['Nov 1'], day(2, [['3:00 PM', 'Vocabulary Practice', 'English 6 - A', 'Completed']]), day(3),
      day(4, [['12:45 PM', 'Equations worksheet', 'Math 6 - B', 'Completed']]), day(5), day(6), day(7), day(8),
      day(9, [['9:58 AM', 'Vocabulary practice', 'English 6 - A', 'To do']]),
      // A title with a Markdown link around it (pasted from somewhere that keeps links), and a class that isn't his: skipped.
      day(10, [['11:00 PM', '[Letter to the teacher](https://academy.school.example/x)', 'History 6 - C', 'To do'], ['11:30 PM', 'Character slides', 'Science 6 - D', 'To do']]),
      ...[11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30].map((n) => day(n)),
      ['Dec 1'], day(2, [['8:00 AM', 'Quiz review', 'Math 6 - B', 'To do']]), day(3), day(4), day(5));
    const PAGE = MONTH('November 2026', NOV);
    const BOX = 'form[data-form="schoolpaste"]';
    const rowsOf = (page) => texts(page, `${BOX} .hw-paste-rows li`);
    const ticks = (page) => page.$$eval(`${BOX} input[name="pick"]`, (es) => es.map((e) => e.checked));
    const addBtn = (page) => page.$eval(`${BOX} [data-act="paste-add"]`, (b) => ({ text: b.textContent.trim(), disabled: b.disabled })).catch(() => null);
    const pasteIn = async (page, text) => { await page.fill(`${BOX} textarea[name="paste"]`, text); await page.click(`${BOX} button[type="submit"]`); await sleep(150); };

    // Schema 14: no box.
    ({ page, db } = await open({ label: 'paste-14', db: pasteDb(), rpc: Object.assign({}, RPC8, { hub_schema_version: () => 14 }) }));
    check('schema 14: no Paste due dates', !(await page.$('[data-act="school-paste"]')), await tc(page, '[data-row="school"]'));
    await page.context().close();
    // A link read by due dates (Looks right): its items carry due dates, so no box.
    ({ page, db } = await open({ label: 'paste-end', db: pasteDb('end'), rpc: RPC15 }));
    check('a link read by due dates (its items carry due dates): no Paste due dates', !(await page.$('[data-act="school-paste"]')), await tc(page, '[data-row="school"]'));
    await page.context().close();

    ({ page, db } = await open({ label: 'paste', db: pasteDb(), rpc: RPC15 }));
    await page.click('[data-keep="new"] summary');
    check('schema 15, dated the day each was assigned: Paste due dates over New from school', !!(await page.$('[data-keep="new"] [data-act="school-paste"]')),
      await tc(page, '[data-keep="new"]'));
    await page.click('[data-act="school-paste"]');
    check('Paste due dates opens the box: how to copy the page, the box focused, Cancel and Read the dates, no Add yet',
      !!(await page.$(BOX)) && await page.$eval(`${BOX} textarea`, (t) => document.activeElement === t)
      && /Choose Display assignments by: Due date, and Month\./.test(await tc(page, `${BOX} .hw-paste-how`))
      && same(await texts(page, `${BOX} .form-actions button`), ['Cancel', 'Read the dates']), await tc(page, BOX));
    await page.click(`${BOX} button[type="submit"]`);
    await sleep(150);
    check('... Read the dates with nothing pasted: "Paste the Assignments page first."', (await tc(page, `${BOX} .form-error`)) === 'Paste the Assignments page first.');
    await pasteIn(page, 'Math 6 - B\nEquations worksheet\nNov 4');
    check('... a paste with no "<Month> <year>": not the Month view, said; nothing found', /^That isn't Blackbaud's Assignments page in Month view\./.test(await tc(page, `${BOX} .form-error`))
      && !(await page.$(`${BOX} .hw-paste-rows`)), await tc(page, BOX));
    // The Assigned date view: every day is the day each was assigned.
    const OCT = [].concat(['Oct 1'], ...Array.from({ length: 27 }, (x, n) => day(n + 2)),
      day(29, [['12:45 PM', 'Equations worksheet', 'Math 6 - B', 'To do']]), day(30, [['9:00 AM', 'Quiz review', 'Math 6 - B', 'To do']]), day(31));
    await pasteIn(page, MONTH('October 2026', OCT));
    check('... the Assigned date view: "Those are the days each was assigned …", and no Add', /^Those are the days each was assigned, not the due dates\./.test(await tc(page, `${BOX} .form-error`))
      && !(await page.$(`${BOX} [data-act="paste-add"]`)), await tc(page, BOX));
    await page.evaluate(() => { window.__xss = 0; });
    await pasteIn(page, `${PAGE}\n<img src=x onerror="window.__xss=1">`);
    check('the November page: found 4 of 5, each with its subject, title and due date, the one done at school marked so',
      (await tc(page, `${BOX} .hw-paste-found`)) === 'Found 4 of 5. Tick the ones to add to Jordan\'s homework with that due date.'
      && same(await rowsOf(page), ['Math · Equations worksheet · due Wed Nov 4 · completed at school', 'Math · Quiz review · due Wed Dec 2',
        'English · Vocabulary practice · due Mon Nov 9', 'History · Letter to the teacher · due Tue Nov 10']), JSON.stringify(await rowsOf(page)));
    check('... the weekly one takes the later date (last week\'s hidden one owns Nov 2); a Markdown link reads as its title; December\'s days after November\'s',
      (await rowsOf(page)).includes('English · Vocabulary practice · due Mon Nov 9') && (await rowsOf(page)).includes('History · Letter to the teacher · due Tue Nov 10')
      && (await rowsOf(page)).includes('Math · Quiz review · due Wed Dec 2'));
    check('... a title under a class that isn\'t its subject isn\'t taken: Character slides "not on the page you pasted"',
      same(await texts(page, `${BOX} .hw-paste-misses li`), ['Character slides: not on the page you pasted']), JSON.stringify(await texts(page, `${BOX} .hw-paste-misses li`)));
    check('... ticked unless done at school; Add 3 to homework; nothing sent yet; the paste is still in the box, as text',
      same(await ticks(page), [false, true, true, true]) && same(await addBtn(page), { text: 'Add 3 to homework', disabled: false })
      && !calls(db, 'school_item_action').length && (await page.$eval(`${BOX} textarea`, (t) => t.value)).startsWith('Skip to Main Content')
      && (await page.evaluate(() => window.__xss)) === 0, JSON.stringify(await addBtn(page)));
    // Ticks change Add's count, without drawing the box again.
    await page.click(`${BOX} .hw-paste-rows li:nth-child(2) input`);
    check('... untick Quiz review: Add 2 to homework', same(await addBtn(page), { text: 'Add 2 to homework', disabled: false }), JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} .hw-paste-rows li:nth-child(3) input`);
    await page.click(`${BOX} .hw-paste-rows li:nth-child(4) input`);
    check('... untick the rest: Add is off', same(await ticks(page), [false, false, false, false]) && same(await addBtn(page), { text: 'Add to homework', disabled: true }),
      JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} .hw-paste-rows li:nth-child(1) input`);
    await page.click(`${BOX} .hw-paste-rows li:nth-child(3) input`);
    await page.click(`${BOX} .hw-paste-rows li:nth-child(4) input`);
    check('... tick Equations worksheet (done at school), Vocabulary practice and the letter: Add 3', same(await ticks(page), [true, false, true, true])
      && same(await addBtn(page), { text: 'Add 3 to homework', disabled: false }), JSON.stringify(await ticks(page)));
    check('phone: no sideways scroll with the box open', await page.setViewportSize({ width: 320, height: 800 }).then(() => noSideScroll(page)));
    await page.locator('[data-keep="new"]').screenshot({ path: SHOTS + 'homework-phone-paste.png' });
    await page.setViewportSize({ width: 1280, height: 900 });
    await page.click(`${BOX} [data-act="paste-add"]`);
    await settle(page);
    const idOf = (t) => db.school_items.find((i) => i.title === t && !i.hidden).id;
    check('Add: school_item_action(add, p_due) for each ticked one, in order; on his homework with those dates; the box closes; the toast counts them',
      same(calls(db, 'school_item_action').map((c) => c.body), [
        { p_item: idOf('Equations worksheet'), p_action: 'add', p_due: '2026-11-04' }, { p_item: idOf('Vocabulary practice'), p_action: 'add', p_due: '2026-11-09' },
        { p_item: idOf('Letter to the teacher'), p_action: 'add', p_due: '2026-11-10' }])
      && ['Equations worksheet:2026-11-04', 'Vocabulary practice:2026-11-09', 'Letter to the teacher:2026-11-10'].every((x) => {
        const [t, due] = x.split(':');
        return db.assignments.some((a) => a.title === t && a.due_date === due);
      })
      && !(await page.$(BOX)) && (await lastToast(page)) === 'On Jordan\'s homework, each with its due date: 3 assignments',
      `${JSON.stringify(calls(db, 'school_item_action').map((c) => c.body))} | ${await lastToast(page)}`);
    check('... New from school keeps the two left, with Paste due dates again', same(await texts(page, '[data-keep="new"] .hw-school-row > span:first-child'),
      ['Math · Quiz review · assigned Fri Oct 30', 'English · Character slides · assigned Thu Nov 5']) && !!(await page.$('[data-act="school-paste"]')),
      JSON.stringify(await texts(page, '[data-keep="new"] .hw-school-row > span:first-child')));
    // Read again: what is on his homework now isn't offered again.
    await page.click('[data-act="school-paste"]');
    await pasteIn(page, PAGE);
    check('... read again: Quiz review only (the added ones left New from school), and Cancel closes the box with nothing sent',
      same(await rowsOf(page), ['Math · Quiz review · due Wed Dec 2']) && (await tc(page, `${BOX} .hw-paste-found`)) === 'Found 1 of 2. Tick the ones to add to Jordan\'s homework with that due date.',
      JSON.stringify(await rowsOf(page)));
    await page.click(`${BOX} [data-act="paste-cancel"]`);
    check('... Cancel: no box, nothing more sent', !(await page.$(BOX)) && calls(db, 'school_item_action').length === 3);
    await page.context().close();

    // A refusal half way: those added stay added, the toast says so, the rest stay in the box, ticked.
    const failing = Object.assign({}, RPC15, {
      school_item_action: (db2, b, email) => (b.p_item === '5c2f1000-0000-4000-8000-000000000003'
        ? { __status: 400, body: { code: '22023', message: 'That item from school isn\'t there any more.', details: null, hint: null } }
        : RPC15.school_item_action(db2, b, email)),
    });
    ({ page, db } = await open({ label: 'paste-fail', db: pasteDb(), rpc: failing, allowConsole: /status of 400/ }));
    await page.click('[data-keep="new"] summary');
    await page.click('[data-act="school-paste"]');
    await pasteIn(page, PAGE);
    await page.click(`${BOX} [data-act="paste-add"]`);
    await settle(page);
    check('a refusal after one was added: the database\'s words, "1 assignment added before that; the rest are still ticked."; the box keeps the rest',
      (await lastToast(page)) === 'That item from school isn\'t there any more. 1 assignment added before that; the rest are still ticked.'
      && db.assignments.some((a) => a.title === 'Quiz review' && a.due_date === '2026-12-02')
      && same(await rowsOf(page), ['Math · Equations worksheet · due Wed Nov 4 · completed at school', 'English · Vocabulary practice · due Mon Nov 9',
        'History · Letter to the teacher · due Tue Nov 10']) && same(await ticks(page), [false, true, true]),
      `${await lastToast(page)} | ${JSON.stringify(await rowsOf(page))}`);
    await page.context().close();

    // Already on his homework under other words (a family's own weekly entry): the row is ticked to Hide, not Add. Same
    // class ("Math" and "Math 6 - B"'s Math), the same due date and a shared word ("Mathlab"); a family entry due the same
    // day in the same class with no word in common ("Spelling list" and Vocabulary practice) is not one.
    const dupeDb = () => {
      const d = pasteDb();
      d.school_items.push(schoolItemRow({ id: '5c2f1000-0000-4000-8000-000000000098', feed_id: FA, title: 'MathLab Due Friday', subject: 'Math', due_date: '2026-11-02' }));
      d.assignments.push(assignmentRow({ kid_id: ID.jordan, added_by: 'family', title: 'Mathlab: 10 topics', subject: 'Math', due_date: '2026-11-06', created_by: 'alex@example.com' }),
        assignmentRow({ kid_id: ID.jordan, added_by: 'family', title: 'Spelling list', subject: 'English', due_date: '2026-11-09', created_by: 'alex@example.com' }));
      return d;
    };
    const NOV2 = [].concat(['Nov 1'], day(2, [['3:00 PM', 'Vocabulary Practice', 'English 6 - A', 'Completed']]), day(3),
      day(4, [['12:45 PM', 'Equations worksheet', 'Math 6 - B', 'Completed']]), day(5), day(6, [['11:59 PM', 'MathLab Due Friday', 'Math 6 - B', 'To do']]), day(7), day(8),
      day(9, [['9:58 AM', 'Vocabulary practice', 'English 6 - A', 'To do']]),
      day(10, [['11:00 PM', 'Letter to the teacher', 'History 6 - C', 'To do']]),
      ...[11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30].map((n) => day(n)),
      ['Dec 1'], day(2, [['8:00 AM', 'Quiz review', 'Math 6 - B', 'To do']]), day(3));
    const PAGE2 = MONTH('November 2026', NOV2);
    const DUPE_ROW = 'Hide: Math · MathLab Due Friday · due Fri Nov 6 · already on homework as “Mathlab: 10 topics”';
    ({ page, db } = await open({ label: 'paste-dupe', db: dupeDb(), rpc: RPC15 }));
    await page.click('[data-keep="new"] summary');
    await page.click('[data-act="school-paste"]');
    await pasteIn(page, PAGE2);
    check('already on his homework under other words: "Hide: …, already on homework as “Mathlab: 10 topics”", ticked; the others as before',
      (await tc(page, `${BOX} .hw-paste-found`)) === 'Found 5 of 6. Tick the ones to add to Jordan\'s homework with that due date. The ones already on it are ticked to hide.'
      && same(await rowsOf(page), ['Math · Equations worksheet · due Wed Nov 4 · completed at school', 'Math · Quiz review · due Wed Dec 2', DUPE_ROW,
        'English · Vocabulary practice · due Mon Nov 9', 'History · Letter to the teacher · due Tue Nov 10'])
      && same(await ticks(page), [false, true, true, true, true]), `${await tc(page, `${BOX} .hw-paste-found`)} | ${JSON.stringify(await rowsOf(page))}`);
    check('... a family entry due that day in that class with no word in common (Spelling list) is not one: Vocabulary practice is to add',
      (await rowsOf(page)).includes('English · Vocabulary practice · due Mon Nov 9'));
    check('... the button counts both: Add 3, hide 1', same(await addBtn(page), { text: 'Add 3, hide 1', disabled: false }), JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} .hw-paste-rows li:nth-child(3) input`);
    check('... untick the hide: Add 3 to homework', same(await addBtn(page), { text: 'Add 3 to homework', disabled: false }), JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} .hw-paste-rows li:nth-child(3) input`);
    check('... tick it again: Add 3, hide 1', same(await addBtn(page), { text: 'Add 3, hide 1', disabled: false }), JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} [data-act="paste-add"]`);
    await settle(page);
    const idOf2 = (t) => db.school_items.find((i) => i.title === t && i.feed_id === FA && (t !== 'Vocabulary practice' || i.due_date === '2026-11-02')).id;
    check('Add 3, hide 1: the three added with their due dates first, then the one already on it hidden (school_item_action hide); the toast says both',
      same(calls(db, 'school_item_action').map((c) => c.body), [
        { p_item: idOf2('Quiz review'), p_action: 'add', p_due: '2026-12-02' }, { p_item: idOf2('Vocabulary practice'), p_action: 'add', p_due: '2026-11-09' },
        { p_item: idOf2('Letter to the teacher'), p_action: 'add', p_due: '2026-11-10' }, { p_item: idOf2('MathLab Due Friday'), p_action: 'hide' }])
      && db.school_items.find((i) => i.title === 'MathLab Due Friday').hidden === true
      && (await lastToast(page)) === 'On Jordan\'s homework, each with its due date: 3 assignments. Hidden, already on it: 1',
      `${JSON.stringify(calls(db, 'school_item_action').map((c) => c.body))} | ${await lastToast(page)}`);
    await page.context().close();
    // Only the ones already on it: "Hide 1", and the toast says so.
    ({ page, db } = await open({ label: 'paste-dupe-only', db: dupeDb(), rpc: RPC15 }));
    await page.click('[data-keep="new"] summary');
    await page.click('[data-act="school-paste"]');
    await pasteIn(page, PAGE2);
    for (const n of [2, 4, 5]) await page.click(`${BOX} .hw-paste-rows li:nth-child(${n}) input`);
    check('only the hide ticked: Hide 1', same(await addBtn(page), { text: 'Hide 1', disabled: false }), JSON.stringify(await addBtn(page)));
    await page.click(`${BOX} [data-act="paste-add"]`);
    await settle(page);
    check('... Hide 1: one school_item_action hide, "Hidden, already on Jordan\'s homework: 1"',
      same(calls(db, 'school_item_action').map((c) => c.body), [{ p_item: '5c2f1000-0000-4000-8000-000000000098', p_action: 'hide' }])
      && (await lastToast(page)) === 'Hidden, already on Jordan\'s homework: 1', `${JSON.stringify(calls(db, 'school_item_action').map((c) => c.body))} | ${await lastToast(page)}`);
    await page.context().close();
  }

  // =====================================================================
  // 16. Adding school items automatically (schema 30, 0030; docs/v1.3-homework.md §30): a checked Assignments link dated
  // by due date has Add automatically (parents only); on adds what is waiting at once and says so; off stops it
  // =====================================================================
  {
    // From 19 the page reads the routine, and from 21 asks can_coach (a non-parent): the database answers both.
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC29 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 29 });
    const RPC30 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 30 });
    const WAIT = [['2026-11-02', 'Old worksheet', 'Math'], ['2026-11-06', 'Grammar quiz', 'Spanish'], ['2026-11-09', 'Reading log', 'English'],
      ['2026-11-13', 'Practice topics', 'Math']];
    const autoDb = (v30, rule) => {
      const d = checkDb(true, WAIT);
      withSchoolAssigned(d);
      if (v30) withSchoolAuto(d);
      Object.assign(d.school_feeds[0], { checked: true, date_rule: rule || 'end' });
      // Last week's practice topics, hidden: this week's copy is hidden too, not added.
      d.school_items.push(schoolItemRow({ id: '5c2f1000-0000-4000-8000-000000000097', feed_id: FA, title: 'Practice topics', subject: 'Math', due_date: '2026-11-04', hidden: true }));
      return d;
    };
    const AUTO = `${FEED('assignments')} [data-act="school-auto"]`;
    ({ page, db } = await open({ label: 'auto-29', db: autoDb(false), rpc: RPC29 }));
    check('schema 29: no Add automatically, and no line about it', !(await page.$(AUTO)) && !(await page.$('.hw-feed-auto')), await tc(page, FEED('assignments')));
    await page.context().close();

    ({ page, db } = await open({ label: 'auto-30', db: autoDb(true), rpc: RPC30 }));
    check('schema 30: the Assignments link has Add automatically, and says new ones wait',
      (await tc(page, AUTO)) === 'Add automatically' && (await tc(page, `${FEED('assignments')} .hw-feed-auto`)) === 'New ones wait in New from school until you add them.',
      await tc(page, FEED('assignments')));
    await page.click(AUTO);
    await settle(page);
    check('Add automatically: set_school_auto_add(the link, true); two added now; this week\'s practice topics hidden (hidden last week), the past one left',
      same(lastCall(db, 'set_school_auto_add').body, { p_feed: FA, p_on: true })
      && (await lastToast(page)) === 'Adding automatically. 2 assignments added to Jordan\'s homework now.'
      && same(db.school_items.filter((i) => i.made_at).map((i) => i.title).sort(), ['Grammar quiz', 'Reading log'])
      && same(db.school_items.filter((i) => i.hidden).map((i) => `${i.title} ${i.due_date}`).sort(), ['Practice topics 2026-11-04', 'Practice topics 2026-11-13']),
      `${JSON.stringify(lastCall(db, 'set_school_auto_add').body)} | ${await lastToast(page)} | ${JSON.stringify(db.school_items.map((i) => [i.title, i.due_date, !!i.made_at, i.hidden]))}`);
    check('... the button reads Stop adding automatically, with what it does',
      (await tc(page, AUTO)) === 'Stop adding automatically'
      && (await tc(page, `${FEED('assignments')} .hw-feed-auto`)) === 'Adding automatically: new ones due in the next 30 days go on Jordan\'s homework within the hour, except ones you hid before or added yourself.',
      await tc(page, FEED('assignments')));
    await page.click(AUTO);
    await settle(page);
    check('Stop adding automatically: set_school_auto_add(the link, false), and the toast says new ones wait',
      same(lastCall(db, 'set_school_auto_add').body, { p_feed: FA, p_on: false }) && (await lastToast(page)) === 'Stopped adding automatically: new ones wait in New from school.'
      && (await tc(page, AUTO)) === 'Add automatically', `${JSON.stringify(lastCall(db, 'set_school_auto_add').body)} | ${await lastToast(page)}`);
    await page.context().close();

    // A link dated by the day each was given: no switch (the hub can't know the due dates).
    ({ page, db } = await open({ label: 'auto-assigned', db: autoDb(true, 'assigned'), rpc: RPC30 }));
    check('an "assigned" link: no Add automatically', !(await page.$(AUTO)) && !(await page.$('.hw-feed-auto')), await tc(page, FEED('assignments')));
    await page.context().close();
    // Sam (not a parent) sees no switch.
    ({ page, db } = await open({ label: 'auto-sam', db: autoDb(true), rpc: RPC30, email: 'sam@example.com' }));
    check('Sam: no Add automatically', !(await page.$(AUTO)));
    await page.context().close();
  }

  // =====================================================================
  // 17. What to do, Test and Check the portal (schema 32, 0032; docs/v1.3-homework.md §32): an assignment's row says what
  // its text asks, a Test tag, and Check the portal for a class a parent ticked under Switches (Choose classes)
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC31 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 31 });
    const RPC32 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 32 });
    const SCI = 'a5c10000-0000-4000-8000-000000000001', HIST = 'a5c10000-0000-4000-8000-000000000004';
    const cdb = (v32) => {
      // The school links and the coach view are read from 6 and 7 on: the database has both.
      const d = withCoach(withSchoolCheck(fullDb()));
      if (v32) d.clarity32 = true;
      Object.assign(d.assignments.find((a) => a.id === SCI), { what: 'Make a poster about a <b>river</b>. Show its source, its mouth and one animal that lives in it.' });
      Object.assign(d.assignments.find((a) => a.id === HIST), { is_test: true });
      return d;
    };
    const ROW = (id) => `.hw-arow[href="#/homework/${id}"]`;
    ({ page, db } = await open({ label: 'clarity-31', db: cdb(false), rpc: RPC31 }));
    check('schema 31: no Check the portal row under Switches', !(await page.$('[data-row="portal"]')));
    await page.context().close();

    ({ page, db } = await open({ label: 'clarity-32', db: cdb(true), rpc: RPC32 }));
    check('schema 32: the river poster\'s row says what to do (the teacher\'s words, as text)',
      (await tc(page, `${ROW(SCI)} .hw-arow-what`)) === 'What to do: Make a poster about a <b>river</b>. Show its source, its mouth and one animal that lives in it.',
      await tc(page, ROW(SCI)));
    check('... the history timeline has a Test tag', (await tc(page, `${ROW(HIST)} .hw-test`)) === 'Test', await tc(page, ROW(HIST)));
    check('... no class ticked: no Check the portal anywhere', !(await page.$('.hw-arow-portal')));
    check('... Switches: Check the portal, "No class ticked.", with Choose classes',
      /No class ticked\./.test(await tc(page, '[data-row="portal"]')) && !!(await page.$('[data-row="portal"] [data-act="portal-classes"]')), await tc(page, '[data-row="portal"]'));
    await page.click('[data-row="portal"] [data-act="portal-classes"]');
    await page.waitForSelector('#formDialog[open]');
    const labels = await page.$$eval('#formDialog [type="checkbox"]', (es) => es.map((e) => e.closest('label').textContent.trim()));
    check('Choose classes: every class on his assignments, A to Z, none ticked', same(labels, ['English', 'History', 'Math', 'Science'])
      && (await page.$$eval('#formDialog [type="checkbox"]', (es) => es.every((e) => !e.checked))), JSON.stringify(labels));
    await page.check('#formDialog label:has-text("Science") input');
    await page.click('#formDialog [type="submit"]');
    await settle(page);
    const k = db.homework_kids.find((x) => x.kid_id === ID.jordan);
    check('Save: homework_kids.portal_classes is ["Science"], and the toast says so', same(k.portal_classes, ['Science'])
      && (await lastToast(page)) === 'Check the portal: Science', `${JSON.stringify(k.portal_classes)} | ${await lastToast(page)}`);
    check('... the river poster now says Check the portal for details; the history timeline doesn\'t',
      (await tc(page, `${ROW(SCI)} .hw-arow-portal`)) === 'Check the portal for details' && !(await page.$(`${ROW(HIST)} .hw-arow-portal`)));
    check('... and the row lists what\'s ticked', /Ticked: Science\./.test(await tc(page, '[data-row="portal"]')), await tc(page, '[data-row="portal"]'));
    await page.context().close();

    ({ page, db } = await open({ label: 'clarity-sam', db: cdb(true), rpc: RPC32, email: 'sam@example.com' }));
    check('Sam (not a parent): no Choose classes', !(await page.$('[data-act="portal-classes"]')));
    await page.context().close();
    ({ page, db } = await open({ label: 'clarity-320', db: cdb(true), rpc: RPC32, ctx: { viewport: { width: 320, height: 700 }, isMobile: true, hasTouch: true } }));
    check('320px: no sideways page scroll with the what-to-do lines', await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth));
    await page.context().close();
  }

  // =====================================================================
  // 18. Starting and finishing (schema 34, 0034; docs/v1.3-homework.md §34.5): this week's and last week's numbers for
  // his tasks (task_week, twice), and the start bonus under Switches' points values. None on 33, none for Sam.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC33 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 33 });
    const RPC34 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 34, task_week: homeworkRpc.task_week });
    const sdb = (v34) => {
      const d = withCoach(withSchoolCheck(fullDb()));
      d.clarity32 = true;
      if (v34) {
        d.starts34 = { week: { [ID.jordan]: {
          now: { assigned: 9, done: 7, on_time: 5, reminders: 4, started: 6, started_unprompted: 3, avg_minutes_to_start: 12, avg_minutes_to_finish: 25, points: 140 },
          last: { assigned: 8, done: 1, on_time: 1, reminders: 0, started: 0, started_unprompted: 0, avg_minutes_to_start: null, avg_minutes_to_finish: null, points: 30 } } } };
        d.homework_kids.forEach((k) => { k.pts_start = 5; });
      }
      return d;
    };
    ({ page, db } = await open({ label: 'starts-34', db: sdb(true), rpc: RPC34 }));
    await page.waitForSelector('[data-sec="starts"]');
    const rowsOf = await page.$$eval('[data-sec="starts"] tbody tr', (rs) => rs.map((r) => [...r.children].map((c) => c.textContent.trim()).join(' | ')));
    check('schema 34: Starting and finishing, this week and last, line by line', same(rowsOf, ['Tasks due | 9 | 8', 'Done | 7 | 1', 'Done on time | 5 | 1', 'Reminders (Nudge) | 4 | 0',
      'Started | 6 | 0', 'Started with no reminder | 3 | 0', 'From the task\'s time to Start | 12 min | —', 'From Start to done | 25 min | —', 'Points earned | 140 | 30']), JSON.stringify(rowsOf));
    const tw = db.starts34.calls || [];
    check('... task_week read twice for him: this week and the week before', tw.length === 2 && tw.every((c) => c.p_kid === ID.jordan) && tw[0].p_from !== tw[1].p_from, JSON.stringify(tw));
    check('... and it says how the numbers come in (Nudge on Today, Start on his My day, 5 points)', /Nudge a task on the Today page/.test(await tc(page, '[data-sec="starts"]'))
      && /pays 5 points, 3 a day at most/.test(await tc(page, '[data-sec="starts"]')), await tc(page, '[data-sec="starts"] .hw-switch-line'));
    check('... before Points and rewards', await page.evaluate(() => { const a = document.querySelector('[data-sec="starts"]'); const b = document.querySelector('[data-sec="points"]');
      return !!(a && b && (a.compareDocumentPosition(b) & Node.DOCUMENT_POSITION_FOLLOWING)); }));
    check('Switches: the start bonus among the points values (5)', (await page.inputValue('form[data-form="values"] [name="pts_start"]')) === '5');
    await page.fill('form[data-form="values"] [name="pts_start"]', '8');
    await page.click('form[data-form="values"] [type="submit"]');
    await settle(page);
    check('... Save writes pts_start 8 with the others', db.homework_kids.find((x) => x.kid_id === ID.jordan).pts_start === 8);
    await page.fill('form[data-form="values"] [name="pts_start"]', '21');
    await page.click('form[data-form="values"] [type="submit"]');
    await sleep(300);
    check('... 21 is refused in plain words', /from 0 to 20/.test(await tc(page, 'form[data-form="values"] .form-error')), await tc(page, 'form[data-form="values"] .form-error'));
    await page.context().close();
    ({ page, db } = await open({ label: 'starts-320', db: sdb(true), rpc: RPC34, ctx: { viewport: { width: 320, height: 700 }, isMobile: true, hasTouch: true } }));
    await page.waitForSelector('[data-sec="starts"]');
    check('320px: no sideways page scroll with the table', await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth));
    await page.context().close();
    ({ page, db } = await open({ label: 'starts-sam', db: sdb(true), rpc: RPC34, email: 'sam@example.com' }));
    check('Sam (not a parent or the coach): no Starting and finishing, and no task_week read', !(await page.$('[data-sec="starts"]')) && !(db.starts34.calls || []).length);
    await page.context().close();
    ({ page, db } = await open({ label: 'starts-33', db: sdb(false), rpc: RPC33 }));
    check('schema 33: no Starting and finishing, and no start bonus field', !(await page.$('[data-sec="starts"]')) && !(await page.$('form[data-form="values"] [name="pts_start"]')));
    await page.context().close();
  }

  // =====================================================================
  // 19. The Sunday summary (schema 35, 0035; docs/v1.3-homework.md §35.5): under a link whose coach view is on, the
  // tutor's address (set_tutor_summary; blank turns it off), the last send from tutor_summary_log, and Preview
  // (hub-jobs summary_preview). None on 34, none with the coach view off.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC35 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 35, task_week: homeworkRpc.task_week });
    const RPC34s = Object.assign({}, RPC35, { hub_schema_version: () => 34 });
    const wdb = (v35, coach = true) => {
      const d = withCoachRewards(withCoach(withSchoolCheck(fullDb())));
      d.clarity32 = true;
      d.starts34 = { week: {} };
      d.homework_kids.forEach((k) => { k.pts_start = 5; });
      d.tutor_links[0].coach = coach;
      if (v35) {
        d.summary35 = true;
        d.tutor_links.forEach((l) => { l.summary_to = null; });
        d.tutor_summary_log = [];
      }
      return d;
    };
    ({ page, db } = await open({ label: 'summary-35', db: wdb(true), rpc: RPC35, allowConsole: /status of 409/ }));
    await page.waitForSelector('.hw-link form[data-form="summary"]');
    check('schema 35, coach view on: the Sunday summary box, empty, with what it sends in plain words and no Preview yet',
      (await page.inputValue('.hw-link form[data-form="summary"] [name="to"]')) === ''
      && /Every Sunday at 5pm, this week's and last week's numbers for Jordan/.test(await tc(page, '.hw-link form[data-form="summary"]'))
      && /No link in it, and nothing else of the family/.test(await tc(page, '.hw-link form[data-form="summary"]'))
      && !(await page.$('.hw-link [data-act="summary-preview"]')), await tc(page, '.hw-link form[data-form="summary"]'));
    await page.fill('.hw-link form[data-form="summary"] [name="to"]', 'pat at example');
    await page.click('.hw-link form[data-form="summary"] [type="submit"]');
    await sleep(300);
    check('a bad address is refused in plain words, and nothing is called', (await tc(page, '.hw-link form[data-form="summary"] .form-error')) === 'That doesn\'t look like an email address.'
      && !calls(db, 'set_tutor_summary').length, await tc(page, '.hw-link form[data-form="summary"] .form-error'));
    await page.fill('.hw-link form[data-form="summary"] [name="to"]', ' Pat.Lee@Example.com ');
    await page.click('.hw-link form[data-form="summary"] [type="submit"]');
    await settle(page);
    check('Save: set_tutor_summary with the link and the address; saved in lower case; a toast', same(lastCall(db, 'set_tutor_summary').body, { p_link: LINK1, p_to: 'Pat.Lee@Example.com' })
      && db.tutor_links[0].summary_to === 'pat.lee@example.com' && (await lastToast(page)) === 'Pat Lee, tutor gets the Sunday summary at pat.lee@example.com',
      `${JSON.stringify(lastCall(db, 'set_tutor_summary').body)} ${await lastToast(page)}`);
    check('... the box shows it, and Preview appears', (await page.inputValue('.hw-link form[data-form="summary"] [name="to"]')) === 'pat.lee@example.com'
      && !!(await page.$('.hw-link [data-act="summary-preview"]')));
    db.summaryPreview = { to: 'pat.lee@example.com', subject: "Jordan's week", html: '<!doctype html><title>x</title><p id="sum">Tasks due 9</p>', text: 'x' };
    const [popup] = await Promise.all([page.waitForEvent('popup'), page.click('.hw-link [data-act="summary-preview"]')]);
    await popup.waitForSelector('#sum');
    check('Preview: summary_preview with the link; the email opens in a new window', (db.summaryCalls || []).length === 1 && db.summaryCalls[0].link === LINK1
      && (await popup.textContent('#sum')) === 'Tasks due 9', JSON.stringify(db.summaryCalls));
    await popup.close();
    db.summaryPreview = { __status: 409, body: { error: 'This link gets no summary: it needs to be on, with its coach view on and an address.' } };
    const [popup2] = await Promise.all([page.waitForEvent('popup'), page.click('.hw-link [data-act="summary-preview"]')]);
    await settle(page);
    check('... a link that gets none: the window closes and the toast says why', popup2.isClosed() && /needs to be on, with its coach view on and an address/.test(await lastToast(page)), await lastToast(page));
    await page.fill('.hw-link form[data-form="summary"] [name="to"]', '');
    await page.click('.hw-link form[data-form="summary"] [type="submit"]');
    await settle(page);
    check('blank: set_tutor_summary with null turns it off', same(lastCall(db, 'set_tutor_summary').body, { p_link: LINK1, p_to: null }) && db.tutor_links[0].summary_to === null
      && (await lastToast(page)) === 'No Sunday summary for Pat Lee, tutor', await lastToast(page));
    await page.context().close();
    const logged = wdb(true);
    logged.tutor_links[0].summary_to = 'pat@example.com';
    logged.tutor_summary_log.push({ id: 's1', link_id: LINK1, week: '2026-11-02', status: 'sent', claimed_at: at('2026-11-08', '17:05'), attempts: 1 });
    ({ page, db } = await open({ label: 'summary-last', db: logged, rpc: RPC35 }));
    await page.waitForSelector('.hw-summary-last');
    check('the last send from the log: "Last sent Sunday Nov 8."', (await tc(page, '.hw-summary-last')) === 'Last sent Sunday Nov 8.', await tc(page, '.hw-summary-last'));
    await page.context().close();
    ({ page, db } = await open({ label: 'summary-off', db: wdb(true, false), rpc: RPC35 }));
    check('coach view off: no Sunday summary box', !(await page.$('.hw-link form[data-form="summary"]')) && !!(await page.$('.hw-link [data-act="link-coach"]')));
    await page.context().close();
    ({ page, db } = await open({ label: 'summary-34', db: wdb(false), rpc: RPC34s }));
    check('schema 34: no Sunday summary box, and no tutor_summary_log read', !(await page.$('.hw-link form[data-form="summary"]')));
    await page.context().close();
    ({ page, db } = await open({ label: 'summary-320', db: wdb(true), rpc: RPC35, ctx: { viewport: { width: 320, height: 700 }, isMobile: true, hasTouch: true } }));
    await page.waitForSelector('.hw-link form[data-form="summary"]');
    check('320px: no sideways page scroll with the box', await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth));
    await page.context().close();
  }

  // =====================================================================
  // 20. Points from the school's marks (schema 36, 0036; docs/v1.3-homework.md §36.2): the six values under Switches'
  // points values, saved with the others; the line must be below the top; a mark line in his points reads "School
  // mark". None on 35.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC36 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 36, task_week: homeworkRpc.task_week });
    const RPC35m = Object.assign({}, RPC36, { hub_schema_version: () => 35 });
    const mdb = (v36) => {
      const d = withCoach(withSchoolCheck(fullDb()));
      d.clarity32 = true;
      d.starts34 = { week: {} };
      d.homework_kids.forEach((k) => { k.pts_start = 5; });
      d.tutor_summary_log = [];   // 0035: the Sunday summaries' log, read on 35 and up
      if (v36) {
        d.marks36 = true;
        d.homework_kids.forEach((k) => Object.assign(k, { pts_missing: 10, pts_low_grade: 5, grade_floor: 75, pts_high_grade: 10, grade_top: 90, pts_mark_week: 50 }));
      }
      return d;
    };
    ({ page, db } = await open({ label: 'marks-36', db: mdb(true), rpc: RPC36 }));
    await page.waitForSelector('form[data-form="values"] [name="pts_missing"]');
    const vals = await page.$$eval('form[data-form="values"] input', (xs) => Object.fromEntries(xs.filter((x) => x.name).map((x) => [x.name, x.value])));
    check('schema 36: the six values under the points values, with their defaults', vals.pts_missing === '10' && vals.pts_low_grade === '5' && vals.grade_floor === '75'
      && vals.pts_high_grade === '10' && vals.grade_top === '90' && vals.pts_mark_week === '50', JSON.stringify(vals));
    check('... in plain words', /Work marked Missing \(points off\)/.test(await tc(page, 'form[data-form="values"]')) && /grades below this lose points/.test(await tc(page, 'form[data-form="values"]')));
    await page.fill('form[data-form="values"] [name="pts_missing"]', '15');
    await page.fill('form[data-form="values"] [name="grade_floor"]', '70');
    await page.click('form[data-form="values"] [type="submit"]');
    await settle(page);
    const k36 = db.homework_kids.find((x) => x.kid_id === ID.jordan);
    check('... Save writes them with the others (15 for Missing, the line at 70)', k36.pts_missing === 15 && k36.grade_floor === 70, JSON.stringify(k36));
    await page.fill('form[data-form="values"] [name="grade_floor"]', '95');
    await page.click('form[data-form="values"] [type="submit"]');
    await sleep(300);
    check('... a line at or above the top is refused in plain words', (await tc(page, 'form[data-form="values"] .form-error')) === 'The line for points off must be below the top for the bonus.'
      && db.homework_kids.find((x) => x.kid_id === ID.jordan).grade_floor === 70, await tc(page, 'form[data-form="values"] .form-error'));
    await page.fill('form[data-form="values"] [name="pts_mark_week"]', '501');
    await page.fill('form[data-form="values"] [name="grade_floor"]', '70');
    await page.click('form[data-form="values"] [type="submit"]');
    await sleep(300);
    check('... 501 a week is refused', /from 0 to 500/.test(await tc(page, 'form[data-form="values"] .form-error')), await tc(page, 'form[data-form="values"] .form-error'));
    await page.context().close();
    ({ page, db } = await open({ label: 'marks-35', db: mdb(false), rpc: RPC35m }));
    await page.waitForSelector('form[data-form="values"] [name="pts_start"]');
    check('schema 35: none of the six', !(await page.$('form[data-form="values"] [name="pts_missing"]')) && !(await page.$('form[data-form="values"] [name="grade_top"]')));
    await page.context().close();
  }

  // =====================================================================
  // 21. Study before tests (schema 38, 0038; docs/v1.3-homework.md §38.2): a Switches row says whether it's on and how
  // many days; a parent's Change picks Off or 2 to 5 days and saves test_prep_days. None on 37.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC38 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 38, task_week: homeworkRpc.task_week });
    const RPC37t = Object.assign({}, RPC38, { hub_schema_version: () => 37 });
    const tdb = (v38) => {
      const d = withCoach(withSchoolCheck(fullDb()));
      d.clarity32 = true;
      d.starts34 = { week: {} };
      d.tutor_summary_log = [];
      d.marks36 = true;
      d.homework_kids.forEach((k) => Object.assign(k, { pts_start: 5, pts_missing: 10, pts_low_grade: 5, grade_floor: 75, pts_high_grade: 10, grade_top: 90, pts_mark_week: 50 }));
      if (v38) { d.prep38 = true; d.homework_kids.forEach((k) => { k.test_prep_days = 0; }); }
      return d;
    };
    ({ page, db } = await open({ label: 'prep-38', db: tdb(true), rpc: RPC38 }));
    await page.waitForSelector('[data-row="test-prep"]');
    check('schema 38: a "Study before tests" row under Switches, off', /Study before tests/.test(await tc(page, '[data-row="test-prep"]'))
      && /Now: Off\./.test(await tc(page, '[data-row="test-prep"]')), await tc(page, '[data-row="test-prep"]'));
    check('... it says a plan someone wrote is never changed', /A plan someone wrote is never changed/.test(await tc(page, '[data-row="test-prep"]')));
    await page.click('[data-row="test-prep"] [data-act="test-prep"]');
    await page.waitForSelector('#formDialog[open] select[name="days"]');
    const opts = await page.$$eval('#formDialog select[name="days"] option', (xs) => xs.map((x) => `${x.value}:${x.textContent}`).join(','));
    check('... Change offers Off and 2 to 5 days', opts === '0:Off,2:2 days before,3:3 days before,4:4 days before,5:5 days before', opts);
    await page.selectOption('#formDialog select[name="days"]', '3');
    await page.click('#formDialog [type="submit"]');
    await settle(page);
    check('... Save writes test_prep_days 3', db.homework_kids.find((x) => x.kid_id === ID.jordan).test_prep_days === 3, JSON.stringify(db.homework_kids.find((x) => x.kid_id === ID.jordan)));
    check('... and the row says so', /Now: 3 days before each test\./.test(await tc(page, '[data-row="test-prep"]')), await tc(page, '[data-row="test-prep"]'));
    await page.context().close();
    ({ page, db } = await open({ label: 'prep-37', db: tdb(false), rpc: RPC37t }));
    await page.waitForSelector('[data-row="portal"]');
    check('schema 37: no Study before tests row', !(await page.$('[data-row="test-prep"]')));
    await page.context().close();
  }

  // =====================================================================
  // 22. Paste grades (schema 39, 0039; docs/v1.3-homework.md §40.2): a "Grades from school" row under Switches; the
  // school's grade report pasted is read in the page (classes without their section and teacher, titles that wrap,
  // rows with no points yet left out) and sent to paste_grades to preview, then to apply; the bonus limit with the
  // points values. None on 38. Every class, title and teacher here is made up.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const preview = [
      { i: 1, status: 'graded', assignment_id: 'a1', title: 'Lab Report', subject: 'Science 6', due: '2026-11-04', grade: '93%' },
      { i: 2, status: 'graded', assignment_id: 'a2', title: 'Fractions Quiz', subject: 'Math 7', due: '2026-11-03', grade: '72%', was: 'Missing' },
      { i: 3, status: 'older', assignment_id: 'a3', title: 'River Poster', subject: 'Science 6', due: '2026-10-01', grade: '88%' },
      { i: 4, status: 'not_found', title: 'Spelling Check', subject: 'English', due: '2026-11-02', grade: '100%' },
    ];
    const RPC39 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 39, task_week: homeworkRpc.task_week,
      paste_grades: (db, body) => ({ applied: !!body.p_apply, rows: body.p_apply
        ? preview.map((x) => Object.assign({}, x, x.i === 1 ? { points: 10 } : x.i === 2 ? { points: 5 } : {})) : preview }) });
    const RPC38g = Object.assign({}, RPC39, { hub_schema_version: () => 38 });
    const gdb = (v39) => {
      const d = withCoach(withSchoolCheck(fullDb()));
      d.clarity32 = true;
      d.starts34 = { week: {} };
      d.tutor_summary_log = [];
      d.marks36 = true;
      d.prep38 = true;
      d.homework_kids.forEach((k) => Object.assign(k, { pts_start: 5, pts_missing: 10, pts_low_grade: 5, grade_floor: 75, pts_high_grade: 10, grade_top: 90, pts_mark_week: 50, test_prep_days: 0 }));
      if (v39) { d.bonus39 = true; d.homework_kids.forEach((k) => { k.pts_bonus_week = 50; }); }
      return d;
    };
    const REPORT = [
      'Grades - By Student with Comments:', 'Total Points with Weight Wednesday, November 25, 2026', 'Example School',
      'Example, Jordan', 'Science 6 (A) Pat Teacher', 'Cum. Grade: 95.00%',
      'Assignment Date Assigned Date Due Max Pts Points Earned Included in Cum. Grade Comments Extra Credit',
      'Preparation', 'Weight: 10.00', 'Average: 90.50%', 'Points: 181.00 (200.00)',
      'Lab Report 11/02/2026 11/04/2026 100.00 93 (93% ) Yes No',
      'River 09/28/2026 10/01/2026 100.00', 'Poster', '88 (88% ) Yes No',
      'Not Graded Yet 11/20/2026 11/24/2026 100.00 Yes No',
      'Math 7 (E) Sam Teacher continued from previous page...', 'Cum. Grade: 90.00%',
      '10/30/2026 11/03/2026 100.00', 'Fractions Quiz (72% )', '72 Yes No',
      'English (B) Lee Teacher', 'Cum. Grade: 99.00%', 'Spelling Check 11/01/2026 11/02/2026 100.00 100 (100% ) Yes No',
    ].join('\n');
    ({ page, db } = await open({ label: 'grades-39', db: gdb(true), rpc: RPC39 }));
    await page.waitForSelector('[data-row="grades"]');
    check('schema 39: a "Grades from school" row with Paste grades', /Grades from school/.test(await tc(page, '[data-row="grades"]'))
      && /due in the last 14 days is marked Graded/.test(await tc(page, '[data-row="grades"]')) && !!(await page.$('[data-row="grades"] [data-act="grades-open"]')), await tc(page, '[data-row="grades"]'));
    const vals = await page.$$eval('form[data-form="values"] input', (xs) => Object.fromEntries(xs.filter((x) => x.name).map((x) => [x.name, x.value])));
    check('... and the bonus limit with the points values (50)', vals.pts_bonus_week === '50' && /Most the grade bonuses give a week/.test(await tc(page, 'form[data-form="values"]')), JSON.stringify(vals));
    await page.click('[data-act="grades-open"]');
    await page.waitForSelector('form[data-form="gradespaste"] textarea');
    await page.click('form[data-form="gradespaste"] [type="submit"]');
    await sleep(200);
    check('nothing pasted: "No grades found", no call', /^No grades found\./.test(await tc(page, 'form[data-form="gradespaste"] .form-error')) && !calls(db, 'paste_grades').length,
      await tc(page, 'form[data-form="gradespaste"] .form-error'));
    await page.fill('form[data-form="gradespaste"] textarea', REPORT);
    await page.click('form[data-form="gradespaste"] [type="submit"]');
    await page.waitForSelector('.hw-grades-will');
    const sent = calls(db, 'paste_grades')[0] || {};
    check('Read the grades: paste_grades previews the rows read in the page (the class without its section and teacher, a wrapped title, the other layout, none without points)',
      sent.body && sent.body.p_apply === false && same(sent.body.p_rows, [
        { title: 'Lab Report', class: 'Science 6', due: '2026-11-04', grade: '93%' },
        { title: 'River Poster', class: 'Science 6', due: '2026-10-01', grade: '88%' },
        { title: 'Fractions Quiz', class: 'Math 7', due: '2026-11-03', grade: '72%' },
        { title: 'Spelling Check', class: 'English', due: '2026-11-02', grade: '100%' }]), JSON.stringify(sent.body));
    check('... the preview: what will be marked, open, and the rest folded', (await tc(page, '.hw-grades-found')) === '2 grades to mark on Jordan\'s homework.'
      && same(await page.$$eval('.hw-grades-will li', (xs) => xs.map((x) => x.textContent.trim())), ['Science 6 · Lab Report · 93%', 'Math 7 · Fractions Quiz · Missing → 72%'])
      && /Older than 14 days, left alone \(1\)/.test(await tc(page, '.hw-grades-older summary')) && /Not on the hub \(1\)/.test(await tc(page, '.hw-grades-missing summary'))
      && (await page.$eval('.hw-grades-will', (d) => d.open)) && !(await page.$eval('.hw-grades-older', (d) => d.open)), await tc(page, '[data-row="grades"]'));
    check('... and "Mark 2 grades"', (await tc(page, '[data-act="grades-apply"]')) === 'Mark 2 grades');
    await page.click('[data-act="grades-apply"]');
    await settle(page);
    check('Mark: paste_grades applies the same rows; "2 grades marked · +15 points"; the box closes',
      lastCall(db, 'paste_grades').body.p_apply === true && same(lastCall(db, 'paste_grades').body.p_rows, sent.body.p_rows)
      && /2 grades marked · \+15 points/.test(await lastToast(page)) && !(await page.$('form[data-form="gradespaste"]')), await lastToast(page));
    await page.context().close();
    ({ page, db } = await open({ label: 'grades-38', db: gdb(false), rpc: RPC38g }));
    await page.waitForSelector('[data-row="test-prep"]');
    check('schema 38: no Grades from school row and no bonus limit', !(await page.$('[data-row="grades"]')) && !(await page.$('form[data-form="values"] [name="pts_bonus_week"]')));
    await page.context().close();
  }

  // =====================================================================
  // Missed steps (schema 42, 0042; docs/v1.3-homework.md §42.2): two values with the points values, "Each step not
  // ticked by its due date" (3) and "Most one assignment loses" (15); Save writes them; their ledger lines read
  // "Not ticked". None on 41.
  // =====================================================================
  {
    const LATER = { routine_status: () => ({ points: 0, sections: [], today: null }), can_coach: () => false };
    const RPC42 = Object.assign({}, RPC8, LATER, { hub_schema_version: () => 42, task_week: homeworkRpc.task_week, paste_grades: () => ({ applied: false, rows: [] }) });
    const RPC41s = Object.assign({}, RPC42, { hub_schema_version: () => 41 });
    const sdb = (v42) => {
      const d = withCoach(withSchoolCheck(fullDb()));
      d.clarity32 = true;
      d.starts34 = { week: {} };
      d.tutor_summary_log = [];
      d.marks36 = true;
      d.prep38 = true;
      d.bonus39 = true;
      d.homework_kids.forEach((k) => Object.assign(k, { pts_start: 5, pts_missing: 10, pts_low_grade: 5, grade_floor: 75, pts_high_grade: 10, grade_top: 90, pts_mark_week: 50, test_prep_days: 0, pts_bonus_week: 50 }));
      if (v42) {
        d.steps42 = true;
        d.homework_kids.forEach((k) => Object.assign(k, { pts_step_miss: 3, pts_step_miss_max: 15 }));
        d.points_ledger.push({ id: 'f4200000-0000-4000-8000-000000000001', kid_id: ID.jordan, at: '2026-11-04T13:00:00Z', day: '2026-11-04', kind: 'step_miss', delta: -6,
          note: 'Not ticked by the due date: Rock Test (2 steps)', who: 'Home Hub', session_id: null, step_id: null, ask_id: null, void_of: null, assignment_id: null });
      }
      return d;
    };
    ({ page, db } = await open({ label: 'missed-42', db: sdb(true), rpc: RPC42 }));
    await page.waitForSelector('form[data-form="values"] [name="pts_step_miss"]');
    const vals = await page.$$eval('form[data-form="values"] input', (xs) => Object.fromEntries(xs.filter((x) => x.name).map((x) => [x.name, x.value])));
    check('schema 42: the two values with the points values (3 a step, 15 at most), in plain words', vals.pts_step_miss === '3' && vals.pts_step_miss_max === '15'
      && /Each step not ticked by its due date \(points off\)/.test(await tc(page, 'form[data-form="values"]'))
      && /Most one assignment loses for steps not ticked/.test(await tc(page, 'form[data-form="values"]')), JSON.stringify(vals));
    await page.fill('form[data-form="values"] [name="pts_step_miss"]', '5');
    await page.fill('form[data-form="values"] [name="pts_step_miss_max"]', '20');
    await page.click('form[data-form="values"] [type="submit"]');
    await settle(page);
    const k42 = db.homework_kids.find((x) => x.kid_id === ID.jordan);
    check('... Save writes them with the others (5 a step, 20 at most)', k42.pts_step_miss === 5 && k42.pts_step_miss_max === 20, JSON.stringify(k42));
    await page.fill('form[data-form="values"] [name="pts_step_miss"]', '21');
    await page.click('form[data-form="values"] [type="submit"]');
    await sleep(300);
    check('... 21 a step is refused', /from 0 to 20/.test(await tc(page, 'form[data-form="values"] .form-error'))
      && db.homework_kids.find((x) => x.kid_id === ID.jordan).pts_step_miss === 5, await tc(page, 'form[data-form="values"] .form-error'));
    check('... and his points list reads "−6 Not ticked · Not ticked by the due date: Rock Test (2 steps)"',
      /[−-]6 Not ticked · Not ticked by the due date: Rock Test \(2 steps\)/.test(await page.evaluate(() => document.body.textContent)));
    await page.context().close();
    ({ page, db } = await open({ label: 'missed-41', db: sdb(false), rpc: RPC41s }));
    await page.waitForSelector('form[data-form="values"] [name="pts_bonus_week"]');
    check('schema 41: neither value', !(await page.$('form[data-form="values"] [name="pts_step_miss"]')) && !(await page.$('form[data-form="values"] [name="pts_step_miss_max"]')));
    await page.context().close();
  }

  console.log(results.join('\n'));
  console.log(`\n${results.filter((r) => r.startsWith('PASS')).length}/${results.length} passed`);
  console.log('PAGE ERRORS:', errors.length ? '\n' + errors.join('\n') : 'none');
  await browser.close();
  await server.close();
  if (results.some((r) => r.startsWith('FAIL')) || errors.length) process.exitCode = 1;
})().catch((err) => {
  // A step that throws (e.g. a selector that never appears) stops the run: report what ran, then fail.
  console.log(results.join('\n'));
  console.log(`FAIL  test run stopped early: ${String((err && err.message) || err).split('\n')[0]}`);
  console.error(err);
  process.exit(1);
});
