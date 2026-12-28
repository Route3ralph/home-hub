/* =====================================================================
   HOME HUB — Settings (v2)
   The household's settings, which admins change and everyone else can
   read: the time zone, the usual morning-email time, days off (school
   holidays; repeating events can skip them) and who new pet and house
   tasks go to. For admins: whether the morning email is running (the
   hub-jobs function's status) and a preview of their own. Then Google
   Calendar & Hearth (schema 3; on schema 2 it waits for the database
   update): which Google calendar is whose, Test, the preview and Start
   copying, Sync now, what went wrong and what was put back, and a note on
   the Hearth wall; from schema 10 (migration 0010), Sort by Hearth person
   on a calendar the hub reads as Family, and its Hearth people to match.
   Members see that card read-only. From schema 11 (migration 0011), the
   parents also get Project guests: every guest, their projects, and Remove
   guest (docs/v1.4-project-guests.md §5). From schema 20 (migration
   0020), the parents also get the Family board's link: make, copy, open,
   replace or turn it off (docs/v2-design.md §25). Then how to put the
   Home Hub on a phone's Home Screen, and Sign out. Dates and times are the
   household's.
   ===================================================================== */
(function () {
  'use strict';

  const HomeHub = window.HomeHub;
  const { core } = HomeHub;
  const { G, esc, q, toast, friendly, firstName, formDialog, detailDialog, wireFormDialog } = core;
  const { v2 } = core;
  const { fmt, dates } = v2;

  // household.tz allows these (the migration's check), with names people know.
  const ZONES = [
    ['America/New_York', 'Eastern time (New York)'],
    ['America/Chicago', 'Central time (Chicago)'],
    ['America/Denver', 'Mountain time (Denver)'],
    ['America/Phoenix', 'Arizona (Phoenix, no daylight saving)'],
    ['America/Los_Angeles', 'Pacific time (Los Angeles)'],
    ['America/Anchorage', 'Alaska (Anchorage)'],
    ['Pacific/Honolulu', 'Hawaii (Honolulu)'],
  ];
  const ZONE = Object.fromEntries(ZONES);
  const MAX_RANGE = 120; // days in one "days off" range (a summer break fits; a typo of a year doesn't)
  // Why a previewed email wouldn't go out (hub-jobs preview's reason).
  const WHY_NOT = {
    email_off: 'Your morning email is off (Family page), so this is only what it would look like.',
    no_email: 'You have no email address on the Family page, so this wouldn\'t be sent.',
    unconfirmed: 'Your address isn\'t confirmed yet, so this wouldn\'t be sent until it is.',
    nothing_today: 'There\'s nothing on that day, so this one wouldn\'t be sent.',
  };

  // ============================================
  // HELPERS
  // ============================================
  const isAdmin = () => !!(core.me && core.me.role === 'admin');
  const hhmm = (t) => String(t || '').slice(0, 5);
  const count = (n, one, many) => `${n} ${n === 1 ? one : many}`;
  function isIso(s) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(s || ''))) return false;
    try { return dates.addDays(s, 0) === s; } catch (e) { return false; }
  }
  const daysBetween = (a, b) => G.parseDate(b) - G.parseDate(a);
  // 'Thu Nov 26', with the year when it isn't the household's this year.
  const dayLabel = (iso) => `${fmt.day(iso)}${iso.slice(0, 4) === dates.today().slice(0, 4) ? '' : `, ${iso.slice(0, 4)}`}`;
  // 'today at 6:30am', 'yesterday at 6:30am', 'Tue Oct 27 at 6:30am' (an instant, in the household's zone).
  function whenLabel(instant) {
    const day = fmt.relDay(instant);
    const time = fmt.time(instant);
    if (!day || !time) return '';
    return `${/^(Today|Yesterday|Tomorrow)$/.test(day) ? day.toLowerCase() : day} at ${time}`;
  }
  const num = (x) => (Number.isFinite(Number(x)) ? Number(x) : 0);

  // Sorted, unique, valid days off, grouped into runs of consecutive days: [{ from, to, days }].
  function dayRuns(list) {
    const days = [...new Set((list || []).map((d) => String(d).slice(0, 10)).filter(isIso))].sort();
    const runs = [];
    days.forEach((d) => {
      const last = runs[runs.length - 1];
      if (last && dates.addDays(last.to, 1) === d) { last.to = d; last.days.push(d); }
      else runs.push({ from: d, to: d, days: [d] });
    });
    return runs;
  }
  function runLabel(r) {
    if (r.from === r.to) return dayLabel(r.from);
    return `${dayLabel(r.from)} – ${dayLabel(r.to)} (${r.days.length} days)`;
  }
  // The same, as HTML: the day count kept on one line.
  function runHTML(r) {
    if (r.from === r.to) return esc(dayLabel(r.from));
    return `${esc(dayLabel(r.from))} – ${esc(dayLabel(r.to))} <span class="set-dayoff-n">(${r.days.length} days)</span>`;
  }

  // The household row, changed only if nobody else changed it since it was read. Returns the saved row.
  // An update the database refuses (not an admin) changes no rows, as does one that lost that race.
  async function saveHousehold(hh, patch) {
    const rows = await q(core.sb.from('household').update(patch).eq('id', true).eq('updated_at', hh.updated_at).select());
    if (!rows || !rows.length) {
      throw new Error('The settings weren\'t saved: someone else changed them a moment ago, or only an admin can. Reload the page to see the latest, then try again.');
    }
    // The rest of the hub (times, "today") follows the saved settings.
    try { await v2.refresh(); } catch (err) { /* the saved row still shows; the next sign-in catches up */ }
    return rows[0];
  }

  // The reason hub-jobs gave ({ error }), if it gave one; else fallback. A function that isn't
  // deployed answers 404 without one, as does a connection that never got through.
  async function fnMessage(error, fallback) {
    const res = error && error.context;
    try {
      const body = res && typeof res.json === 'function' ? await res.json() : null;
      if (body && typeof body.error === 'string' && body.error) return body.error;
    } catch (e) { /* not JSON */ }
    return fallback;
  }

  // ============================================
  // PROJECT GUESTS (schema 11, the parents)
  // Everyone outside the family who signs in to manage a project, with their projects. A guest is added from a
  // project's Guest access; Remove guest (remove_guest) takes every project away and stops new logins for the address.
  // ============================================
  async function drawGuests(box, ctx) {
    let guests;
    let links;
    let projects;
    try {
      [guests, links, projects] = await Promise.all([
        q(core.sb.from('guests').select('email,name').order('name')),
        q(core.sb.from('project_guests').select('project_id,guest_email')),
        q(core.sb.from('projects').select('id,name')),
      ]);
    } catch (err) {
      if (ctx.stale()) return;
      box.innerHTML = `<p class="form-error" role="alert">Couldn't load the guests. ${esc(friendly(err))}</p>`;
      return;
    }
    if (ctx.stale()) return;
    const names = new Map((projects || []).map((p) => [p.id, p.name]));
    const theirs = (email) => (links || []).filter((l) => l.guest_email === email).map((l) => names.get(l.project_id)).filter(Boolean).sort();
    box.innerHTML = `<p class="set-help">A guest, like a designer, signs in with an emailed code and sees only the projects you give them, from the project's Guest access. Removing a guest takes every project away; their login stays in Supabase (Authentication, Users) until you delete it there, and sees nothing.</p>
      ${(guests || []).length ? `<ul class="set-guests">${guests.map((g) => {
        const ps = theirs(g.email);
        return `<li class="set-row"><span class="set-row-text"><b>${esc(g.name)}</b> · ${esc(g.email)}<br><small>${ps.length ? esc(ps.join(', ')) : 'No projects'}</small></span>
          <button type="button" class="btn btn-danger set-btn" data-guest-remove="${esc(g.email)}">Remove guest</button></li>`;
      }).join('')}</ul>` : '<p class="set-status">No guests.</p>'}
      <p class="form-error" role="alert" hidden></p>`;
    box.querySelectorAll('[data-guest-remove]').forEach((b) => b.addEventListener('click', async () => {
      const g = guests.find((x) => x.email === b.dataset.guestRemove);
      if (!window.confirm(`Remove ${g.name}? They won't see any project any more.`)) return;
      b.disabled = true;
      try {
        await q(core.sb.rpc('remove_guest', { p_email: g.email }));
        toast(`${g.name} removed`);
        drawGuests(box, ctx);
      } catch (err) {
        b.disabled = false;
        const e = box.querySelector('.form-error');
        e.textContent = friendly(err);
        e.hidden = false;
      }
    }));
  }

  // ============================================
  // THE FAMILY BOARD (schema 20, the parents; docs/v2-design.md §25)
  // One link (board.html?b=<code>) for a screen the whole house sees, with no sign-in: board_link('show') reads it,
  // 'new' makes one (the old link stops at once) and 'off' turns the board off.
  // ============================================
  const boardUrl = (tok) => new URL(`board.html?b=${encodeURIComponent(tok)}`, location.href).href;
  async function drawBoard(box, ctx) {
    let tok;
    try {
      tok = await q(core.sb.rpc('board_link', { p_action: 'show' }));
    } catch (err) {
      if (ctx.stale()) return;
      box.innerHTML = `<p class="form-error" role="alert">Couldn't load the board link. ${esc(friendly(err))}</p>`;
      return;
    }
    if (ctx.stale()) return;
    const about = `<p class="set-help">A screen the whole house can see, like a monitor on the kitchen wall: everyone's day, the chores to tick and the kids' routines, with no sign-in. It shows what the Hearth wall shows: private items read "Private item", and there are no notes, phone numbers, homework, points or shopping list. Anyone with the link can see the board and tick things off on it, so keep the link on that screen.</p>`;
    if (!tok) {
      box.innerHTML = `${about}
        <div class="set-actions"><button type="button" class="btn btn-primary set-btn" data-board="new">Make the board link</button></div>
        <p class="form-error" role="alert" hidden></p>`;
    } else {
      const url = boardUrl(tok);
      box.innerHTML = `${about}
        <p class="set-row"><span class="set-row-text"><b>The board's link</b><br><small class="set-board-url">${esc(url)}</small></span></p>
        <div class="set-actions">
          <button type="button" class="btn btn-primary set-btn" data-board="copy">Copy link</button>
          <a class="btn set-btn" href="${esc(url)}" target="_blank" rel="noopener noreferrer" data-board="open">Open the board</a>
          <button type="button" class="btn set-btn" data-board="new">New link</button>
          <button type="button" class="btn btn-danger set-btn" data-board="off">Turn off</button>
        </div>
        <p class="set-help">On the screen, open the link in Chrome and press F11 for full screen. It reads the board again every minute, goes dark from 9pm to 6am, and keeps the screen awake where the browser allows it.</p>
        <p class="form-error" role="alert" hidden></p>`;
    }
    const fail = (err) => {
      const e = box.querySelector('.form-error');
      e.textContent = friendly(err);
      e.hidden = false;
    };
    box.querySelectorAll('[data-board]').forEach((b) => b.addEventListener('click', async () => {
      const act = b.dataset.board;
      if (act === 'open') return;
      if (act === 'copy') {
        try {
          await navigator.clipboard.writeText(boardUrl(tok));
          toast('Copied the board link');
        } catch (err) {
          window.prompt('Copy the board link:', boardUrl(tok));
        }
        return;
      }
      if (act === 'new' && tok && !window.confirm('Make a new board link? The old link stops working right away, so open the new one on the board\'s screen.')) return;
      if (act === 'off' && !window.confirm('Turn the family board off? Its screen stops showing it right away.')) return;
      b.disabled = true;
      try {
        await q(core.sb.rpc('board_link', { p_action: act }));
      } catch (err) {
        b.disabled = false;
        fail(err);
        return;
      }
      toast(act === 'off' ? 'Family board turned off' : tok ? 'New board link made. Open it on the board\'s screen.' : 'Board link made');
      drawBoard(box, ctx);
    }));
  }

  // ============================================
  // THE SUNDAY SHEETS (schema 25, the parents; docs/v2-design.md §31)
  // The coming week, printed: on Sundays at weekly_at, hub-jobs emails the chosen sheets (the family's, and one for
  // each person picked, each in a language) to the people on weekly_to. Saved on the household row like the rest;
  // "Open to print" asks hub-jobs (weekly_preview) for the sheets as they'd go, with what's ticked here, saved or not.
  // ============================================
  const LANGS = [['en', 'English'], ['es', 'Español']];
  function drawWeekly(box, ctx, getHousehold, onSaved) {
    const hh = getHousehold();
    const people = v2.people().filter((p) => p.active !== false);
    const saved = Array.isArray(hh.weekly_sheets) ? hh.weekly_sheets : [];
    const sheetOf = (who) => saved.find((x) => x && x.who === who);
    const to = Array.isArray(hh.weekly_to) ? hh.weekly_to : [];
    const on = !!hh.weekly_at;
    const langSelect = (name, value) => `<select name="${esc(name)}" class="set-weekly-lang" aria-label="Language">${LANGS.map(([v, l]) =>
      `<option value="${v}"${v === value ? ' selected' : ''}>${l}</option>`).join('')}</select>`;
    const sheetRow = (who, label, lang) => {
      const s = sheetOf(who);
      return `<li class="set-weekly-row"><label class="set-check"><input type="checkbox" name="sheet" value="${esc(who)}"${s ? ' checked' : ''}> ${esc(label)}</label>
        ${langSelect(`lang:${who}`, (s && s.lang) || lang)}</li>`;
    };
    const kinds = { parent: 'parent', adult: 'adult', kid: 'kid: events, homework and routine', helper: 'helper: rides, chores and shopping list' };
    box.innerHTML = `<p class="set-help">On Sunday afternoon the hub emails the coming week, Monday to Sunday, ready to print: each sheet on its own page. The family's week is for the fridge and shows what the wall does (private items read "Private item", with no notes or phone numbers). A person's sheet shows what their My day does.</p>
      <form class="form set-form set-weekly" novalidate>
        <label class="set-check"><input type="checkbox" name="on"${on ? ' checked' : ''}> Send them on Sundays at</label>
        <label class="field set-weekly-time"><span class="sr-only">Time</span><input type="time" name="at" value="${esc(hhmm(hh.weekly_at) || '16:00')}"></label>
        <fieldset class="set-weekly-set"><legend>Sheets</legend><ul class="set-weekly-list">
          ${sheetRow('family', 'Family week', 'en')}
          ${people.map((p) => sheetRow(p.id, `${p.name} (${kinds[p.role] || p.role})`, p.language === 'es' ? 'es' : 'en')).join('')}
        </ul></fieldset>
        <fieldset class="set-weekly-set"><legend>Send to</legend><ul class="set-weekly-list">
          ${people.filter((p) => p.email).map((p) => `<li class="set-weekly-row"><label class="set-check"><input type="checkbox" name="to" value="${esc(p.id)}"${to.includes(p.id) ? ' checked' : ''}> ${esc(p.name)}</label>
            ${p.email_verified_at ? '' : '<small class="set-weekly-note">hasn\'t confirmed their email yet, so nothing goes until they do</small>'}</li>`).join('')
            || '<li class="set-help">Nobody on the family list has an email address yet (Family page).</li>'}
        </ul></fieldset>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions">
          <button type="submit" class="btn btn-primary set-btn">Save</button>
          <button type="button" class="btn set-btn" data-weekly="this">Open this week to print</button>
          <button type="button" class="btn set-btn" data-weekly="next">Open next week to print</button>
        </div>
      </form>`;
    const form = box.querySelector('form');
    const errBox = form.querySelector('.form-error');
    const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
    const chosen = () => [...form.querySelectorAll('input[name="sheet"]:checked')].map((c) => ({
      who: c.value, lang: form.elements[`lang:${c.value}`].value === 'es' ? 'es' : 'en' }));
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      errBox.hidden = true;
      const sheets = chosen();
      const ids = [...form.querySelectorAll('input[name="to"]:checked')].map((c) => c.value);
      const turnOn = form.elements.on.checked;
      const at = form.elements.at.value;
      if (turnOn && !at) { fail('Pick the time on Sunday they go out.'); return; }
      if (turnOn && !sheets.length) { fail('Tick at least one sheet.'); return; }
      if (turnOn && !ids.length) { fail('Tick who they go to.'); return; }
      if (ids.length > 6) { fail('They can go to at most 6 people.'); return; }
      const btn = form.querySelector('[type="submit"]');
      btn.disabled = true;
      try {
        const row = await saveHousehold(getHousehold(), { weekly_at: turnOn ? at : null, weekly_sheets: sheets, weekly_to: ids });
        if (ctx.stale()) return;
        toast(turnOn ? `Sunday sheets on: ${sheets.length === 1 ? '1 sheet' : `${sheets.length} sheets`} on Sundays at ${fmt.time(at)}` : 'Sunday sheets off');
        onSaved(row);
      } catch (err) {
        btn.disabled = false;
        fail(friendly(err));
      }
    });
    form.querySelectorAll('[data-weekly]').forEach((b) => b.addEventListener('click', async () => {
      errBox.hidden = true;
      const sheets = chosen();
      if (!sheets.length) { fail('Tick at least one sheet to print.'); return; }
      // The window opens on the click, so the browser doesn't block it; the sheets go in when they arrive.
      const win = window.open('', '_blank');
      if (win) win.document.write('<!doctype html><title>Making the sheets…</title><p style="font-family:sans-serif">Making the sheets…</p>');
      b.disabled = true;
      let res;
      try { res = await core.sb.functions.invoke('hub-jobs', { body: { action: 'weekly_preview', week: b.dataset.weekly, sheets } }); } catch (err) { res = { error: err }; }
      b.disabled = false;
      if (res.error || !res.data || typeof res.data.html !== 'string') {
        if (win) win.close();
        fail(res.error ? await fnMessage(res.error, 'Couldn\'t make the sheets: the email function isn\'t updated yet.') : 'Couldn\'t make the sheets.');
        return;
      }
      if (!win) { fail('Your browser blocked the new window. Allow pop-ups for the Home Hub, then try again.'); return; }
      win.document.open();
      win.document.write(res.data.html);
      win.document.close();
      win.focus();
    }));
  }

  // ============================================
  // DUE TOMORROW (schema 29, the parents; docs/v1.3-homework.md §29)
  // Every evening at due_at, hub-jobs emails the people on due_to each homework kid's lists: due tomorrow, not marked
  // done yet, and the 3 days after. Saved on the household row like the rest; "Preview tonight's" asks hub-jobs
  // (due_preview) for this evening's email as it would go.
  // ============================================
  function drawDue(box, ctx, getHousehold, onSaved) {
    const hh = getHousehold();
    const people = v2.people().filter((p) => p.active !== false);
    const to = Array.isArray(hh.due_to) ? hh.due_to : [];
    const on = !!hh.due_at;
    box.innerHTML = `<p class="set-help">Every evening the hub emails the homework of each kid who has homework turned on: what's due tomorrow (ticked when done), what's still not marked done from today or before (and anything marked Missing), and what's due in the 3 days after, so Friday's shows Monday. On an evening with nothing due it still goes, saying so.</p>
      <form class="form set-form set-due" novalidate>
        <label class="set-check"><input type="checkbox" name="on"${on ? ' checked' : ''}> Send it every evening at</label>
        <label class="field set-weekly-time"><span class="sr-only">Time</span><input type="time" name="at" value="${esc(hhmm(hh.due_at) || '17:30')}"></label>
        <fieldset class="set-weekly-set"><legend>Send to</legend><ul class="set-weekly-list">
          ${people.filter((p) => p.email).map((p) => `<li class="set-weekly-row"><label class="set-check"><input type="checkbox" name="to" value="${esc(p.id)}"${to.includes(p.id) ? ' checked' : ''}> ${esc(p.name)}</label>
            ${p.email_verified_at ? '' : '<small class="set-weekly-note">hasn\'t confirmed their email yet, so nothing goes until they do</small>'}</li>`).join('')
            || '<li class="set-help">Nobody on the family list has an email address yet (Family page).</li>'}
        </ul></fieldset>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions">
          <button type="submit" class="btn btn-primary set-btn">Save</button>
          <button type="button" class="btn set-btn" data-due="preview">Preview tonight's</button>
        </div>
      </form>`;
    const form = box.querySelector('form');
    const errBox = form.querySelector('.form-error');
    const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      errBox.hidden = true;
      const ids = [...form.querySelectorAll('input[name="to"]:checked')].map((c) => c.value);
      const turnOn = form.elements.on.checked;
      const at = form.elements.at.value;
      if (turnOn && !at) { fail('Pick the time it goes out each evening.'); return; }
      if (turnOn && !ids.length) { fail('Tick who it goes to.'); return; }
      if (ids.length > 6) { fail('It can go to at most 6 people.'); return; }
      const btn = form.querySelector('[type="submit"]');
      btn.disabled = true;
      try {
        const row = await saveHousehold(getHousehold(), { due_at: turnOn ? at : null, due_to: ids });
        if (ctx.stale()) return;
        toast(turnOn ? `Due tomorrow on: every evening at ${fmt.time(at)}` : 'Due tomorrow off');
        onSaved(row);
      } catch (err) {
        btn.disabled = false;
        fail(friendly(err));
      }
    });
    form.querySelector('[data-due="preview"]').addEventListener('click', async (e) => {
      const b = e.currentTarget;
      errBox.hidden = true;
      // The window opens on the click, so the browser doesn't block it; the email goes in when it arrives.
      const win = window.open('', '_blank');
      if (win) win.document.write('<!doctype html><title>Making the email…</title><p style="font-family:sans-serif">Making the email…</p>');
      b.disabled = true;
      let res;
      try { res = await core.sb.functions.invoke('hub-jobs', { body: { action: 'due_preview' } }); } catch (err) { res = { error: err }; }
      b.disabled = false;
      if (res.error || !res.data || typeof res.data.html !== 'string') {
        if (win) win.close();
        fail(res.error ? await fnMessage(res.error, 'Couldn\'t make the email: the email function isn\'t updated yet.') : 'Couldn\'t make the email.');
        return;
      }
      if (!win) { fail('Your browser blocked the new window. Allow pop-ups for the Home Hub, then try again.'); return; }
      win.document.open();
      win.document.write(res.data.html);
      win.document.close();
      win.focus();
    });
  }

  // ============================================
  // PHONE REMINDERS (schema 31, the parents; docs/v1.3-homework.md §31)
  // Every day at push_at, hub-jobs sends each kid who turned reminders on in his My day (added to his phone's Home
  // Screen) one notification of what's due tomorrow. The time is saved on the household row; who turned them on comes
  // from push_people; Send a test asks hub-jobs (push_test) to send one to that person's phones now.
  // ============================================
  function drawPush(box, ctx, getHousehold, onSaved) {
    const hh = getHousehold();
    const on = !!hh.push_at;
    box.innerHTML = `<p class="set-help">A notification on a kid's phone every day with his homework due tomorrow and how many aren't marked done. On the phone: open his My day link in Safari, tap Share, then Add to Home Screen; open My day from the Home Screen, then Homework, then Turn on reminders. Needs iOS 16.4 or later.</p>
      <form class="form set-form set-push" novalidate>
        <label class="set-check"><input type="checkbox" name="on"${on ? ' checked' : ''}> Send them every day at</label>
        <label class="field set-weekly-time"><span class="sr-only">Time</span><input type="time" name="at" value="${esc(hhmm(hh.push_at) || '16:00')}"></label>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions"><button type="submit" class="btn btn-primary set-btn">Save</button></div>
      </form>
      <div class="set-push-who" data-ref="push-who"><p class="set-status">Checking…</p></div>`;
    const form = box.querySelector('form');
    const errBox = form.querySelector('.form-error');
    const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      errBox.hidden = true;
      const turnOn = form.elements.on.checked;
      const at = form.elements.at.value;
      if (turnOn && !at) { fail('Pick the time they go out each day.'); return; }
      const btn = form.querySelector('[type="submit"]');
      btn.disabled = true;
      try {
        const row = await saveHousehold(getHousehold(), { push_at: turnOn ? at : null });
        if (ctx.stale()) return;
        toast(turnOn ? `Phone reminders on: every day at ${fmt.time(at)}` : 'Phone reminders off');
        onSaved(row);
      } catch (err) {
        btn.disabled = false;
        fail(friendly(err));
      }
    });
    const who = box.querySelector('[data-ref="push-who"]');
    (async () => {
      let list = null;
      try {
        const { data, error } = await core.sb.rpc('push_people');
        if (error) throw error;
        list = Array.isArray(data) ? data : [];
      } catch (err) {
        if (!ctx.stale()) who.innerHTML = '<p class="set-status">Couldn\'t read who has them on.</p>';
        return;
      }
      if (ctx.stale()) return;
      who.innerHTML = list.length
        ? `<ul class="set-weekly-list">${list.map((p) => `<li class="set-weekly-row set-push-row"><span>${esc(p.name)}: ${esc(p.phones === 1 ? 'on 1 phone' : `on ${p.phones} phones`)}${p.last_ok_at ? `, last sent ${esc(fmt.day(String(p.last_ok_at).slice(0, 10)))}` : ''}</span>
            <button type="button" class="btn btn-sm set-btn" data-push-test="${esc(p.person_id)}">Send a test</button></li>`).join('')}</ul>`
        : '<p class="set-help">Nobody has turned them on yet. It\'s done on the kid\'s phone, in his My day.</p>';
    })();
    who.addEventListener('click', async (e) => {
      const b = e.target.closest('[data-push-test]');
      if (!b) return;
      b.disabled = true;
      let res;
      try { res = await core.sb.functions.invoke('hub-jobs', { body: { action: 'push_test', person_id: b.dataset.pushTest } }); } catch (err) { res = { error: err }; }
      b.disabled = false;
      if (res.error || !res.data) {
        toast(res.error ? await fnMessage(res.error, 'Couldn\'t send it: the email function isn\'t updated yet.') : 'Couldn\'t send it.', { error: true });
        return;
      }
      const d = res.data;
      toast(d.sent ? `Test sent to ${d.sent === 1 ? '1 phone' : `${d.sent} phones`}` : 'No phone took it. Turn reminders on again on the phone.', d.sent ? undefined : { error: true });
    });
  }

  // ============================================
  // THE PAGE
  // ============================================
  async function renderSettings(main, ctx) {
    const admin = isAdmin();
    // Fresh settings: another admin may have changed them since sign-in.
    let refreshFailed = false;
    try { await v2.refresh(); } catch (err) { refreshFailed = true; }
    if (ctx.stale()) return;
    let hh = v2.household;

    main.innerHTML = `
      <div class="page-head set-head">
        <div><h1>Settings</h1><p class="meta">${admin ? 'For the whole household.' : 'Only admins (parents who sign in) can change these.'}</p></div>
      </div>
      ${refreshFailed ? '<div class="banner banner-warn">Couldn\'t load the latest settings, so these are the ones from when you signed in. Reload the page to try again.</div>' : ''}
      <section class="card set-card" aria-labelledby="setHousehold">
        <div class="card-head"><h2 id="setHousehold">Household</h2></div>
        <div class="set-body" data-ref="household"></div>
      </section>
      <section class="card set-card" aria-labelledby="setDaysOff">
        <div class="card-head"><h2 id="setDaysOff">Days off</h2><span class="card-sub">School holidays and other days off</span></div>
        <div class="set-body">
          <p class="set-help">Repeating events set to skip days off (the school run, say) don't happen on these days.</p>
          ${admin ? `<form class="set-dayoff" data-ref="dayoffForm" novalidate>
            <label class="field"><span>From</span><input type="date" name="from" required></label>
            <label class="field"><span>To <small>(optional)</small></span><input type="date" name="to"></label>
            <button type="submit" class="btn btn-primary set-btn">Add</button>
          </form>
          <p class="form-error" data-ref="dayoffError" role="alert" hidden></p>` : ''}
          <div data-ref="daysoff"></div>
          ${admin ? '<div class="set-stillon" data-ref="stillOn" aria-live="polite"></div>' : ''}
        </div>
      </section>
      <section class="card set-card" aria-labelledby="setEmail">
        <div class="card-head"><h2 id="setEmail">Morning email</h2></div>
        <div class="set-body">${admin ? `
          <div data-ref="status" aria-live="polite"></div>
          <div class="set-actions"><button type="button" class="btn set-btn" data-act="preview">Preview my morning email</button></div>`
          : '<p class="set-help">Each person\'s morning email is set on the Family page. Ask an admin to turn yours on or change it.</p>'}
        </div>
      </section>
      ${admin && core.schemaVersion >= 25 ? `<section class="card set-card" aria-labelledby="setWeekly">
        <div class="card-head"><h2 id="setWeekly">Sunday sheets</h2><span class="card-sub">The coming week, printed</span></div>
        <div class="set-body" data-ref="weekly"></div>
      </section>` : ''}
      ${admin && core.schemaVersion >= 29 ? `<section class="card set-card" aria-labelledby="setDue">
        <div class="card-head"><h2 id="setDue">Due tomorrow</h2><span class="card-sub">The kids' homework, every evening</span></div>
        <div class="set-body" data-ref="due"></div>
      </section>` : ''}
      ${admin && core.schemaVersion >= 31 ? `<section class="card set-card" aria-labelledby="setPush">
        <div class="card-head"><h2 id="setPush">Phone reminders</h2><span class="card-sub">Homework due tomorrow, on a kid's phone</span></div>
        <div class="set-body" data-ref="push"></div>
      </section>` : ''}
      <section class="card set-card" aria-labelledby="setCalendar">
        <div class="card-head"><h2 id="setCalendar">Google Calendar &amp; Hearth</h2></div>
        <div class="set-body" data-ref="calendar">${core.schemaVersion >= 3 ? '<p class="set-status">Checking…</p>'
          : '<div class="set-row"><span class="set-row-text">Waiting for the database update</span></div>'}</div>
      </section>
      ${admin && core.schemaVersion >= 20 ? `<section class="card set-card" aria-labelledby="setBoard">
        <div class="card-head"><h2 id="setBoard">Family board</h2><span class="card-sub">One screen for the whole house</span></div>
        <div class="set-body" data-ref="board"><p class="set-status">Checking…</p></div>
      </section>` : ''}
      ${admin && core.schemaVersion >= 11 ? `<section class="card set-card" aria-labelledby="setGuests">
        <div class="card-head"><h2 id="setGuests">Project guests</h2><span class="card-sub">People outside the family who manage a project</span></div>
        <div class="set-body" data-ref="guests"><p class="set-status">Checking…</p></div>
      </section>` : ''}
      <section class="card set-card" aria-labelledby="setApp">
        <div class="card-head"><h2 id="setApp">Add Home Hub to your Home Screen</h2></div>
        <div class="set-body">
          <p class="set-help">It then opens like an app, full screen, one tap away.</p>
          <ul class="set-steps">
            <li><b>iPhone:</b> in Safari, tap Share (the square with an arrow), then <b>Add to Home Screen</b>. Open it from there and sign in again: the Home Screen app keeps its own sign-in.</li>
            <li><b>Android:</b> in Chrome, tap the ⋮ menu, then <b>Install app</b> (or <b>Add to Home screen</b>).</li>
          </ul>
          <p class="set-ok" data-ref="standalone" hidden>You're using the Home Screen app now.</p>
        </div>
      </section>
      <section class="card set-card" aria-labelledby="setAccount">
        <div class="card-head"><h2 id="setAccount">Signed in</h2></div>
        <div class="set-body set-account">
          <p class="set-who" data-ref="who"></p>
          <button type="button" class="btn set-btn" data-act="sign-out">Sign out</button>
        </div>
      </section>`;
    const ref = (name) => main.querySelector(`[data-ref="${name}"]`);
    // The family list's name (as the More sheet shows it), else the sign-in list's.
    const myName = (v2.mePerson && v2.mePerson.name) || (core.me && core.me.name) || '';
    ref('who').textContent = core.me ? `${myName}${core.me.email ? ` (${core.me.email})` : ''}`.trim() : '';
    let standalone = false;
    try { standalone = window.matchMedia('(display-mode: standalone)').matches || navigator.standalone === true; } catch (e) { /* older browsers */ }
    ref('standalone').hidden = !standalone;

    if (ref('guests')) drawGuests(ref('guests'), ctx);
    if (ref('board')) drawBoard(ref('board'), ctx);

    if (!hh) {
      ref('household').innerHTML = '<p class="set-help">The household\'s settings aren\'t there yet. Reload the page to try again.</p>';
    }

    // ---------- Household: time zone, morning-email time, who gets new pet and house tasks
    function ownerName(id) {
      const p = id && v2.person(id);
      return p ? `${p.name}${p.active === false ? ' (not active)' : ''}` : 'Nobody (choose each time)';
    }
    function ownerOptions(current) {
      const people = v2.people().filter((p) => p.active !== false || p.id === current);
      return `<option value="">Nobody (choose each time)</option>${people.map((p) =>
        `<option value="${esc(p.id)}"${p.id === current ? ' selected' : ''}>${esc(p.name)}${p.active === false ? ' (not active)' : ''}</option>`).join('')}`;
    }

    function drawHousehold() {
      if (!hh) return;
      const box = ref('household');
      if (!admin) {
        box.innerHTML = `<dl class="set-dl">
          <dt>Time zone</dt><dd>${esc(ZONE[hh.tz] || hh.tz)}</dd>
          <dt>Morning email time</dt><dd>${esc(fmt.time(hhmm(hh.digest_time)) || '—')}</dd>
          <dt>New pet tasks go to</dt><dd>${esc(ownerName(hh.pets_owner_id))}</dd>
          <dt>New house tasks go to</dt><dd>${esc(ownerName(hh.house_owner_id))}</dd>
        </dl>`;
        return;
      }
      const zones = ZONE[hh.tz] ? ZONES : [[hh.tz, hh.tz], ...ZONES];
      box.innerHTML = `<form class="form set-form" novalidate>
        <label class="field"><span>Time zone</span><select name="tz">${zones.map(([v, l]) => `<option value="${esc(v)}"${v === hh.tz ? ' selected' : ''}>${esc(l)}</option>`).join('')}</select>
          <small>Every date and time in the Home Hub and the morning email uses this, wherever your phone is.</small></label>
        <label class="field"><span>Morning email time</span><input type="time" name="digest_time" value="${esc(hhmm(hh.digest_time))}" required>
          <small>When morning emails go out, unless someone picks their own time on the Family page.</small></label>
        <div class="field-row">
          <label class="field"><span>New pet tasks go to</span><select name="pets_owner_id">${ownerOptions(hh.pets_owner_id)}</select></label>
          <label class="field"><span>New house tasks go to</span><select name="house_owner_id">${ownerOptions(hh.house_owner_id)}</select></label>
        </div>
        <small class="set-help">Who's in charge to start with when you add a pet or house task (and starter tasks).</small>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions"><button type="submit" class="btn btn-primary set-btn">Save</button></div>
      </form>`;
      const form = box.querySelector('form');
      const errBox = form.querySelector('.form-error');
      const submit = form.querySelector('[type="submit"]');
      form.addEventListener('submit', async (e) => {
        e.preventDefault();
        const el = form.elements;
        const tz = el.tz.value;
        const time = String(el.digest_time.value || '').slice(0, 5);
        errBox.hidden = true;
        if (!ZONE[tz]) { errBox.textContent = 'Pick a time zone from the list.'; errBox.hidden = false; return; }
        if (!/^\d{2}:\d{2}$/.test(time)) { errBox.textContent = 'Pick a time for the morning email.'; errBox.hidden = false; return; }
        const patch = { tz, digest_time: time, pets_owner_id: el.pets_owner_id.value || null, house_owner_id: el.house_owner_id.value || null };
        const moved = tz !== hh.tz;
        submit.disabled = true;
        try {
          hh = await saveHousehold(hh, patch);
          if (ctx.stale()) return;
          toast('Settings saved');
          drawAll();
          // The last run's time reads differently in the new zone.
          if (moved) loadStatus();
        } catch (err) {
          errBox.textContent = friendly(err);
          errBox.hidden = false;
        } finally {
          submit.disabled = false;
        }
      }, { signal: ctx.signal });
    }

    // ---------- Days off
    function drawDaysOff() {
      const box = ref('daysoff');
      if (!hh) { box.innerHTML = ''; return; }
      const today = dates.today();
      const runs = dayRuns(hh.days_off);
      const coming = runs.filter((r) => r.to >= today);
      const past = runs.filter((r) => r.to < today);
      const row = (r) => `<li class="set-dayoff-row" data-from="${esc(r.from)}" data-to="${esc(r.to)}">
        <span class="set-dayoff-label">${runHTML(r)}</span>
        ${admin ? `<button type="button" class="btn btn-danger set-btn" data-remove="${esc(r.from)}" aria-label="Remove ${esc(runLabel(r))}">Remove</button>` : ''}
      </li>`;
      box.innerHTML = `${coming.length
        ? `<ul class="set-dayoffs">${coming.map(row).join('')}</ul>`
        : '<p class="empty-line">No days off coming up.</p>'}
        ${past.length ? `<details class="set-past"><summary>${esc(count(past.reduce((n, r) => n + r.days.length, 0), 'past day off', 'past days off'))}</summary>
          <ul class="set-dayoffs">${past.map(row).join('')}</ul></details>` : ''}`;
    }

    // Repeating events that would still happen on a coming day off, because they don't skip days off
    // (that box is easy to miss when adding the school run): each with a one-tap "Skip on days off".
    let repeating = null; // weekly events that don't skip days off; null until read (or if that failed)
    async function loadRepeating() {
      try {
        repeating = (await q(core.sb.from('events').select('id,title,start_date,repeat_every,repeat_weekdays,repeat_until')
          .eq('repeat', 'weekly').eq('skip_days_off', false).order('title'))) || [];
      } catch (err) { repeating = null; }
    }
    // The coming days off this event falls on (the database's rule: its weekdays, every N weeks from its start).
    function hitsOf(ev, days) {
      const weekdays = (ev.repeat_weekdays || []).map(Number);
      const every = Number(ev.repeat_every) || 1;
      const startMonday = dates.mondayOf(ev.start_date);
      return days.filter((d) => d >= ev.start_date && (!ev.repeat_until || d <= ev.repeat_until) && weekdays.includes(dates.isoWeekday(d))
        && (daysBetween(startMonday, dates.mondayOf(d)) / 7) % every === 0);
    }
    function drawStillOn() {
      const box = ref('stillOn');
      if (!box) return;
      const today = dates.today();
      const coming = hh ? dayRuns(hh.days_off).flatMap((r) => r.days).filter((d) => d >= today) : [];
      const hits = (repeating || []).map((ev) => ({ ev, days: hitsOf(ev, coming) })).filter((x) => x.days.length);
      if (!hits.length) { box.innerHTML = ''; return; }
      const daysText = (list) => `${list.slice(0, 3).map(dayLabel).join(', ')}${list.length > 3 ? ` and ${list.length - 3} more` : ''}`;
      box.innerHTML = `<p class="set-help">These repeating events still happen on days off:</p>
        <ul class="set-dayoffs">${hits.map(({ ev, days }) => `<li class="set-dayoff-row">
          <span class="set-dayoff-label"><b>${esc(ev.title)}</b> <small>${esc(daysText(days))}</small></span>
          <button type="button" class="btn set-btn" data-skip-off="${esc(ev.id)}" aria-label="Skip ${esc(ev.title)} on days off">Skip on days off</button>
        </li>`).join('')}</ul>`;
    }
    async function setSkipDaysOff(ev, on) {
      const rows = await q(core.sb.from('events').update({ skip_days_off: on }).eq('id', ev.id).select('id'));
      if (!rows || !rows.length) throw new Error('That event was deleted a moment ago. Reload the page to see the latest.');
      await loadRepeating();
      if (!ctx.stale()) drawStillOn();
    }
    async function skipDaysOff(btn) {
      const ev = (repeating || []).find((x) => x.id === btn.dataset.skipOff);
      if (!ev) return;
      btn.disabled = true;
      try {
        await setSkipDaysOff(ev, true);
      } catch (err) {
        btn.disabled = false;
        toast(friendly(err), { error: true });
        return;
      }
      toast(`${ev.title} won't happen on days off`, {
        action: {
          label: 'Undo',
          async onClick() {
            await setSkipDaysOff(ev, false);
            toast(`${ev.title} happens on days off again`);
          },
        },
      });
    }

    async function writeDaysOff(next, done) {
      const errBox = ref('dayoffError');
      if (errBox) errBox.hidden = true;
      try {
        hh = await saveHousehold(hh, { days_off: next });
        if (ctx.stale()) return false;
        drawDaysOff();
        drawStillOn();
        toast(done);
        return true;
      } catch (err) {
        if (ctx.stale()) return false;
        if (errBox) { errBox.textContent = friendly(err); errBox.hidden = false; }
        else toast(friendly(err), { error: true });
        return false;
      }
    }

    const dayoffForm = ref('dayoffForm');
    if (dayoffForm) {
      dayoffForm.addEventListener('submit', async (e) => {
        e.preventDefault();
        const errBox = ref('dayoffError');
        const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
        errBox.hidden = true;
        if (!hh) { fail('The household\'s settings aren\'t there yet. Reload the page to try again.'); return; }
        const from = dayoffForm.elements.from.value;
        const to = dayoffForm.elements.to.value || from;
        if (!isIso(from)) { fail('Pick the first day off.'); return; }
        if (!isIso(to)) { fail('Pick a valid last day, or leave it empty for one day.'); return; }
        if (to < from) { fail('The last day comes before the first. Check the dates.'); return; }
        if (daysBetween(from, to) + 1 > MAX_RANGE) { fail(`That's more than ${MAX_RANGE} days. Check the dates, or add it in parts.`); return; }
        const have = new Set(dayRuns(hh.days_off).flatMap((r) => r.days));
        const adding = [];
        for (let d = from; d <= to; d = dates.addDays(d, 1)) if (!have.has(d)) adding.push(d);
        if (!adding.length) { fail(from === to ? `${dayLabel(from)} is already a day off.` : 'Those days are already days off.'); return; }
        const next = [...have, ...adding].sort();
        const btn = dayoffForm.querySelector('[type="submit"]');
        btn.disabled = true;
        const label = from === to ? `${dayLabel(from)} is now a day off` : `Added ${count(adding.length, 'day', 'days')} off (${fmt.span(from, to)})`;
        if (await writeDaysOff(next, label)) dayoffForm.reset();
        btn.disabled = false;
      }, { signal: ctx.signal });
    }

    // ---------- Morning email: hub-jobs status (admins). Any failure reads "Not set up yet".
    async function loadStatus() {
      const box = ref('status');
      if (!box) return;
      box.innerHTML = '<p class="set-status">Checking…</p>';
      let data = null;
      let error = null;
      try {
        ({ data, error } = await core.sb.functions.invoke('hub-jobs', { body: { action: 'status' } }));
      } catch (err) { error = err; }
      if (ctx.stale()) return;
      if (error || !data || typeof data !== 'object') {
        const why = error ? await fnMessage(error, '') : '';
        if (ctx.stale()) return;
        box.innerHTML = `<p class="set-status"><b>Not set up yet</b></p>
          <p class="set-help">The morning email isn't switched on yet. Whoever set up the Home Hub needs to finish one last step (see the README).</p>
          <p class="set-help set-why" hidden></p>`;
        if (why) { const w = box.querySelector('.set-why'); w.textContent = why; w.hidden = false; }
        return;
      }
      const run = data.last_run && typeof data.last_run === 'object' ? data.last_run : null;
      const lines = [];
      if (!run) lines.push('<p class="set-status"><b>Hasn\'t run yet</b></p>');
      else {
        const failed = num(run.failed);
        lines.push(`<p class="set-status"><b>Last run ${esc(whenLabel(run.started_at) || 'at an unknown time')}, ${num(run.sent)} sent</b>${failed ? `<span class="badge late">${esc(`${failed} failed`)}</span>` : ''}</p>`);
        if (typeof run.message === 'string' && run.message) lines.push(`<p class="set-help">${esc(run.message)}</p>`);
      }
      const last = data.last_sent && typeof data.last_sent === 'object' ? data.last_sent : null;
      if (last && (!run || last.started_at !== run.started_at)) {
        lines.push(`<p class="set-help">Emails last went out ${esc(whenLabel(last.started_at))} (${esc(count(num(last.sent), 'email', 'emails'))}).</p>`);
      }
      const today = data.today_counts && data.today_counts.digest ? data.today_counts : null;
      if (today) {
        const sent = num(today.digest.sent);
        const confirms = today.confirm ? num(today.confirm.sent) : 0;
        lines.push(`<p class="set-help">Today: ${esc(count(sent, 'morning email', 'morning emails'))} sent${confirms ? `, ${esc(count(confirms, 'confirmation', 'confirmations'))}` : ''}.</p>`);
      }
      const messages = Array.isArray(data.messages) ? data.messages.filter((m) => typeof m === 'string' && m) : [];
      if (messages.length) lines.push(`<div class="banner banner-warn set-messages"><ul>${messages.map((m) => `<li>${esc(m)}</li>`).join('')}</ul></div>`);
      box.innerHTML = lines.join('');
    }

    // ---------- Preview my morning email (admins): subject and the text version, nothing sent.
    async function preview(btn) {
      const mine = v2.mePerson;
      if (!mine) { toast('You\'re not on the family list, so there\'s no morning email to preview.', { error: true }); return; }
      btn.disabled = true;
      btn.textContent = 'Making a preview…';
      try {
        let res;
        try { res = await core.sb.functions.invoke('hub-jobs', { body: { action: 'preview', person_id: mine.id } }); }
        catch (err) { res = { error: err }; }
        if (res.error) throw new Error(await fnMessage(res.error, 'Couldn\'t make a preview: the morning email isn\'t set up yet.'));
        const emails = res.data && Array.isArray(res.data.emails) ? res.data.emails : [];
        if (!ctx.stale()) showPreview(emails.find((x) => x && x.person_id === mine.id) || emails[0] || null);
      } catch (err) {
        if (!ctx.stale()) toast(friendly(err), { error: true });
      } finally {
        btn.disabled = false;
        btn.textContent = 'Preview my morning email';
      }
    }

    main.addEventListener('click', async (e) => {
      const skipOff = e.target.closest('[data-skip-off]');
      if (skipOff) { skipDaysOff(skipOff); return; }
      const rm = e.target.closest('[data-remove]');
      if (rm && hh) {
        const r = dayRuns(hh.days_off).find((x) => x.from === rm.dataset.remove);
        if (!r) return;
        const gone = new Set(r.days);
        rm.disabled = true;
        const ok = await writeDaysOff(dayRuns(hh.days_off).flatMap((x) => x.days).filter((d) => !gone.has(d)),
          r.from === r.to ? `${dayLabel(r.from)} is no longer a day off` : `Removed ${count(r.days.length, 'day', 'days')} off`);
        if (!ok) rm.disabled = false;
        return;
      }
      const act = e.target.closest('[data-act]');
      if (!act) return;
      if (act.dataset.act === 'preview') preview(act);
      if (act.dataset.act === 'sign-out') {
        act.disabled = true;
        try { await core.sb.auth.signOut(); } catch (err) { act.disabled = false; toast(friendly(err), { error: true }); }
      }
    }, { signal: ctx.signal });

    function drawWeeklyCard() {
      if (ref('weekly') && hh) drawWeekly(ref('weekly'), ctx, () => hh, (row) => { hh = row; drawWeeklyCard(); });
    }
    function drawDueCard() {
      if (ref('due') && hh) drawDue(ref('due'), ctx, () => hh, (row) => { hh = row; drawDueCard(); });
    }
    function drawPushCard() {
      if (ref('push') && hh) drawPush(ref('push'), ctx, () => hh, (row) => { hh = row; drawPushCard(); });
    }
    function drawAll() { drawHousehold(); drawDaysOff(); drawStillOn(); drawWeeklyCard(); drawDueCard(); drawPushCard(); }
    drawAll();
    // Google Calendar & Hearth loads alongside the admin's reads (schema 3 only).
    const google = core.schemaVersion >= 3 ? googleCard(ref('calendar'), ctx, admin, { get: () => hh, set: (row) => { hh = row; } }) : null;
    if (admin) {
      await loadRepeating();
      if (ctx.stale()) return;
      drawStillOn();
      await loadStatus();
    }
    if (google) await google;
  }

  // The preview dialog: who it's for, why it wouldn't go out (if so), the subject and the plain text.
  function showPreview(email) {
    wireFormDialog();
    if (detailDialog.open) detailDialog.close();
    formDialog.innerHTML = `<div class="form d-inner set-preview">
      <div class="d-top"><h3>Your morning email</h3><button type="button" class="d-close" data-close aria-label="Close">×</button></div>
      <p class="meta" data-ref="for"></p>
      <p class="d-warn" data-ref="why" hidden></p>
      <div class="set-subject" data-ref="subjectBox"><span>Subject</span><strong data-ref="subject"></strong></div>
      <pre class="set-text" data-ref="text"></pre>
      <div class="form-actions"><button type="button" class="btn btn-primary set-btn" data-close>Done</button></div>
    </div>`;
    const ref = (name) => formDialog.querySelector(`[data-ref="${name}"]`);
    if (!email) {
      ref('for').textContent = 'There\'s no email to preview for you yet.';
      ref('subjectBox').hidden = true;
      ref('text').hidden = true;
    } else {
      ref('for').textContent = [email.local_date ? `For ${fmt.dayLong(email.local_date)}` : '', email.email ? `to ${email.email}` : ''].filter(Boolean).join(' · ');
      const why = !email.would_send && (WHY_NOT[email.reason] || 'This one wouldn\'t be sent.');
      if (why) { ref('why').textContent = why; ref('why').hidden = false; }
      ref('subject').textContent = String(email.subject || '');
      ref('text').textContent = String(email.text || '');
    }
    if (!formDialog.open) formDialog.showModal();
  }

  // ============================================
  // GOOGLE CALENDAR & HEARTH (schema 3: migration 0003_google_calendar.sql)
  // One Google calendar per column on the kitchen wall (each active person, Family; Pets and House if
  // wanted) that the hub copies its items to, plus calendars it only reads. hub-jobs does the copying
  // every 5 minutes and answers Test and Sync now; this card sets the calendars rows (admins: RLS and
  // column grants), shows what hub-jobs recorded (calendar_sync, calendars' status, calendar_links),
  // and nothing is copied to a calendar until an admin has looked at everything it copies (the job's
  // window, yesterday to 60 days ahead) and pressed Start copying. Members see the same card without buttons or the problem lists.
  // ============================================
  const HUB_ID = /^[a-z0-9._-]+@group\.calendar\.google\.com$/;    // a calendar made for the hub (the table's check)
  const ANY_ID = /^[a-z0-9._+#-]{1,200}@[a-z0-9.-]+\.[a-z]{2,}$/;    // any Calendar ID ('#' for holiday calendars)
  const SLOT = { family: 'Family', pets: 'Pets', house: 'House' };
  const MAIN = "Family account's main calendar";
  const MAIN_LABEL = 'Family account';
  const WAITING = 'Waiting for the hub-jobs update';
  // Who a calendar the hub only reads reaches (private.google_for, docs/v1.1 §5.4).
  const READ_HELP = 'Their events show on the Calendar and Today pages and in grown-ups\' morning emails. A Family one\'s reach kids\' My day only with Show to kids, '
    + 'and never a helper\'s. One you give to a person reaches that person\'s My day, texts and morning email, kids and helpers included.';
  const FAMILY_READ = 'They reach kids\' My day only with Show to kids, and never a helper\'s.';
  const personRead = (first) => `They also reach ${first}'s My day, texts and morning email.`;
  // Schema 10 (migration 0010, docs/v1.1 §11.6): Sort by Hearth person, on a calendar the hub reads as Family, and the
  // Hearth people (hearth_tags) the reads of a sorted one found, each matched by a parent with set_hearth_tag.
  const hearthOn = () => core.schemaVersion >= 10;
  const READ_HELP_10 = 'On the calendar Hearth keeps its own events in, Sort by Hearth person sends each event to its person instead.';
  const SORT_HELP = 'For the calendar the kitchen wall keeps its own events in. Hearth adds the person an event is for as a guest (jordan@team-…). '
    + 'The hub sends each event to the person you match below.';
  const SORT_ON = 'Sorting by Hearth person. Press Sync now, then match each person below.';
  const SORT_OFF_ASK = 'Stop sorting this calendar? Its events then reach the grown-ups only (turn on Show to kids for kids too). The matches are kept for next time.';
  const SORT_OFF = 'Not sorted any more: its events reach the grown-ups only.';
  const GONE = 'This calendar was disconnected a moment ago. Reload the page to see the latest.';
  const NOT_SAVED = 'It didn\'t change: this calendar was changed a moment ago. Reload the page to see the latest.';
  const HEARTH_FAIL = 'Couldn\'t load the Hearth people. Reload the page to try again.';
  const HEARTH_NOT_READ = 'Not read yet. Press Sync now: the people Hearth put on its events show here.';
  const HEARTH_NOT_READ_MEMBER = 'Not read yet. The people Hearth put on its events show here after the next read.';
  const HEARTH_NONE = 'No Hearth people on its events (yesterday to 60 days ahead). Hearth adds one as a guest when an event on the wall is for someone. '
    + 'Is this the calendar Hearth keeps its events in?';
  const HEARTH_MAX = 50;   // the most one calendar lists (calendar_store_events)
  const HEARTH_FULL = 'That\'s 50, the most the hub lists. A new Hearth person isn\'t listed, and its events go to the grown-ups';
  const HEARTH_HOW = 'A person\'s events reach their My day, texts and morning email, and a kid\'s are his busy time for homework (his tutor sees only that he is busy, never what). '
    + 'Family\'s reach every kid too, never the helper. The grown-ups\' (and events with no Hearth person, and private ones) reach only the grown-ups\' morning emails. '
    + 'An event for several reaches each of them. Everything shows on the Calendar and Today pages for everyone who signs in. A match works at once. '
    + 'A new person on Hearth shows here after the next read, and goes to the grown-ups until you match it.';
  const REMOVED = 'Was matched to someone who was removed: match it again.';
  const OFF_LIST = 'Off the family list: these go to the grown-ups for now.';
  const forgetAsk = (n) => `Forget ${n}? Its events go to the grown-ups until it is matched again. If Hearth still uses it, it shows here again as new after the next read.`;
  // A calendar the hub reads as Family (the only kind that can be sorted), and one that is sorted now.
  const readsAsFamily = (c) => !!c && c.kind === 'family' && !c.writes;
  const isSorted = (c) => hearthOn() && readsAsFamily(c) && c.sort_by_guest === true;
  // A Hearth tag's state: 'new' (never matched), 'removed' (matched to someone since removed), 'off' (matched to someone
  // off the family list), or 'ok'.
  function tagState(t) {
    if (!t.matched_to) return 'new';
    if (t.matched_to !== 'person') return 'ok';
    const p = t.person_id ? v2.person(t.person_id) : null;
    return !p ? 'removed' : p.active === false ? 'off' : 'ok';
  }
  const toMatch = (t) => { const s = tagState(t); return s === 'new' || s === 'removed'; };
  // One calendar's tags by name (then address, byte order), each with the name Settings shows: "jordan", or with the
  // team's last four characters when two of that calendar have the same name: "jordan (…0001)".
  function tagsOf(tags, calendarId) {
    const mine = (tags || []).filter((t) => t.calendar_id === calendarId)
      .sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : a.tag < b.tag ? -1 : a.tag > b.tag ? 1 : 0));
    return mine.map((t) => Object.assign({}, t, {
      label: mine.some((o) => o !== t && o.name === t.name) ? `${t.name} (…${String(t.tag).slice(-4)})` : String(t.name),
    }));
  }
  // A person as the Hearth people's picker, toasts and lines name them: the first name, or the full name when someone
  // else on the list has the same first name (the hub's rule, as the core's person chips and Food's).
  function shortName(p) {
    const first = firstName(p.name);
    return v2.people().some((x) => x.id !== p.id && firstName(x.name) === first) ? p.name : first;
  }
  // Whose a match makes a tag's events, as the toast and a member's line say it.
  function matchWords(t) {
    if (t.matched_to === 'family') return 'Family';
    if (t.matched_to === 'grown_ups') return 'the grown-ups';
    const p = t.person_id ? v2.person(t.person_id) : null;
    return p ? shortName(p) : '';
  }
  // A refusal in set_hearth_tag's own words (friendly() would turn its 42501 into a general one).
  const hearthError = (err) => (err && (err.code === '22023' || err.code === '42501') && err.message ? err.message : friendly(err));
  // A failed item's error, as Settings words it: what hub-jobs stored (Google's own words already say
  // "Google said …"), without a full stop of its own. The 4th repair in a day is someone's doing.
  const problemText = (error) => {
    if (!error) return 'it couldn\'t be copied';
    if (/^Google keeps changing this event/.test(error)) return 'someone keeps changing it in Google; change it in the hub instead (to skip one day, use Skip this day)';
    return String(error).trim().replace(/[.!?]+$/, '');
  };
  // A run that stopped on something to fix (calendar_sync.last_stop): hub-jobs' fixed message (or this
  // one, if it left none), then what to do about it.
  const STOP_FIX = {
    auth: ['Google refused the key.', 'Make a new key (README, step A.4) and replace GOOGLE_SA_JSON in Supabase.'],
    config: ['The Google setup isn\'t right.', 'Fix it, then press Sync now.'],
    error: ['The last sync failed.', 'It tries again within 5 minutes; if it keeps happening, tell Claude.'],
  };
  // Test's steps (hub-jobs calendar_test), in words.
  const STEP = { list: 'Read the calendar', insert: 'Add a test event', delete: 'Delete it', restore: 'Bring it back', read: 'Read it back',
    compare: 'Same as what was written', cleanup: 'Delete it again' };
  const liveProject = (status) => !['done', 'idea', 'on-hold'].includes(status);

  // The Calendar ID from what was pasted: the ID itself, or the calendar's embed address
  // (…/calendar/embed?src=<id>&…, or the whole <iframe> Google gives), lowercased.
  function calendarId(raw) {
    let s = String(raw || '').trim();
    const m = s.match(/[?&]src=([^&"'\s<>]+)/);
    if (m) s = m[1];
    try { s = decodeURIComponent(s); } catch (e) { /* keep it as pasted */ }
    return s.trim().toLowerCase();
  }

  // An instant's date and minute of the day in the household's time zone.
  function wallOf(instant) {
    const d = new Date(instant);
    if (!instant || isNaN(d)) return null;
    const o = {};
    try {
      new Intl.DateTimeFormat('en-US', { timeZone: (v2.household && v2.household.tz) || (v2.clock && v2.clock.tz) || 'America/New_York',
        year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
        .formatToParts(d).forEach((p) => { o[p.type] = p.value; });
    } catch (e) { return null; }
    return { date: `${o.year}-${o.month}-${o.day}`, min: (Number(o.hour) % 24) * 60 + Number(o.minute) };
  }
  // Minutes from an instant to the household's clock now (negative for one still to come), or null.
  // The household's clock, never the device's.
  function minutesSince(instant) {
    const c = v2.clock;
    const w = wallOf(instant);
    if (!c || !w || !isIso(c.local_date) || !/^\d{1,2}:\d{2}/.test(String(c.local_time || ''))) return null;
    const [h, m] = String(c.local_time).split(':').map(Number);
    return (G.parseDate(c.local_date) - G.parseDate(w.date)) * 1440 + h * 60 + m - w.min;
  }
  // '3 minutes ago', 'just now', or 'today at 6:30am' for anything an hour old or more.
  function agoText(instant) {
    const m = minutesSince(instant);
    if (m != null && m >= 0 && m < 1) return 'just now';
    if (m != null && m >= 1 && m < 60) return `${count(m, 'minute', 'minutes')} ago`;
    return whenLabel(instant) || 'at an unknown time';
  }
  // '3:40pm' on the household's today, else 'Wed Oct 28 at 3:40pm'.
  function atText(instant) {
    const w = wallOf(instant);
    if (!w) return '';
    return w.date === dates.today() ? fmt.time(instant) : `${fmt.day(instant)} at ${fmt.time(instant)}`;
  }
  // When a failed item is tried again: 'at 3:40pm', 'on Wed Oct 28 at 3:40pm', or 'within 5 minutes'
  // once that time has come.
  function retryText(instant) {
    const m = instant ? minutesSince(instant) : null;
    if (m == null || m >= 0) return 'within 5 minutes';
    const w = wallOf(instant);
    return w.date === dates.today() ? `at ${fmt.time(instant)}` : `on ${atText(instant)}`;
  }
  const hubName = (word) => `Hub – ${word}`;
  // 'last seen today', 'last seen yesterday', 'last seen Thu Oct 29', or in another year 'last seen Oct 3, 2025': the
  // household's day of an instant.
  function lastSeen(instant) {
    const w = wallOf(instant);
    if (!w) return '';
    const today = dates.today();
    if (w.date >= today) return 'last seen today';
    if (w.date === dates.addDays(today, -1)) return 'last seen yesterday';
    return `last seen ${w.date.slice(0, 4) === today.slice(0, 4) ? fmt.day(w.date) : `${fmt.short(w.date)}, ${w.date.slice(0, 4)}`}`;
  }

  // Calls hub-jobs with the admin's sign-in, as status and preview do. → { data }, { waiting: true }
  // (a hub-jobs from before v1.1 answers 400 Unknown action; one that isn't deployed, 404; a database
  // without 0003, 503 no_schema: never an error), or { error } with hub-jobs' reason.
  async function hubJobs(body) {
    let res;
    try { res = await core.sb.functions.invoke('hub-jobs', { body }); } catch (err) { res = { error: err }; }
    if (!res.error) return { data: res.data && typeof res.data === 'object' ? res.data : {} };
    const r = res.error.context;
    const status = r && typeof r.status === 'number' ? r.status : 0;
    let reply = null;
    try { reply = r && typeof r.json === 'function' ? await r.json() : null; } catch (e) { /* not JSON */ }
    const said = reply && typeof reply.error === 'string' ? reply.error : '';
    if (status === 404 || (status === 400 && (!said || /unknown action/i.test(said))) || (status === 503 && reply && reply.stop === 'no_schema')) return { waiting: true };
    return { error: said || friendly(res.error) };
  }

  async function copyText(text) {
    try { await navigator.clipboard.writeText(text); return true; } catch (e) { /* no clipboard access: the old way */ }
    try {
      const t = document.createElement('textarea');
      t.value = text;
      t.setAttribute('readonly', '');
      t.style.cssText = 'position:fixed;top:0;left:0;opacity:0';
      document.body.appendChild(t);
      t.select();
      const ok = document.execCommand('copy');
      t.remove();
      return ok;
    } catch (e) { return false; }
  }

  // What the card shows. Members read calendars and calendar_sync; admins also what went wrong and
  // what was put back (calendar_links), projects whose dates are stale, and how many events the hub
  // keeps on Google in the job's window.
  // Schema 10: also the Hearth people of every calendar (tags: null when that read failed, which only its own line says).
  async function loadGoogle(admin) {
    const sb = core.sb;
    const [rows, sync, tags] = await Promise.all([
      q(sb.from('calendars').select('*').order('created_at')),
      q(sb.from('calendar_sync').select('*').limit(1)),
      hearthOn() ? q(sb.from('hearth_tags').select('id,calendar_id,tag,name,matched_to,person_id,last_seen').order('name')).then((t) => t || [], () => null) : [],
    ]);
    const d = { rows: rows || [], sync: (sync || [])[0] || {}, tags, problems: [], repairs: [], stale: [], copied: null };
    if (!admin) return d;
    const from = d.sync.window_from;
    const [problems, repairs, stale, copied] = await Promise.all([
      q(sb.from('calendar_links').select('calendar_id,google_calendar,title,day,error,next_try_at,failing_since')
        .eq('status', 'error').order('failing_since', { ascending: false }).limit(5)),
      q(sb.from('calendar_links').select('calendar_id,google_calendar,title,day,repaired_at,repair_kind')
        .not('repaired_at', 'is', null).order('repaired_at', { ascending: false }).limit(5)),
      q(sb.from('projects').select('id,name,status').eq('on_calendar', true).is('task_dates', null).order('name')),
      isIso(from) ? q(sb.from('calendar_links').select('status').not('synced_at', 'is', null).gte('end_day', from)) : null,
    ]);
    return Object.assign(d, {
      problems: problems || [], repairs: repairs || [], stale: (stale || []).filter((p) => liveProject(p.status)),
      copied: Array.isArray(copied) ? copied.length : null,
    });
  }

  // The calendar rows Settings lists: every active person and Family (each with its writing calendar,
  // if it has one), then anyone off the family list who still has one; Pets and House apart. And the
  // calendars it only reads: the family account's main calendar (a Family one at an account's own
  // address), then the others.
  function slotsOf(d) {
    const writer = (kind, pid) => d.rows.find((c) => c.writes && c.kind === kind && (c.person_id || null) === (pid || null)) || null;
    const person = (p) => ({ key: `person:${p.id}`, kind: 'person', person: p, word: firstName(p.name), cal: writer('person', p.id), writes: true });
    const people = v2.people();
    const reads = d.rows.filter((c) => !c.writes);
    const main = reads.find((c) => c.kind === 'family' && !/calendar\.google\.com$/.test(c.google_id)) || null;
    return {
      columns: people.filter((p) => p.active !== false).map(person)
        .concat([{ key: 'family', kind: 'family', word: SLOT.family, cal: writer('family'), writes: true }])
        .concat(people.filter((p) => p.active === false && writer('person', p.id)).map(person)),
      optional: ['pets', 'house'].map((k) => ({ key: k, kind: k, word: SLOT[k], cal: writer(k), writes: true })),
      main: { key: 'main', kind: 'family', word: MAIN_LABEL, cal: main, writes: false, main: true },
      reads: reads.filter((c) => c !== main),
    };
  }
  // Its status chip: [class, words].
  function chipOf(c) {
    if (!c) return ['none', 'Not connected'];
    if (c.status === 'ok') return c.writes && !c.copy_approved_at ? ['wait', 'Waiting: press Preview, then Start copying'] : ['ok', 'Connected'];
    if (c.status === 'no_access') return ['bad', 'Can\'t reach it'];
    if (c.status === 'error') return ['bad', 'Problem'];
    return ['new', 'Not checked yet'];
  }
  // "Jordan's calendar", "the Family calendar", for the problem and put-back lines.
  function whoseCalendar(d, calendarIdOf) {
    const c = d.rows.find((x) => x.id === calendarIdOf);
    if (!c) return 'a calendar that was disconnected';
    if (c.kind === 'person') {
      const p = v2.person(c.person_id);
      return `${p ? firstName(p.name) : c.label}'s calendar`;
    }
    return `the ${SLOT[c.kind] || c.label} calendar`;
  }

  // The card: draws itself into box, and answers its own buttons. Resolves once it has loaded.
  function googleCard(box, ctx, admin, house) {
    // tagSeq counts the matches and Forgets: a reload under way when one is made (Sync now's second round) keeps the
    // Hearth people that one reads, not the older list it read itself.
    const st = { d: null, failed: false, tests: new Map(), syncNote: null, tagSeq: 0 };

    async function reload() {
      const seq = st.tagSeq;
      try {
        const d = await loadGoogle(admin);
        if (seq !== st.tagSeq && st.d) d.tags = st.d.tags;
        st.d = d;
        st.failed = false;
      } catch (err) { st.failed = true; }
      if (!ctx.stale()) draw();
    }

    // ---------- Drawing
    function statusHTML(d) {
      const y = d.sync;
      const lines = [];
      const fix = STOP_FIX[y.last_stop];
      if (fix) {
        // hub-jobs' message (a full stop added if it has none), then the fix unless the message says it already.
        const said = String(y.last_error || fix[0]).trim().replace(/([^.!?])$/, '$1.');
        lines.push(`<p class="set-gstop" role="alert"><b>${esc(said)}</b>${said.includes(fix[1]) ? '' : ` ${esc(fix[1])}`}</p>`);
      } else if (!y.auth) {
        lines.push(admin
          ? '<p class="set-gline"><b>Not set up:</b> add the Google key to Supabase (README → Google Calendar and Hearth). Added it? Press Sync now.</p>'
          : '<p class="set-gline"><b>Not set up yet.</b> An admin adds the Google key.</p>');
      } else if (y.auth === 'oauth') lines.push('<p class="set-gline">Signed in as the family account</p>');
      else {
        const acct = y.account || 'the service account';
        lines.push(`<p class="set-gline set-gacct">Signed in as <b>${esc(acct)}</b>${admin && y.account
          ? ` <button type="button" class="btn set-btn set-copy" data-copy="${esc(y.account)}" aria-label="Copy the address ${esc(y.account)}">Copy</button>` : ''}${y.key_id
          ? ` · key …${esc(String(y.key_id).slice(-6))}` : ''}${admin ? ': share each Hub calendar with this address (Make changes and see event details)' : ''}</p>`);
      }
      const sync = [y.last_ok_at ? `Last synced ${agoText(y.last_ok_at)}` : 'Hasn\'t synced yet'];
      if (y.last_ok_at && d.copied != null) sync.push(count(d.copied, 'event', 'events'));
      lines.push(`<p class="set-gline">${esc(sync.join(' · '))}</p>`);
      const r = y.last_result && typeof y.last_result === 'object' ? y.last_result : {};
      const pausedFor = y.paused_until ? minutesSince(y.paused_until) : null;
      if (pausedFor != null && pausedFor < 0) lines.push(`<p class="set-gline">Paused by Google until ${esc(atText(y.paused_until))}</p>`);
      else {
        const hiding = num(r.hiding);
        const copying = num(r.pending) - hiding;
        if (hiding > 0) lines.push(`<p class="set-gline">Hiding ${esc(count(hiding, 'item', 'items'))} in Google…</p>`);
        if (copying > 0) lines.push(`<p class="set-gline">Copying ${esc(count(copying, 'item', 'items'))} to Google…</p>`);
      }
      const since = y.last_run_at ? minutesSince(y.last_run_at) : null;
      if (admin && since != null && since > 30) {
        lines.push('<p class="banner banner-warn set-gwarn">Last synced more than 30 minutes ago. The calendar job may not be scheduled: run supabase/cron.sql again (README).</p>');
      }
      return lines.join('');
    }

    function testHTML(t) {
      if (!t) return '';
      const steps = (t.steps || []).filter((x) => x && typeof x.step === 'string');
      return `<div class="set-gtest is-${t.cls}"><p><b>Test:</b> ${esc(t.text)}</p>${steps.length
        ? `<details class="set-gsteps"><summary>What Test did</summary><ul>${steps.map((x) => `<li class="${x.ok ? 'is-ok' : 'is-bad'}">${esc(STEP[x.step] || x.step)}: ${x.ok
          ? 'done' : `didn't work${x.http ? ` (${esc(x.http)})` : ''}`}</li>`).join('')}</ul></details>` : ''}</div>`;
    }

    // One calendar row: the label, the status chip, the name to make in Google (with Copy), the Google
    // name once read, what's wrong, the name question, the last Test, and the buttons.
    function rowHTML(s) {
      const c = s.cal;
      const [cls, chip] = chipOf(c);
      const first = s.person ? firstName(s.person.name) : '';
      const off = s.person && s.person.active === false;
      const prefix = c && (s.kind === 'pets' || s.kind === 'house') && c.label !== s.word ? ` <small>titles start "${esc(c.label)}:"</small>` : '';
      const whose = !s.writes && c && !s.main ? ` <small>${esc(c.kind === 'person' ? (v2.person(c.person_id) || {}).name || 'Someone' : SLOT[c.kind] || c.kind)}</small>` : '';
      const label = s.main ? MAIN : s.writes ? s.word : c.label;
      const ask = s.person && c && c.google_name && !c.google_name.toLowerCase().includes(first.toLowerCase())
        ? `<p class="set-gq">This calendar is called '${esc(c.google_name)}'. Is that ${esc(first)}'s?</p>` : '';
      const kids = readsAsFamily(c) ? (hearthOn() ? checksHTML(c) : admin ? kidsBox(c)
        : c.for_kids ? '<p class="set-gmeta">Shown to kids on My day</p>' : '') : '';
      const acts = !admin ? '' : `<div class="set-gacts">
        ${s.key ? `<button type="button" class="btn set-btn${c ? '' : ' btn-primary'}" data-gset="${esc(s.key)}">Set</button>` : ''}
        ${c ? `<button type="button" class="btn set-btn" data-gtest="${esc(c.id)}">Test</button>` : ''}
        ${c && c.writes ? `<button type="button" class="btn set-btn" data-gpreview="${esc(c.id)}">Preview</button>` : ''}
        ${c ? `<button type="button" class="btn btn-danger set-btn" data-gdrop="${esc(c.id)}">Disconnect</button>` : ''}
      </div>`;
      return `<li class="set-gcal" data-slot="${esc(s.key || (c && c.id) || '')}">
        <div class="set-gcal-top">
          <span class="set-gcal-label">${s.person ? v2.ui.personDot(s.person) : ''}<b>${esc(label)}</b>${off ? ' <small>off the family list</small>' : ''}${prefix}${whose}</span>
          <span class="set-chip is-${cls}">${esc(chip)}</span>
        </div>
        ${admin && s.writes ? `<div class="set-gname"><span>Name in Google: <b>${esc(hubName(s.word))}</b></span>
          <button type="button" class="btn set-btn set-copy" data-copy="${esc(hubName(s.word))}" aria-label="Copy the name ${esc(hubName(s.word))}">Copy</button></div>` : ''}
        ${c && c.google_name ? `<p class="set-gmeta">In Google: ${esc(c.google_name)}</p>` : ''}
        ${c && c.status_detail && (c.status === 'no_access' || c.status === 'error') ? `<p class="set-gdetail">${esc(c.status_detail)}</p>` : ''}
        ${ask}${kids}${testHTML(c && st.tests.get(c.id))}${acts}${isSorted(c) ? hearthHTML(c) : ''}
      </li>`;
    }
    const kidsBox = (c) => `<label class="check set-gkids"><input type="checkbox" data-gkids="${esc(c.id)}"${c.for_kids ? ' checked' : ''}> Show to kids</label>`;
    // Schema 10, a calendar the hub reads as Family: for admins Show to kids (hidden while sorted) and Sort by Hearth
    // person beside it, with what the switch is for; for members what is on.
    function checksHTML(c) {
      const on = isSorted(c);
      if (!admin) return on ? '<p class="set-gmeta">Sorted by Hearth person</p>' : c.for_kids ? '<p class="set-gmeta">Shown to kids on My day</p>' : '';
      return `<div class="set-gchecks">${on ? '' : kidsBox(c)}<label class="check set-gkids set-gsort"><input type="checkbox" data-gsort="${esc(c.id)}"${on ? ' checked' : ''}> Sort by Hearth person</label></div>
        <p class="set-help set-gsort-help">${esc(SORT_HELP)}</p>`;
    }
    // A sorted calendar's Hearth people: the failed read, not read yet, none found, or one line each (by name), the 50
    // line and what a match does. Admins match each with a picker and can Forget one; members read the matches as text.
    function hearthHTML(c) {
      const d = st.d;
      const box = (inner) => `<div class="set-hp" data-hearth="${esc(c.id)}"><h4 class="set-hp-h">Hearth people</h4>${inner}</div>`;
      if (d.tags === null) return box(`<p class="set-help set-hp-state" role="alert">${esc(HEARTH_FAIL)}</p>`);
      const tags = tagsOf(d.tags, c.id);
      if (!tags.length) return box(`<p class="set-help set-hp-state">${esc(c.read_at ? HEARTH_NONE : admin ? HEARTH_NOT_READ : HEARTH_NOT_READ_MEMBER)}</p>`);
      const full = tags.length >= HEARTH_MAX ? `<p class="set-help set-hp-full">${esc(`${HEARTH_FULL}${admin ? ': forget one you don\'t need.' : '.'}`)}</p>` : '';
      return box(`<ul class="set-hp-list">${tags.map(admin ? tagRowHTML : tagTextHTML).join('')}</ul>${full}<p class="set-help set-hp-how">${esc(HEARTH_HOW)}</p>`);
    }
    // A member's line: "jordan → Jordan", "grandma → not matched yet: the grown-ups".
    function tagTextHTML(t) {
      const s = tagState(t);
      const p = t.person_id ? v2.person(t.person_id) : null;
      const to = s === 'new' ? 'not matched yet: the grown-ups' : s === 'removed' ? 'someone who was removed: the grown-ups'
        : s === 'off' ? `${shortName(p)} (off the family list): the grown-ups` : matchWords(t);
      return `<li class="set-hp-row set-hp-text" data-tag="${esc(t.id)}">${esc(`${t.label} → ${to}`)}</li>`;
    }
    // An admin's line: the name, New (or what to do), when it was last seen, the picker and Forget.
    function tagRowHTML(t) {
      const s = tagState(t);
      const people = v2.people().filter((p) => p.active !== false);
      const value = s === 'new' || s === 'removed' ? '' : t.matched_to === 'person' ? `person:${t.person_id}` : t.matched_to;
      const opt = (v, words) => `<option value="${esc(v)}"${v === value ? ' selected' : ''}>${esc(words)}</option>`;
      const off = s === 'off' ? v2.person(t.person_id) : null;
      const options = [value ? '' : '<option value="" selected>Choose…</option>', opt('grown_ups', 'The grown-ups')]
        .concat(people.map((p) => opt(`person:${p.id}`, shortName(p))), off ? [opt(`person:${off.id}`, `${shortName(off)} (off the family list)`)] : [], [opt('family', 'Family')]);
      const note = s === 'removed' ? REMOVED : s === 'off' ? OFF_LIST : '';
      return `<li class="set-hp-row" data-tag="${esc(t.id)}">
        <div class="set-hp-who"><div class="set-hp-top"><b class="set-hp-name">${esc(t.label)}</b>${s === 'new' ? ' <span class="set-chip set-hp-new">New</span>' : ''}<small class="set-hp-seen">${esc(lastSeen(t.last_seen))}</small></div>
        ${note ? `<p class="set-hp-note">${esc(note)}</p>` : ''}</div>
        <div class="set-hp-acts">
          <select class="set-hp-pick" data-hpick="${esc(t.id)}" data-was="${esc(value)}" aria-label="${esc(`Whose are ${t.label}'s events`)}">${options.join('')}</select>
          <button type="button" class="btn set-btn" data-hforget="${esc(t.id)}" aria-label="${esc(`Forget ${t.label}`)}">Forget</button>
        </div>
      </li>`;
    }
    // At the top of the card (admins): the tags of a sorted calendar still to match (New, or a removed person's).
    function todoHTML(d) {
      if (!admin || !hearthOn() || !Array.isArray(d.tags)) return '';
      const names = d.rows.filter(isSorted).flatMap((c) => tagsOf(d.tags, c.id).filter(toMatch).map((t) => t.label)).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
      if (!names.length) return '';
      return `<p class="set-gtodo" data-ref="htodo" role="status">${esc(`${names.length === 1 ? 'Hearth person' : 'Hearth people'} to match: ${names.join(', ')}. See Calendars to read.`)}</p>`;
    }

    function listsHTML(d) {
      if (!admin) return '';
      const out = [];
      if (d.problems.length) {
        out.push(`<h3 class="set-gh">Problems</h3><ul class="set-glist" data-ref="gproblems">${d.problems.map((l) => `<li>${esc(`${l.title || 'An item'}, ${fmt.day(l.day)}, on ${whoseCalendar(d, l.calendar_id)}: `
          + `${problemText(l.error)}. Trying again ${retryText(l.next_try_at)}.`)}</li>`).join('')}</ul>`);
      }
      if (d.repairs.length) {
        out.push(`<h3 class="set-gh">Changed in Google and put back</h3><ul class="set-glist" data-ref="grepairs">${d.repairs.map((l) => `<li>${esc(`${l.title || 'An item'}, ${fmt.day(l.day)}, ${whoseCalendar(d, l.calendar_id)}: `
          + `${l.repair_kind === 'deleted' ? 'deleted in Google' : 'changed in Google'}, put back ${atText(l.repaired_at)}.`)}</li>`).join('')}</ul>`);
      }
      if (d.stale.length) {
        out.push(`<h3 class="set-gh">Projects with stale dates</h3><ul class="set-glist" data-ref="gstale">${d.stale.map((p) => `<li><a href="#/projects/${encodeURIComponent(p.id)}">${esc(`${p.name}'s dates are out of date: open it in Projects.`)}</a></li>`).join('')}</ul>`);
      }
      const people = v2.people();
      const has = (p) => d.rows.some((c) => c.writes && c.kind === 'person' && c.person_id === p.id);
      const missing = people.filter((p) => p.active !== false && !has(p));
      const gone = people.filter((p) => p.active === false && has(p));
      if (missing.length || gone.length) {
        out.push(`<h3 class="set-gh">Not on Google</h3><div data-ref="gmissing">${missing.length
          ? `<p class="set-help">No Hub calendar, so their items aren't copied to Google or the wall: ${esc(missing.map((p) => firstName(p.name)).join(', '))}.</p>` : ''}
          ${gone.map((p) => {
            const c = d.rows.find((x) => x.writes && x.kind === 'person' && x.person_id === p.id);
            const n = firstName(p.name);
            const g = (c && c.google_name) || hubName(n);
            return `<p class="set-help set-gleft">${esc(`${n} is off the family list, so the hub copies nothing to '${g}'. If ${n} has left: in Google, stop sharing '${g}' with ${n}'s own account, then Disconnect it here.`)}</p>`;
          }).join('')}</div>`);
      }
      return out.join('');
    }

    // Schema 43 (0043, docs/v1.1-google-calendar.md §12): an event with several people on each one's calendar (each, as
    // before) or once, on the calendar of the person in charge (owner), naming who's along. Admins pick; members read it.
    function copiesHTML() {
      const hh = house && house.get();
      if (core.schemaVersion < 43 || !hh || !hh.calendar_copies) return '';
      const owner = hh.calendar_copies === 'owner';
      if (!admin) {
        return `<p class="set-help" data-ref="gcopies">${esc(owner
          ? 'An event with several people goes on one calendar only: the person in charge\'s, naming who\'s along.'
          : 'An event with several people goes on each person\'s calendar.')}</p>`;
      }
      return `<fieldset class="set-gcopies" data-ref="gcopies"><legend class="set-help"><b>An event with several people goes on</b></legend>
        <label class="set-check"><input type="radio" name="gcopies" value="each"${owner ? '' : ' checked'}> Each person's calendar (it shows in each of their columns on the wall)</label>
        <label class="set-check"><input type="radio" name="gcopies" value="owner"${owner ? ' checked' : ''}> One calendar only: the person in charge's, naming who's along (with nobody in charge, the first person along)</label>
        <small class="set-help">Events with 4 or more of the family go once on Family either way. Tasks always go on one calendar.</small>
      </fieldset>`;
    }

    async function saveCopies(input) {
      const value = input.value === 'owner' ? 'owner' : 'each';
      const boxes = box.querySelectorAll('input[name="gcopies"]');
      boxes.forEach((b) => { b.disabled = true; });
      try {
        const row = await saveHousehold(house.get(), { calendar_copies: value });
        house.set(row);
        if (ctx.stale()) return;
        toast(value === 'owner'
          ? 'Events with several people: one copy, on the calendar of the person in charge. Google follows within 5 minutes.'
          : 'Events with several people: a copy on each person\'s calendar. Google follows within 5 minutes.');
      } catch (err) {
        if (ctx.stale()) return;
        toast(friendly(err), { error: true });
      }
      if (!ctx.stale()) draw();
    }

    function draw() {
      if (st.failed || !st.d) {
        box.innerHTML = '<p class="set-help">Couldn\'t load the Google Calendar settings. Reload the page to try again.</p>';
        return;
      }
      const d = st.d;
      const s = slotsOf(d);
      const note = st.syncNote;
      box.innerHTML = `${todoHTML(d)}
        <div class="set-gstatus" data-ref="gstatus" aria-live="polite">${statusHTML(d)}</div>
        ${admin ? `<div class="set-actions"><button type="button" class="btn set-btn" data-act="gsync">Sync now</button></div>
          ${note ? `<p class="set-gsync is-${note.cls}" data-ref="gsync" role="status">${esc(note.text)}</p>` : ''}` : ''}
        <h3 class="set-gh">Calendars</h3>
        <p class="set-help">One Google calendar per column on the wall, made in the family Gmail and shared with the hub. The hub copies each person's events and tasks to theirs.</p>
        ${copiesHTML()}
        <ul class="set-gcals" data-ref="gcolumns">${s.columns.map(rowHTML).join('')}</ul>
        <p class="set-help set-gopt">Optional: only if pet or house tasks are often left with nobody in charge</p>
        <ul class="set-gcals" data-ref="goptional">${s.optional.map(rowHTML).join('')}</ul>
        <h3 class="set-gh">Calendars to read</h3>
        <p class="set-help">${esc(hearthOn() ? `${READ_HELP} ${READ_HELP_10}` : READ_HELP)}</p>
        <ul class="set-gcals" data-ref="greads">${[s.main].concat(s.reads.map((c) => ({ cal: c, writes: false }))).map(rowHTML).join('')}</ul>
        ${admin ? '<div class="set-actions"><button type="button" class="btn set-btn" data-act="gadd">Add a calendar to read</button></div>' : ''}
        ${listsHTML(d)}
        <h3 class="set-gh">Hearth (the kitchen wall)</h3>
        <ul class="set-steps set-hearth">
          <li>Connect the family Gmail in the Hearth app from a parent's profile that will stay: if that profile is deleted, its calendars leave the wall. Tick the Hub calendars and give each to its person's profile. A new person needs a new Hub calendar, ticked and given to them in the Hearth app.</li>
          <li>Something missing from the wall? In the Hearth app, press <b>Resync</b>. A change in the hub reaches Google within 5 minutes (for yesterday onward); Hearth then adds its own delay.</li>
          <li>Events are view-only on the wall, and Hearth doesn't alert for them. The morning email does.</li>
          <li>Everyone in the house sees the wall, including the helper and visitors: mark Private anything about health, trips and away days, or with codes or money. Any member can change an item, and from yesterday onward the change reaches the wall within 5 minutes. Earlier days stay on Google as they were: only Private or Delete takes a past item off.</li>
          <li>Every Hub calendar has its notifications turned off in Google (Settings and sharing → Event notifications), so phones signed in to the family account don't ring for each item.</li>
        </ul>`;
    }

    // ---------- Set: a calendar for a column, or the family account's main calendar
    function slotFor(key) {
      const s = slotsOf(st.d);
      return s.columns.concat(s.optional, [s.main]).find((x) => x.key === key) || null;
    }

    function openSet(s) {
      const c = s.cal;
      const pets = s.kind === 'pets' || s.kind === 'house';
      const name = hubName(s.word);
      wireFormDialog();
      if (detailDialog.open) detailDialog.close();
      formDialog.innerHTML = `<form class="form d-inner set-gform" novalidate>
        <div class="d-top"><h3>${esc(s.main ? MAIN : name)}</h3><button type="button" class="d-close" data-close aria-label="Close">×</button></div>
        <p class="meta">${s.main
          ? 'The family Gmail address: the family account\'s own calendar, where events typed on a phone usually land. Share it with the hub\'s address first (See event details).'
          : `In Google Calendar, open "${esc(name)}" → Settings and sharing → Integrate calendar, and copy its Calendar ID. Its embed address works too.`}</p>
        <label class="field"><span>${s.main ? 'Family Gmail address' : 'Calendar ID'}</span>
          <input type="text" name="google_id" value="${esc(c ? c.google_id : '')}" autocomplete="off" autocapitalize="none" spellcheck="false"
            placeholder="${s.main ? 'family@gmail.com' : '…@group.calendar.google.com'}"></label>
        ${pets ? `<label class="field"><span>Title prefix</span><input type="text" name="label" maxlength="40" value="${esc(c ? c.label : s.word)}">
          <small>Its items read "${esc(c ? c.label : s.word)}: Heartworm pill" on the wall.</small></label>` : ''}
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions"><button type="button" class="btn set-btn" data-close>Cancel</button><button type="submit" class="btn btn-primary set-btn">Save</button></div>
      </form>`;
      const form = formDialog.querySelector('form');
      const errBox = form.querySelector('.form-error');
      const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
      form.addEventListener('submit', async (e) => {
        e.preventDefault();
        errBox.hidden = true;
        const id = calendarId(form.elements.google_id.value);
        const label = pets ? String(form.elements.label.value || '').trim() : s.main ? MAIN_LABEL : s.word.slice(0, 40);
        if (!id) return fail(s.main ? 'Paste the family Gmail address.' : 'Paste the Calendar ID.');
        if (s.writes && !HUB_ID.test(id)) {
          return fail(ANY_ID.test(id)
            ? `That's someone's main calendar (an address like name@gmail.com). The hub copies only to a calendar made for it, whose ID ends in @group.calendar.google.com: make "${name}" in Google Calendar and paste its ID.`
            : 'That isn\'t a Calendar ID. In Google Calendar: Settings and sharing → Integrate calendar → Calendar ID. It ends in @group.calendar.google.com.');
        }
        if (!s.writes && !ANY_ID.test(id)) return fail('That isn\'t an email address or a Calendar ID. Check you copied all of it.');
        if (s.main && /calendar\.google\.com$/.test(id)) return fail('Paste the family account\'s own address (its Gmail address) here. For another calendar, use Add a calendar to read.');
        if (!label) return fail('Give it a title prefix, such as Pets or Dogs.');
        const btn = form.querySelector('[type="submit"]');
        btn.disabled = true;
        try {
          const row = await saveCalendar(c, { google_id: id, kind: s.kind, person_id: s.person ? s.person.id : null, label, writes: s.writes, for_kids: false });
          await reload();
          if (!ctx.stale()) openCheck(row, true);
        } catch (err) {
          fail(calendarError(err));
        } finally {
          btn.disabled = false;
        }
      });
      if (!formDialog.open) formDialog.showModal();
      if (window.innerWidth > 700) form.elements.google_id.focus();
    }

    // A new calendars row (the columns admins may insert), or the changed Google ID and label of one.
    // Changing the Google ID starts it again: the database forgets what it knew, Start copying included.
    async function saveCalendar(c, row) {
      if (!c) return q(core.sb.from('calendars').insert(row).select().single());
      const patch = {};
      if (row.google_id !== c.google_id) patch.google_id = row.google_id;
      if (row.label !== c.label) patch.label = row.label;
      if (!Object.keys(patch).length) return c;
      const rows = await q(core.sb.from('calendars').update(patch).eq('id', c.id).select());
      if (!rows || !rows.length) throw new Error('This calendar was disconnected a moment ago. Reload the page to see the latest.');
      return rows[0];
    }
    function calendarError(err) {
      const msg = (err && err.message) || '';
      if (err && err.code === '23505' && /one_writer/.test(msg)) return 'That column has a calendar already (someone set it a moment ago). Reload the page to see it.';
      if (err && err.code === '23505') return 'That calendar is set up here already, on another row.';
      if (err && err.code === '23514') return 'The hub can\'t use that Calendar ID. Check you copied all of it.';
      return friendly(err);
    }

    // ---------- Add a calendar to read (a person's, or Family's, with Show to kids)
    function openAddRead() {
      const people = v2.people().filter((p) => p.active !== false);
      wireFormDialog();
      formDialog.innerHTML = `<form class="form d-inner set-gform" novalidate>
        <div class="d-top"><h3>Add a calendar to read</h3><button type="button" class="d-close" data-close aria-label="Close">×</button></div>
        <p class="meta">Its events show on the Calendar and Today pages and in grown-ups' morning emails. <span data-ref="whose-help">${esc(FAMILY_READ)}</span> Share it with the hub's address first (See event details).</p>
        <label class="field"><span>Calendar ID</span><input type="text" name="google_id" autocomplete="off" autocapitalize="none" spellcheck="false" placeholder="…@group.calendar.google.com"></label>
        <label class="field"><span>What to call it</span><input type="text" name="label" maxlength="40" placeholder="School calendar"></label>
        <label class="field"><span>Whose</span><select name="whose"><option value="family">Family</option>${people.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('')}</select></label>
        <label class="check set-gkids" data-ref="kids"><input type="checkbox" name="for_kids"> Show to kids</label>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions"><button type="button" class="btn set-btn" data-close>Cancel</button><button type="submit" class="btn btn-primary set-btn">Add</button></div>
      </form>`;
      const form = formDialog.querySelector('form');
      const el = form.elements;
      const errBox = form.querySelector('.form-error');
      const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
      const kids = form.querySelector('[data-ref="kids"]');
      const whoseHelp = form.querySelector('[data-ref="whose-help"]');
      const showKids = () => {
        kids.hidden = el.whose.value !== 'family';
        el.for_kids.disabled = kids.hidden;
        const p = kids.hidden && people.find((x) => x.id === el.whose.value);
        whoseHelp.textContent = p ? personRead(firstName(p.name)) : FAMILY_READ;
      };
      showKids();
      el.whose.addEventListener('change', showKids);
      form.addEventListener('submit', async (e) => {
        e.preventDefault();
        errBox.hidden = true;
        const id = calendarId(el.google_id.value);
        const label = String(el.label.value || '').trim();
        if (!id) return fail('Paste the Calendar ID.');
        if (!ANY_ID.test(id)) return fail('That isn\'t a Calendar ID. In Google Calendar: Settings and sharing → Integrate calendar → Calendar ID.');
        if (!label) return fail('Give it a name, such as School calendar.');
        const family = el.whose.value === 'family';
        const btn = form.querySelector('[type="submit"]');
        btn.disabled = true;
        try {
          const row = await saveCalendar(null, { google_id: id, kind: family ? 'family' : 'person', person_id: family ? null : el.whose.value,
            label, writes: false, for_kids: family && el.for_kids.checked });
          await reload();
          if (!ctx.stale()) openCheck(row, true);
        } catch (err) {
          fail(calendarError(err));
        } finally {
          btn.disabled = false;
        }
      });
      if (!formDialog.open) formDialog.showModal();
    }

    // ---------- Test, then (a calendar the hub writes) everything Start copying would put on it (the
    // job's whole window: yesterday to 60 days ahead), with Make private on each event or task, and
    // Start copying.
    async function runTest(c) {
      const r = await hubJobs({ action: 'calendar_test', calendar_id: c.id });
      let t;
      if (r.waiting) t = { cls: 'wait', text: WAITING };
      else if (r.error) t = { cls: 'bad', text: `It couldn't run: ${r.error}` };
      else {
        const ok = r.data.ok === true;
        t = { cls: ok ? 'ok' : 'bad', text: typeof r.data.message === 'string' && r.data.message ? r.data.message : ok ? 'It worked.' : 'It didn\'t work.',
          steps: Array.isArray(r.data.steps) ? r.data.steps : [], name: typeof r.data.name === 'string' && r.data.name.trim() ? r.data.name.trim() : null };
      }
      st.tests.set(c.id, t);
      return t;
    }

    function previewHTML(rows) {
      if (!rows.length) return '<li class="set-pv-none">Nothing to copy from yesterday to 60 days ahead.</li>';
      let last = '';
      return rows.map((r) => {
        const day = r.day !== last ? `<li class="set-pv-day">${esc(fmt.day(r.day))}</li>` : '';
        last = r.day;
        const canHide = !r.private && (r.item_kind === 'event' || r.item_kind === 'task') && r.item_id;
        const meta = [r.place, r.details].filter((x) => typeof x === 'string' && x.trim()).join(' · ');
        // What can't be made private here, and where it can be kept off instead.
        // A dinner (schema 4) comes from the Food page: it is locked or taken off the wall there.
        const hint = r.item_kind === 'meal' ? 'Dinners come from the Food page. Lock a dinner there to keep its title off the wall, or turn off \'Dinners on the kitchen wall\'.'
          : r.private ? '' : r.item_kind === 'project' ? 'To keep a project\'s jobs off the wall, untick "Show in Home Hub calendar" on the project.'
            : r.item_kind === 'late' ? 'To hide a task on this line, make the task private on the Tasks page.' : '';
        return `${day}<li class="set-pv-row"><span class="set-pv-what"><span class="set-pv-title">${esc(r.title)}</span>${meta ? `<small class="set-pv-meta">${esc(meta)}</small>` : ''}${hint
          ? `<small class="set-pv-hint">${esc(hint)}</small>` : ''}</span>${r.private ? '<span class="badge">Private</span>' : ''}${canHide
          ? `<button type="button" class="btn set-btn" data-gprivate="${esc(r.item_kind)}|${esc(r.item_id)}" aria-label="Make private: ${esc(r.title)}">Make private</button>` : ''}</li>`;
      }).join('');
    }

    function openCheck(c, test) {
      const s = slotsOf(st.d);
      const slot = s.columns.concat(s.optional).find((x) => x.cal && x.cal.id === c.id);
      const title = slot ? hubName(slot.word) : s.main.cal && s.main.cal.id === c.id ? MAIN : c.label;
      const approve = c.writes && !c.copy_approved_at;
      const first = slot && slot.person ? firstName(slot.person.name) : '';
      // Start copying is the main button only once Home Hub can reach the calendar (the Test passed, or
      // the row is ok) and its Google name doesn't ask whose it is.
      let ready = !test && c.status === 'ok';
      let ask = null;
      wireFormDialog();
      if (detailDialog.open) detailDialog.close();
      formDialog.innerHTML = `<div class="form d-inner set-gcheck">
        <div class="d-top"><h3>${esc(title)}</h3><button type="button" class="d-close" data-close aria-label="Close">×</button></div>
        <p class="meta set-gid">${esc(c.google_id)}</p>
        <div data-ref="test" aria-live="polite">${test ? '<p class="set-gline">Testing…</p>' : ''}</div>
        ${c.writes ? `<section class="set-gpv" aria-labelledby="gpvTitle">
          <h4 id="gpvTitle">What it copies: yesterday to 60 days ahead</h4>
          <p class="set-help">Everyone in the house sees the wall. This is everything Start copying puts on it (later days follow as they come). Press Make private on anything that shouldn't be on it: health, trips and away days, anything with a code or money.${c.copy_approved_at ? ' Copying is on.' : ''}</p>
          <p class="set-help set-pv-note">Make private changes the item itself, on every day it repeats: kids and helpers then see only "Private item" for it on My day, in texts and in emails, even when it is their own.</p>
          <ul class="set-pv" data-ref="pv"><li class="set-pv-none">Loading…</li></ul>
        </section>` : ''}
        <div data-ref="ask"></div>
        <p class="form-error" role="alert" hidden></p>
        <div class="form-actions">
          <button type="button" class="btn set-btn" data-close>${approve ? 'Not now' : 'Done'}</button>
          ${approve ? '<button type="button" class="btn set-btn" data-gstart>Start copying</button>' : ''}
        </div>
      </div>`;
      const dlg = formDialog.querySelector('.set-gcheck');
      const errBox = dlg.querySelector('.form-error');
      const fail = (msg) => { errBox.textContent = msg; errBox.hidden = false; };
      const pv = dlg.querySelector('[data-ref="pv"]');
      const here = () => formDialog.open && formDialog.contains(dlg);
      const paint = () => {
        const btn = dlg.querySelector('[data-gstart]');
        if (btn) btn.classList.toggle('btn-primary', ready && !ask);
        dlg.querySelector('[data-ref="ask"]').innerHTML = ask ? `<p class="set-gq">${esc(ask)}</p>` : '';
      };
      paint();
      async function loadPreview() {
        if (!pv) return;
        try {
          const rows = await v2.call('calendar_preview', { p_calendar: c.id });
          if (here()) pv.innerHTML = previewHTML(Array.isArray(rows) ? rows : []);
        } catch (err) {
          if (here()) pv.innerHTML = `<li class="set-pv-none">Couldn't load what it copies: ${esc(friendly(err))}</li>`;
        }
      }
      if (test) {
        runTest(c).then((t) => {
          if (here()) {
            // What Google calls the calendar, here in the dialog: a pasted ID of the wrong person's calendar shows now.
            dlg.querySelector('[data-ref="test"]').innerHTML = testHTML(t) + (t.name ? `<p class="set-gmeta">In Google: ${esc(t.name)}</p>` : '');
            ready = t.cls === 'ok';
            ask = first && t.name && !t.name.toLowerCase().includes(first.toLowerCase())
              ? `This calendar is called '${t.name}'. Is that ${first}'s? If not, press Not now and Set the right Calendar ID.` : null;
            paint();
          }
          reload();
        });
      }
      loadPreview();
      dlg.addEventListener('click', async (e) => {
        const priv = e.target.closest('[data-gprivate]');
        if (priv) {
          const [kind, id] = priv.dataset.gprivate.split('|');
          priv.disabled = true;
          errBox.hidden = true;
          try {
            const rows = await q(core.sb.from(kind === 'event' ? 'events' : 'tasks').update({ private: true }).eq('id', id).select('id'));
            if (!rows || !rows.length) throw new Error('That item was deleted a moment ago.');
            await loadPreview();
          } catch (err) {
            priv.disabled = false;
            fail(friendly(err));
          }
          return;
        }
        const start = e.target.closest('[data-gstart]');
        if (start) {
          start.disabled = true;
          errBox.hidden = true;
          try {
            const rows = await q(core.sb.from('calendars').update({ copy_approved_at: new Date().toISOString() }).eq('id', c.id).select('id'));
            if (!rows || !rows.length) throw new Error('This calendar was disconnected a moment ago. Reload the page to see the latest.');
            formDialog.close();
            toast(ready ? `Copying to ${title} starts within 5 minutes`
              : `Approved: copying to ${title} starts once Home Hub can reach it (see its row)`);
            reload();
          } catch (err) {
            start.disabled = false;
            fail(friendly(err));
          }
        }
      });
      if (!formDialog.open) formDialog.showModal();
    }

    // ---------- The card's buttons
    async function onClick(e) {
      const t = e.target;
      const copy = t.closest('[data-copy]');
      if (copy) {
        const ok = await copyText(copy.dataset.copy);
        toast(ok ? `Copied: ${copy.dataset.copy}` : `Couldn't copy. Select "${copy.dataset.copy}" and copy it by hand.`, ok ? {} : { error: true });
        return;
      }
      const set = t.closest('[data-gset]');
      if (set) { const s = slotFor(set.dataset.gset); if (s) openSet(s); return; }
      const cal = (attr) => {
        const b = t.closest(`[data-${attr}]`);
        return b ? [b, st.d.rows.find((x) => x.id === b.dataset[attr.replace(/-./g, (m) => m[1].toUpperCase())]) || null] : [null, null];
      };
      const [testBtn, testCal] = cal('gtest');
      if (testBtn) {
        if (!testCal) return;
        testBtn.disabled = true;
        testBtn.textContent = 'Testing…';
        await runTest(testCal);
        if (!ctx.stale()) await reload();
        return;
      }
      const [pvBtn, pvCal] = cal('gpreview');
      if (pvBtn) { if (pvCal) openCheck(pvCal, false); return; }
      const [dropBtn, dropCal] = cal('gdrop');
      if (dropBtn) {
        if (!dropCal) return;
        const s = slotsOf(st.d);
        const slot = s.columns.concat(s.optional).find((x) => x.cal === dropCal);
        const name = slot ? hubName(slot.word) : dropCal === s.main.cal ? MAIN : dropCal.label;
        // Schema 10: a sorted calendar's matches (or ones kept from before) are deleted with it.
        const matches = hearthOn() && (isSorted(dropCal) || (Array.isArray(st.d.tags) && st.d.tags.some((x) => x.calendar_id === dropCal.id)));
        const ask = !dropCal.writes ? `Disconnect ${name}? Its events stop showing in the hub.${matches ? ' Its Hearth matches go with it.' : ''}`
          : dropCal.status === 'no_access'
            ? `Disconnect ${name}? Home Hub can't reach that calendar now, so the events it put there stay on it, and on the wall. To take them off, delete that calendar in Google Calendar (or share it with the hub again, wait for it to connect, and then Disconnect).`
            : `Disconnect ${name}? The hub's events are taken off that calendar within a few minutes.`;
        if (!window.confirm(ask)) return;
        dropBtn.disabled = true;
        try {
          await q(core.sb.from('calendars').delete().eq('id', dropCal.id));
          st.tests.delete(dropCal.id);
          toast(`Disconnected ${name}`);
        } catch (err) {
          toast(friendly(err), { error: true });
        }
        if (!ctx.stale()) await reload();
        return;
      }
      const forget = t.closest('[data-hforget]');
      if (forget) { await forgetTag(forget); return; }
      const act = t.closest('[data-act]');
      if (act && act.dataset.act === 'gadd') openAddRead();
      if (act && act.dataset.act === 'gsync') syncNow(act);
    }

    // Sync now: one run of the calendar job, which also reads every calendar. What it did shows under
    // the button; what it recorded shows in the card as it reloads.
    async function syncNow(btn) {
      btn.disabled = true;
      btn.textContent = 'Syncing…';
      const r = await hubJobs({ action: 'calendar' });
      if (ctx.stale()) return;
      st.syncNote = r.waiting ? { cls: 'wait', text: WAITING } : r.error ? { cls: 'bad', text: r.error } : syncText(r.data);
      await reload();
    }
    function syncText(x) {
      const stop = x.stop;
      if (stop === 'busy') return { cls: 'wait', text: 'A sync is running already. Try again in a minute.' };
      if (stop === 'paused' || stop === 'slow_down') return { cls: 'wait', text: 'Google asked the hub to slow down, so it waits a little. It carries on by itself.' };
      if (stop === 'not_set_up') return { cls: 'bad', text: 'Not set up: add the Google key to Supabase (README → Google Calendar and Hearth), then press Sync now.' };
      if (stop && stop !== 'time') return { cls: 'bad', text: (typeof x.error === 'string' && x.error) || 'The sync didn\'t finish.' };
      const done = [[x.inserted, 'added'], [x.updated, 'changed'], [x.deleted, 'taken off']].filter(([n]) => num(n) > 0).map(([n, w]) => `${num(n)} ${w}`);
      let text = done.length ? `Synced: ${done.join(', ')} in Google.` : 'Synced: nothing to change in Google.';
      if (num(x.read)) text += ` ${count(num(x.read), 'calendar', 'calendars')} read.`;
      if (num(x.failed)) text += ` ${count(num(x.failed), 'item', 'items')} couldn't be copied (see Problems).`;
      if (stop === 'time') text += ' The rest goes in the next run, within 5 minutes.';
      return { cls: num(x.failed) ? 'bad' : 'ok', text };
    }

    // Show to kids, on a Family calendar the hub only reads; from schema 10 also Sort by Hearth person there, and each
    // Hearth person's picker. On 10 both switches read back id, sort_by_guest and for_kids: a row without the change is
    // an error, never the success toast (the database refuses Show to kids on a sorted row, from a tab opened before).
    async function onChange(e) {
      if (e.target.name === 'gcopies') { await saveCopies(e.target); return; }
      const pick = e.target.closest('[data-hpick]');
      if (pick) { if (pick !== keyNow) await matchTag(pick); return; }
      const sort = e.target.closest('[data-gsort]');
      if (sort) { await setSort(sort); return; }
      const box2 = e.target.closest('[data-gkids]');
      if (!box2) return;
      const on = box2.checked;
      box2.disabled = true;
      try {
        const rows = await q(core.sb.from('calendars').update({ for_kids: on }).eq('id', box2.dataset.gkids).select(hearthOn() ? 'id,sort_by_guest,for_kids' : 'id'));
        if (!rows || !rows.length) throw new Error(GONE);
        if (hearthOn() && rows[0].for_kids !== on) throw new Error(NOT_SAVED);
        toast(on ? 'Kids now see its events on My day' : 'Kids no longer see its events on My day');
      } catch (err) {
        box2.checked = !on;
        toast(friendly(err), { error: true });
      }
      if (!ctx.stale()) await reload();
    }
    // Sort by Hearth person: on saves {sort_by_guest: true, for_kids: false}; off asks first, and keeps the matches.
    async function setSort(box2) {
      const on = box2.checked;
      if (!on && !window.confirm(SORT_OFF_ASK)) { box2.checked = true; return; }
      box2.disabled = true;
      try {
        const rows = await q(core.sb.from('calendars').update(on ? { sort_by_guest: true, for_kids: false } : { sort_by_guest: false })
          .eq('id', box2.dataset.gsort).select('id,sort_by_guest,for_kids'));
        if (!rows || !rows.length) throw new Error(GONE);
        if (rows[0].sort_by_guest !== on || (on && rows[0].for_kids !== false)) throw new Error(NOT_SAVED);
        toast(on ? SORT_ON : SORT_OFF);
      } catch (err) {
        box2.checked = !on;
        toast(friendly(err), { error: true });
      }
      if (!ctx.stale()) await reload();
    }
    // The Hearth people again, after a match or Forget (the rest of the card is as it was).
    async function reloadTags() {
      try { st.d.tags = (await q(core.sb.from('hearth_tags').select('id,calendar_id,tag,name,matched_to,person_id,last_seen').order('name'))) || []; }
      catch (err) { st.d.tags = null; }
      if (!ctx.stale()) draw();
    }
    // A Hearth person's picker: a pick with the mouse (or a phone's list) saves at once. A key that moves the choice (an
    // arrow, a letter) only shows it; Enter, or leaving the picker, saves it, so a keyboard user going down the list
    // doesn't save every option on the way. keyNow is the picker a key is changing, until that key's change has run.
    let keyNow = null;
    const pickMoved = (pick) => !pick.disabled && pick.isConnected && pick.value !== (pick.dataset.was || '');
    function onKey(e) {
      const pick = e.target.closest('[data-hpick]');
      if (!pick) return;
      if (e.key === 'Enter') { if (pickMoved(pick)) matchTag(pick); return; }
      keyNow = pick;
      setTimeout(() => { if (keyNow === pick) keyNow = null; }, 0);
    }
    function onLeave(e) {
      const pick = e.target.closest('[data-hpick]');
      if (pick && pickMoved(pick)) matchTag(pick);
    }
    // The card is drawn again after a match: back to that tag's picker, unless the focus has gone somewhere else.
    function focusPick(id) {
      const pick = box.querySelector(`[data-hpick="${id}"]`);
      if (pick && !ctx.stale() && (!document.activeElement || document.activeElement === document.body)) pick.focus();
    }
    const tagById = (id) => (Array.isArray(st.d.tags) ? st.d.tags.find((x) => x.id === id) : null);
    const labelOf = (t) => (tagsOf(st.d.tags, t.calendar_id).find((x) => x.id === t.id) || t).label || t.name;
    // A pick: set_hearth_tag(p_id, p_to, p_person). A refusal is the toast's error, in the function's words, and the
    // picker goes back.
    async function matchTag(pick) {
      if (pick.disabled) return;   // its save is under way (Enter, then leaving it)
      const t = tagById(pick.dataset.hpick);
      const v = pick.value;
      if (!t || !v) { pick.value = pick.dataset.was || ''; return; }
      const person = v.startsWith('person:') ? v.slice(7) : null;
      const to = person ? 'person' : v;
      pick.disabled = true;
      st.tagSeq += 1;
      try {
        if (person) await v2.call('set_hearth_tag', { p_id: t.id, p_to: 'person', p_person: person });
        else await v2.call('set_hearth_tag', { p_id: t.id, p_to: to });
        toast(`${labelOf(t)}: ${matchWords({ matched_to: to, person_id: person })}'${to === 'grown_ups' ? '' : 's'} from now on.`);
      } catch (err) {
        pick.value = pick.dataset.was || '';
        pick.disabled = false;
        if (document.activeElement === document.body) pick.focus();
        toast(hearthError(err), { error: true });
        return;
      }
      await reloadTags();
      focusPick(t.id);
    }
    // Forget: asks first, then set_hearth_tag(p_id, 'forget').
    async function forgetTag(btn) {
      const t = tagById(btn.dataset.hforget);
      if (!t) return;
      const label = labelOf(t);
      if (!window.confirm(forgetAsk(label))) return;
      btn.disabled = true;
      st.tagSeq += 1;
      try {
        await v2.call('set_hearth_tag', { p_id: t.id, p_to: 'forget' });
        toast(`${label}: forgotten.`);
      } catch (err) {
        btn.disabled = false;
        toast(hearthError(err), { error: true });
        return;
      }
      await reloadTags();
    }

    box.addEventListener('click', onClick, { signal: ctx.signal });
    box.addEventListener('change', onChange, { signal: ctx.signal });
    box.addEventListener('keydown', onKey, { signal: ctx.signal });
    box.addEventListener('focusout', onLeave, { signal: ctx.signal });
    return reload();
  }

  // ============================================
  // REGISTER
  // ============================================
  HomeHub.register({
    name: 'settings',
    schema: { min: 2, max: 99 },
    nav: { label: 'Settings', order: 70 },
    match: (parts) => (parts[0] === 'settings' ? {} : null),
    render: renderSettings,
  });
})();
