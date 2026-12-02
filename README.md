<p align="center">
  <img src="assets/icon/icon_full_1024.png" width="112" alt="StudyMate app icon" />
</p>

<h1 align="center">StudyMate</h1>

<p align="center">
  <strong>Your study hours, honestly counted.</strong><br>
  A local-first, offline Android study-time tracker built around one idea: every studied minute is backed by a stored segment, not a guess.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter&logoColor=white">
  <img alt="Android 8.0+" src="https://img.shields.io/badge/Android-8.0%2B-3DDC84?logo=android&logoColor=white">
  <img alt="Version 1.0.0" src="https://img.shields.io/badge/version-1.0.0-5B5BD6">
  <img alt="Offline first, no account" src="https://img.shields.io/badge/offline--first-no%20account-E8A33D">
  <img alt="2,344 tests passing" src="https://img.shields.io/badge/tests-2%2C344%20passing-2E7D32">
</p>

<p align="center">
  <a href="https://github.com/hasibulhasanjoy/studyMates/releases/download/v1.0.0/studymate-1.0.0-universal.apk">
    <img alt="Download StudyMate 1.0.0 for Android" src="https://img.shields.io/badge/Download-StudyMate%201.0.0%20APK-5B5BD6?style=for-the-badge&logo=android&logoColor=white">
  </a>
</p>

<p align="center">
  <sub>Universal APK · Android 8.0+ · <a href="https://github.com/hasibulhasanjoy/studyMates/releases/tag/v1.0.0">all release files</a></sub>
</p>

<p align="center">
 <a href="#how-studymate-tracks-your-day"><strong>How daily tracking works</strong></a> &nbsp;·&nbsp;
  <a href="#core-features"><strong>Features</strong></a> &nbsp;·&nbsp;
  <a href="#getting-started"><strong>Build it</strong></a> &nbsp;·&nbsp;
  <a href="#documentation"><strong>Docs</strong></a>
</p>

---

**StudyMate 1.0.0 is here.** Organise your studies as `Plan > Subject`, start a timer, pause when you step away, and stop when you are done. StudyMate keeps the pause visible, derives every total from stored segments, and shows you your day, week and month without ever sending a byte off your phone.

> No account. No cloud sync. No analytics. No ads. No `INTERNET` permission.

## Download & install

<p align="center">
  <a href="https://github.com/hasibulhasanjoy/studyMates/releases/download/v1.0.0/studymate-1.0.0-universal.apk">
    <img alt="Download StudyMate 1.0.0 for Android" src="https://img.shields.io/badge/Download-StudyMate%201.0.0%20APK-5B5BD6?style=for-the-badge&logo=android&logoColor=white">
  </a>
</p>

Tap the button above, or scan the code with your phone camera to open the same download link.

<p align="center">
  <img src="assets/qr/studymate-1.0.0-download.png" width="240" alt="QR code linking to the StudyMate 1.0.0 APK download" />
</p>

- **File:** `studymate-1.0.0-universal.apk` — one APK for arm64-v8a, armeabi-v7a and x86_64.
- **Requires:** Android 8.0 (API 26) or newer.
- **Install:** open the downloaded APK and allow installs from your browser or file manager when Android asks.
- **Replacing a debug build?** Uninstall it first. A release-signed APK cannot install over a debug-signed one, and uninstalling deletes its local data, so export a CSV first.

## Screenshots

Captured on a real Android device in the dark theme.

|  |  |  |  |
|:---:|:---:|:---:|:---:|
| <img src="assets/screenshots/today.jpg" width="200" alt="Today screen" /> | <img src="assets/screenshots/focus-timer.jpg" width="200" alt="Focus timer running" /> | <img src="assets/screenshots/log.jpg" width="200" alt="Log grouped by study day" /> | <img src="assets/screenshots/stats-day.jpg" width="200" alt="Stats Day view" /> |
| **Today**<br>Day total, start card, today's sessions | **Focus**<br>Full-screen timer with pause and stop | **Log**<br>Every session, grouped by study day | **Stats — Day**<br>Segment timeline and breakdown |
| <img src="assets/screenshots/stats-week.jpg" width="200" alt="Stats Week view" /> | <img src="assets/screenshots/stats-month.jpg" width="200" alt="Stats Month heatmap" /> | <img src="assets/screenshots/session-detail.jpg" width="200" alt="Session detail with editable segments" /> | <img src="assets/screenshots/settings.jpg" width="200" alt="Settings screen" /> |
| **Stats — Week**<br>Daily totals and stacked bars | **Stats — Month**<br>Calendar heatmap of study time | **Session detail**<br>Editable segments and pauses | **Settings**<br>Day start, theme, focus and data |

