# Home Hub

A private family web app for running the house: today's plan for everyone, a shared calendar, tasks that come round again, projects with Gantt schedules, a directory of contractors and accounts, and the family list. Kids and helpers get their own **My day** page, with no sign-in.

- **Hub (family only):** https://hub.webshek.com/ (the old address, https://route3ralph.github.io/home-hub/, forwards there)
- **Share links (for contractors):** each project can have its own read-only link, made from the project's **Share** button.
- **My day links (for kids and helpers):** each person on the Family page has one. It shows their today and tomorrow.

## What's new in v2

v2 turns on by itself once the database is upgraded (see [Upgrading to v2](#upgrading-to-v2)). Until then the site shows the pages it always had.

| Page | What it's for |
|---|---|
| **Today** | Your day at a glance: your events in time order, then your tasks with a box to tick (and **Undo** for 6 seconds). Chips at the top show anyone else's day, or **Everyone**. Below: what's **Late**, a **Heads-up** for what's coming (tasks with a heads-up, contracts ending soon), **Nobody's on it** for parents, **Send their day** and (from migration 0017) **Send tomorrow** for kids and helpers, and one line per project with work today. Tap a row to open it on the Calendar or Tasks. A short checklist helps you set the hub up the first time. |
| **Calendar** | A week view (the default on phones) and a month grid. Filter by person; everything is coloured by who's in charge. Tap an event for its details, **Edit**, and for repeating ones **Change this day** or **Skip this day**. Project work shows as bars. **Print** puts one person's day or week (or the whole family's) on paper, in their language: the week as seven columns or one section per day. |
| **Tasks** | Late · Today · Coming up · No date · Done (last 2 weeks), for you, everyone or one person. A task can repeat **on set dates** ("the 1st of every month") or **a while after it's done** ("60 days after the last filter change"). Its menu has done on another day, skip, pause, edit and delete. **Repeating → Add from starter list** adds the usual jobs (furnace filter, smoke alarms, heartworm pills…) spread over the next 4 weeks and given to whoever Settings says looks after the house or the pets. |
| **Projects** | As before, plus an **owner** (who gets the project in their morning email), **Show in Home Hub calendar**, and a **Tasks** card for calls, orders and errands. **Put on the schedule** turns one of those into a Gantt task. |
| **Directory** | Replaces Contractors. Contractors, **accounts and utilities**, services and emergency numbers, with search and one tap to call, text, WhatsApp, email or open the website. Account numbers are for admins only, masked until **Show**. A contract or promo end date gets a reminder 30 days ahead. |
| **Family** | One list of everyone in the house: parents, adults, kids and helpers, each with a colour, language (English or Spanish), phone and email. Parents and adults can sign in; kids and helpers get a **My day link** (Copy, WhatsApp, Text, New link). |
| **Settings** | Time zone, the usual morning-email time, days off (school holidays: repeating events can skip them), who new pet and house tasks go to, whether the morning email is running, (v1.1) [Google Calendar and Hearth](#google-calendar-and-hearth), (migration 0020) the [Family board](#the-family-board-migration-0020)'s link, and (migration 0029) [Due tomorrow](#due-tomorrow-an-evening-email-of-the-homework-v13-migration-0029). |
| **Food** (v1.2) | This week's dinners and the family's one shopping list: see [Food](#food-dinners-and-the-shopping-list-v12). |
| **Homework** (v1.3) | Jordan's assignments in small steps, a focus timer on his My day, points and rewards, and a link for his tutor: see [Homework](#homework-plans-focus-sessions-and-points-v13). |

**Event or task?** The ＋ button asks first. *Piano, pickups, appointments → Event. Pills, filters, chores, calls → Task.* With v1.2 it also offers **Shopping**, for something to buy.

**My day.** A kid or helper opens their link (no password, nothing to install) and sees their today and tomorrow in their language. They can tick off their own tasks, with Undo, and flip **English | Español** on My day at the top of the page (it changes their language everywhere: My day, their morning email and their printed schedule; from migration 0014). "Add to Home Screen" keeps it one tap away. If the link ever gets passed around, **New link** on the Family page stops the old one at once.

**Family board.** One screen for the whole house, like a monitor on the kitchen wall: everyone's day, chores and the kids' routines to tick, with no sign-in. See [The family board](#the-family-board-migration-0020).

**Morning email.** Anyone with an email address can get their day before breakfast (or tomorrow's plan in the evening). Parents also get a block per kid or helper with Send buttons, what nobody is on, and the project lines. The first email asks the person to confirm their address; signing in to the hub confirms it too. Every email has a link to stop them.

**On a phone.** The bottom bar has Today · Calendar · ＋ · Tasks · More (with v1.2: Today · Calendar · ＋ · Tasks · Food · More; with v1.3, Homework is under More). Add the hub to your Home Screen (Settings explains how on iPhone and Android) and it opens like an app.

Every date and time is in the household's time zone, wherever your phone is.

## Using it

| To… | Do this |
|---|---|
| Sign in | Enter your email, then type the code from the email that arrives. Each device stays signed in. |
| Add an event or a task | **＋** (or **Add** on a computer), then **Event** or **Task**. Tap a name once to put them in charge, again on more names for who's with them. |
| Tick something off | The box on Today, Calendar or Tasks. **Undo** appears for 6 seconds. |
| Send a kid or helper their day | **Today → Send their day → WhatsApp** or **Text**: the message is ready to send from your phone. |
| Send tomorrow's plan in the evening | **Today → Send tomorrow → WhatsApp** or **Text**: tomorrow's times, who else is on it, the place and what to bring, in their language (from migration 0017). |
| Say what to bring | On the event, **More → Bring** ("Cleats"): every day it happens. For one day only, open that day and use **Change this day → Bring this day** (from migration 0017). It shows on the Calendar, Today, My day, the printed sheet, the texts and the email, never on the wall or Google. |
| Give someone their My day link | **Family →** their card **→ Copy**, **WhatsApp** or **Text**. |
| Start a project | **Projects → + New project**. Start blank or copy an existing project's tasks. |
| Add or change a schedule task | Open the project, click **+ Schedule task**, or click any task, then **Edit task**. |
| Record progress | Click a schedule task, then **Mark done** or **Mark in progress**. |
| Lock in a contractor's date | Edit the task and set **Confirmed start date**. Later tasks reflow automatically. |
| Move a task by dragging | On the Timeline, drag its bar to the new day (a finger works too). That sets its **Confirmed start date**; the tasks that wait on it move with it, and **Undo** puts it back. A tap still opens the task. |
| Link a contractor to a trade | Project → **Trades & contractors** |
| Send a contractor their dates | Project → **Share** → turn on, copy the link. On the shared page, tap a trade to get a link showing only that trade. |
| Add someone to the family | **Family → Add person** (admins only) |

Each schedule task has two kinds of notes. **Notes** appear on the shared link. **Private notes** are family-only and never shared, so they're the place for gate codes and similar details.

## Food: dinners and the shopping list (v1.2)

The **Food** page has this week's dinners at the top (and from schema 13 the family's recipes) and the family's one shopping list below: groceries, and household things too (batteries, detergent). It turns on by itself once the database is upgraded to v1.2 (see [Turning on Food](#turning-on-food)). The design, with every rule, is [`docs/v1.2-kitchen.md`](docs/v1.2-kitchen.md).

**The shopping list**
- **Add:** **Food →** type **→ Enter** (the box stays ready for the next one), or **＋ → Shopping** from any page. "2 milk", "2 lb ground beef" or "Milk: 2 gallons" put the amount in a small note. Something already on the list isn't added twice ("Already on the list"), and "Leche" joins "Milk".
- **Tap = bought.** The line is struck through, with **Undo**, then moves to **Just bought** (today's buys; tap one to put it back). **Buy again** (folded away) has what was bought in the last 60 days: one tap puts it back on the list, so the weekly milk is one tap.
- Lines are grouped by aisle, in store order, cold things last. The hub guesses the aisle; **Aisle?** or **⋯ → Edit** corrects it, and the item remembers.
- **⋯ → Forget** removes a line for good (a typo), so it isn't suggested again.
- **The lock** next to **Add** (or in **⋯ → Edit**). Locked: hidden from My day links; every grown-up who signs in still sees it. The list is seen by Taylor and anyone her link reaches: lock anything private. (So it isn't for a gift for someone who signs in.)
- **Taylor's list.** Her My day shows a **Lista de compras** button: the list in Spanish, in big rows, where she ticks things off (and can undo her own tick for 15 minutes) and adds what has run out. **Send Taylor the list** on the Food page sends her the link. A grown-up who signs in (a parent or an adult) and has a phone in the hub (Sam) gets a **Send Sam the list** row too (not a grown-up who can't sign in, such as a tutor): the message carries what's to buy now (never a locked line) and the Food page's link, where they sign in; it's there whatever the helper switch says, and never for the person signed in. At the foot of the Food page a parent chooses what she can do: Off · See and tick · See, tick and add. Kids see dinners on their My day, not the list.
- **Two phones, bad signal.** The list checks for changes every 10 seconds while it's open. With no signal, ticks and adds wait on the phone ("Not sent yet") and go when it's back. **Open Food before you go into the store, and don't reload it there:** the hub can't start without the database.

**Dinners**
- Tap a day: a name ("Tacos", with your usual dinners as suggestions), or one tap for Leftovers · Eating out · Takeout · Fend for yourself. Empty days are fine.
- **Who cooks** (optional; for Leftovers and Takeout, who's on dinner): they see the note and the recipe link on their My day and in their email, and get the email that day even with nothing else in it.
- **Keep the title private** (under More) locks a dinner: the wall, other people's My day and every email subject say "Private item". Grown-ups who sign in still see it.
- **Add a prep reminder…** on a saved dinner makes an ordinary task for the day before ("Prep: Tacos"). It doesn't move if the dinner moves. On a locked dinner it starts as a private task (Private is ticked under More), so the wall, My day and email subjects say "Private item".
- Dinner shows on **Today**, on everyone's **My day**, at the end of Today in the morning email, in the cook's **Send their day** text, and on the wall's **Family column** as "Dinner: Tacos (Sam)", all day, once [Google Calendar and Hearth](#google-calendar-and-hearth) has a Family calendar. A parent can turn the wall copy off at the foot of the Food page.

**Recipes** (from schema 13: migration 0013, the design's §19)
- The family's saved recipes, between the dinners and the list: a name, an optional link (a recipe web page, or a file in the family's Google Drive **Recipes** folder), what it's for (Dinner, Lunch, Breakfast, Snack, Other) and a note. Search by name or note, or tap a label.
- **+ Recipe** adds one; **Edit** changes it or deletes it (it asks first). Every grown-up who signs in can add and change them.
- **Use for dinner** picks a day this week (the first free one) and opens the dinner with the recipe in it; it asks before replacing a dinner already planned.
- **Recipes folder** opens the family's Drive folder for recipe files and photos. A parent sets it at the foot of the Food page; share the folder in Drive with the grown-ups. The hub stores links only, never the files.
- Recipes stay on the Food page: not on My day, in an email, on the wall, or for a project guest.
- To turn it on: merge, then the owner runs [`supabase/migrations/0013_recipes.sql`](supabase/migrations/0013_recipes.sql) after 0012 (no Edge Function or `cron.sql` change).

**Hearth's Meals and Groceries.** Use Home Hub's, not Hearth's Meals or Groceries: anything added there won't reach Taylor, the email or the hub. Home Hub can't read or fill them, and using both puts every dinner on the wall twice.

### Turning on Food

The order matters (the design's §15):
1. `tests/run.sh` ends with `0 failed`; merge. The site stays on schema 3, with no Food tab and nothing new.
2. Nothing to deploy: hub-jobs and `supabase/cron.sql` don't change.
3. The owner runs [`supabase/migrations/0004_meals_and_shopping.sql`](supabase/migrations/0004_meals_and_shopping.sql) in the Supabase SQL editor. Food appears at the next load. If it says "already installed" or "isn't installed", nothing was changed.

To hide Food again, turn off both switches at the foot of the Food page first, then follow the design's §15.

## Homework: plans, focus sessions and points (v1.3)

The **Homework** page helps Jordan with big homework: a two-week project broken into small steps he can start, a timer for working in short blocks, and points he trades for rewards the parents list. Pat Lee, his tutor, plans with him through a link of Pat's own. It turns on by itself once the database is upgraded to v1.3 (see [Turning on Homework](#turning-on-homework)). On a phone it is under **More**; on a computer it is a tab after Food. The design, with every rule, is [`docs/v1.3-homework.md`](docs/v1.3-homework.md).

It is help with starting, timing and planning that suits any kid. Nothing in the hub gives anyone a medical or learning label, and nothing asks for one.

**What Jordan sees (on his My day)**
- A **Homework** card under his greeting: tonight's steps and minutes, his points, the next step with its own **Start** (one tap from My day to a running timer), and the **next-reward bar**: "6 points to A new book", or "You can get 15 minutes of extra game time now!". The bar is on every homework screen.
- **Open ›** shows **Now** (the next step, what "done" looks like, his own start cue, and one big **Start**: 10, 15, 20 or 25 minutes, 10 offered first, alone, with Pat or with a parent), **Tonight**, **From earlier** (folded; **Re-plan** puts his steps on the next homework days with room), and **Due soon**, with two bars: the work left and the homework time left before it's due.
- **+ Homework:** he writes down tonight's homework himself (what, class, due date, about how many minutes). **Quick** makes a small one tonight's step in one tap; anything due 4 or more days out he plans with Pat.
- **The timer** is a ring that shrinks. It counts from the hub's clock, so it's right whenever he looks, even after the phone was locked. Under it his points count up while he works ("★ 118 +12 so far", a point a minute, never more than the hub will pay). **I'm stuck** opens his own if-stuck plan and three ways on: **Make it smaller** (a tiny first piece; the timer moves to it), **Ask Pat** (a short question Pat answers on the link) and **Next step**. **The second the ring runs out he is paid**: his balance counts up to the new total, a "+30" pops up, and a short sound plays if sound is on. Then **Step done** and **More to do** (they earn the same), with an optional "what I got done".
- A step's box ticks it (with **Undo** for 15 minutes); **Not today** moves a plain step to the next homework day with room. He can rename, move and add plain steps. **Milestones** are checkpoints he sets with Pat: their days stay put until they change them together. Ticking one pays half its points at once ("+20 now · +20 more when Pat checks it").
- **Points** (★): his balance, the rewards (**Get it now** on an instant one, which is his on the spot; **Ask** on the others, and a parent says yes), and **Suggest a reward** (a parent prices it).
- His screen says who sees what: "Pat and the grown-ups in your family see your plan and your notes. The grown-ups see your points."

**What Pat sees (the tutor link)**
- A link with no sign-in that shows only Jordan's homework, in a fixed order, so a check-in takes under 15 minutes: **To check** (milestones he ticked: **Looks done**, with a word about the work, or **Not yet**, saying what's missing), **To talk about** (a milestone his steps can't reach any more), **Questions** (**Answer**), plans to look at, his assignments (Pat can add assignments and lessons, plan them with him from a starter plan, and **Give Jordan this plan**), his homework time for two weeks with his other commitments shown only as "Busy", and his finished blocks of the last 14 days.
- With the [AI planner](#the-ai-planner-v13-optional) on, and **Can ask the AI** on for the link: **Send to Claude** on an assignment, for a draft Pat checks with Jordan.
- Never: points, rewards, family names, the family's events, phone numbers, or whether he is working right now. (With the [coach view](#the-coach-view-v13-migration-0007) on, Pat also sees his points, rewards, focus sessions, his own calendar and his daily tasks, and still nothing of anyone else.)
- **Open it on your own phone or computer**, not Jordan's or a shared one. It ends after 180 days (the family can **Extend** it); if it is ever passed around, **New link** on the Homework page stops the old one at once.

**What the parents do (the Homework page)**
- **Turn on homework for Jordan**, then set his **homework time**: an ordinary repeating event in his name ("Homework", Mon–Thu 4:30–5:15), which shows on his My day, the Calendar page, the morning email and the wall like any event. Change it, skip a day or make a one-day change on the Calendar page (**Change** opens it there); tick **Private** on it if the wall shouldn't name it. Steps are placed only into homework time, less his other timed events that day (piano, tutoring with Pat), up to 8 weeks ahead.
- **+ Assignment** or **+ Lesson:** title, class, due date (a lesson's "do by" day), and the teacher's text, pasted. To use a photo of the sheet, copy its text with the phone's Live Text and paste it: photos aren't sent anywhere.
- **Print** (beside + Assignment): his open assignments and lessons by due date on paper (due in the next 3 days, week, 2 weeks (the default) or 3 weeks, always with any late, or everything open), each with its class and due day and, once a plan is given, its steps as boxes with the day each is planned for; in English or Spanish, with the teacher's text if you tick it. The Calendar's **Print** does the same for a person's or the family's day or week.
- Plan it with Jordan: **Start from a starter plan** (Essay or project, Test, Reading, Practice, Short), rename each step to the real work ("Find 2 sources and save their links"), set one to four milestones, then **Give Jordan this plan**. Until then he sees "Being planned". **Place again** puts the steps not done on homework days again (after a due date moves, or a week went sideways).
- **To approve:** his asks for rewards, with his balance and where this week's points came from beside each, **Yes** or **Not now** (also on **Today**). An instant reward he got shows on **Today** ("Jordan cashed in: 15 minutes of extra game time · 15 · 4:52pm") and in **Recent**, with nothing to decide. **To check:** milestones he ticked. **Questions and notes:** his open questions, and every answer and note Pat or a parent wrote to him in the last 7 days, with who wrote it.
- **Points and rewards:** **Give points** (with a note he sees, for what the rules can't see) and **Void** (a correction with a reason he sees, never a penalty); the rewards, in three sizes to start, each **Instant** or not (an instant one he gets on the spot, at most 2 a day).
- **Switches:** homework on or off, points on or off and their values (with the instant rewards a day and the focus length offered first), the tutor's link (**Copy**, **WhatsApp**, **Text**, **New link**, **Off**, **Extend 180 days**, **Can ask the AI**), the [AI planner](#the-ai-planner-v13-optional), and **Erase Jordan's homework** (type ERASE; the homework-time events stay on the calendar, and Erase also deletes his AI run records).
- Sam sees all of it, read-only. Taylor's link shows none of it.

**Seeing the weeks (timelines)** — for assignments that run two weeks or more, with milestones. Nothing to turn on: it comes with the pages ([§21](docs/v1.3-homework.md#21-timelines-no-migration)).
- **The parents and Pat:** **Next 3 weeks** (on the Homework page a parent can make it Next 3 days, Next week or Next 2 weeks; this device remembers the choice, and on Next week **Bars | Days** switches to one column a day, today first, three across on a phone with a swipe for the rest, [§41](docs/v1.3-homework.md#41-bars-or-days-pages-only)), each open assignment due in those days (or with work planned in them) as a bar from its first step to its due date, the others counted under it ("4 more due after Sat Nov 7"), the done part filled, milestones as diamonds, the due date a flag, today a line (on the Homework page between Assignments and lessons and This week; at the top of Assignments on Pat's link). Each name opens its assignment, where a **chart** above the plan shows every step on its day, grouped by milestone, with the days without homework time shaded; on a phone it opens on what's next and scrolls sideways. On Pat's link every bar starts today and shows only the next milestone, since his list carries step counts, not their days ([§21.4](docs/v1.3-homework.md#214-what-isnt-drawn-and-why)); the chart on an assignment's screen has every step.
- **Jordan:** a simple **path** instead, under Tonight on his homework screen, for each plan due 4 or more days out or with a milestone: a dot a day to the due date, flags on his milestones, today highlighted, and one line on top: "Next flag: Outline · Thu (3 days)". Tapping its name opens his plan, with the path at the top. It never says "late".

**Points**

| What | Points |
|---|---|
| A focus block on a step or an assignment | 1 for every minute the hub saw, paid the second the block ends, whatever he answers then (a 20-minute block is 20) |
| Starting the day's first block on time: from 30 minutes before to 10 minutes after his homework time starts (when piano runs into it, after piano ends, plus 15 minutes) | +10, paid once 5 minutes of it are done |
| A milestone | +40: +20 when he ticks it, +20 when Pat or a parent checks it |
| At most | 60 a day from blocks and on-time starts; 160 a week from milestones |

Nothing is ever taken away: **Not yet** on a milestone keeps the 20 his tick paid, and taking a check back removes only what the check paid, never below zero. There are no streaks to break, and nothing earns for grades, for making steps, or for a block on something that isn't homework (his own projects keep the timer, without points). About 340 to 380 points in two weeks; a homework day earns 30 to 50. Start with rewards in three sizes, for example "15 minutes of extra game time · 15" (instant), "Pick the movie · 200" and "A trip to the water park · 500". **Instant rewards** are his on the spot (the points go at once, from his free points, at most 2 a day; you see each one on Today); the others he asks for and a parent says **Yes** or **Not now**. Each value is yours to change on the switches card. Tell Jordan at the start that you'll look at the points with him after a term; a change agreed then isn't a penalty.

**Where he works, and his reminder**
- **On his phone:** face up beside him, with a **Focus scheduled for his homework time**, so other apps stay quiet while the ring runs. iPhone: **Settings → Focus → + → Custom**, name it "Homework" → **Add Schedule** → the same days and times as his homework time. Android: **Settings → Do Not Disturb** (or **Modes**) → **Schedules** → the same days and times.
- **On a family computer:** My day in its own small window beside his work. It can show a notification when a block ends (it asks once).
- **Not on a school-managed laptop:** its web filter may log the addresses he opens, and his My day address carries his link.
- **A web page can't ring at 4:30**, or while the phone is locked. Set a **repeating alarm on his phone, "Homework: open My day"**, at his usual time. Optionally, on an iPhone: **Shortcuts → Automation → + → Alarm** → "Homework" → **Is Stopped** → **Run Immediately** → **Open URLs** → his My day link with `#homework` at the end, so stopping the alarm opens his homework. Try it on his phone.
- Add My day to his Home Screen. During a block the screen stays on where the phone allows it; where it doesn't, the timer is right when he looks. The silent switch may mute the chime at the end; the end always shows on the screen.

### Turning on Homework

The order matters (the design's §16.1). The owner's part is about 25 minutes, plus 5 if Food isn't on yet:
1. `tests/run.sh` ends with `0 failed`; merge. The site stays on schema 3 or 4: no Homework tab, no new request, My day as before.
2. Nothing to deploy: hub-jobs and `supabase/cron.sql` don't change.
3. **Only if Food (v1.2) isn't on yet, about 5 minutes:** run [`supabase/migrations/0004_meals_and_shopping.sql`](supabase/migrations/0004_meals_and_shopping.sql) first ([Turning on Food](#turning-on-food)).
4. **About 5 minutes:** run [`supabase/migrations/0005_homework.sql`](supabase/migrations/0005_homework.sql) in the Supabase SQL editor. "isn't installed" means 0004 is missing; "already installed" means it's done; either way nothing was changed. Reload the hub: **More → Homework**.
5. **About 10 minutes, on a computer:** Homework → **Turn on homework for Jordan** → his homework time (days, from, to) → **Add** (a second time for Sunday if it differs) → three rewards (about 15 and instant, 200 and 500 points) → **+ Tutor link**: "Pat Lee, tutor" and Pat's language → **Make the link** → **WhatsApp** or **Text**.
6. **About 10 minutes, with Jordan:** add his real next assignment and paste the teacher's text → a starter plan → change a step → **Give Jordan this plan**. On his phone: My day shows the card; he types his start cue and if-stuck line; he taps **Start** on the card, watches his points count up, lets the ring run out and sees them arrive, taps **Step done**; he sees the next-reward bar and how **Get it now** works; he adds tonight's homework himself with **+ Homework** and **Quick**. Set the Homework Focus on his phone (2 minutes) and the repeating alarm.
7. **Tell Pat** (one message): the link shows only Jordan's homework; open it on your own phone or computer; plan at the next session; keep the link private.

To turn it off: **Homework for Jordan** off on the switches card hides his card and stops Pat's link at once, and deletes nothing. If the hub can't be reached, paste this in the Supabase SQL editor; it stops every homework function and link without deleting anything:

```sql
update public.homework_kids set active = false;
update public.household set homework_ai = false;
update public.tutor_links set active = false;
```

To hide the page altogether, follow the design's §16.3.

### The school's calendar links (v1.3, migration 0006)

Home Hub can read Jordan's assignments, and his class schedule and games, from the school's Blackbaud site, so his assignments appear on his My day as **New from school** and his classes and games are busy time when steps are placed. A parent's own login is enough.

**Turning it on** (`hub-jobs` and `supabase/cron.sql` change, so the order matters):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 3: the school parts show only on schema 6.
2. **Claude deploys `hub-jobs`** from main with JWT verification off, as before. There is **no new secret**: the links live in the database. Until step 3 its `school` action answers 503 `no_schema`, which is harmless.
3. **About 5 minutes:** run [`supabase/migrations/0006_homework_school.sql`](supabase/migrations/0006_homework_school.sql) in the Supabase SQL editor. "isn't installed" means 0005 is missing; "already installed" means it's done; either way nothing was changed.
4. **About 2 minutes:** run [`supabase/cron.sql`](supabase/cron.sql) again. It adds the `hub-school` job (every hour at 23 minutes past) and is safe to run again.
5. **About 5 minutes, on a computer, the links:** sign in to the school's Blackbaud site **as yourself** → under **Jordan's Calendars**, open **Calendar** → the feed button → **WebCal Feed for External Calendar** → under **Individual Filter Feeds**, right-click **Assignments** → **Copy Link Address** (not **Entire Calendar**). In Home Hub: **Homework → Switches → School links → Assignments** → paste → **Save**. Do the same for **Schedule** and **Games/Practices** if you like (busy time only). Then **Check now**, and answer the first-import check: the card shows the next five items, or, when nothing is due yet (a weekend or a holiday), the five latest ones, marked "was due" (with fewer than five to come, the latest past ones fill it; from [migration 0008](#the-first-import-check-when-nothing-is-due-yet-v13-migration-0008); Blackbaud still lists past assignments, so you can compare those too); tap **Looks right** if their dates are the due dates Blackbaud shows (or **Use the first date**, or **One day off**). Nothing from the Assignments link reaches Jordan or Pat until you do.

**Treat each link like a password.** Anyone with it can read his calendar, and Blackbaud offers no way to cancel one. Home Hub keeps it where no page, no tutor link and no My day can read it back; it shows only the school's address and the link's last 4 characters ("…a1b2"), and never writes it to a log. To stop using one, **Remove** it on the switches card. Don't paste it anywhere else.

**Day to day:** the hub reads each link every hour; Blackbaud itself can take up to an hour to show a change. On Jordan's My day, **New from school** lists what's coming up: **Quick** (one tap: a small one becomes tonight's step), **Plan with Pat** (it goes on Pat's link) or **Hide**. Once an assignment is on his homework, the school's later changes (a new title, a new due date, the description) reach it, except anything you, Jordan or Pat changed by hand; a due date never moves by itself on an assignment with a plan (the page says "Due date moved", and you place it again). One taken off the school site stays, marked. The switches card says when each link was last read, how many items it had, and what went wrong, in words: "Blackbaud answered with a sign-in page" (the link was replaced at the school: copy it again), "came back empty: new school year?", "not checked for over 3 hours: run supabase/cron.sql again". If Assignments shows nothing, the school may need to switch on calendar feeds for families (the email to send is in the design's §11.2 C).

### The AI planner (v1.3, optional)

With it on, Pat or a parent can tap **Send to Claude** on an assignment and get a draft plan, usually in under a minute, from Anthropic's Claude. It drafts plans and nothing else: it never does the work for Jordan, and Jordan's own link can't ask it. The draft is labelled **"Draft · Suggested by AI (Claude). Check it with Jordan."** and becomes the plan only when a person saves it: **Use this plan** puts its steps in the editor (each marked AI until someone changes it), then **Save** or **Give Jordan this plan**; its optional question for him is copied too. **Ask again** sends a revision ("Smaller steps", "Fewer steps", "Nothing on Wednesday", "Start later", "More time for writing", a note, his answers to its questions): every step a person typed or changed comes back as the person left it. **Undo** puts the draft before back; **Dismiss** clears it. Every failure says why in a line and leaves **Start from a starter plan** where it always is. His My day says "Plan by Pat, with AI help" (or "Plan by your parents, with AI help") on a plan made from a draft.

**What is sent, and what never is.** One assignment at a time, only when someone taps the button: its title, class, kind and dates, the teacher's text, Jordan's free minutes per day (minutes only, never what fills the rest of his day), how long his steps take against the plan, his first focus length, and for a revision the plan as it stands, the request and his short answers. Before it leaves the database, every name Home Hub knows (the family's, the tutor link's) and every **Word never to send** becomes `[name]`, and email addresses, phone numbers, links and ids become `[email]`, `[phone]`, `[link]` and `[id]`. **What Claude will see**, above **Send to Claude**, shows exactly that text, open whenever it has changed since the last send; if it changes after it is shown (the school's update, an edit on another phone), **Send to Claude** shows it again and sends nothing until the next tap. Never sent: a name, the school's name (once it is a word never to send), Jordan's My day link or Pat's link, points, rewards, events, notes, or any other assignment. Anthropic doesn't train on it; it may keep it up to 30 days, or up to 2 years if its safety checks flag it. The hub keeps a record of each run (who asked, when, how it ended, its tokens and an estimated cost), never the text sent; the draft stays with the assignment until it is dismissed or 30 days pass.

**What it costs.** About 6 cents a plan, about $3–4 a month. The hub stops at 12 runs a day (10 from each tutor link), 8 for one assignment and 150 a month, and the spend limit you set at Anthropic (step 2) stops it at $15 a month whatever happens.

**Setting it up** (about 15 minutes, on a computer, once this release is live; the design's §6.12):
1. **Anthropic.** platform.claude.com: sign in as a parent → **Settings → Billing → Buy credits** ($10 lasts about three months), unless the family's plan includes API credits. Turn on auto-reload, or set a reminder for three months.
2. **Settings → Workspaces → Create workspace** "Home Hub" → open it → **Spend limits**: **$15 a month**, with an alert at $5.
3. In that workspace, create an API key named "homework" and copy it.
4. **Supabase:** **Edge Functions → Secrets** → name `ANTHROPIC_API_KEY`, paste, **Save** (no redeploy needed). Close the Console page. The key goes nowhere else: not in a chat, an email, the database or this repository.
5. **Home Hub:** **Homework → Switches → AI planner → Words never to send**: the school's name and its short form, and Jordan's teachers' names (2 to 40 characters each, up to 20).
6. **Test the AI planner.** It sends a made-up assignment (nothing about the family) and should answer "Working · claude-opus-5-5 · 18 s · about 3 cents". It works while the AI planner is still off.
7. Read the line under **AI planner**, then turn it on. It can't be turned on before steps 5 and 6. Each tutor link has its own **Can ask the AI** (on when the link is made).

**What the switches card says.** "AI planner: not set up (README → Homework)": the secret isn't there (step 4). "Anthropic refused the key. Make a new key and replace ANTHROPIC_API_KEY.": do that (steps 3 and 4). "This month's limit at Anthropic is reached": wait for next month, or raise the limit (step 2). "Anthropic says the account is out of credit": buy credits (step 1). It also shows this month's runs and their estimated cost, and today's count.

**To stop it:** the **AI planner** switch (every request stops at once; the starter plans keep working); or delete the key in Anthropic's Console (it stops at once); or remove the secret. **Erase Jordan's homework** deletes his run records; Anthropic's copy goes on its own schedule (above).

### The coach view (v1.3, migration 0007)

Pat is Jordan's tutor and also his coach for starting, timing and planning. With the **coach view** on for Pat's link, the link also shows, read-only, in a **Coach** section under the homework:
- his **points**: the balance, this week's and last week's by kind (focus, on time, milestones, given, voided, trades) and the last 30 days, without who gave or took them;
- his **rewards** (cost, instant or not) and his asks and cash-ins asked or decided in the last 30 days;
- his **focus sessions** of the last 30 days: the day, the assignment, the minutes he chose and the minutes the hub saw, how it ended, his note;
- **his own calendar**, the next 14 days and the last 7: what he is in charge of, or is the only one on with nobody in charge (an event he is only along on is the family's); private ones as "Private item";
- **his daily tasks**, today and the last 7 days, done or not, and before them the ones still late; private items and health tasks as "Private item".

Only his own days: a chore or a weekly event handed to him from Sam shows his days from the hand-over on, never Sam's from before (the hub notes who was in charge from 0007 on, so nothing from before it shows).

Never the rest of the family: no one else's events, tasks or names, no dinners, shopping list or contacts, and nothing live. Pat can also leave you a note ("suggest lowering the on-time bonus"), which shows under Pat's link on the Homework page with **Done**; that is all Pat can change. Jordan's screen then says what Pat sees too.

**Turning it on** (nothing to deploy: no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the coach parts show only on schema 7.
2. **About 2 minutes:** run [`supabase/migrations/0007_homework_coach.sql`](supabase/migrations/0007_homework_coach.sql) in the Supabase SQL editor. "isn't installed" means 0006 is missing; "already installed" means it's done; either way nothing was changed. Every link's coach view starts **off**.
3. **About 1 minute:** Homework → **Switches** → **Tutor links** → Pat Lee, tutor → tick **Coach view** (off by default; turn it on for the tutor). Tell Pat (the Coach section shows the next time the link is opened) and Jordan.

To stop it for one link, untick **Coach view**: it stops at once, and Pat's link is as before. **Off** and **New link** stop the whole link, as always. If the hub can't be reached: `update public.tutor_links set coach = false;` in the SQL editor.

### The coach's rewards (v1.3, migration 0012)

With the coach view on, a second switch on Pat's link, **Can manage rewards** (off by default), lets Pat run Jordan's rewards as you can, from **Run his rewards** in the Coach section:
- **Yes** or **Not now** (with an optional word) on his asks;
- his rewards: add one, change one, price his suggestion, take one off his list or put it back, delete his suggestion nobody priced;
- **Give points** with a note he sees: at most 200 points a week through tutor links (your own Give doesn't count);
- **Void** an earned or given line, with a reason he sees.

Each change shows as Pat's ("Pat Lee, tutor (tutor link)"), on the Homework page and on his screen, and only ever Jordan's: never another kid's rewards or points.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the switch shows only on schema 12.
2. **About 2 minutes:** run [`supabase/migrations/0012_coach_rewards.sql`](supabase/migrations/0012_coach_rewards.sql) in the Supabase SQL editor, after 0011. "isn't installed" means 0011 is missing; "already installed" means it's done; either way nothing was changed. Every link's switch starts **off**.
3. **About 1 minute:** Homework → **Switches** → **Tutor links** → Pat Lee, tutor → **Coach view** on (if it isn't) → tick **Can manage rewards**. Tell Pat (Run his rewards shows the next time the link is opened).

To stop it, untick **Can manage rewards**: it stops at once. If the hub can't be reached: `update public.tutor_links set rewards = false;` in the SQL editor.

### Watch: movies and shows to see (v2, migration 0022)

A page of its own, **Watch**, for the movies and shows the family wants to see: on Netflix, another streaming service, in the cinema or at a theatre. Every grown-up who signs in adds, changes and deletes them: a title, movie or show, where, which one ("Disney+", "AMC"), the last day it's showing, a link (the trailer or the tickets) and a note. A cinema or theatre one turns red in its last week. **Watched ✓** folds it into **Seen**; **Plan it** opens the Calendar with "Movie night: …" at 7pm, so it reaches everyone's day and the wall once you save it. Once the list has anything on it, the kids add their own from their My day (**Movies and shows**), and the page says who added each one.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the page shows only on schema 22.
2. **About 2 minutes:** run [`supabase/migrations/0022_watch_list.sql`](supabase/migrations/0022_watch_list.sql) in the Supabase SQL editor, after 0021. "isn't installed" means 0021 is missing; "already installed" means it's done; either way nothing was changed.

### Selections: a project's colors, hardware and fixtures (v1.4, migration 0024)

On a project's page, under the schedule, **Selections** lists the finishes by room: a paint color, the cabinet knobs, a faucet, with the product, color or finish, price and how many, a product link and a photo link, and where each stands (Proposed, Approved, Ordered, Installed, Not this one). You, the family and the project's guest (the designer) add and change them; **Approve** and **Not this one** are yours (the parents'), and if anyone else changes an approved one it goes back to Proposed. The heading adds up what's approved. Photos and samples go in the project's Documents folder; paste the file's Drive link as the photo link.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the card shows only on schema 24.
2. **About 2 minutes:** run [`supabase/migrations/0024_project_selections.sql`](supabase/migrations/0024_project_selections.sql) in the Supabase SQL editor, after 0023. "isn't installed" means 0023 is missing; "already installed" means it's done; either way nothing was changed.

### Due tomorrow: an evening email of the homework (v1.3, migration 0029)

Every evening at the time you pick (5:30pm, say), the hub emails the people you tick each kid's homework: what's **due tomorrow** (ticked off when done), what's **not marked done yet** from today or before (and anything marked Missing), and what's **coming up** in the 3 days after, so Friday's email shows Monday. On an evening with nothing due it still goes, saying so. Everyone gets the same email, the kid too, in their own language. It is only as right as the due dates on the Homework page.

**Turning it on** (about 10 minutes; no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge, and deploy `hub-jobs` (verify_jwt false). Nothing changes until step 2: the card shows only on schema 29.
2. **About 2 minutes:** run [`supabase/migrations/0029_due_tomorrow.sql`](supabase/migrations/0029_due_tomorrow.sql) in the Supabase SQL editor, after 0028. "isn't installed" means 0028 is missing; "already installed" means it's done; either way nothing was changed.
3. **Settings → Due tomorrow:** tick **Send it every evening at**, pick the time, tick who gets it, **Save**. **Preview tonight's** shows this evening's email. Each person needs a confirmed email address first (the morning email's confirmation does it).

### What to do, Test and Check the portal (v1.3, migration 0032)

A school item's title can hide what it asks ("Study for …" when the teacher wants a marked-up printout). Each assignment now shows **What to do:** the teacher's own words, cut short (the part after "What to turn in:" when there is one), and a **Test** tag on an exam or quiz. On **Homework → Switches → Check the portal** you tick the classes whose assignments often leave things out; each of their assignments then says "Check the portal for details". All three show on the Homework page, his My day and the Due tomorrow email; the phone reminder marks a test.

**Turning it on** (about 10 minutes; no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge, and deploy `hub-jobs` (verify_jwt false). Nothing changes until step 2: the pages show them only on schema 32.
2. **About 2 minutes:** run [`supabase/migrations/0032_school_clarity.sql`](supabase/migrations/0032_school_clarity.sql) in the Supabase SQL editor, after 0031. "isn't installed" means 0031 is missing; "already installed" means it's done; either way nothing was changed.
3. **Homework → Switches → Check the portal → Choose classes**, tick, **Save**.

### Take points on the tutor link (v1.3, migration 0033)

A tutor whose link runs his rewards can take points off too: **Take points** after Give points on the link, how many (1 to 200) and why. The same rules as yours: never below zero, never points held for a reward he asked for (the form says how many are free), and he sees "−10 Taken away · reason". At most 200 a week taken through tutor links. To undo one, give the points back.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2.
2. **About 2 minutes:** run [`supabase/migrations/0033_tutor_take.sql`](supabase/migrations/0033_tutor_take.sql) in the Supabase SQL editor, after 0032. "isn't installed" means 0032 is missing; "already installed" means it's done; either way nothing was changed.

### Paste grades (v1.3, migration 0039)

The school's feed has no grades, but its portal has a grade report. On a computer: your kid's Assignments on the school's site → **Reports → View Assignment Grades** → pick the marking period → Ctrl+A, Ctrl+C. Then **Homework → Switches → Grades from school → Paste grades**, paste, and **Read the grades**: it shows what it will mark Graded, what is older than 14 days (left alone) and what isn't on the hub. **Mark** them and the points follow (a grade below 75 takes 5, 90 or more gives a 10-point bonus). Grade bonuses now have a weekly limit too, **Most the grade bonuses give a week** (50), with the other points values.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge.
2. **About 2 minutes:** run [`supabase/migrations/0039_paste_grades.sql`](supabase/migrations/0039_paste_grades.sql) in the Supabase SQL editor, after 0038.

### Study before tests (v1.3, migration 0038)

Under **Homework → Switches → Study before tests**, pick how many days before each test the studying starts (Off, or 2 to 5 days). From then on, every test on your kid's list that has no plan of its own gets five short study steps on the days before it (list what the test covers, make a study list, practice the first half, practice the second half, quiz yourself), on their My day within the hour, each as long as their first focus length. A "Take the test" step already there stays as the last step. A plan someone wrote is never changed, and if you delete the study steps they don't come back.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge (the site goes live; the setting shows only once 0038 is in).
2. **About 2 minutes:** run [`supabase/migrations/0038_test_prep.sql`](supabase/migrations/0038_test_prep.sql) in the Supabase SQL editor, after 0037. "isn't installed" means 0037 is missing; "already installed" means it's done; either way nothing was changed.
3. Set **Study before tests** on the Homework page.

### The school's missing-assignment emails (v1.3, migration 0037)

Forward the school portal's "missing assignment" emails to the hub's inbox address (an Outlook or Gmail rule does it for you), and the hub marks that assignment **Missing** on your kid's homework within a minute, so the points come off by themselves. It reads the title, class and due date from the email; if the assignment isn't on the hub yet, it adds it. You get a reply saying what it did. When he makes the work up, tap **Clear mark** and the points come back.

**Turning it on** (about 15 minutes; no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge, and deploy `hub-jobs` (verify_jwt false).
2. **About 2 minutes:** run [`supabase/migrations/0037_school_missing_email.sql`](supabase/migrations/0037_school_missing_email.sql) in the Supabase SQL editor, after 0036.
3. **About 5 minutes:** in Outlook on the web, Settings → Mail → Rules → Add new rule: from the portal's address, subject includes "missing assignment", forward to the hub's inbox address.

### Points from the school's marks (v1.3, migration 0036)

When you or the coach mark an assignment **Missing** or **Graded** on the Homework page, your kid's points follow at once: Missing takes 10, a grade below 75 takes 5, a grade of 90 or more gives a 10-point bonus, at most 50 taken a week. Clearing the mark (a makeup) or a better grade gives the points back. He sees each line ("−10 School mark · Missing: Lab report"). Change the numbers under **Homework → Switches → Points**; 0 turns one off. Blackbaud's feed has no grades or missing status, so the marks are still set by hand.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2.
2. **About 2 minutes:** run [`supabase/migrations/0036_school_mark_points.sql`](supabase/migrations/0036_school_mark_points.sql) in the Supabase SQL editor, after 0035. "isn't installed" means 0035 is missing; "already installed" means it's done; either way nothing was changed.

### The Sunday summary (v1.3, migration 0035)

Every Sunday from 5pm, an email to the tutor with the week's numbers for the kid: tasks due, done, on time, reminders, starts, starts with no reminder, minutes to start and to finish, points, this week next to last week, in the link's language. There's no link in it, so a mistyped address can't open his page, and nothing else of the family. Set it on the Homework page, under the tutor's link (its coach view on): **Sunday summary to**, his address, **Save**, then **Preview**. Blank turns it off.

**Turning it on** (about 10 minutes; no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge, and deploy `hub-jobs` (verify_jwt false). Nothing changes until step 2.
2. **About 2 minutes:** run [`supabase/migrations/0035_tutor_summary.sql`](supabase/migrations/0035_tutor_summary.sql) in the Supabase SQL editor, after 0034. "isn't installed" means 0034 is missing; "already installed" means it's done; either way nothing was changed.
3. **Homework → the tutor's link → Sunday summary to**: his address, **Save**, **Preview**.

### Nudge, Start and the week's numbers (v1.3, migration 0034)

For the tutor's goal: starting and finishing tasks on time without being reminded again and again.
- **Nudge** (Today page, parents): on each open or late task of a kid. Each tap is one time-stamped reminder; the button counts them ("Nudged 2×"); the toast's Undo takes it back. He never sees it.
- **Start** (his My day): he taps it when he begins a task, then ticks it when it's done. A start nobody nudged first pays 5 points (3 a day at most; change it under Homework → Switches → Points).
- **Starting and finishing** (Homework page, and the tutor link with the coach view on): this week and last, tasks due, done, on time, reminders, starts, starts with no reminder, minutes from the task's time to Start and from Start to done, points. Give each chore a time for "to Start" to count it.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2.
2. **About 2 minutes:** run [`supabase/migrations/0034_task_starts.sql`](supabase/migrations/0034_task_starts.sql) in the Supabase SQL editor, after 0033. "isn't installed" means 0033 is missing; "already installed" means it's done; either way nothing was changed.

### Phone reminders (v1.3, migration 0031)

A notification on the kid's iPhone every day at the time you pick (4:00pm, say): his homework due tomorrow and how many aren't marked done yet. A tap opens his My day. It works from his My day added to the Home Screen (iOS 16.4 or later), with no app. A web page can't add to the phone's Reminders app, so this is the way to get it on his phone.

**Turning it on** (about 15 minutes; no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 3: the card shows only on schema 31.
2. **About 5 minutes:** on any computer with Node, run `npx web-push generate-vapid-keys`. In Supabase → Edge Functions → Secrets add `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY` and `VAPID_SUBJECT` (`mailto:` and your address), then deploy `hub-jobs` (verify_jwt false).
3. **About 2 minutes:** run [`supabase/migrations/0031_phone_reminders.sql`](supabase/migrations/0031_phone_reminders.sql) in the Supabase SQL editor, after 0030. "isn't installed" means 0030 is missing; "already installed" means it's done; either way nothing was changed.
4. **Settings → Phone reminders:** tick **Send them every day at**, pick the time, **Save**.
5. **On his phone, about 3 minutes:** open his My day link in Safari → Share → **Add to Home Screen**. Open My day from the Home Screen → Homework → **Turn on reminders** → **Allow**. Then **Send a test** on Settings.

### Adding school items automatically (v1.3, migration 0030)

Once the Assignments link's dates are checked, **Add automatically** on its row (Homework → Switches → School links) puts the school's new items on his homework by themselves, within the hour, with their due dates: anything due in the next 30 days. One you hid before (the same title and class, like the weekly practice you enter by hand with a count) or already added yourself is hidden instead. A link dated by the day each was given can't do it (use **Paste due dates**). **Stop adding automatically** turns it off; what it added stays.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the button shows only on schema 30.
2. **About 2 minutes:** run [`supabase/migrations/0030_school_auto_add.sql`](supabase/migrations/0030_school_auto_add.sql) in the Supabase SQL editor, after 0029. "isn't installed" means 0029 is missing; "already installed" means it's done; either way nothing was changed.
3. **Homework → Switches → School links → Assignments → Add automatically.**

### Take points (v1.3, migration 0028)

On the Homework page, **Take points** sits beside **Give points**: how many (1 to 200) and why. He sees it on his My day ("−10 Taken away · Phone at the dinner table"). It never takes him below zero, and never touches points held for a reward he asked for: the dialog says how many are free to take. You and the coach can take points; the coach at most 200 a week. To undo one, give the points back.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the button shows only on schema 28.
2. **About 2 minutes:** run [`supabase/migrations/0028_take_points.sql`](supabase/migrations/0028_take_points.sql) in the Supabase SQL editor, after 0027. "isn't installed" means 0027 is missing; "already installed" means it's done; either way nothing was changed.


### Missed steps (v1.3, migration 0042)

The morning after an assignment or test is due, if it isn't marked done, each of its steps he still hasn't ticked costs points: **3 a step, 15 at most** for one assignment. Change both with the other points values on the Homework page (**Each step not ticked by its due date** and **Most one assignment loses**; 0 turns it off). He sees "−6 Not ticked · Not ticked by the due date: Rock Test (2 steps)". It never takes him below his free points, runs once per assignment on the hourly school read, and never charges anything due before 0042 was applied. To undo one, give the points back.

To turn it on: the site first, then paste `supabase/migrations/0042_missed_steps.sql` into the SQL editor. No Edge Function or `cron.sql` change (`docs/v1.3-homework.md` §42).
### Tasks on the calendar only when you ask (v2, migration 0027)

A task shows on the Calendar page only when its **Show on the calendar** box is ticked (on the task's form, under Repeats). New tasks start unticked, and so does every task you had. A task that isn't on the Calendar still shows everywhere else: Today, the person's My day, the morning and Sunday emails, the Tomorrow message and the family board. A project's own bars still follow its **Show in Home Hub calendar** switch.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the box shows only on schema 27.
2. **About 2 minutes:** run [`supabase/migrations/0027_task_calendar.sql`](supabase/migrations/0027_task_calendar.sql) in the Supabase SQL editor, after 0026. "isn't installed" means 0026 is missing; "already installed" means it's done; either way nothing was changed.

### Counts: "5 of 7 done" (v1.3, migration 0026)

For homework that is a number of things (7 ALEKS topics, 20 IXL questions), an assignment's page (Homework → the assignment) has **Count…**: type how many. The page then shows "0 of 7 done" with **−1** and **+1**, **Change count…** and **Take count off**, and the Homework list shows "5 of 7" on the row. On his My day, under Due soon, he sees "5 of 7 done" with a big **+1** (and **−1** for a slip). When the count is reached the assignment is done; −1 from there opens it again. You and the coach set it; a count pays no points, and nobody else sees it.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the counts show only on schema 26.
2. **About 2 minutes:** run [`supabase/migrations/0026_homework_counts.sql`](supabase/migrations/0026_homework_counts.sql) in the Supabase SQL editor, after 0025. "isn't installed" means 0025 is missing; "already installed" means it's done; either way nothing was changed.

### Missing and Graded: what the school says (v1.3, migration 0023)

On an assignment's page (Homework → the assignment), **Missing** and **Graded…** mark it as the school's portal shows it; **Graded…** asks for the grade ("92", "B+"), or leave it empty for just "Graded". The Homework list then shows "Missing" or "Graded: B+" on its row; **Clear mark** takes it off. You and the coach mark them; nobody else sees them (not his My day or the tutor link). The hub doesn't read the portal: the school's feed has no grades.

**Turning it on** (no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 2: the buttons show only on schema 23.
2. **About 2 minutes:** run [`supabase/migrations/0023_school_marks.sql`](supabase/migrations/0023_school_marks.sql) in the Supabase SQL editor, after 0022. "isn't installed" means 0022 is missing; "already installed" means it's done; either way nothing was changed.

### The coach: a grown-up who runs the kids' homework (v1.3, migration 0021)

A box on an adult's card, **Can manage the kids' homework, rewards and routine** (Family → Edit; off by default), lets Sam, once he can sign in, do on the Homework page what you do for the kids: assignments and lessons, plans and the AI planner, To check, Answer, To approve, rewards, **Give points** (at most 200 a week to a kid from Sam; yours have no limit) and **Void**, New from school, and the routine (its points stay yours). Everything he does shows as his.

It never gives him the switches (homework on or off, points and what they're worth, homework time, tutor links, school links, the AI's switch and Test, Erase) or anything outside the Homework page: not Family, not Settings, not anyone's link.

**Turning it on** (the site and `hub-jobs` first, no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. Nothing changes until step 3: the box shows only on schema 21.
2. **About 5 minutes:** deploy `hub-jobs` from main with verify_jwt false (so the coach can use the AI planner).
3. **About 2 minutes:** run [`supabase/migrations/0021_coach.sql`](supabase/migrations/0021_coach.sql) in the Supabase SQL editor, after 0020. "isn't installed" means 0020 is missing; "already installed" means it's done; either way nothing was changed.
4. **About 1 minute:** Family → Sam's card → **Edit** → tick **Can sign in** (if it isn't) and **Can manage the kids' homework, rewards and routine** → **Save**. His card says **Manages homework**.

To stop it, untick the box: it stops at once. If the hub can't be reached: `update public.people set coach = false;` in the SQL editor.

### The first-import check when nothing is due yet (v1.3, migration 0008)

The school links' first-import check (**Check the dates**) used to show only assignments still to come. A link added over a weekend or a holiday may hold only past ones (the hub keeps those due in the last 14 days), so the card had nothing to ask, and nothing from the link could reach Jordan or Pat until the school posted something new. From 0008 the card shows the next five, or, when nothing is due yet, the five latest, each marked "was due …" (with fewer than five to come, the latest past ones fill it), and says so; answer it as before. When it is still empty it says why: not read yet, read with nothing in it, or everything on it already past; and, for a link that is paused or whose last read needs **Replace**, to do that first. A link removed and added again shows as not read until its first read.

**Turning it on** (nothing to deploy: no Edge Function and no `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge. The page works as before on schema 7, and says why an empty check is empty.
2. **About 1 minute:** run [`supabase/migrations/0008_school_check.sql`](supabase/migrations/0008_school_check.sql) in the Supabase SQL editor. "isn't installed" means 0007 is missing; "already installed" means it's done; either way nothing was changed.

There is nothing to switch off: the answer only adds the past ones, and the page reads both. The design's §16.7 has the undo, if ever wanted.

### Paste due dates (v1.3, the site only)

When the school's feed dates each assignment by the day it was given, **Paste due dates** on the parents' New from school saves typing each due date: on a computer, open Jordan's Assignments on Blackbaud with **Display assignments by: Due date** and **Month**, press Ctrl+A then Ctrl+C, paste, and tap **Read the dates**. The hub matches each waiting assignment by its title and class, ticks the ones it found (not those the school shows done), and **Add N to homework** adds them with those due dates. One already on Jordan's homework under other words (your own weekly entry, the same class and due date) is ticked to **Hide** instead, so the button reads "Add 3, hide 1". The page is read in the browser and never sent or kept; only the due dates added are saved. Details: [docs/v1.3-homework.md §23.5](docs/v1.3-homework.md#235-paste-due-dates-pages-only).

**Turning it on:** merge. Nothing to run.

### The routine (v1.3, migration 0019)

A kid's day as a checklist on his My day, the way a poster on the wall has it: sections (Morning, Home time, After school, Before bed) of items he ticks top to bottom, the same every day; it starts again each day. Items can carry a tag ("30 min early"), sit in a group ("Pack up"), or show only on school days. Finishing a whole section can pay a few points, once a section a day. Details: [docs/v1.3-homework.md §24](docs/v1.3-homework.md#24-the-routine-migration-0019).

**Turning it on** (after the merge):
1. **About 2 minutes:** run [`supabase/migrations/0019_routine.sql`](supabase/migrations/0019_routine.sql) in the Supabase SQL editor. "isn't installed" means 0018 is missing; "already installed" means it's done.
2. **About 10 minutes:** Homework → Switches → Routine → **Write the routine**: each section's title and its items, one a line, then the points for each finished section.

### Keeping what the school gave (v1.3, migration 0018)

On a link dated by the day each assignment was given, an assignment nobody added in its first 10 days used to drop off New from school and be deleted 4 days later, and homework added from one stopped following the school after 14 days. From 0018 New from school keeps what was given in the last 30 days, and homework added from one keeps following the school while it's open: a changed description reaches it, and one taken off the school site shows as "no longer on the school site". When it runs, anything that had already left New from school is put on its hidden list instead of coming back. Details: [docs/v1.3-homework.md §23.6](docs/v1.3-homework.md#236-keeping-what-the-school-gave-migration-0018).

**Turning it on** (about 5 minutes, after the merge; the two steps work in either order):
1. **About 2 minutes:** run [`supabase/migrations/0018_school_given_keep.sql`](supabase/migrations/0018_school_given_keep.sql) in the Supabase SQL editor. "isn't installed" means 0017 is missing; "already installed" means it's done.
2. **About 3 minutes:** deploy `hub-jobs` from main (verify_jwt off), then **Check now** on the school links.

### Change dates keeps due dates (v1.3, migration 0016)

**Change dates** says homework already added keeps its due dates. Before 0016 that held only for **The day it was assigned**: switching between **Looks right** and **Use the first date** (or a day earlier or later) moved the due dates of homework added from those items. From 0016 it moves only the items' dates; the school's own later changes to a date still reach its homework.

**Turning it on** (nothing to merge first, nothing to deploy: no page, Edge Function or `cron.sql` change): **about 2 minutes:** run [`supabase/migrations/0016_school_redate_keeps.sql`](supabase/migrations/0016_school_redate_keeps.sql) in the Supabase SQL editor. "aren't installed" means 0015 is missing; "already installed" means it's done.

### The school's assigned dates (v1.3, migration 0015)

Some schools' Assignments feed puts each assignment on the day it was **assigned**, not the day it's due (Blackbaud's Assignment Center shows the due date; its calendar feed may not). Read as due dates, those items dropped off New from school the day after they were given. From 0015 the dates check has a third answer, **The day it was assigned**, and a checked link has **Change dates** to answer it again. Then New from school shows what was assigned in the last 10 days (30 from migration 0018), marked "assigned …", and **Add to homework** (or, on Jordan's My day, **Plan with Pat** or **Quick**) asks for the due date. The school never moves a due date a person gave.

1. **Merge** (the site first: nothing changes until step 2).
2. **About 2 minutes:** run [`supabase/migrations/0015_school_assigned_dates.sql`](supabase/migrations/0015_school_assigned_dates.sql) in the Supabase SQL editor. "isn't installed" means 0014 is missing; "already installed" means it's done.
3. **About 2 minutes:** Homework → Switches → School links → Assignments → **Change dates** → **The day it was assigned**, then add each new item with its due date from the Assignment Center.

### The school items' keys (v1.3, migration 0009)

Blackbaud makes its calendar feeds again every hour or two, and each time it gives every assignment and class a new ID. The hub used to tell items apart by that ID, so after each change it took every assignment for a new one: the first-import check showed each one twice, and once the link was checked every assignment would have come back in Jordan's New from school, an assignment already made from it marked "no longer on the school site", and his classes counted twice as busy time. From 0009 the hub tells an assignment by its class, its title and its first day (a class or a game by its title and start), whatever the ID, and the copies it already has become one each. A due date the school moves still keeps its assignment; a title the school rewords comes as a new item (the old one goes after two reads).

**Turning it on** (nothing to merge first, nothing to deploy: no page, Edge Function or `cron.sql` change):
1. `tests/run.sh` ends with `0 failed`; merge.
2. **About 1 minute:** run [`supabase/migrations/0009_school_keys.sql`](supabase/migrations/0009_school_keys.sql) in the Supabase SQL editor, after 0008, at any time (if the hourly read is running just then, it waits a moment for it). "isn't installed" means 0008 is missing; "already installed" means it's done; either way nothing was changed. On the next load each assignment shows once.

There is nothing to switch off. The design's §16.9 has the undo, if ever wanted.

### What goes where

- **Never in an email, a text or on the wall:** the teacher's text, steps, questions, notes, points, rewards or asks. Only the homework-time event shows there, as any event does.
- **Jordan's My day** never shows the teacher's text, and never a parent's name or email: notes are "Pat:" or "Your parents:".
- **Pat's link** never shows points, rewards, asks, family names, event titles (only "Busy"), or anything live, unless you turn on its coach view: then it also shows, read-only, his points, rewards and asks, his focus sessions, his own calendar's titles and his daily tasks (health tasks as "Private item"), and still never anyone else's, nor anything live.
- **Anthropic (Claude)**, only while the AI planner is on and only when someone taps **Send to Claude**: what **What Claude will see** shows, nothing else (see [the AI planner](#the-ai-planner-v13-optional)).
- **Everyone who signs in** reads the Homework page; only the parents change it.
- **The school links** are never shown again once saved, not even to the parents: only "…a1b2". An assignment's description from the school is its teacher's text: for the grown-ups and Pat, never on Jordan's screen.
- **How long things are kept:** the teacher's text until 30 days after the due date; done and dropped assignments, focus blocks, questions and notes 180 days; points until **Erase**.

## Birthdays (migration 0040)

A page of its own, **Birthdays**, for the family's birthdays and anyone else you buy presents for: a name, the day, the year of birth if you know it (for "turns 12"), and who it is when they're on the family list. A parent (an admin) adds, changes and deletes them; everyone else who signs in sees the list, the next one first.

- **On the day:** "🎂 Sam turns 12" on the Calendar page (all day, under every person filter) and at the top of Today in the morning email, for everyone but Sam. Today says "🎂 Happy birthday!" to the person themselves.
- **A week before:** a parent's Today page and morning email show "🎁 Gift for Sam" every day until someone taps **Mark bought**. Tapping **Bought ✓** takes it back. The reminder never reaches the person whose birthday it is, which is why "Who is it" matters for the family.
- **Not shown** on My day, the wall, the family board, Google Calendar, a tutor link or a guest's page. A 29 February birthday is on the 28th in other years.
- **Remind me to buy a gift** (migration 0041): ticked for every birthday. Untick it for anyone you don't buy for, such as cousins or friends: their 🎂 still shows on the day, with no gift reminder.

To turn it on: the site first, then paste `supabase/migrations/0040_birthdays.sql` and then `0041_birthday_gift_switch.sql` into the SQL editor. No Edge Function or `cron.sql` change (`docs/v2-design.md` §46, §47).

## The family board (migration 0020)

One screen for the whole house, made for a monitor on the wall (an old computer or a mini PC with Chrome, or a tablet), with no sign-in. It shows today: the date and the time, today's meals, a **Family** column (anything with four or more of the family, or nobody, and tasks nobody is in charge of, as on the Hearth wall), and a column for each person on the family list with their events and tasks, and their late tasks. A kid with a routine has it at the top of his column, the same as on his My day.

- **Ticking.** Tap a chore's box to tick it off (it's logged as done by "Family board"), with **Undo** for 15 minutes. Tick a kid's routine items the same way; a finished section pays its bonus once a day, as on his My day.
- **What it shows.** What the wall may show, nothing more: private items and health tasks read "Private item", and there are no notes, phone numbers, Bring, homework, points or shopping list.
- **Staying current.** It reads the board again every minute and at midnight, and goes dark from 9pm to 6am. If it can't reach Home Hub it keeps the board and says when it's from. **Español / English** at the bottom is kept on that screen.

**Setting it up (about 15 minutes).** On **Settings → Family board** (parents only), press **Make the board link**, then **Copy link**. On the screen's computer, open the link in Chrome and press **F11** for full screen. To have it come back by itself after a restart, start Chrome with the link in kiosk mode (`chrome --kiosk "<the link>"`) from the computer's start-up programs, and set the computer never to sleep. **New link** makes a new one (the old link stops at once: open the new one on the screen) and **Turn off** stops the board. The design is [`docs/v2-design.md`](docs/v2-design.md) §25.

## The Sunday sheets: the week, printed (migration 0025)

On Sunday afternoon the hub emails the coming week, Monday to Sunday, ready to print, one sheet to a page (print it landscape).

- **The family's week.** Seven columns for the fridge, with each person's colour down the side of their items and a key at the foot. It shows what the Hearth wall shows: private items and health tasks read "Private item", and there are no notes or phone numbers.
- **A person's week.** What their My day shows, day by day. The helper's has her rides and chores (with the place, who's along and what to bring) and the shopping list. A kid's has his events, each day's homework steps with boxes to tick, the homework due that week, and his routine as a grid to tick each day.
- **Languages.** Each sheet is in the language you pick for it (English or Español), whatever the email is in.
- **Who gets it.** The people you tick, once they've confirmed their email address (the morning email's confirmation does it).

**Setting it up (about 5 minutes).** On **Settings → Sunday sheets** (parents only), tick **Send them on Sundays at** and pick the time, tick the sheets and each one's language, tick who it goes to, and **Save**. **Open this week to print** (or next week's) opens the sheets in a new window to print now, with what's ticked, saved or not. The design is [`docs/v2-design.md`](docs/v2-design.md) §31.

## Project guests: a designer's own login (v1.4, migration 0011)

A **project guest** is someone outside the family, such as an interior designer, who manages one of your projects in the hub. They sign in with an emailed code, like the family, but see only the projects you give them: the schedule, the trades and the contractors on it (names, phones and emails; never account numbers). They never see the calendar, tasks, the family, homework, school, food, settings, emails or the rest of the Directory. They get no email from the hub besides their sign-in code, and their messages to contractors go from their own phone or email.

- **Give access (a parent, about 1 minute):** open the project → **Guest access** → type their name and email → **Give access**. Tell them to go to the hub's address and sign in with that email.
- **What they can do:** change the schedule (tasks, dates, phases, trades), the project's name, status, description and documents folder; add contractors to the project under **Contractors** and link them to trades; copy the share link while you have sharing on. They can't change the owner, **Show in Home Hub calendar**, sharing, or any other project, and can't delete a project. Their schedule changes reach the family calendar and the morning email like anyone's.
- **When the job ends:** the project → **Guest access** → **Remove**, or Settings → **Project guests** → **Remove guest** (every project at once). It works on their next tap. Their Supabase login stays (it sees nothing); to delete it too: Supabase → Authentication → Users → their address → Delete user.
- **Documents:** each project's **Settings** has a **Documents folder** (for a parent or the project's guest): paste the Google Drive folder's address (it must start with `https://drive.google.com/`). A **Documents** button then opens it for the family and the guest. It never shows on the public share link. Share the folder itself in Google Drive (Editor, and keep it Restricted rather than "anyone with the link"); the hub only links to it.

### Turning on project guests

1. **Merge the site first.** On the current database (schema 10) nothing changes.
2. **About 1 minute:** run [`supabase/migrations/0011_project_guests.sql`](supabase/migrations/0011_project_guests.sql) in the Supabase SQL editor, after 0010. "isn't installed" means 0010 is missing; "already installed" means it's done; either way nothing was changed. On the next load the parents see **Guest access** on each project.

## Messaging contractors

A **Message** button appears on a project's Team cards and in a schedule task's details (and on the Contractors page before v2). It drafts a note with that contractor's upcoming dates and, if sharing is on, a link to their part of the live schedule. Edit the draft, then choose how to send it:

- **Text** or **WhatsApp** opens the app on your phone with the message ready to send.
- **Share** opens your device's share menu with the same message, for WhatsApp Business or any other app. It appears wherever the browser has a share menu (phones, and some desktop browsers such as Safari on a Mac), beside every WhatsApp button that sends a ready message.
- **Open in my email** does the same with your email app.
- **Send email now** sends it from the hub through Resend, with your address set for replies. (Not for a project guest: theirs go from their own email.)

The first three come from your own phone number or email address, so replies come straight back to you, and they need no setup. The Directory's cards have one-tap Call, Text and WhatsApp as well.

## How the data is protected

- Everything lives in a Supabase database. Every table has row-level security, so only the family members who can sign in can read or change anything. Signed-out visitors and other accounts see nothing.
- Account numbers in the Directory are for admins (parents who sign in) only, and the page asks for them only when an admin is looking.
- A **My day** link shows only that person's own items for today and tomorrow, never notes or anyone else's details (from migration 0017, an event's **Bring** shows under it). Items marked **Private** show as "Private item", without their Bring.
- The email that asks someone to confirm their address carries its own confirmation code, never their My day link, so an email that goes to a mistyped address gives nothing away.
- The share page can read one project by its secret link. It returns only the schedule plus each contractor's name and company. It never returns phone numbers, emails or private notes. Turning sharing off, or clicking **Get a new link**, stops the old link immediately.
- **Google Calendar (v1.1)** copies to the kitchen wall only what everyone in the house may see, and only after an admin has looked at it: see [Privacy](#privacy) under Google Calendar and Hearth.
- **The shopping list (v1.2)** is seen by every grown-up who signs in, and by the helper's My day link (and so anyone her link reaches) while a parent allows it. A locked line never reaches a My day link. What is typed there is shown as plain text, only on the Food page and her own screen, never in an email, a text or on the wall. A dinner's note and recipe link go only to the person cooking it.
- **Homework (v1.3)** is read by every grown-up who signs in; only the parents change it. Jordan's My day shows his own homework and points, never the teacher's text or anyone's email. The tutor's link shows only Jordan's homework: never points, rewards, family names, the family's events or anything live; it ends after 180 days, and **New link** or **Off** stops it at once. Nothing about homework goes into an email, a text or onto the wall, except the homework-time event, as any event.
- **The family board (migration 0020)** shows what the wall may show: private items and health tasks read "Private item", and there are no notes, phone numbers, Bring, homework, points or shopping list. Anyone with its link can see the board and tick chores and routines on it, so keep the link on the board's screen; **New link** or **Turn off** on Settings stops it at once.
- **Project guests (v1.4)** see only the projects a parent gives them, and on those only the schedule, trades and the contractors' names, companies, phones, emails and websites; never account numbers, directory notes or addresses. Every other table answers them nothing. A parent removes them at once from the project or from Settings.
- This repository is public, but it contains only code. `config.js` holds a *publishable* key, which is designed to be public. Never put a `service_role` or secret key in this repo.

The rules are in [`supabase/schema.sql`](supabase/schema.sql) and [`supabase/migrations/`](supabase/migrations/).

## One-time setup

1. **Create a Supabase project.** Then run [`supabase/schema.sql`](supabase/schema.sql) in its SQL editor, followed by each file in [`supabase/migrations/`](supabase/migrations/) in order (for v2).
2. **Add yourself as the first admin.** In the SQL editor:
   `insert into members (email, name, role) values ('you@example.com', 'Your Name', 'admin');`
   (On a v2 database, run this before the migration, or add yourself on the Family page afterwards: the migration makes a person for every member it finds.)
3. **Connect the site.** Put the project URL and publishable key in [`config.js`](config.js).
4. **Set the sign-in redirect.** In Supabase, open **Authentication → URL Configuration**:
   - Set **Site URL** to the site's address, here `https://hub.webshek.com/`.
   - Add the same address followed by `**` (`https://hub.webshek.com/**`) under **Redirect URLs**.
5. **Recommended: block strangers from creating logins.** Go to **Authentication → Hooks → Before User Created → Postgres function** and choose `hook_family_only_signup`. (From migration 0011 it also lets in a project guest a parent has added.)
6. **Set up email.** This step is required: see [Email through Resend](#email-through-resend) below.
7. **Publish.** In GitHub, open **Settings → Pages** and deploy from branch `main`, folder `/ (root)`.
   - **Your own address (optional).** At your domain's DNS host, add a CNAME record from a subdomain (here `hub`) to `<your GitHub user>.github.io`. Then in **Settings → Pages**, enter it under **Custom domain**, and tick **Enforce HTTPS** once GitHub offers it. Afterwards change the **Site URL** and **Redirect URLs** (step 4) and the `SITE_URL` secret to the new address. The `github.io` address keeps working and forwards to it.
8. **For the morning email (v2):** steps 4–7 of [Upgrading to v2](#upgrading-to-v2).

The kitchen renovation's starting schedule is in [`supabase/kitchen-renovation.json`](supabase/kitchen-renovation.json).

## Upgrading to v2

The order matters, and it's written out in [`CLAUDE.md`](CLAUDE.md) under **Deploy order** (and in [`docs/v2-design.md`](docs/v2-design.md) §7). In short:

0. Move the Supabase project into the paid organization, and check its URL and project ref haven't changed.
1. Run [`supabase/preflight.sql`](supabase/preflight.sql) in the SQL editor. It only reads. Go on only if every row says ok.
2. Publish the new site. It keeps showing the v1 pages until the next step, because it asks the database for its version first.
3. Apply [`supabase/migrations/0002_home_hub_v2.sql`](supabase/migrations/0002_home_hub_v2.sql). The site switches to v2 the next time each phone loads it. **Never apply a migration before the site that understands it is live.**
4. Deploy [`supabase/functions/hub-jobs`](supabase/functions/hub-jobs) with JWT verification turned off (`supabase functions deploy hub-jobs --no-verify-jwt`; it checks who is asking itself). In **Edge Functions → Secrets**, add:
   - `HUB_CRON_SECRET`: at least 32 random characters, for example from `openssl rand -hex 32`. Without it every run is refused.
   - `SITE_URL`: the site's address, such as `https://hub.webshek.com/`, for the My day and confirmation links in the emails.
   - `HEALTHCHECK_URL` (optional): a ping address, such as one from healthchecks.io, called after every good run, so you hear about it if the email stops.
   - `RESEND_API_KEY`, `EMAIL_FROM` and `EMAIL_FROM_NAME` are the same as for `send-email`.
   - `GOOGLE_SA_JSON` (optional, for [Google Calendar and Hearth](#google-calendar-and-hearth)): the whole service-account key file (step B there). Without it the calendar job stops at once and the morning email is unchanged.
   - `ANTHROPIC_API_KEY` (optional, for v1.3's [AI planner](#the-ai-planner-v13-optional)): the key from the family's Anthropic workspace (step 4 there). Without it the `homework_ai` action answers `not_set_up` and everything else works.
   - `RESEND_WEBHOOK_SECRET`, `INBOX_ADDRESS` and `INBOX_ALSO_FROM` (optional, for the calendar inbox: email the hub and it goes on the calendar; `docs/v2-design.md` §28.3). Without them the webhook answers `not_set_up` or ignores the mail.
   - `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY` and `VAPID_SUBJECT` (optional, for [phone reminders](#phone-reminders-v13-migration-0031)): the hub's key pair from `npx web-push generate-vapid-keys` and a `mailto:` contact. Without them no reminder goes and the rest works.
5. Create two Vault secrets by hand (`hub_cron_secret`, with the same value as `HUB_CRON_SECRET`, and `hub_jobs_url`), then run [`supabase/cron.sql`](supabase/cron.sql). Its header shows the exact commands. It refuses to run with a missing or placeholder secret and is safe to run again. Run it again after a release that changes it: v1.1 adds the `hub-calendar` job, and v1.3's school feed (migration 0006) the `hub-school` job.
6. Smoke checks: a POST to hub-jobs without the header answers 401; **Settings → Preview my morning email** shows an email; **Settings → Morning email** shows the last run; the next morning `notification_log` has `sent` rows.
7. Ops hardening: set the Auth email rate limit to about 6 an hour, keep the signup hook on, and turn Resend's click and open tracking off (so links in emails aren't rewritten).

Until hub-jobs is deployed, Settings says the morning email is **Not set up yet**; everything else works.

## Google Calendar and Hearth

Hearth, the kitchen wall display, shows Google calendars only, one column per calendar. Home Hub copies its items, one way, into one Google calendar per column ("Hub – Alex", "Hub – Jordan", …, "Hub – Family", and "Hub – Pets" and "Hub – House" if wanted), within 5 minutes of a change. It also reads the events people type into Google (on a phone, or into the family account's own calendar) and shows them in the hub. Home Hub stays the source of truth: a change made in Google to one of the hub's events is put back, and the parents are told. The design, with every rule, is [`docs/v1.1-google-calendar.md`](docs/v1.1-google-calendar.md).

**What goes where.**
- An event or task goes on the calendar of the person in charge. Everyone along gets a copy that says who's in charge ("Piano (Taylor)"). An event with 4 or more family members goes once on Family instead.
- (Migration 0043) To show an event once on the wall, pick **One calendar only** under **An event with several people goes on** (Settings → Google Calendar & Hearth → Calendars): it then goes on the person in charge's calendar alone, naming who's along ("Piano (with Jordan)"); with nobody in charge, or someone in charge with no Hub calendar, on the first person along who has one. The extra copies leave Google within 5 minutes. To turn it on: the site first, then paste `supabase/migrations/0043_calendar_owner_copy.sql` into the SQL editor; no Edge Function or `cron.sql` change (`docs/v1.1-google-calendar.md` §12).
- A task nobody is in charge of goes on Pets, House or Family, by its category. An event nobody is on goes on Family.
- Done tasks and skipped days are taken off Google. Late tasks become one line on today ("2 late: Heartworm pill, Nail trim").
- Private items and health tasks show as "Private item", with no place and no details.
- Someone without a Hub calendar gets nothing on Google: Settings lists them under **Not on Google**.
- Hub items reach Google up to 60 days ahead. Events read from Google show in the hub from yesterday to 60 days ahead.
- Events read from Google show on the Calendar and Today pages (with a "Google" tag and no box to tick) and in grown-ups' morning emails. A kid's or helper's My day, texts and email get the events of a calendar that is theirs (their Hub calendar, or a calendar to read given to them under **Whose**), and of Pets or House if they look after those. A kid also gets Hub – Family's and those of a Family calendar marked **Show to kids**; a helper never gets a Family calendar's. The wall's own calendar can instead be sorted by Hearth person (below). The hub never changes them: change them in Google Calendar.

### Turning it on

The order matters (the design's §8.3):
1. `tests/run.sh` ends with `0 failed`; merge. The site stays on schema 2, and Settings' Google card says **Waiting for the database update**.
2. Deploy `hub-jobs` (`index.ts`, `handler.ts`, `render.ts`, `util.ts`, `google.ts`, `calendar.ts`) with JWT verification off. Until the migration is applied it answers the calendar job with 503 `no_schema`, and the morning email is unchanged.
3. The owner runs [`supabase/migrations/0003_google_calendar.sql`](supabase/migrations/0003_google_calendar.sql) in the Supabase SQL editor, then [`supabase/cron.sql`](supabase/cron.sql) again (it adds the `hub-calendar` job).
4. The owner sets up the calendars and Hearth (steps D to G below).

### Setting it up (about 2 to 2½ hours, over three sittings)

Before you start, turn on 2-step verification for the family Gmail (it holds the calendars and signs the wall in) and for the parent's own Google account used in step A.

**Sitting 1: the key (about 25 minutes)**

A. **Google Cloud and the key.** Signed in as a parent's own personal Gmail (not a work or school account), at console.cloud.google.com:
   1. Make a new project "Home Hub", with Location **No organization**. Accept the terms if asked.
   2. **APIs & Services → Library → Google Calendar API → Enable.**
   3. **IAM & Admin → Service Accounts → Create service account**: name it `home-hub-sync` and give it no roles.
   4. Open it → **Keys → Add key → Create new key → JSON**. The file downloads. If Google says "Service account key creation is disabled", stop here and tell Claude: the hub then signs in another way.
   5. Check that **Keys** lists exactly one key.
   6. **IAM → Grant access**: the other parent's Google account, role **Owner**, so the project doesn't depend on one person. They accept the invitation email; then check that **IAM** lists them as Owner (until they accept, the project still depends on one person).

B. **The secret.** Supabase → **Edge Functions → Secrets**: add `GOOGLE_SA_JSON`. Its value is the whole JSON file: open it in a text editor, select all, copy, paste. Then delete the file and empty the trash. Never email it, put it in a chat or commit it.

**Between sittings: when the new site and hub-jobs are live**

C. **Database and schedule.** In the Supabase SQL editor, run `supabase/migrations/0003_google_calendar.sql`, then `supabase/cron.sql` again.

**Sitting 2: the calendars (about an hour)**

D. **One pass per calendar.** Open the hub's **Settings → Google Calendar & Hearth** next to Google Calendar (signed in as the family Gmail, on a computer). Do Taylor's first, then Alex, Morgan, Sam, Jordan and Family. For each row:
   1. In Settings, press **Copy** next to the name it suggests ("Hub – Taylor").
   2. In Google Calendar: **Other calendars → + → Create new calendar** → paste the name → **Create calendar**.
   3. Open that calendar's **Settings and sharing**:
      - **Share with specific people → Add people**: paste the hub's address (Settings has a **Copy** button for it) and choose **Make changes and see event details** (not "Make changes and manage sharing", and not "Make changes (see private events as free/busy)") → **Send**.
      - **Event notifications** and **All-day event notifications**: remove every notification, or every phone signed in to the family account rings for every hub item.
      - **Integrate calendar → Calendar ID**: copy it.
   4. In Settings, **Set** on that row → paste → **Save**. The hub tests the calendar, shows its name in Google, then lists everything it will copy there: yesterday to 60 days ahead (later days follow as they come). Press **Make private** on anything that shouldn't be on the wall (health, trips and away days, anything with a code or money), then **Start copying**. Make private changes the item itself: kids and helpers then see only "Private item" for it, even for their own, on every day it repeats. To keep a project's jobs off the wall, untick **Show in Home Hub calendar** on the project.
   If, after sharing it with **Make changes and see event details** (step 3), Taylor's Test still says "Home Hub can't change this calendar", "Shared correctly, but Google won't let Home Hub add an event to it", "Google refused…" or "Google answered differently than expected", stop and tell Claude. (A Test that names "Make changes (see private events as free/busy)" only means that option was chosen: share it again with **Make changes and see event details**.)

E. **The family account's main calendar.** Events typed on a phone usually land here. In Google Calendar, the family Gmail's own calendar → **Settings and sharing → Share with specific people**: the hub's address, **See event details**. Then in Settings → **Calendars to read → Family account's main calendar → Set** → the family Gmail address → **Save**.

Optional: **Pets and House**, only if pet or house tasks are often left with nobody in charge: make "Hub – Pets" and "Hub – House" the same way as step D.

Settings shows "Copying N items to Google…" for about 30 minutes after the first calendars are set.

**Sitting 3: Hearth (about 45 minutes, once Copying has reached 0)**

F. **Hearth.** In the Hearth Companion app, signed in as a parent whose profile will stay (if that profile is ever deleted, every calendar it connected leaves the wall):
   1. **Calendars**: note what is connected now, and from which profile. If the family Gmail is already connected, open it and tick the Hub calendars; don't add it a second time and don't untick anything. Otherwise **add Google**, sign in as the family Gmail, and tick the Hub calendars and the main calendar.
   2. Profiles: Taylor as a kid **without email** (never an adult profile), and a no-email profile called "Family".
   3. Give each Hub calendar to its person's profile, and Hub – Family and the main calendar to Family. Pets and House go to profiles of their own or to Family.
   4. Look at the wall, then time how long a change in the hub takes to reach it (use **Resync** in the app if needed). Add one event on the wall in Jordan's column, and see whether, and in which calendar, it shows up in Google Calendar. If it does, add that calendar under **Calendars to read**; if not, add events in the hub or in Google, not on the wall.

G. **Phones** (optional). Share Hub calendars with people's own personal Google accounts (never a school or work account): each parent gets **Make changes and see event details** on every Hub calendar; everyone else gets **See event details** on their own. Each person sets that calendar's notifications on their phone. Parents: keep Family and your own calendar shown and hide the rest, or events with two people show twice.

### What Settings says

| It says | What it means |
|---|---|
| **Not set up:** add the Google key… | `GOOGLE_SA_JSON` isn't in hub-jobs' secrets (step B). Add it, then press **Sync now**. |
| In red: "Google refused the key…", "GOOGLE_SA_JSON isn't a service-account key…", "The Google Calendar API isn't turned on…" | The last run stopped. Do what it says: make a new key (step A.4) and replace the secret, paste the whole file again, or turn the API on (step A.2). |
| Signed in as `home-hub-sync@…` · key …a1b2c3 | The address to share each Hub calendar with, and the end of the key's id: Cloud Console's **Keys** tab must list exactly one key, ending the same way. |
| Not checked yet · Waiting: press Preview, then Start copying · Connected | Press **Test**; press **Preview**, look at what it copies and press **Start copying**; all is well. |
| Can't reach it | The calendar isn't shared with the hub's address, or only to see events, or with "Make changes (see private events as free/busy)". Share it with **Make changes and see event details** (a calendar it only reads: **See event details**). The hub notices by itself within an hour. |
| Problem | Usually the calendar's name doesn't start with "Hub" (the hub writes only to calendars named "Hub …"), or it was shared with "Make changes and manage sharing". Rename it, or share it again with **Make changes and see event details**. While it is a Problem, the hub still takes off what it put there that was made private or deleted. |
| "This calendar is called 'Hub – Jordan'. Is that Taylor's?" | The Calendar ID on that row may be the wrong one. **Set** it again with the right one. |
| Copying N items to Google… / Hiding N items in Google… | The first copy, or a burst of changes, is on its way: up to 60 changes every 5 minutes, nearest days first, private ones first. |
| Paused by Google until 3:40pm | Google asked the hub to slow down. It carries on by itself. |
| Last synced more than 30 minutes ago… | The calendar job isn't running: run `supabase/cron.sql` again, and check hub-jobs was deployed with JWT verification off (see the log below). |
| Waiting for the hub-jobs update | The hub-jobs that is deployed is from before v1.1, or isn't deployed: deploy it. |
| **Problems** | Items Google refused, with its reason. Each is tried again by itself, further apart each time. The parents' morning email mentions one only after 24 hours. An item that keeps failing until its day has passed is dropped from the list: Google keeps the copy it has, as for any past day. "Someone keeps changing it in Google" means a family member keeps editing it on a phone: change it in the hub instead. |
| **Changed in Google and put back** | Someone changed or deleted one of the hub's events in Google, and the hub put it back. Change it in the hub instead; to skip one day of a repeat, use **Skip this day**. |
| **Projects with stale dates** | That project's work isn't updated on Google until the project is opened in Projects. |

The parents' morning email also says "Google Calendar isn't up to date…" when the last good sync is more than 2 hours old or a calendar can't be reached, and lists what was put back.

### Day to day

- **Mark Private** in the hub anything about health, trips and away days, or with codes or money: everyone in the house sees the wall, including the helper and visitors. Google's own Private setting doesn't hide anything on the wall, because Hearth reads each calendar as its owner. Any member can change an item, and from yesterday onward the change reaches the wall within 5 minutes. Earlier days stay on Google as they were: only Private or Delete takes a past item off.
- **To put an event in Jordan's column from Google,** choose "Hub – Jordan" in the event's calendar menu.
- **To end a repeat,** set its end date in the hub. Deleting it also takes its past days off Google.
- **Something missing from the wall?** In the Hearth app, press **Resync**.
- **A new person** needs a new Hub calendar, set in Settings, and ticked and given to their profile in the Hearth app.

### When a helper leaves

1. On the Family page, remove her: her Hub calendar goes with her, and the hub's events come off it. (Only turned off the list? Settings reminds you to **Disconnect** her calendar.) Give the next helper their own My day link.
2. In Google Calendar, stop sharing "Hub – Taylor" with her own Google account.
3. Delete her Hearth profile.
4. For the next helper, make a new Hub calendar rather than reusing the old one.

### Sorting the wall's own calendar (migration 0010)

Hearth keeps every event made on the wall in one Google calendar, "Hearth Calendar", for everyone, and marks whose an event is by adding that Hearth profile as a guest, with an address like `jordan@team-example-0000` (not a real mailbox). Read as Family, every one of those events is everyone's: all of them reach the grown-ups' emails and a kid gets none (or, with **Show to kids**, all of them). With **Sort by Hearth person** on that calendar, the hub sends each event to its people instead. The family keeps adding events on the wall as now; the hub never writes to that calendar. The design is [`docs/v1.1-google-calendar.md`](docs/v1.1-google-calendar.md) §11.

**Turning it on** (the order is the design's §11.9):
1. `tests/run.sh` ends with `0 failed`; merge. The site goes live on schema 9: nothing new shows or is asked for.
2. Deploy `hub-jobs` from main with JWT verification off. On 9 nothing changes (no guest address is asked for).
3. The owner pastes [`supabase/migrations/0010_hearth_people.sql`](supabase/migrations/0010_hearth_people.sql) into the Supabase SQL editor → **Run** (about 2 minutes). "isn't installed" means 0009 is missing, "already installed" that it's done, "A calendar run is under way" that the calendar job is reading (every 5 minutes): **Run** again in a minute. Each time nothing was changed. No calendar is sorted yet, so nothing changes. Then press **Sync now** in Settings (it reads every calendar again).
4. On a computer (about 10 minutes):
   1. In Google Calendar, signed in as the family Gmail: **Hearth Calendar → Settings and sharing → Share with specific people → Add people**: the hub's address (Settings has a **Copy** button for it), **See event details** → **Send**. Then **Integrate calendar → Calendar ID**: copy it. (If Hearth Calendar is already under **Calendars to read** as Family, go to step 3; if it is there as someone's, **Disconnect** it first.)
   2. Hub **Settings → Google Calendar & Hearth → Calendars to read → Add a calendar to read**: paste the ID, call it "Hearth", **Whose: Family**, Show to kids off → **Add**.
   3. On its row: **Sort by Hearth person** on.
   4. **Sync now.** Within a minute the Hearth people show under the row, each **New**.
   5. Match each one: jordan → Jordan, sam → Sam, taylor → Taylor, familyanddogs → Family; anything unclear → **The grown-ups**. When none is New, the line at the top of the card goes.
   6. Check: **Calendar**, filtered to Jordan, shows his wall lessons in his colour; **Today**, Taylor's day, has only her own wall events; Jordan's **My day**, on a day he has a lesson, has it; Alex's **Preview my morning email** has the family's wall events, and not Jordan's lesson in Alex's own list (it is in Jordan's box, the text to send him); Homework shows a lesson as busy only where it touches his homework time.
5. Smoke checks in the SQL editor: `select name, matched_to, person_id is not null as person from hearth_tags order by name` lists what Settings shows; after the next read, `select count(*) from google_events g join calendars c on c.id = g.calendar_id where g.guests <> '{}' and not c.sort_by_guest` is 0.

**What each match does.**
- **A person** (Taylor included): that person's events: their My day, texts and morning email, and for a kid his busy time for homework (his tutor sees only that he is busy, never what). Nobody else's own list in the morning email gets them, unless another tag on the event reaches them or a parent's email has everyone's items (every parent's email also has each kid's and helper's day, in the text to send them).
- **Family**: every kid's My day, texts and email, and every parent's and adult's email; never the helper's.
- **The grown-ups** (and a tag still New, one matched to someone off the family list or removed, events with no Hearth person, and private events): only the parents' and adults' morning emails and their days on Today.
- An event for several reaches each of them ("jordan" and "dogs": Jordan's and the grown-ups'). Everything still shows on the Calendar and Today pages for everyone who signs in. A match works at once. A new person on Hearth shows as New after the next read and goes to the grown-ups until it is matched. **Forget** takes a tag off the list; if Hearth still uses it, it comes back as New. A New or grown-ups' tag not seen for 90 days goes by itself; a matched one stays.
- Turning the switch off makes it an ordinary read-only Family calendar again at once (the grown-ups'; Show to kids can be turned on); the matches are kept for next time.

**Privacy.**
- The hub asks Google for guest addresses only on a calendar with the switch on, and keeps only the ones shaped like a Hearth profile (`name@team-…`): a guest's real address never leaves hub-jobs, and nothing about tags is logged or put in an email, a text or a Google write.
- Only signed-in grown-ups see the tags and the matches (Settings shows the profile's name). Kids, the helper, the tutor and anyone signed out never do. Only parents match; every member can see every match.
- A private wall event comes without its guests (Google hides them from See event details), so it goes to the grown-ups only, as "Private item".
- Pat's coach view shows none of the wall's events; his week shows Jordan busy, without titles.
- Anyone at the wall can make an event for any profile, and it reaches that person's My day and texts with the title as typed. That is wider than a person's own Google calendar; the wall is in the house, and nothing typed there reaches Pat but as busy time.

**Undoing it.** For one calendar: Sort by Hearth person off. The migration itself needn't be undone (with the switch off everywhere, every answer is as before); its header has the steps if wanted.

### Looking at the job, and stopping it

In the Supabase SQL editor:

```sql
-- The calendar job's last runs, and what hub-jobs answered (counts and fixed codes only)
select status, return_message, start_time from cron.job_run_details d
  join cron.job j using (jobid) where j.jobname = 'hub-calendar' order by start_time desc limit 10;
select status_code, error_msg, left(content, 300) as answer, created from net._http_response order by created desc limit 10;
-- What the job last did
select last_run_at, last_ok_at, last_stop, last_error, last_result from public.calendar_sync;
```

A 401 in `net._http_response` on every run means hub-jobs was deployed with JWT verification on.

To stop it: **Disconnect** a calendar in Settings (the hub's events are taken off it within a few minutes, if the hub can still reach it: one that says **Can't reach it** keeps them, so delete that calendar in Google Calendar, or share it again and wait for it to connect before you Disconnect), or stop the whole job with `select cron.unschedule('hub-calendar');` (what is already in Google stays). Migration 0003 only adds, so the site's pages work either way.

### Privacy

- **The wall is public in the house.** Copied: titles, times, an event's place, a project job's name, and a linked directory entry's name and business number. Never copied: notes and a day's own note, private items' and health tasks' titles and places, the family's phone numbers and emails, account numbers, My day and confirmation links.
- **The key is a password for every Hub calendar.** It lives only in Supabase's Edge Function secrets, never in this repository, the database, a chat or a log. To rotate it: Cloud Console → the service account → **Keys → Add key**, replace `GOOGLE_SA_JSON`, delete the old key, and check that Settings shows the new key id. If it ever leaks, delete it in Cloud Console at once: that revokes it.
- **The hub writes only** to a calendar that an admin set in Settings, whose ID ends in `@group.calendar.google.com` (never someone's main calendar), whose Google name starts with "Hub", that is shared with **Make changes and see event details** (which can't change sharing), and whose preview (everything it copies, yesterday to 60 days ahead) an admin looked at before pressing **Start copying**.
- **Reading is opt-in per calendar.** Only calendars an admin sets are read, and only ordinary events the calendar made or accepted: an invitation from a stranger never reaches an email or a helper's My day. A Google event marked private is kept without its title or place. A place from Google is shown as plain text, never as a link.
- **No attendees and no reminders** are ever set, so Google sends nobody an invitation or an email. Guest addresses are read only on the wall's own calendar with Sort by Hearth person on, and only Hearth's profile tags are kept (above).
- **Phones:** share Hub calendars only with personal Google accounts, never a school or work account. Never turn on **Make available to public**, and never hand out the **Secret address in iCal format**.

## If the hub says it can't reach the database

On Supabase's free plan, a project that sees little use for about a week gets **paused**. Supabase emails a warning first, and nothing is lost. To resume it, open the [Supabase dashboard](https://supabase.com/dashboard), select the project and click **Resume project**. Regular family use keeps it awake. (The paid organization doesn't pause projects.)

## Email through Resend

Supabase's built-in email sender only delivers to people on your Supabase organization's team, and only a few messages an hour, so family members can't get sign-in codes without a sender of your own. Resend's free plan (3,000 emails a month, up to 100 a day) is plenty. It sends the sign-in emails, the morning emails and **Send email now**. The morning email holds back once the hub's own emails (morning emails and Send email now) reach 60 in a day, so about 40 are always left for sign-in codes.

1. **Verify a domain you own** in Resend: **Domains → Add Domain**. Add the DNS records it shows at your domain's DNS host, then wait for **Verified**.
2. **Create an API key** with sending access: **API Keys → Create API Key**.
3. **Sign-in emails.** In Supabase, open **Authentication → Emails → SMTP Settings**, turn on custom SMTP and enter:
   - Host: `smtp.resend.com`
   - Port: `465`
   - Username: `resend`
   - Password: your API key
   - Sender: an address on your domain, such as `home@yourdomain.com`
4. **Send a code instead of a link.** In **Authentication → Emails → Templates**, set both **Confirm signup** (someone's first sign-in) and **Magic Link** (every sign-in after that) to the subject `Your Home Hub sign-in code` and the body in [`supabase/email-templates/sign-in-code.html`](supabase/email-templates/sign-in-code.html).
5. **Emails from the hub.** In **Edge Functions → Secrets**, add:
   - `RESEND_API_KEY`
   - `EMAIL_FROM` (an address on your domain)
   - `EMAIL_FROM_NAME` (optional; defaults to "Home Hub")
6. **Deploy** [`supabase/functions/send-email`](supabase/functions/send-email) with JWT verification turned off. Supabase's built-in check only works with the legacy API keys, so the function checks who is signed in itself. **Send email now** is switched on by `emailSending` in [`config.js`](config.js).

The function only sends for signed-in family members. It sets each email's reply-to address to whoever sent it, sends to at most 10 people at a time, stops after 50 emails in 24 hours, and records every send in the `email_log` table.

**Why a code and not a link.** Email security scanners, such as Microsoft's in Outlook and Microsoft 365, open the links in new mail to check them. A sign-in link works only once, so a scanner can use it up before you tap it, and you'd see "Email link is invalid or has expired". The code is the same one-time token, so the email deliberately has no sign-in link for a scanner to open. For the same reason, the links in the morning email never change anything by being opened: confirming or stopping the emails takes a tap on a button on the My day page.

Paste API keys only into Resend and Supabase, never into this repository or a chat.

## Texting

The **Text** and **WhatsApp** buttons (Send their day, My day links, contractors) use your own phone, so they need no setup and cost nothing. Having the hub send texts *on its own* is a different matter: for example, an automatic reminder the day before a contractor arrives. In the US that requires a messaging provider such as Twilio, with your number registered under the A2P 10DLC rules. WhatsApp would require Meta's Business Platform, with pre-approved message templates and per-message fees. Neither is set up.

## Working on the hub with Claude Code

Claude Code sessions on this repo reach the home-hub Supabase project through [`.mcp.json`](.mcp.json), separately from the Supabase connector in claude.ai, so that connector can stay on another organization. The connection needs, in the cloud environment's settings:

- A secret `SUPABASE_ACCESS_TOKEN`: a Supabase *scoped* access token limited to the home-hub project (Account → Access Tokens). Don't use a classic token: it reaches every organization on the account.
- `mcp.supabase.com` and `api.supabase.com` under **Network access → Allowed domains**.

Never commit the token. The rules for changing the repo (tests, migrations, deploy order, test data) are in [`CLAUDE.md`](CLAUDE.md).

## Files

| File | What it is |
|---|---|
| `index.html`, `assets/hub.js` | The private hub: `hub.js` is the core (sign-in, the shell and bottom bar, forms, data access, messages, toasts, the shared v2 pieces) |
| `assets/modules/` | The hub's pages, one file each. v2: `today.js`, `calendar.js`, `tasks.js`, `projects.js` (v1 and v2), `directory.js`, `people.js` (Family), `settings.js`; v1.2: `food.js` (Food); v1.3: `homework.js` (Homework). v1: `home.js`, `contractors.js`, `family.js`. Each page shows only for the database version it was made for |
| `assets/shoplist.js` | The shopping list's shared pieces, for the Food page and My day: aisles in English and Spanish, grouping, and the outbox that keeps changes on the phone until they are sent |
| `assets/plan.js` | Homework's shared pieces, for the Homework page, My day and the tutor link: the plan editor, the starter plans, the week strip and the two bars, the timelines (Next 3 weeks, an assignment's chart, Jordan's path), the timer's arithmetic, the tutor's view, and their words in English and Spanish |
| `assets/styles.css`, `assets/css/` | Styles with automatic light and dark mode: the shared ones, then one file per v2 page (`food.css` for Food; `plan.css` and `homework.css` for Homework) |
| `board.html`, `assets/board.js` | The family board (migration 0020): one screen for the whole house, with no sign-in (the link carries the board's code) |
| `day.html`, `assets/day.js` | The public My day page for kids and helpers (no sign-in; the link carries the person's code), with the helper's shopping list (`#list`) and a kid's homework (`#homework`, `#focus`, `#points`); and the tutor's link (`day.html?h=…`), which shows one kid's homework only |
| `share.html` | The public, read-only project page |
| `assets/gantt.js` | Schedule engine and Gantt chart, shared by the hub and the share page |
| `manifest.webmanifest`, `assets/icons/` | The Home Screen app: name, colours and icons |
| `config.js` | Database connection settings |
| `supabase/schema.sql` | The v1 tables, security rules and functions (the baseline) |
| `supabase/migrations/` | Every database change since, in order: `0002_home_hub_v2.sql` is v2, `0003_google_calendar.sql` is v1.1 (Google Calendar), `0004_meals_and_shopping.sql` is v1.2 (Food), `0005_homework.sql` is v1.3 (Homework), `0006_homework_school.sql` its school feed, `0007_homework_coach.sql` its coach view, `0008_school_check.sql` its first-import check when nothing is due yet and `0009_school_keys.sql` its school items' keys; `0010_hearth_people.sql` sorts the wall's own calendar by Hearth person (v1.1); `0011_project_guests.sql` is v1.4 (project guests); `0012_coach_rewards.sql` is v1.3's coach's rewards; `0015_school_assigned_dates.sql` its school dates that are the day each was assigned, and `0016_school_redate_keeps.sql` keeps the due dates of homework already added when a parent changes the dates; `0019_routine.sql` is the routine on My day, and `0020_family_board.sql` the family board |
| `supabase/preflight.sql` | Read-only checks to run before applying the v2 migration (0002 only) |
| `supabase/cron.sql` | Schedules the morning email and the Google Calendar job (pg_cron) once hub-jobs is deployed |
| `supabase/config.toml` | Supabase CLI settings: both Edge Functions deploy with JWT verification off |
| `supabase/functions/hub-jobs/` | Edge Function for the morning email (sending, preview and status) and the Google Calendar job: `handler.ts` checks who is asking, `render.ts` makes the email, `calendar.ts` runs the calendar job and Test, `google.ts` signs in to Google and calls it, `util.ts` holds what they share |
| `supabase/functions/send-email/` | Edge Function that sends email through Resend |
| `supabase/email-templates/` | The sign-in email, for Supabase's email templates |
| `docs/v2-design.md` | The v2 design: what was built and why |
| `docs/v1.1-google-calendar.md` | The v1.1 design: Google Calendar and Hearth |
| `docs/v1.2-kitchen.md` | The v1.2 design: Food, dinners and the shopping list |
| `docs/v1.3-homework.md` | The v1.3 design: Homework, plans, focus sessions and points, and the tutor's link |
| `docs/v1.4-project-guests.md` | The v1.4 design: project guests (a designer's own login) and the Documents link |
| `.mcp.json`, `.claude/settings.json` | Supabase access for Claude Code sessions (token comes from the environment) |
| `tests/` | Automated tests: run `tests/run.sh` (see [`tests/README.md`](tests/README.md)) |
| `CLAUDE.md` | Rules for changing this repo: tests, migrations, deploy order, test data |