## Why StudyMate

- **Honest by construction.** A stopwatch in memory can drift, reset, or lie after a crash. StudyMate stores timestamped segments in SQLite and computes duration from them, so a paused break is a real gap and a recovered session is a real recovery.
- **Built for real study days.** Late-night study should not disappear into the next calendar day. Set when your day starts, and StudyMate buckets every session, total and chart from that boundary.
- **Private by default.** Plans, subjects, sessions, notes and settings live in one on-device database. There is no login, no sync server, no analytics SDK and no network call.
- **Easy to fix.** Every completed session is editable at the segment level. Add a forgotten block, remove a pause, correct an end time, or undo an edit or delete for five seconds.
- **One source of truth.** Today, Log, Stats, Day Detail, the Library and the CSV export all read the same session data. The numbers agree because they are computed the same way.

## Contents

- [Download & install](#download--install)
- [Why StudyMate](#why-studymate)
- [Screenshots](#screenshots)
- [Core features](#core-features)
- [How StudyMate tracks your day](#how-studymate-tracks-your-day)
- [Under the hood](#under-the-hood)
- [Project structure](#project-structure)
- [Getting started](#getting-started)
- [Testing](#testing)
- [Release](#release)
- [Documentation](#documentation)
- [Scope](#scope)

## Core features

### Track

#### Plans and subjects

A two-level hierarchy keeps the model simple: `BCS > English`, `IELTS > Writing`, `University > Algorithms`. The subject is optional, so a quick session can belong to a plan alone.

- Create, rename, recolor, archive and unarchive plans and subjects.
- Ten fixed subject swatches, used consistently across the timer, log, charts and library.
- Move a subject to another plan; the history follows it.
- Names are 1-40 characters and unique case-insensitively within their scope.
- Deleting an item with history is blocked. Archive it instead: it stays in history but leaves the pickers.
- A protected default plan is seeded on first install, so you can start tracking immediately.

#### One timer, no guesswork

Start a session with a plan and an optional subject. Pause closes the current active segment; resume opens a new one. Stop freezes the end time at the instant you pressed Stop, not when you later tap Save.

- Only one session can be active at a time, and sessions can never overlap.
- Pauses are stored as gaps between segments, so break time is never counted as study time.
- The timer survives app death and device reboot: the active session and its segments are in SQLite, and elapsed time is recomputed when the UI returns.
- A short-session rule (60 seconds by default) asks whether to save or discard an accidental tap.
- The last used plan and subject are remembered for the next start.

#### Focus screen

A calm, full-screen timer with a large tabular clock, a pulsing ring while running, and a static ring while paused.

- Pause / Resume and Stop, with an optional note (up to 280 characters).
- Keep-screen-on support while the Focus screen is open (configurable).
- Minimize without stopping. A mini timer bar appears above the bottom navigation on Log and Stats.
- The Stop Summary shows studied time, start/pause/end details, subject, note, Save, Keep going and Discard.

#### Timer in the notification shade

A persistent, low-importance notification mirrors the timer so you can leave the app without losing sight of it.

- Pause, Resume and Stop actions directly from the notification.
- Actions run in a background isolate with their own database connection, so they work while the app UI is not in the foreground.
- Android 13+ notification permission is requested in context, with a settings hint when it is denied.
- The notification can be turned off without affecting tracking.

#### Today at a glance

The home tab answers one question: how is today going?

- A time-based greeting and the current date.
- The study-day total and a thin stacked bar split by plan and subject colour.
- A start card with the last-used `Plan > Subject` chip, or a live active-session card that opens Focus.
- Today’s completed sessions in one scroll.
- Loading, error and friendly empty states. The day rolls over cleanly on app resume.

### Review

#### Log, grouped the way you think

Every session becomes a log row, grouped by the study day it started and shown newest first.

- Each day header carries that day’s total.
- A row shows `Plan > Subject`, first start to last end, active duration, and status badges.
- `MANUAL`, `NEEDS REVIEW` and `Still running or missing end` badges make special sessions obvious.
- Filters for All, Plan, Subject and Date. A subject filter implies and displays its plan; archived items stay selectable with an `Archived` tag.
- Pages of 50 with lazy loading, so a long history stays fast.
- Tap any completed row to open it for editing; the FAB adds a session manually.

#### Session detail and editing

The session detail screen exposes the real model: a list of active segments.

- Edit each segment’s start and end with Material date/time pickers at minute precision.
- Add or delete segments; remove a pause by merging two adjacent segments.
- Change the plan, the optional subject and the note.
- Live validation catches end-before-start, future times, overlaps, empty sessions and long notes before saving.
- Saves are transactional; the database is never left half-edited.
- If moving the first segment changes the study day, an inline note explains where it will move.
- A five-second **Undo** snackbar restores the previous session and all its segments after an edit or delete.
- Active sessions are read-only and show a missing-end banner until they are finished.

#### Manual add

Not everything is tracked live. Add a forgotten session from the Log screen: plan, optional subject, start, end and note. It is stored as one completed `MANUAL` segment, defaulting to the last 30 minutes at minute precision.

#### CSV export

Settings → **Export all logs (CSV)** turns your history into a UTF-8 CSV (BOM-prefixed for Excel) and opens the Android share sheet. The export includes every completed session with plan, subject, local start/end, duration, paused time, note and source. It is written atomically, never shares a partial file, and tells you when there is nothing to export yet.

### Understand

#### Stats: day, week and month

The Stats tab is the long view of the same data. Switch between **Day**, **Week** and **Month**, move backwards and forwards with the arrows, and drill into any day.

**Day**

- Total time and session count.
- A horizontal segment timeline with real gaps for pauses, including a `continues past day end` marker for a session that runs over the boundary.
- A ranked plan → subject breakdown with time and whole-percent bars.
- The day’s sessions in chronological order, with note and duration.

**Week**

- Summary cards: total, daily average per studied day, and best day.
- Seven stacked bars ending on the selected date, coloured by plan, with a tooltip and legend.
- Tap any bar or empty day to open that day’s detail.

**Month**

- A Monday-first calendar heatmap with five intensity levels: the busiest day is always the darkest cell.
- A today ring, dimmed future days, and a `Less → More` legend.
- Month total and the same plan/subject breakdown.
- Tap any past or current day to open Day Detail.

All three views support filtering by plan or subject, keep the previous numbers visible during a refresh, and update reactively after a start, stop, edit or delete.

#### Library totals that agree with the charts

Plans and subjects are not just labels; each one shows the time actually studied.

- Lifetime totals on Library cards, Plan Detail, Subject Detail and the Subject Picker.
- A seven-day sparkline on Plan Detail.
- The ten newest completed sessions on Subject Detail.
- One `No subject` bucket per plan.
- Archived plans and subjects still count in history.
- The same totals are used everywhere, so a plan cannot show two different numbers.

### Recover

#### Unfinished-session recovery

Real life happens. If a running or paused session passes the unfinished threshold (eight hours by default), a banner appears at the top of Today and Stats with the exact start time.

- Open **Set end time** and choose when you actually stopped.
- For a paused session, the default is the exact pause instant; one tap finishes it.
- See the resulting duration and study day before saving.
- Invalid times keep Save disabled; overlapping or future times are rejected.
- **Discard** permanently removes the session after confirmation.
- Reach recovery from the banner, the Log warning badge, or the session detail screen.

#### Auto-stop

Optionally, StudyMate can close a session that was left running past a configured limit. On the next launch or resume, the open segment is closed at `start + limit`, the session is completed, and it is flagged `NEEDS REVIEW` so you can correct it later. A paused session is never auto-stopped.

### Make it yours

#### First-run onboarding

A three-step welcome: the promise, an optional first plan and subject with the shared colour picker, and your day-start time. Every step can be skipped. Finish writes all choices in one transaction and drops you on Today.

#### Settings

- **Day starts at** with a 12-hour time picker and a warning that changing it regroups existing history.
- **Theme**: System, Light or Dark, applied instantly.
- **Keep screen on** during Focus.
- **Show timer notification**, with Android permission handling.
- **Unfinished threshold**, **auto-stop** and **minimum session length** presets.
- **Manage Plans and Subjects**, CSV export, and **Restore default settings**.
- **About** with the real app version from `package_info_plus`.

#### Design and accessibility

- Custom Material 3 light and dark themes built from one token file: colours, spacing, radii, touch targets, type roles.
- Bundled Plus Jakarta Sans, Inter and Noto Sans Bengali (so Bangla notes render correctly). No runtime font download.
- Semantics on the mini timer bar, charts, heatmap days and session rows; minimum 48 dp touch targets.
- Polite motion: a pulsing focus ring, count-up totals, 250–300 ms transitions, animated bars and heatmap cells.

### Privacy

- **Local-first:** one Drift/SQLite database on the device. No backend, no account, no sync.
- **No network:** the release manifest does not request `INTERNET`, and the app contains no network client.
- **No tracking:** no analytics, crash-reporting or advertising SDKs.
- **No runtime downloads:** fonts and icons are bundled.
- **Yours to take:** export a CSV whenever you want. Uninstalling removes the database, so export first if the history matters.

## How StudyMate tracks your day

This is the heart of the app: not a stopwatch that counts in memory, but a small, auditable record of when you were actually studying.

### 1. A session is built from segments

When you tap **Start**, StudyMate opens a segment. **Pause** closes it. **Resume** opens a new one. **Stop** completes the session, closing the open segment first if there is one. The gaps between segments are your breaks.

```text
active time = Σ (closed segment end − closed segment start)
            + (now − open segment start, if a segment is open)
```

That number is always derived from stored timestamps. A one-second ticker only refreshes the display; it is never the source of truth. If the app is killed, the next launch reads the same rows and shows the same elapsed time.

```mermaid
flowchart LR
    A["Start: open a segment"] --> B["Running: segment open"]
    B -->|"Pause"| C["Paused: segment closed"]
    C -->|"Resume"| B
    B -->|"Stop"| D["Completed: segments saved"]
    C -->|"Stop"| D
    D --> E["Study day = day of started_at"]
    E --> F["Today total, Log group, Stats"]
```

### 2. A study day starts when you say it does

A **study day** is a calendar day shifted by the `day_start_minutes` setting. The default is midnight, but a night owl can set it to 04:00 and keep a late session on the previous day.

A session counts **wholly** toward the study day of its `started_at`. It is never split across midnight. This is a deliberate product decision: one session belongs to one day, so every total is easy to explain.

| Day starts at | Session | Counts toward |
| --- | --- | --- |
| 12:00 AM | Mon 23:00 → Tue 01:30 | **Monday**, 2h 30m |
| 04:00 AM | Tue 23:00 → Wed 01:30 | **Tuesday**, 2h 30m |
| 04:00 AM | Wed 03:00 → Wed 05:00 | **Tuesday**, 2h 00m |
| 04:00 AM | Wed 04:30 → Wed 06:00 | **Wednesday**, 1h 30m |

The day-start setting is applied at read time, not written into every row. Changing it re-buckets your entire history immediately, which is why Settings warns you before the change.

### 3. Only completed sessions count

A running or paused session is visible live in Focus and the mini timer bar, but it does not inflate your totals. When it is completed, it appears everywhere at once: Today, Log, Stats and Day Detail.

| Session state | Counted in daily totals? | Why |
| --- | --- | --- |
| Running | No | It has no final end time yet. |
| Paused | No | The break is real, but the session is not finished. |
| Completed | Yes | Its segments and end time are final. |
| Completed with `NEEDS REVIEW` | Yes | It is real time; the badge asks you to verify it. |
| Manual | Yes | It is a completed session with one segment. |
| Archived plan/subject | Yes | Archive hides it from pickers, not from history. |

Editing or deleting a completed session updates the totals on the next database emission. The same is true after an Undo.

### 4. The day rolls up into Today, Log and Stats

Each study day is converted to a half-open instant range, `[start, end)`, built from local date and time components. That keeps daylight-saving days exact: a day can be 23 or 25 hours long without breaking a query.

- **Today** uses the current study-day range and sums completed sessions that started inside it — including one that ran past the boundary.
- **Log** groups sessions by the same `studyDayOf(started_at)` and prints the day total in each header.
- **Stats Day** uses the same one-day range for the timeline, breakdown and session list.
- **Stats Week** is seven study days ending on the selected date.
- **Stats Month** is the calendar month of the selected date.
- **Daily average** is total time divided by the number of days with any study time, not by 7 or 30.
- **Best day** is the study day with the largest total.
- **Month heatmap intensity** is scaled against the busiest day in that month, so the darkest cell is always the best day.

### 5. A day in the life

Suppose you study `BCS > English` in two blocks, with a break in between:

| Time | Action | What StudyMate stores | Day total |
| --- | --- | --- | --- |
| 08:00 | Start | An open segment starting at 08:00 | — |
| 08:40 | Pause | Close `08:00 → 08:40` (40m) | — |
| 09:10 | Resume | Open a new segment at 09:10 | — |
| 10:00 | Stop, add note | Close `09:10 → 10:00` (50m), save the session | **1h 30m** |

The 30-minute pause is a gap, not study time. Today shows `1h 30m` and a bar in the session’s plan/subject colour. The Log adds the session under today’s study-day header with the total. Stats Day draws the two segments with a real gap between them; the Week bar and Month heatmap move up by the same 90 minutes. Edit the first start to 07:30 and every one of those views updates together.

Now change the day start to 04:00 and picture a session from **Tuesday 23:00 to Wednesday 01:30**. It is 2h 30m, and it all counts toward Tuesday. The Wednesday total stays untouched. At 04:30 on Wednesday, a new session starts counting toward Wednesday.

### 6. Why the numbers agree

- One `StudyDay.studyDayOf` rules every bucket; one `StatsCalculator` derives every aggregate.
- Stats uses one bounded, reactive Drift query for the visible range; the Library reuses the same completed-session projection.
- Today, Log, Stats, Day Detail, the Library and the CSV export reuse the same session model and attribution.
- Cross-screen tests assert that filtered Log rows, Stats totals and library totals match after edits and deletes.

## Under the hood

| Area | Choice |
| --- | --- |
| Framework | Flutter 3.47.9 stable, Dart 3.13.7 |
| UI | Material 3, custom design tokens, light/dark themes, bundled fonts |
| State | `flutter_riverpod` 3.5.0 |
| Persistence | `drift` 2.35.4 on SQLite, WAL, foreign keys on, schema v1 |
| Navigation | `go_router` 18.1.4 with a stateful three-tab shell |
| Notifications | `flutter_local_notifications` 23.0.1, background-isolate actions |
| Charts | `fl_chart` 1.3.1 for the Week bars; custom Month heatmap and Day timeline |
| Sharing | `share_plus` 13.3.1 + `path_provider` 2.1.6 for CSV |
| Focus utilities | `wakelock_plus` 1.8.2 |
| Dates, ids, icons | `intl` 0.20.3, `uuid` 4.6.0, `material_symbols_icons` |
| Tests and codegen | `flutter_test`, `mocktail`, in-memory Drift, `timezone`, `drift_dev`, `build_runner` |

The code follows a feature-first, three-layer structure:

- `domain/` — immutable entities, repository interfaces, pure rules and calculations. **No Flutter imports**; an architecture test scans every domain directory.
- `data/` — Drift repositories, row mapping, platform gateways, provider wiring.
- `presentation/` — screens, widgets, Riverpod controllers. Widgets render; domain and controllers decide.

Two seams keep time testable: an injected `Clock` (`int Function()`) and an injected `ZoneRules`. All timestamps are UTC epoch milliseconds; local time is used only for display and study-day bucketing. Multi-row writes run in one transaction and re-check the invariants before commit.

The database is five tables — `plans`, `subjects`, `sessions`, `session_segments` and `settings` — with case-insensitive name uniqueness, foreign keys, and indexes on session start/status and segment order. Duration is never stored; it is always the sum of segment lengths.

## Project structure

```text
lib/
  core/
    db/            Drift schema, database connection, location, migrations
    domain/time/   DateOnly, StudyDay, CalendarMonth, ZoneRules, formatters
    router/        GoRouter, routes, tab destinations
    theme/         Tokens, light/dark schemes, text roles, subject colours
    time/          Clock and minute-precision helpers
    widgets/       App shell, mini timer slot, undo host, shared states
  features/
    plans/         Plans, subjects, library, detail screens
    timer/         Timer state machine, Focus, notification, mini bar
    logs/          Log list, filters, session edit, manual add, undo
    dashboard/     Stats ranges, calculator, Day/Week/Month, Day Detail
    recovery/      Pending detection, Set end time, auto-stop rules
    settings/      Typed settings repository and screen
    onboarding/    Three-step first-run flow
test/            Unit, widget and in-memory-Drift integration tests
docs/            Specs, tickets, status report, release guide
drift_schemas/   Exported schema JSON (v1)
```

## Getting started

### Prerequisites

- Flutter 3.47.9 stable (Dart 3.13.7).
- Android SDK with a device or emulator running Android 8.0 (API 26) or newer.
- The project targets SDK 36, compiles with SDK 37, and uses the Flutter/Dart versions above.

### Run it

```bash
git clone https://github.com/hasibulhasanjoy/studyMates.git
cd studyMates
flutter pub get
flutter run
```

### Build a release

```bash
flutter build apk --release                  # universal APK
flutter build apk --release --split-per-abi  # smaller per-ABI APKs
flutter build appbundle --release            # Play Store app bundle
```

Signed release builds require the upload keystore and `android/key.properties`. Both are git-ignored and must never be committed. The exact build, signing, verification and install steps are in [`docs/RELEASE.md`](docs/RELEASE.md).

The release outputs are:

- `build/app/outputs/flutter-apk/app-release.apk` — universal APK
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk` — per-ABI APKs from the split build
- `build/app/outputs/bundle/release/app-release.aab` — app bundle

## Testing

The project ships with **2,344 automated tests** across unit, widget and in-memory-Drift integration suites, and `flutter analyze` is clean.

```bash
flutter analyze
flutter test --fail-fast --reporter expanded
```

`--fail-fast` stops on the first failure; `--reporter expanded` shows which test is running. On Windows, `run_tests.ps1` adds an external five-minute process limit around the whole run:

```powershell
.\run_tests.ps1
```

Per-test and suite-load timeouts live in `dart_test.yaml` (60 seconds and 2 minutes). The suite covers the pure time rules (including DST and the 04:00 boundary), segment editing, recovery planning, stats aggregation, repository invariants, notification actions, routing, and cross-screen total consistency.

## Release

The current release is **1.0.0+1** (`versionName 1.0.0`, `versionCode 1`), application id `com.hasibul.studymates`, `minSdk 26`, `targetSdk 36`, `compileSdk 37`. All 42 tracked implementation tickets are complete.

Release builds are signed and minified with R8. The release manifest requests only `POST_NOTIFICATIONS`, `VIBRATE` and an app-private signature permission — no `INTERNET`. Signed APKs are published on the [Releases](https://github.com/hasibulhasanjoy/studyMates/releases) page, not committed to the repository; build them locally with the steps above.

If you are replacing a debug install with the release build, uninstall the debug build first; uninstalling removes its local data, so export a CSV first if you want a copy of that history. A release-signed APK cannot install over a debug-signed one.

## Documentation

| Document | What it covers |
| --- | --- |
| [`docs/StudyMate-User-Manual.pdf`](docs/StudyMate-User-Manual.pdf) | The non-technical user manual to share with anyone using the app |
| [`docs/01-functional-spec.md`](docs/01-functional-spec.md) | Data model, timer rules, validation, study-day attribution, dashboard math |
| [`docs/02-theme-and-ui.md`](docs/02-theme-and-ui.md) | Layout, navigation, copy, visual design and motion |
| [`docs/03-implementation-tickets.md`](docs/03-implementation-tickets.md) | The ticket-by-ticket build plan |
| [`docs/PROJECT_STATUS_REPORT.md`](docs/PROJECT_STATUS_REPORT.md) | Architecture snapshot: what exists, how it is built, known gaps |
| [`docs/progress.md`](docs/progress.md) | Live progress, decisions and per-ticket verification notes |
| [`docs/RELEASE.md`](docs/RELEASE.md) | Signing, build commands, artifact verification and install steps |
| [`docs/manual-tests/`](docs/manual-tests/) | On-device checklists for notifications, recovery and release |

## Scope

StudyMate is deliberately a personal, local tracker, not a study platform. The following are out of scope for 1.x:

- Accounts, login, cloud sync or a backend.
- Social features: following, sharing, friends, leaderboards.
- Goals, streaks, badges, Pomodoro modes.
- iOS, web, desktop and home-screen widgets.
- Localisation beyond English.
- A persistent edit history. Edits overwrite; only the five-second Undo remains.

Android 8.0+ is the supported platform. If those are must-haves, StudyMate is intentionally not the app for it.

---

<p align="center">
  <sub>Built with Flutter by <a href="https://github.com/hasibulhasanjoy">Hasibul Hasan Joy</a>. Designed to be calm. Your data stays yours.</sub>
</p>

<p align="center">
  <sub>If StudyMate helps you study a little more honestly, consider giving the repository a star.</sub>
</p>
