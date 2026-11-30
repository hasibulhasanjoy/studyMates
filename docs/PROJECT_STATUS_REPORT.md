# StudyMate — Current Project Status Report

**Snapshot:** the `T-40: release build` commit, branch `main`, 30 Nov 2026. The code tree was clean at that commit; this report is committed with the ticket.

**Purpose:** a self-contained handoff of what exists today, how it is built, and what is not finished yet. It is written for another AI or developer who has not seen this repository. It intentionally contains no roadmap or future plan; the specifications in `docs/` already cover that.

---

## 1. Executive summary

StudyMate is a Flutter Android app for one person to record how long they study, organised as **Plan > Subject** (for example `BCS > English`). Time is tracked with a start/pause/resume/stop timer. Every session is stored as an editable log with explicit segments, so pauses are visible and elapsed time can always be recomputed from the database. The app is local-first: all data is in on-device SQLite, there is no account, no network call, and no INTERNET permission.

The project is being built ticket by ticket from three specification documents. **42 of 42 tracked ticket items are complete: T-01 to T-40, including T-07b and T-16b.** The app runs and the main loop works: create plans and subjects, start a timed session, pause/resume it, stop it with a note, receive a persistent notification with Pause/Resume/Stop actions, browse the log grouped by study day, edit a completed session at segment level, add a manual session, undo the last edit or delete for five seconds, see a warning when a session has been left unfinished past the configured threshold, finish that session by choosing its real end time or discarding it, and have a session that was left running past the auto-stop limit completed automatically on the next launch or resume. T-27 adds the dashboard data layer: Day, Week and Month windows resolve to exact half-open UTC ranges, completed sessions are queried reactively, and a pure calculator produces day, plan and subject aggregates. T-28 adds the Stats screen shell on top: Day/Week/Month selection, previous/next navigation clamped at today, summary cards, a plan-then-subject breakdown with percentage bars, friendly empty/error/loading states and the pending banner, all reactive to the same store. T-29 adds the Week view's seven-day stacked bar chart, with per-day plan colours, a press tooltip, a plan legend and a tap-through to Day Detail. T-30 adds the Month view's calendar heatmap: a Monday-first five-level intensity grid between the month total and the breakdown, with a today ring, dimmed future days, weekday headers and a legend, and a tap-through to Day Detail. T-31 fills the Day view's session list and the Day Detail screen: the day total and count, a stacked plan > subject bar with legend, the same completed sessions in chronological order (each opening Session Detail), the exact `continues past day end` caption for a crossing session, and a friendly empty day; Week bars and Month cells open the same screen. T-32 wires real totals into the plan and subject screens: every COMPLETED session feeds one shared lifetime stream, the Library cards, Plan Detail header, Subject Detail header and Subject Picker headers show the same StatsCalculator totals, Plan Detail adds a seven-day sparkline, and Subject Detail lists its ten newest sessions. T-33 adds filters to Log and Stats: one shared single-scope filter (a plan or a subject) plus an optional Log date range, plan and grouped-subject picker sheets, a chip bar on both screens, filtered empty states with Clear filters, and a read-only `Filtered:` label on Day Detail; both screens query through the same Drift predicate, so filtered Log day totals and filtered Stats totals agree (proven by a cross-screen test).

T-34 replaces the Settings placeholder with the real screen: day-start picker and regroup warning, theme System/Light/Dark, keep-screen-on, the notification switch with Android permission handling, the unfinished/auto-stop/minimum-length choices, Manage Plans and Subjects, and the About version. T-35 adds CSV export: the Settings row builds a BOM-prefixed CSV of every completed session in one repository query, writes it to a temporary file, and opens the Android share sheet while showing progress and a generic failure message. T-36 replaces the onboarding placeholder with the real three-step first-run flow: Welcome, an optional first plan and subject with the shared colour swatches, and the day-start time; every step can be skipped, Finish writes all choices in one transaction, and a typed router gate keeps a fresh install out of Today until `onboarding_done` is true. T-37 completes the empty-state sweep: one shared `EmptyStateCopy`/`AppEmptyState`/`AppErrorState`/`AppLoading` now covers Today, Log, Stats, Day Detail, Library, Plan Detail, Subject Detail, the Subject Picker and CSV export, and empty Stats ranges hide their cards, chart, heatmap and breakdown. T-38 adds the visual polish: a pulsing Focus ring, 250-300 ms ease-out transitions, count-up totals, a 300 ms Week-bar and Month-cell animation, and the Day-view segment timeline (FR-DSH-14) with real pause gaps and a `continues past day end` marker. The SHOULD-item audit leaves only the icon half of FR-PLN-2 (no icon picker exists in the UI spec). T-39 verified the host suite and the static release manifest; T-40 adds the signed 1.0.0+1 release artifacts and inspects them. There has been no emulator or physical-device run, so the owner's on-device checklist is the remaining validation.

| Item | Current value |
| --- | --- |
| Product stage | Internal MVP complete (T-01 to T-40); signed release 1.0.0+1 built, on-device check pending |
| Tickets complete | 42 of 42 (T-01 to T-40, including T-07b and T-16b) |
| Flutter / Dart | Flutter 3.47.9 stable / Dart 3.13.7 |
| Static analysis | `flutter analyze`: no issues |
| Automated tests | 2,344 passing in one `flutter test --fail-fast` run; 0 failures |
| Test files | 245 files ending in `_test.dart`, plus shared fakes/helpers |
| Code size | 244 non-generated Dart files, 29,340 lines under `lib/` (counted at this snapshot; generated `.g.dart` excluded) |
| Database | Drift/SQLite schema version 1, WAL, foreign keys on |
| Device validation | None yet (no emulator or physical phone run); the owner checklist is open |
| Release build | Signed 1.0.0+1 (universal/split APKs + AAB) in the git-ignored `release/`; upload key, R8 on |
| Network / accounts | None; no INTERNET permission, no analytics |

### What works end-to-end today

1. **Plans and subjects.** Create, rename, recolor (10 fixed swatches), archive/unarchive, move a subject to another plan, and delete only when there are no study logs. Archived plans/subjects stay visible in history but disappear from pickers.
2. **Timer.** Start from Today with a plan and optional subject. Pause closes the current segment; resume opens a new one. Stop opens a Stop Summary sheet and freezes the end time at the moment Stop was pressed. Discard asks for confirmation. Elapsed time is always derived from stored segments, never from a counter in memory.
3. **Timer UI.** Today shows the study-day total, a stacked bar, the start/active card and the day's completed sessions. The Focus Screen shows a large ticking clock, Pause/Resume and Stop, a note field and a focus ring. A mini timer bar appears above the bottom navigation on Log and Stats.
4. **Notification.** A single low-importance `study_timer` notification shows the running or paused state with Pause/Resume/Stop action buttons. Actions work from a background isolate that opens its own SQLite connection, including while the UI is not running. The setting `show_timer_notification` is honoured on every sync.
5. **Log.** Sessions are listed newest study day first, with a day total per group. Rows show `Plan > Subject`, first start to last end, active duration, and MANUAL / NEEDS REVIEW / missing-end badges. The list loads 50 rows at a time.
6. **Editing.** A completed session opens in Session Detail: edit each segment start/end with Material date/time pickers (minute precision), add or delete segments, merge a pause by deleting the later segment, change plan/subject and note. Validation runs before a transactional save. Active sessions are read-only with a missing-end banner.
7. **Manual add.** The Log FAB opens the same screen in create mode: plan, optional subject, start, end, note; one COMPLETED MANUAL segment is written. It defaults to a 30-minute session ending at the current whole minute.
8. **Undo.** After a successful edit or delete, a five-second snackbar can restore the exact previous session and segments in one transaction, with all invariants re-checked.
9. **Unfinished-session warning.** A RUNNING or PAUSED session older than `unfinished_threshold_hours` (default 8) shows `Unfinished session from {local start}` at the top of Today and Stats. The banner is not dismissible and tapping it opens the Set end time screen. Threshold changes and app resume re-evaluate immediately; a 60-second tick keeps it current while a session is active.
10. **Launch and resume.** On every cold start and every resume the app restores the active session silently, then auto-stops a RUNNING session whose open segment is longer than `auto_stop_hours` (when non-zero), then re-evaluates the pending banner. An auto-stopped session ends at its open segment start plus the limit, gets `needs_review = true`, cancels the timer notification, and appears in the Log with NEEDS REVIEW. No prompt, snackbar or dialog is shown; one sequence runs at a time and extra triggers coalesce.
11. **Recovery.** The Set end time screen is reachable from the Today/Stats banner, the Log row warning badge and Session Detail's missing-end banner. It shows plan > subject, the start and (for PAUSED) the exact pause time. The default end is the current minute for RUNNING and the exact pause instant for PAUSED; PAUSED also offers one-tap **Finish session**. A picked end extends or trims the last segment and drops later segments; for RUNNING it closes or discards the open segment. The preview shows the resulting duration and study day, invalid §15 times keep Save disabled, and the transactional write re-checks I2/I3/I4. Discard asks for confirmation and permanently deletes the session. Recovery/discard clears the notification and the pending banner.
12. **Dashboard data (T-27).** Day, Week (the 7 study days ending on the selected date) and Month (the calendar month) resolve to half-open `[startMs, endMs)` windows built from `StudyDay.studyDayRange`, so DST days are exact. One bounded, reactive Drift query returns only COMPLETED sessions in the window with plan, subject and segments; the pure `StatsCalculator` then yields totals, per-day counts, plan slices, subject breakdowns, best day, longest session and averages. Archived plans/subjects stay included, and changing the day-start setting re-buckets without a refresh. T-28 renders this data in a real Stats screen, T-29 adds the Week stacked bar chart and T-30 adds the Month calendar heatmap and T-31 fills the Day session list and Day Detail.
13. **Stats screen shell (T-28).** Day, Week and Month tabs share one reactive selection. The fixed header carries the pending banner, the segmented control, previous/next arrows and a date label (`Today`/`Yesterday`/`EEE, d MMM`, `6 Nov – 12 Nov`, `November 2026`); Next is disabled once the range reaches today. Summary cards show total plus session count (Day), Total/Daily average/Best day (Week) and the month total (Month). The breakdown lists plans with time and a whole-percent bar; tapping a plan expands its subject rows, with `No subject` last. Empty ranges now hide the cards and breakdown while keeping the selector, arrows, date label and pending banner, and show mode-specific copy with **Start studying** (when the range contains today) or **Go to today**; failures use the shared error state with **Try again**, and first loads use the shared spinner. The Week chart is T-29 (item 14), the Month heatmap is T-30 (item 15) and the Day session list plus Day Detail is T-31 (item 16).
14. **Week chart (T-29).** The Week view draws seven stacked bars ending on the selected date, one per day, with plan colours matching the breakdown, a soft grid, 13sp axes, rounded tops, a press tooltip (day total, per-plan durations and `No study` for empty days) and a plan legend. Tapping any day column opens the T-31 Day Detail screen (`/day/yyyy-MM-dd`). Bar totals are tested against the Week summary cards, and the chart is omitted when the range has no sessions.
15. **Month heatmap (T-30).** The Month view renders a Monday-first calendar card between the total card and the breakdown: five indigo intensity levels, weekday headers, a `Less ... More` legend, a 2 dp amber ring on today and dimmed non-tappable future days. The busiest day is always the darkest cell, empty days stay at the base surface colour, and tapping a past or today cell opens the existing Day Detail route. An empty month now shows the shared range empty state instead of the all-base calendar (T-37): the calendar, legend and total card are hidden, while the selector, arrows, date label and pending banner stay.
16. **Day view and Day Detail (T-31).** The Day view now lists the day's completed sessions below the summary and breakdown, oldest first. Each row shows `Plan > Subject`, the 12-hour time range, duration, a one-line note, the existing MANUAL / NEEDS REVIEW badges and the exact `continues past day end` caption when the session crosses the study-day boundary; tapping opens Session Detail. Day Detail (`/day/yyyy-MM-dd`) repeats the day total and session count, draws a stacked plan > subject bar with a matching legend (duplicate labels disambiguated), lists the same sessions chronologically and supports the same tap-through. Week bars and Month cells open this route. Invalid date keys fall back to today's study day; empty days show `0m`, `0 sessions` and the shared `No sessions on this day.` state with one **Add a session** action that opens plain manual add (no date prefill); loaded days remain read-only and have no Add action. One pure `DayDetailBuilder` projects the total, bar segments and rows from the same `StatsCalculator` one-day window, so they cannot disagree.
17. **Totals everywhere (T-32).** Plans and subjects now show real studied time instead of the `0m` placeholders. Every COMPLETED session (including `needs_review`, including archived plans/subjects, excluding RUNNING/PAUSED) feeds one shared lifetime stream; the pure `EntityTotals` derives plan totals, subject totals, the per-plan `No subject` bucket and the all-time total through the existing `StatsCalculator`. Library cards, the Plan Detail header, Subject Detail and the Subject Picker headers watch the same family, so one plan cannot show two numbers; Plan Detail adds a seven-day plan sparkline, and Subject Detail lists its ten newest COMPLETED sessions (tap opens Session Detail). Loading or failure shows `–` and keeps the previous value during a refresh; a genuinely unstudied plan shows `0m`. `test/features/dashboard/totals_consistency_test.dart` proves the Library numbers equal the StatsCalculator result for a Month range covering every session, and stay equal after an edit and a delete.
18. **Filters (T-33).** Log has All / Plan / Subject / Date chips. A filter is one plan or one subject, never both; a subject implies and displays its plan, and archived plans/subjects stay selectable with an `Archived` tag. The date chip uses an inclusive study-day range with Material's date-range picker and respects `day_start_minutes`. Stats has the same chips without Date. Pickers are bottom sheets that commit on tap and show loading/error/empty states. A filtered empty list shows the shared `No sessions match these filters.` with one **Clear filters** action; Log and Stats (including Month) use the shared filtered state. Changing a Log filter resets paging and returns to the top, and Day Detail shows a read-only `Filtered: Plan > Subject` label. A cross-screen test proves the filtered Log rows and filtered Stats totals agree.
19. **Settings (T-34).** The real Settings screen replaces the T-07 placeholder. It groups the rows under `Study day`, `Appearance`, `Focus`, `Session handling` and `More`. Day starts at uses Material's 12-hour time picker, shows the exact hint `Sessions count toward the day they start.`, and asks `Change day start?` / `This will regroup your existing history.` before writing; cancelling leaves the value alone and picking the same time is a no-op. Theme offers System/Light/Dark and applies app-wide immediately through `themeModeProvider`; Keep screen on and Show timer notification write their existing repository flags. The notification row always shows the stored value, but on Android 13+ with the runtime permission denied it is disabled with `Allow notifications for StudyMate in system settings to use this.`; unknown permission is treated as enabled so the row never flashes disabled while the platform query runs. Unfinished threshold, Auto-stop and Minimum session length are preset choice dialogs; auto-stop and minimum length include `Off`, and a stored value outside the presets is still shown and selected. Manage Plans and Subjects pushes the Library. About shows `StudyMate` and `Version x.y.z (build)` from `package_info_plus`, and hides the version while package info loads or fails. The CSV row is present (T-35); it shows the export icon and subtitle, disables while exporting, and reports success or a generic failure without exposing a path.
20. **CSV export (T-35).** Settings > `Export all logs (CSV)` builds a UTF-8 CSV with a header and every COMPLETED session (plan, subject, start/end, duration, paused minutes, note, source). It fetches rows in one query, writes atomically to a temporary file, prunes the previous export, and opens the Android share sheet. A busy state prevents a second export; success and failure use the exact snackbar copy, failure never shares a partial file, and a zero-session export shows `No sessions to export yet.` without opening the share sheet.
21. **Onboarding (T-36).** A fresh install starts at Welcome (`Track your study time, calmly.`) instead of Today. Step 2 optionally creates the first plan and subject with the shared 10-swatch picker, validating 1-40 characters and duplicate names inline; step 3 picks the day start with the same 12-hour picker and hint as Settings. Next/Back move through the steps, Skip works on every step, and Finish writes plan, subject, last-used ids, day start and `onboarding_done` in one transaction before going to Today. On later launches the gate leaves Today and deep links alone.

### What is not available yet

- Dashboard visuals: the Week chart (T-29), Month heatmap (T-30), Day session list and Day Detail (T-31), the Library/Plan/Subject totals and plan sparkline (T-32), the Log/Stats filters (T-33) and the Day segment timeline (T-38) are built. The Stats data layer and summary/breakdown UI are complete (T-27/T-28).
- On-device validation of the signed release (the T-39/T-40 manual checklists); the release build itself is done.
- Device-level validation of onboarding, CSV sharing, notifications, process death and layout.
- Device-level verification of notifications, process death, wakelocks, swipe actions and layout.

---

## 2. Product scope and hard constraints

### In scope (MVP)

Plans and subjects; timer with pause/resume; session logs; manual entry; editing; unfinished-session recovery; dashboard; settings; first-run onboarding; CSV export; local storage.

### Explicitly out of scope

Accounts/login, following/sharing, backend/cloud sync, goals, streaks, leaderboards, Pomodoro, iOS/web, home-screen widgets, localisation beyond English, and edit history (edits overwrite; only the short Undo exists).

### Non-negotiable constraints from the specification

- Local-first: on-device SQLite only; **never add the INTERNET permission or any network call**.
- Android only; `minSdk 26`; latest stable target SDK.
- All timestamps are **UTC epoch milliseconds** (INTEGER). Local time is used only for display and study-day bucketing.
- UUID v4 string ids; every table has `created_at` and `updated_at` for future sync readiness.
- At most one active (RUNNING or PAUSED) session. Sessions never overlap. Hierarchy is exactly two levels. Subject is optional.
- Duration is never stored or typed; it is the sum of segment lengths.
- Time pickers use minute precision (seconds set to 0); the timer itself records exact milliseconds.
- Domain code has no Flutter imports; no business logic in widgets.
- All colours, sizes and fonts come from design tokens; only `lib/core/theme/tokens.dart` contains `Color(0x...)` literals.
- Fonts are bundled assets; no runtime font download.

Specification precedence: `docs/01-functional-spec.md` wins for data, rules, behaviour and validation; `docs/02-theme-and-ui.md` wins for layout, navigation, copy and visuals. If they conflict, the specs say to stop and ask the owner rather than guess.

---

## 3. Tech stack

| Area | Choice / pinned version |
| --- | --- |
| Framework | Flutter 3.47.9 stable, Dart 3.13.7; SDK constraint `^3.13.7` |
| State management | `flutter_riverpod` 3.5.0 |
| Database | `drift` 2.35.4, `drift_flutter` 0.3.1, SQLite with WAL |
| Navigation | `go_router` 18.1.4 |
| Notifications | `flutter_local_notifications` 23.0.1 |
| Keep screen awake | `wakelock_plus` 1.8.2 |
| Dates / ids / icons | `intl` 0.20.3, `uuid` 4.6.0, `material_symbols_icons` 4.2960.0 |
| Charts | `fl_chart` 1.3.1 (Stats Week stacked bars) |
| Sharing | `share_plus` 13.3.1 (CSV export share sheet) |
| Platform utilities | `path_provider` 2.1.6, `package_info_plus` 10.2.2 (About version), `device_info_plus` 13.x |
| Test / codegen | `flutter_test`, `mocktail` 1.0.5, `timezone` 0.11.2 (tests only), `drift_dev` 2.35.3, `build_runner` 2.17.1 |
| Lints | `flutter_lints` 6.x plus `strict-casts`, `strict-inference`, `strict-raw-types` |

T-27 through T-38 add no package: the dashboard data layer is plain Dart plus Drift streams, the Stats shell, Month heatmap, filter UI, Settings screen, onboarding and empty states use Material widgets, design tokens and the existing providers, T-29 uses the already-pinned `fl_chart` 1.3.1, T-33 uses Material's date-range picker, T-34 uses the already-pinned `package_info_plus` for the About version, T-35 uses the already-pinned `share_plus`/`path_provider` for the CSV share sheet, T-36 uses the existing colour picker, repositories and router, T-37 uses only existing tokens and widgets, and T-38 adds no package (the pulsing ring and timeline are custom widgets; the Week chart still uses the pinned `fl_chart`).

### Android configuration

- Application id: `com.hasibul.studymates` (a suggestion from the spec; the owner has not confirmed it for publishing). It was kept unchanged when the app was renamed to StudyMate so existing installs and on-device data survive; the launcher label, in-app copy and docs use StudyMate.
- `minSdk = 26`; `compileSdk = 37` (required by `flutter_local_notifications` 23.x); `targetSdk` follows Flutter's latest stable default.
- Core-library desugaring enabled with `desugar_jdk_libs:2.1.4`.
- Release manifest permissions: `POST_NOTIFICATIONS`, `VIBRATE` and the signature-level app-private `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. There is no INTERNET permission.
- The `ActionBroadcastReceiver` from `flutter_local_notifications` is registered for notification action buttons.
- Release builds use the upload keystore from the git-ignored `android/key.properties` (never debug signing); missing signing material fails the build with a clear message. R8 minification and resource shrinking stay on, with app rules in `android/app/proguard-rules.pro` and the icon keep in `res/raw/keep.xml`.
- Environment workarounds: `ndkVersion` is pinned to `30.0.16248370` because the expected 28.2 NDK on this machine is a broken stub; `kotlin.incremental=false` because the Kotlin incremental compiler fails when the project (`D:`) and pub cache (`C:`) are on different drives. Both are documented deviations to remove when the machine/SDK is repaired.
- Bundled fonts: Plus Jakarta Sans (headings/display), Inter (body), Noto Sans Bengali (so Bangla notes render).

---

## 4. Repository layout

```text
docs/                     specifications, ticket plan, live progress, manual test notes
docs/01-functional-spec.md
docs/02-theme-and-ui.md
docs/03-implementation-tickets.md
docs/progress.md          live status + per-ticket notes and verification records
drift_schemas/            exported schema JSON (v1)
lib/
  core/
    db/                   Drift tables, AppDatabase, generated code, connection/location
    domain/time/          DateOnly, StudyDay, CalendarMonth, ZoneRules, duration formatting
    filters/              shared Log/Stats filter model, Drift predicate, providers, bar and sheets (T-33)
    id/                   UUID helper
    lifecycle/            app lifecycle provider
    router/               GoRouter, routes, destinations
    services/             haptics and wakelock abstractions
    theme/                tokens, light/dark themes, text styles, colours
    time/                 Clock typedef and minute precision helper
    widgets/              app shell, mini timer slot, undo host, placeholders
  features/
    plans/{data,domain,presentation}/
    timer/{data,domain,presentation}/
    logs/{data,domain,presentation}/
    recovery/{data,domain,presentation}/ pending detection + banner; recovery rules; Set end time
    dashboard/{data,domain,presentation}/  stats ranges, calculator, Drift query, providers, Stats shell, Week chart, Month heatmap, Day sessions and Day Detail (T-27 to T-31)
    settings/{data,domain,presentation}/
    onboarding/{data,domain,presentation}/  three-step first-run flow, one-transaction repository, typed router gate (T-36)
test/                     unit, widget and in-memory-Drift integration tests
tool/                     timeout wrapper helpers
assets/fonts/             bundled font files and licences
```

Every feature follows the same layering:

- `domain/`: entities, repository interfaces, pure rules and calculations. No Flutter imports (enforced by a test that scans every `lib/**/domain/` directory).
- `data/`: Drift repositories, row mappers, platform gateways, provider wiring.
- `presentation/`: screens, widgets, Riverpod controllers/providers. Widgets render; controllers and repositories decide.

---

## 5. Architecture and cross-cutting design

### 5.1 App bootstrap

`lib/main.dart` opens the real database (`AppDatabase(openAppConnection())`), overrides `appDatabaseProvider`, and runs `StudyMateApp` inside a `ProviderScope`. The app:

- listens to the lifecycle provider and the active-session stream from startup so a session is restored silently on launch, and runs the T-26 launch/resume sequence (restore -> auto-stop -> pending) from a post-frame callback on cold start and from the resume lifecycle callback;
- keeps the notification coordinator alive so every timer/setting/permission change resyncs the notification;
- wraps `MaterialApp.router` in a `TimerExternalChangeListener` (background-isolate signals) and a `UndoSnackbarHost` (global five-second Undo snackbar);
- uses the custom `lightTheme` / `darkTheme` with the current `ThemeMode`.

### 5.2 Navigation

`go_router` with a `StatefulShellRoute.indexedStack` and three branches: **Today**, **Log**, **Stats**. The fourth bottom-nav slot is deliberately reserved for the future Friends layer and is not built. The gear icon is available on all three tabs and pushes Settings.

Root-navigator routes sit above the shell: `/launch`, `/onboarding`, `/focus`, `/end-time/:sessionId`, `/session/new`, `/session/:sessionId`, `/day/:date`, and the nested library chain `/library` -> `/library/plan/:planId` -> `/library/plan/:planId/subject/:subjectId`. Focus is a root route so the mini bar never appears on it. `/launch` is a neutral scaffold shown only while the first settings read is loading; the router's redirect then sends a fresh install to `/onboarding` and an onboarded install to `/today`, without recreating the router.

### 5.3 Database and transactions

Single Drift database with schema version 1 and five tables (details in section 6). `AppDatabase` seeds the default plan `General` on creation and applies the shared connection PRAGMAs in `beforeOpen`, so in-memory test databases behave like the real file.

`lib/core/db/database_location.dart` is the only place that knows the database name/path/pragmas. Both the UI connection and the background-isolate connection use the same constants and the same file resolution:

- `PRAGMA journal_mode = WAL`
- `PRAGMA foreign_keys = ON`
- `PRAGMA busy_timeout = 5000`

The main connection uses `driftDatabase` with `DriftNativeOptions`; the background isolate uses a plain `NativeDatabase(File, setup:)` on the same file. There is deliberately no `shareAcrossIsolates`, and Drift streams do not cross isolates. WAL plus the busy timeout serialise the two connections.

Every multi-row/business write runs in one Drift transaction and re-reads/re-checks invariants before committing. A failed validation or a duplicate id rolls back to a byte-identical database. There is no migration step yet because schema version 1 is the first schema; the upgrade skeleton is in place.

### 5.4 Time, clock and study days

- `typedef Clock = int Function()` with `systemClock()` in `lib/core/time/clock.dart`; repositories and controllers take a clock so tests can control "now".
- `ZoneRules` abstracts local-time conversion: `DeviceZone` in production, `TzZoneRules` (package `timezone`) in tests. All wall-clock conversion and day bucketing goes through it, including daylight-saving days.
- `DateOnly` is a date without a zone and uses `DateTime.utc(y, m, d + n)` for `addDays`, so it is DST-immune.
- A session belongs wholly to the study day of its `started_at`. It is never split across days. Grouping is computed at read time from `started_at` and the current `day_start_minutes`, so changing that setting re-buckets all history without rewriting rows.
- `StudyDay.studyDayOf` subtracts the day-start minutes in wall-clock fields; `StudyDay.studyDayRange` builds both range ends from local date/time components (not "start + 24h"), so a DST day can be 23 or 25 hours.

### 5.5 Validation and errors

All user-facing rule failures use `ValidationCode` (`lib/features/timer/domain/validation_error.dart`) with the exact copy from spec section 15. A validation function returns only the **first** failure. The original spec codes are `E_END_BEFORE_START`, `E_FUTURE`, `E_OVERLAP`, `E_NO_TIME`, `E_ACTIVE_EXISTS`, `E_NAME_EMPTY`, `E_NAME_TAKEN`, `E_HAS_SESSIONS`. The implementation adds codes the spec did not cover: `E_SEGMENT_ORDER`, `E_NOTE_TOO_LONG`, `E_SESSION_NOT_COMPLETED`, `E_SUBJECT_PLAN_MISMATCH`, plus repository-level `E_NOT_FOUND`, `E_DEFAULT_PLAN` and `E_PLAN_ARCHIVED`.

`E_OVERLAP` is rendered as `This overlaps your session on {date}, {start}-{end}.` with an injected zone and clock. Touching endpoints do **not** overlap. A time equal to `now` is valid; strictly later is `E_FUTURE`.

### 5.6 Theme and design tokens

Custom Material 3 light and dark `ColorScheme`s built from `lib/core/theme/tokens.dart`: a full colour palette, 10 fixed subject colours (Indigo, Teal, Coral, Amber, Sky, Rose, Lime, Violet, Slate, Orange), spacing, radii, touch targets, sheet height fraction, button sizes and later ticket-specific tokens. `app_theme.dart` composes the schemes and text themes; `text_styles.dart` holds the named text roles.

`themeModeProvider` maps the stored `theme_mode` setting to Flutter's `ThemeMode` and `MaterialApp` watches it, so System/Light/Dark applies immediately; while settings load or after a read error it stays on System, which matches the repository default. The only visible edge is the first frame before the settings stream emits.

---

## 6. Data model

Schema version 1, all timestamps UTC epoch milliseconds, all ids UUID strings.

| Table | Columns |
| --- | --- |
| `plans` | `id` PK, `name`, `color` (ARGB int), `icon` (key), `is_archived`, `is_default`, `created_at`, `updated_at` |
| `subjects` | `id` PK, `plan_id` FK -> plans RESTRICT, `name`, `color` (nullable ARGB override), `is_archived`, `created_at`, `updated_at` |
| `sessions` | `id` PK, `plan_id` FK -> plans RESTRICT, `subject_id` nullable FK -> subjects RESTRICT, `started_at`, `ended_at` nullable, `status` RUNNING/PAUSED/COMPLETED, `source` TIMER/MANUAL, `note` nullable max 280, `needs_review`, `created_at`, `updated_at` |
| `session_segments` | `id` PK, `session_id` FK -> sessions CASCADE, `start_at`, `end_at` nullable (null = open), `created_at`, `updated_at` |
| `settings` | `key` PK, `value` TEXT nullable, `created_at`, `updated_at` |

Case-insensitive uniqueness is enforced in SQL: one unique index on `lower(plans.name)` across all plans including archived, and one on `(subjects.plan_id, lower(subjects.name))`. Sessions have indexes on `started_at` and `status`; segments have indexes on `(session_id, start_at)` and `start_at`. Foreign keys are ON.

### Invariants (enforced in repository transactions)

| ID | Invariant |
| --- | --- |
| I1 | At most one session is RUNNING or PAUSED. |
| I2 | Segments are ordered and non-overlapping; every closed segment has start < end. |
| I3 | RUNNING has exactly one open last segment; PAUSED has no open segment; COMPLETED has no open segment and an end. |
| I4 | `started_at` equals the first segment start. For COMPLETED, `ended_at` equals the last segment end. Active sessions have `ended_at` null. |
| I5 | Duration is the sum of `(end_at - start_at)`; an open segment uses now. It is never stored. |
| I6 | No two sessions overlap. A session occupies `[started_at, ended_at]`; an active one occupies `[started_at, now]`. |
| I7 | A session's subject belongs to the session's plan. |

### Settings keys and defaults

`day_start_minutes = 0`, `unfinished_threshold_hours = 8`, `auto_stop_hours = 0` (off), `min_session_seconds = 60`, `last_plan_id`, `last_subject_id`, `theme_mode = system`, `keep_screen_on = true`, `show_timer_notification = true`, `onboarding_done = false`, plus two internal flags: `notification_permission_asked` and `notification_hint_dismissed`.

Missing rows mean "use the default"; defaults are never written. Reads are total and fall back to the default on malformed values; writes validate first and throw `InvalidSettingException` without touching the database. `last_plan_id`/`last_subject_id` have no foreign key and are treated as stale by consumers if the row is gone.

Seed on first launch: one plan named **General**, `is_default = true`, colour Indigo `0xFF5B5BD6`, icon `book`. The default plan can be renamed but not archived or deleted.

---

## 7. Timer and session state machine

| From | Action | To | Effect |
| --- | --- | --- | --- |
| none | start(plan, subject?) | RUNNING | Create a TIMER session with one open segment at now. Reject if an active session exists. Save last-used plan/subject. |
| RUNNING | pause | PAUSED | Close the open segment at now. |
| PAUSED | resume | RUNNING | Open a new segment at now. |
| RUNNING | stop(note?) | COMPLETED | Close the open segment at the **Stop-press instant**, set `ended_at` to it. |
| PAUSED | stop(note?) | COMPLETED | Ignore the stop instant; set `ended_at` to the end of the last segment (the pause time). |
| RUNNING/PAUSED | discard | deleted | Delete the session; segments cascade. Frontend asks for confirmation. |
| RUNNING | launch/resume auto-stop | COMPLETED | Implemented (T-26). If `auto_stop_hours > 0` and `now - open segment start > limit`, close the open segment at `open segment start + limit`, set `ended_at` to that instant and `needs_review = true`. PAUSED and COMPLETED are never auto-stopped. |
| RUNNING/PAUSED | recover(endAt) | COMPLETED | Implemented (T-25). Sets `ended_at` to the recovered end; closes/extends/trims or discards the open/last segment as needed and drops later segments. PAUSED defaults to the exact pause instant; RUNNING defaults to the current minute. |

The pure transition functions live in `lib/features/timer/domain/timer_transitions.dart`; the pure recovery planner lives in `lib/features/recovery/domain/recovery_rules.dart`, and the pure auto-stop rule in `lib/features/recovery/domain/auto_stop.dart`. Recovery is reused by the live preview and the transactional write. Persistence lives in `DriftTimerRepository` and `DriftRecoveryRepository`, which run each transition in a transaction and assert I1-I4 (recovery also re-checks the computed duration, and auto-stop re-reads the session and asserts the resulting completed state) before commit. `start` also checks I6/I7 and writes the last-used setting in the same transaction; recovery never writes the last-used plan/subject.

Elapsed time is always `sum(closed segment lengths) + (now - open segment start)`; it is recomputed from the database while a timer widget is visible. There is no running counter as the source of truth. The ticker is Riverpod `autoDispose`, so it stops when no timer UI listens, and it freezes while PAUSED.

---

## 8. Implemented work, phase by phase

Ticket IDs below are the implementation tickets in `docs/03-implementation-tickets.md`. Each completed ticket had its acceptance items met, `flutter analyze` clean, tests passing, a tick in `docs/progress.md`, and a commit named after the ticket. `docs/progress.md` contains the detailed per-ticket decisions, deviations and verification counts.

### Phase 0 — Foundation (complete)

| Ticket | Result |
| --- | --- |
| T-01 | Flutter project scaffolded for Android, package `com.hasibul.studymates`, `minSdk 26`, app label StudyMate, strict lints, no INTERNET permission, git initialised. |
| T-02 | All runtime/dev packages added and pinned; feature-first folder structure; `ProviderScope`; domain-purity test. |
| T-03 | Design tokens, custom light/dark Material 3 themes, bundled fonts, text styles, subject palette; theme tests. |
| T-04 | Drift schema v1 with the five tables, indexes, converters, WAL/foreign-key PRAGMAs, `General` seed, connection tests, exported `drift_schemas/drift_schema_v1.json`. |
| T-05 | Pure time/validation core: `DateOnly`, `StudyDay`, `ZoneRules`/`DeviceZone`, duration formatters, `SessionValidator`, overlap/ordering/future checks, DST and day-start tests; extra `E_SEGMENT_ORDER` code. |
| T-06 | Typed settings repository: defaults, bounds, total reads, validated writes, last-used pair write, notification flags and one-shot readers for the background isolate. |
| T-07 | App shell with three-tab `StatefulShellRoute`, all routes and placeholder screens reachable, settings action, back-button behaviour, router tests. |
| T-07b | Renamed the hierarchy from Project to Plan throughout code, tables, settings keys and tests without changing behaviour. |

### Phase 1 — Plans and Subjects (complete)

| Ticket | Result |
| --- | --- |
| T-08 | `PlanRepository` and `SubjectRepository` interfaces plus Drift implementations: case-insensitive name uniqueness, trim/1-40 validation, archive rules, default-plan protection, delete blocked when sessions exist, subject colour override, move subject with conflict handling. |
| T-09 | Library screen: plan cards (colour dot, name, subject count, current total), archived toggle, Add/Edit sheet with name, 10-swatch colour picker, parent plan for subjects, delete-vs-archive flow, error message mapping, empty/loading/error states. |
| T-10 | Plan Detail and Subject Detail: live-by-id streams, subject list, archive/edit actions, move-subject sheet, delete flow, breadcrumb navigation, edge-case and end-to-end tests. |

The Phase 1 totals placeholders (Library/Plan/Subject `0m`, the empty 7-day sparkline and the empty Subject Detail Recent Sessions card) were replaced by T-32; see section 10.15.

### Phase 2 — Timer core (complete)

| Ticket | Result |
| --- | --- |
| T-11 | Timer repository and pure state machine: start/pause/resume/stop/discard, segment persistence, one-active-session rule, overlap checks, last-used setting write, watch-active stream, completed-session range queries. |
| T-12 | Riverpod timer providers and elapsed time: active-session stream, one-second autoDispose ticker, derived elapsed/paused totals, stop flow; clock reused from `core/time`. |
| T-13 | Subject Picker bottom sheet: search, Recent chips from real sessions, collapsible plan groups with colours, optional subject, archived filtering, "+ New subject" via the existing sheet; pure picker logic; new read-only `watchRecentSelections` and `watchAllSubjects`. |
| T-14 | Today screen: time-based greeting, date, study-day total and stacked bar, start card with last-used chip, active card that opens Focus, today's sessions list, empty/loading/error states, one-time notification permission hint, study-day rollover on resume. |
| T-15 | Focus Screen: full-screen clock (tabular digits), pulsing/static ring, Pause/Resume/Stop, note (280), wakelock according to setting, minimize; Stop Summary sheet with studied duration, start/end/paused line, optional subject change, note, Save/Keep going/Discard confirmation, short-session notice. Stop is frozen at press time; `TimerRepository.stop` accepts a selection and a stop instant and writes atomically. |
| T-16 | Mini timer bar above the bottom nav on Log and Stats only: `Plan > Subject`, live elapsed, opens Focus, hidden when no active session, one semantics node, tabular figures. |
| T-16b | `show_timer_notification` setting added end-to-end (key, default, repository accessors, tests). |

### Phase 3 — Notification (complete, device checks pending)

| Ticket | Result |
| --- | --- |
| T-17 | Timer notification: one `study_timer` channel/id, RUNNING with Android chronometer (`when = now - elapsed`), PAUSED with elapsed text, Pause/Stop or Resume/Stop actions, tap opens Focus when a session is active, permission request/hint flow, setting respected. A single `TimerNotificationService.sync` is the only post/update/cancel path; it reads the setting from the database on every call and serialises calls. |
| T-18 | Notification actions in a background isolate: `@pragma('vm:entry-point')` handler, separate SQLite connection with the same pragmas, testable `NotificationActionRunner` (repository transition -> one notification sync -> UI signal), `IsolateNameServer` cross-isolate signal, UI listener + `resumed` refresh using `notifyUpdates`, Android manifest wiring, manual test plan. |

Accepted gap D1: **Stop from the notification** completes immediately at the tap instant with no note, and it does not apply the minimum-session rule or the discard choice. This is intentional and documented, not a handler bug; foreground Stop keeps those rules.

### Phase 4 — Logs and editing (complete)

| Ticket | Result |
| --- | --- |
| T-19 | Log screen: paged query (`limit + 1`, 50 per page), grouping by study day newest-first, per-day totals, incomplete detection, `MANUAL` / `NEEDS REVIEW` / `Still running or missing end` badges, relative Today/Yesterday labels, 12-hour times, lazy loading near the end, empty and error states. Rows open Session Detail; FAB opens manual add. |
| T-20 | Segment edit rules (domain + repository): immutable snapshots, `EditRules.validate`, merge-adjacent, whole-session overlap check excluding self, plan/subject ownership, note trimming/280, completed-only editing, one transaction for session + segments, re-validation after write, injected clock/id, `SessionEditException` with conflicting range. |
| T-21 | Session Detail / Edit screen: read-only header (subject picker disabled for active sessions), derived study date, auto-summed duration, collapsible segment summary, per-segment rows, material date/time pickers at minute precision, add/delete segment, pause rows with remove, dirty-back confirmation, save/delete, study-day "Moves to ..." note, missing-end banner for active sessions. |
| T-22 | Manual add session: create mode of the same screen, defaults to last used plan/subject only as a starting pair, 30-minute range ending at the floored minute, one COMPLETED MANUAL segment, optional subject, no discard prompt on back, "Session added" confirmation, create-mode repository validation. |
| T-23 | Undo snackbar: one app-wide pending snapshot with a monotonic token, pre-write snapshot read in the same transaction, five-second snackbar with Undo, transactional restore of every session column and all segments including ids/timestamps, re-check of ownership/one-active/overlap, double-tap safety, failure snackbar, host in `MaterialApp.builder`. |

### Phase 5 — Recovery (complete)

| Ticket | Result |
| --- | --- |
| T-24 | Pending detection and banner: pure `isPending` uses the open segment start for RUNNING and the last segment end for PAUSED, with a strict `>` threshold comparison and defensive false results; an autoDispose provider re-evaluates on session/threshold/lifecycle changes and a 60-second tick; one reusable banner slot is shown at the top of Today and Stats, formatted from the session start through the injected zone, and pushes `/end-time/:id`. |
| T-25 | Set end time and recovery: pure `RecoveryRules.plan` produces changed/dropped segments, `ended_at` and duration with the §8.5 rules and the validation order `E_NOT_FOUND` -> `E_SESSION_NOT_ACTIVE` -> `E_FUTURE` -> `E_END_BEFORE_START` -> `E_NO_TIME` -> `E_OVERLAP`; `DriftRecoveryRepository` watches details, previews through the same rules, and commits the session/segments in one transaction with a final I2/I3/I4 and duration re-check. The screen shows plan > subject, start/pause and an exact pause default, a live result/study-day preview, a 12-hour date/time picker pair, one-tap **Finish session** for PAUSED, the long-session hint, exact inline errors and a confirmed permanent **Discard session**. Reachable from the pending banner, the Log warning badge (48 dp target) and Session Detail; recovery/discard cancels the timer notification and clears the banner. |
| T-26 | Launch and resume sequence and auto-stop: on every cold start and resume, silently restore the active session, then (only when `auto_stop_hours > 0`) complete a RUNNING session whose open segment is longer than the limit, closing the segment at `open segment start + limit` with `needs_review = true`, then re-evaluate the pending banner. Steps are independent and error-tolerant; triggers coalesce; the banner provider is gated while the sequence runs; the notification is cancelled through the existing sync. No prompt, snackbar or Undo. |

### Phase 6 — Dashboard (complete)

| Ticket | Result |
| --- | --- |
| T-27 | StatsCalculator and range queries: `CalendarMonth`; `StatsRangeWindow`/`StatsRangeResolver` (Day, 7-day Week ending on the selection, calendar Month, DST-exact half-open bounds, `shift` for navigation); `StatsSession`, `StatsResult` and the nested day/plan/subject/longest-session value objects; pure `StatsCalculator` (whole session to its start study day, pre-filled days, ordered plan slices, subject buckets, averages, tie-breaks, defensive rows); `StatsRepository` + `DriftStatsRepository` with one bounded reactive join query (COMPLETED, `[start, end)`, plans/subjects/segments, ordered) and archived rows included; `StatsRequest`/`statsWindowProvider`/`statsResultProvider` so a day-start or zone change re-resolves and re-buckets automatically. 112 tests; data-layer benchmark (2,500 sessions / 5,000 segments: month query 4 ms + calculator 1 ms; full year 53 ms + 9 ms, median of 3). No UI. |
| T-28 | Stats screen shell: reactive `StatsSelection` (Day = today on cold start, a mode switch keeps the date, previous is unlimited, Next is disabled at today); `statsViewModelProvider` maps the T-27 result into sealed `DaySummary`/`WeekSummary`/`MonthSummary`, an ordered plan/subject breakdown, a date label and a refresh flag; fixed header (pending banner, segmented control, arrows, 2 px reload bar) with scrolling content; Day/Week/Month views, plan rows that expand to subjects (`No subject` last), whole-percent largest-remainder bars, mode-specific empty copy with **Add session** (T-37 later replaces this with the shared range empty state and **Start studying**/**Go to today**), loading and error/**Try again**; same-kind reloads keep the previous numbers. 103 new tests; no chart, heatmap, Day session list, Day Detail, filters or Library totals. |
| T-29 | Week view chart: `ChartAxisScale` picks a short rounded minute axis; `WeekChartData.fromStats` projects the Week `StatsResult` into seven calendar days (zero days included) with week-wide plan stack order and derived totals; `WeekBarChart` draws `fl_chart` stacked rods with rounded tops, a soft horizontal grid, 13sp axes, selected-day emphasis, a press tooltip and empty-day background rods; `weekChartDataProvider` derives from the result's own window so same-mode reloads stay consistent; tapping a bar or empty column pushes `/day/yyyy-MM-dd`. 26 new tests; bar totals match the Week cards; no schema/package/route change. |
| T-30 | Month view heatmap: Flutter-free `buildMonthHeatmap` (Monday-first, leading/trailing blanks, 28-31 days, today/future flags, value-equal cells) with integer level scaling where the busiest day is always 4; `heatmapCellColor`/`heatmapTextColor` implement the five-level indigo ramp (level 0 = `surfaceContainerHighest`, level 4 = `primary`, text `onPrimary` at 3+); `MonthHeatmap` draws seven equal columns with 48 dp hit height, weekday headers, a today ring, future dimming, per-day semantics and a `Less ... More` legend; `monthHeatmapProvider` projects the loaded Month result; the Stats screen places the card between the total and the breakdown and reuses the Day Detail route; an empty month keeps the calendar with a one-line message. 31 new tests; no schema/package/route/query change. |
| T-31 | Day view and Day Detail: Flutter-free `DayDetail`/`DayBarSegment` plus `DayDetailBuilder` (one-day `StatsCalculator` window, repository order, `continuesPastDayEnd` for a completed session crossing the day end, plan/subject colours, duplicate-label legend support); reactive `dayDetailProvider` keyed by `yyyy-MM-dd` with invalid-key fallback to today; `DayDetailScreen` date header, total and count, stacked subject bar, chronological `DaySessionTile` rows with the Log badges and exact caption, tap to Session Detail, and exact empty/error/loading states; the Stats Day view gains a `Sessions` section from the same read model; Week/Month taps use the shared `dayDetailDateKey`. 45 new tests; no route/schema/package change. |

| T-32 | Totals wiring: Flutter-free `EntityTotals` (value equality, `fromStats`/`fromSessions`) and `plan_sparkline.dart` (seven study-day buckets, whole session on its start day, `sparklineMax`/`sparklineTotalMs`); `StatsRepository.watchAllCompleted()` and `watchRecentCompletedForSubject(subjectId, limit: 10)` backed by one shared COMPLETED query and a `LIMIT` subquery; `allCompletedSessionsProvider`, `entityTotalsProvider` and the plan/subject/no-subject/sparkline/recent autoDispose families; `formatTotalMs` (`–` while loading or failed, `0m` for a real zero); `StudySparkline` (static `CustomPaint`, plan colour, minimum 40 dp, last-day dot, all-zero baseline, semantics `Last 7 days: ...`); Library cards, `PlanTotalHeader`, `SubjectListTile`, Subject Detail header, `RecentSessionsSection` (newest ten, 12-hour range, tap to Session Detail) and Subject Picker headers now read the providers; `planTotalProvider` and the dead T-13 picker placeholder deleted. 48 net new tests. No schema/package/route change. |
Phase 6 is complete.

### Phase 7 — Settings, polish and release (complete)

| Ticket | Result |
| --- | --- |
| T-33 | Filters for Log and Stats: one value-equal `SessionFilter` with at most one scope (plan or subject) plus an inclusive date-only range; instant `SessionCriteria` built at query time from `day_start_minutes` and the injected `ZoneRules`; one shared Drift predicate used by the Log page query and the Stats window query; `logFilterProvider`/`statsFilterProvider` with stale-id resolution against live plans/subjects; plan and grouped-subject bottom sheets (archived rows labelled, empty/error/loading states); an All/Plan/Subject/Date chip bar on Log and All/Plan/Subject on Stats; filtered empty states with **Clear filters**; paging reset and scroll-to-top on a Log criteria change; a read-only `Filtered:` label on Day Detail; a cross-screen consistency test for no filter, BCS, IELTS, BCS > English, IELTS > English and the archived Old plan (580/310/210/160/210/60 min), per day and per plan, at a 04:00 day start and over a date range. No schema, package or route change. |
| T-34 | Settings screen: `settings_screen.dart` replaces the T-07 placeholder with rows grouped under Study day, Appearance, Focus, Session handling and More. `DayStartTile` opens the Material 12-hour time picker and asks `Change day start?` / `This will regroup your existing history.` before saving; same-time is a no-op and cancel writes nothing. `ThemeModeTile` writes System/Light/Dark through `AppThemeMode`; `themeModeProvider` now derives the live `ThemeMode` from `appThemeModeProvider`, so the app restyles immediately. Keep screen on and Show timer notification use the existing flags; `NotificationSwitchTile` disables the switch and shows the system-settings hint only when the runtime permission applies and is denied, while unknown permission stays enabled. `ValueChoiceTile` opens `showSettingsChoiceDialog` for the unfinished/auto-stop/minimum-length presets (auto-stop and minimum include Off) and keeps a stored out-of-list value visible. Manage Plans and Subjects pushes the Library; About shows StudyMate and `Version x.y.z (build)` from the already-pinned `package_info_plus`, hiding the version while loading. Loading, error + Retry states added. T-35 later adds the CSV row; T-34 itself added no repository, schema, route, package or permission change. |
| T-35 | CSV export: the Settings `Export all logs (CSV)` row and `CsvExportTile` drive a busy-guarded controller, a service, a Drift export repository and a pure encoder/builder. The file has the exact nine-column header, a UTF-8 BOM, RFC-style quoting and formula escaping, and includes only COMPLETED sessions with their plan/subject names (archived rows included). Rows are fetched in one query, the file is written atomically under the app cache and the previous export is removed, then `share_plus` opens the Android share sheet. Failures produce one generic message and never share a partial file; success reports the session count. 56 new tests; no schema, package, route or permission change. |
| T-36 | Onboarding: pure `OnboardingDraft` plus one-transaction `DriftOnboardingRepository`; a `Notifier` controller holds step, draft, inline name errors, busy and save-failure state; a three-step screen (Welcome, optional first plan/subject with the shared swatches, day start) with step dots, Back/Next/Finish, Skip on every step, system-back handling and a double-tap guard. Finish atomically creates the optional plan and subject, sets `last_plan_id`/`last_subject_id`, `day_start_minutes` and `onboarding_done = true`; a failed save rolls back and stays on the step. A typed router gate reads nullable `onboardingDoneOrNullProvider` through one `ValueNotifier` + `refreshListenable`, shows `/launch` while settings load, sends a fresh install to `/onboarding`, and moves onboarding/launch to `/today` when done without touching other deep links. 81 new tests; no schema, package, permission or notification-flow change. |

| T-38 | Visual polish: motion tokens plus reduced-motion helpers; `AnimatedDurationText` count-up for Day/Week/Month totals and the Today total; `PulsingRing` on Focus (1500 ms halo pulse, pause fade, reduced-motion static); 300 ms Week-bar and 250 ms Month-cell animations; a 250 ms Today Start/active swap; the FR-DSH-14 Day timeline (`DayTimelineLayout` + `DayTimelineView`) between the total and the breakdown, with real pause gaps, four hour labels, a chevron + `continues past day end` for a clipped segment and a semantics summary. 48 new tests; no schema, package, route, query, provider contract or setting change. |
| T-39 | Verification pass: every §17 group mapped to tests, the missing subject-repository coverage added (14 tests), the full suite green, the static release manifest checked (no INTERNET) and a year-of-data performance pass inside the 1 s budget. The manual device checklist was written, not run. |
| T-40 | Release build: signing from `android/key.properties` with no debug fallback, label/icon/version confirmed, R8 keep rules added, and universal/split APKs plus an AAB built and inspected. Outputs in the git-ignored `release/`. |
| T-37 | Empty states and SHOULD-item sweep: the shared `EmptyStateCopy`, `AppEmptyState`, `AppErrorState` and `AppLoading` replace the ad-hoc empty/loading/error UI on Library, Plan Detail, Subject Detail, the Subject Picker, Today, Log, Day Detail, Stats and the CSV export row. Empty actions are wired (Today **Add a past session**, Log **Add a session**, Day Detail plain manual add, picker **New subject**, Stats **Start studying** / **Go to today**, export snackbar). Empty Stats ranges hide their cards, chart, heatmap and breakdown while keeping navigation and the pending banner. The SHOULD audit records FR-DSH-14 as T-38 and the FR-PLN-2 icon picker as consciously skipped. |

Phase 7 is complete: T-33 through T-40 are done. Device validation remains the owner's.

---

## 9. Screen-by-screen status

| Screen | Status | Notes |
| --- | --- | --- |
| Onboarding | Implemented (T-36) | Three steps with step dots, Back/Next/Finish, Skip on every step, optional plan+first subject (shared swatches, inline validation), day-start picker, one-transaction save, save-failure snackbar, 48 dp targets and 1.3 text-scale layouts. `/launch` gates the first settings read; `onboarding_done` redirects. |
| Today | Implemented | Greeting, total + stacked bar, pending-session banner, start/active card, sessions list with a shared empty state and **Add a past session**, permission hint. |
| Subject Picker | Implemented | Search, recents, plan groups with lifetime totals, optional subject, add subject; shared loading/error states, a full-picker empty state and an inline per-plan no-subjects hint. |
| Focus Screen | Implemented | Real timer, wakelock, ring, note, pause/resume/stop. |
| Stop Summary | Implemented | Note, subject change, save/keep going/discard, short-session notice. |
| Log | Implemented | Grouping, totals, badges, lazy loading, All/Plan/Subject/Date filter chips with picker sheets and the shared filtered empty state; changing the filter resets paging and scrolls to the top. Empty log shows **Add a session**; the warning badge opens Set end time; no pending banner. |
| Session Detail / Edit | Implemented | Segment editing, validation, delete, manual create mode. The missing-end banner opens the real Set end time screen. |
| Stats | Implemented (T-28 to T-33, T-37) | Day/Week/Month selector, previous/next with a today clamp, date label, summary cards, Day session list with tap-through to Session Detail, Week stacked bar chart with plan legend/tooltip/day tap-through, Month calendar heatmap with today ring/legend/day tap-through, expandable plan/subject breakdown with percentage bars, All/Plan/Subject filter chips, pending banner, shared loading/error states and shared filtered/range empty states. Empty ranges hide the cards, chart, heatmap and breakdown; the action is **Start studying** or **Go to today**. |
| Day Detail | Implemented (T-31, T-33, T-37) | Date header and day total/count, a read-only `Filtered:` label when the Stats scope is active, stacked plan > subject bar with legend, chronological completed sessions (tap to Session Detail), exact `continues past day end` caption, shared loading/error states with retry, shared filtered state and an empty state with **Add a session** (plain manual add, no date prefill); invalid keys fall back to today. |
| Library | Implemented | Plan cards with real subject count and lifetime total; shared loading/error states, no-plans state and an archived-only hint. |
| Plan Detail | Implemented | Live plan/subjects, actions; lifetime total and seven-day sparkline, subject rows with totals, shared loading/error states and the shared no-subjects state. |
| Subject Detail | Implemented | Colour, actions, move, delete; lifetime total and the ten newest sessions (tap to Session Detail), shared loading/error states and a shared no-sessions state. |
| Add/Edit Plan or Subject | Implemented | Shared bottom sheet with colour swatches and parent-plan picker. |
| Settings | Implemented (T-34) | Study day (time picker + regroup confirmation), Appearance (System/Light/Dark), Focus (keep screen on, timer notification switch with permission-disabled state), Session handling (unfinished threshold, auto-stop, minimum length preset dialogs), More (Manage Plans and Subjects, About version). Loading/error/Retry states. CSV export row (T-35). |
| Set end time | Implemented (T-25) | Plan > subject, start/pause, default end, date/time pickers, live duration/study-day preview, exact validation copy, one-tap Finish for PAUSED, confirmed Discard, friendly already-finished state. |
| Pending session banner | Implemented (T-24) | Today and Stats; title uses the local session start, is non-dismissible, and opens the real Set end time screen. |
| App launch / resume | Implemented (T-26) | No screen: silent restore, auto-stop of an expired RUNNING session, pending re-check; one sequence at a time. |
| CSV export | Implemented (T-35, T-37) | Settings row with busy state, one-query export of COMPLETED sessions, BOM + escaped CSV, atomic temp file and Android share sheet; success/failure snackbars and `No sessions to export yet.` for a zero-session export. |

---

## 10. Important implementation details worth knowing

### 10.1 The timer cannot be corrupted by a kill

Nothing keeps elapsed time in a variable that must survive. The session and its segments are always in SQLite; the displayed clock is a derived stream that ticks once per second while visible. After a kill/reboot, the app reads the open segment and recomputes. Tests simulate restart by reopening an in-memory/real Drift database. This is the central design decision of the app.

### 10.2 Segment model instead of a paused-seconds field

A pause is the gap between two segments. This gives exact pause times for the editor, the dashboard timeline and `Paused 35m` summaries, and makes duration derivable. Editing is segment-level: extend/trim by changing segment endpoints, add a segment for untracked time, delete a segment, or merge adjacent segments to remove a pause.

### 10.3 Editing is transactional and re-validated

`DriftSessionEditRepository` loads the session and segments, captures the previous snapshot, checks plan/subject existence and I7, fetches overlap candidates with a bounded query, runs `EditRules.validate`, updates the session row, replaces segment rows, then re-reads and asserts I2/I3/I4. Any throw rolls back everything. Only COMPLETED sessions are editable; active sessions are read-only. A manual session has no stored prior state, so manual add is not undoable.

### 10.4 Undo is a snapshot restore, not an inverse operation

Before a successful edit/delete, the repository reads a full `SessionSnapshot` (every session column plus all segments with their ids and timestamps). Undo calls `restoreSession`, which re-inserts the row and segments in one transaction and re-checks ownership, the one-active-session rule and overlap with other sessions. It can legitimately fail if the world changed in between (for example a new overlapping session); the user then sees `Couldn't undo. Your logs were left as they are.` A pending Undo is not persisted across process death, and only one exists app-wide.

### 10.5 Notification is one shared, serialised sync

`TimerNotificationService.sync(db)` is the only place that posts, updates or cancels the timer notification. On each call it reads `show_timer_notification` fresh from that database, reads the active session and permission state, runs a pure planner (`CancelNotification`, `ShowRunning`, `ShowPaused`), then calls the gateway. Calls are chained so an older call cannot overwrite a newer state. Errors are logged and swallowed: notification failure never blocks tracking.

The background action path is: platform callback -> `NotificationActionRunner` -> repository transition at the captured tap instant -> one `sync` -> best-effort `IsolateNameServer` signal. The UI isolate listens for the signal and calls `notifyUpdates({sessions, session_segments})`, plus refreshes on `resumed`. A missed signal is recovered by the resume refresh. Unknown/stale actions are ignored without data changes.

### 10.6 Study-day grouping happens at read time

No day key is stored. The Log groups loaded sessions using `StudyDay.studyDayOf(started_at, dayStartMinutes, zone)`. Changing the day-start setting re-buckets the same rows; changing the device timezone does the same. This is documented, expected behaviour. The Log's Today/Yesterday labels use the current study-day window provider, so they roll over at the configured boundary.

### 10.7 Log paging handles day boundaries

Page size is 50. The repository fetches `limit + 1` to know `hasMore`. Because a page boundary can split a study day, the grouper drops the oldest day while `hasMore` is true, and the screen loads another page when the user is near the end (or immediately if every day was dropped, so the empty state never flashes). A page request is ignored while another is in flight. Changing any filter resets the limit to the first page and jumps the list to the top, so the filtered rows always start from the newest matching session.

### 10.8 Test seams are deliberate

- `Clock` is injected everywhere time matters; no new `DateTime.now()` was added outside the existing clock/defaults.
- `ZoneRules` is injected; tests use the real `timezone` package.
- Id generation is injected into edit repositories.
- Material date/time pickers are behind provider seams so widget tests can use fakes.
- The notification gateway is an interface; tests use a fake gateway.
- `AppDatabase` is overridden in tests with an in-memory executor (and some integration tests use a real temporary file).
- Pending-session detection uses the injected clock and zone; tests override the 60-second `pendingTickProvider` with a controllable stream and keep the autoDispose provider alive through a container listener.

### 10.9 The launch/resume sequence is silent, ordered and serialized

`StudyMateApp` is a `ConsumerStatefulWidget` with a `WidgetsBindingObserver`. A cold start schedules the sequence in a post-frame callback (Riverpod forbids modifying a provider from `initState`); a resume calls it directly from `didChangeAppLifecycleState`. The controller runs **restore -> auto-stop -> pending**, catches and logs each step independently, and always finishes on `done`. Extra triggers coalesce: a launch followed immediately by a resume runs at most one more sequence. While the sequence runs, `pendingSessionProvider` returns null, so a session completed by auto-stop cannot flash the banner; before refreshing pending, the controller also waits for the active-session stream to stop reporting the old session. The auto-stop decision is pure (`autoStopCloseAt`), and the repository re-reads the session inside its transaction and acts only while it is still RUNNING and still expired, so a repeated run is harmless. The only visible signal is the Log's NEEDS REVIEW badge; there is no dialog, snackbar, route or Undo.

### 10.10 Dashboard ranges and aggregates (T-27)

The dashboard never stores a day key or a total. `StatsRangeResolver.resolve` turns a range kind and a selected date into a `StatsRangeWindow`: Day is that study day, Week is the 7 study days ending on it, Month is the calendar month containing it. The window carries its unmodifiable `days` list (so every range can pre-fill zeros) and its half-open instant bounds, built from `StudyDay.studyDayRange` of the first and last day; a DST transition therefore yields the true 23/25-hour span. `StatsRangeResolver.shift` moves a selection by a day/week/month without touching providers, and `CalendarMonth.addMonthsClamped` handles month-end dates.

`DriftStatsRepository.watchCompletedSessions` runs one query per window: sessions joined to plans (inner), subjects (left) and segments (left), filtered to `status = COMPLETED` and `started_at >= startMs AND started_at < endMs`, ordered by session start, session id, segment start and segment id. It uses Drift's `.watch()`, so the stream re-emits when any of those tables changes. `statsResultProvider` watches the window, the day-start setting and the zone, and maps each emission through the pure calculator; changing `day_start_minutes` re-buckets the sessions after one new bounded query, with no manual refresh, and plan/subject renames or recolours are reflected immediately. `EXPLAIN QUERY PLAN` is asserted in tests to use the session and segment indexes.

The calculator keeps Today's attribution rule: a session belongs wholly to the study day of its `started_at` and is never split at midnight. It counts only closed segments; an open segment in a stored COMPLETED row contributes nothing. Days with a positive total are `studiedDays`; the average is rounded; `bestDay` keeps the earliest day on a tie and `longestSession` breaks ties by earliest start and then id. Plans are ordered by total descending, then lowercase name, then id; per-day plan slices use that window-wide order and omit zero slices. Subjects are grouped inside each plan with a `null` bucket for "No subject", ordered by total, then "No subject" last, then name. Fractions are doubles and 0 when the denominator is 0. `StatsResult` and all nested objects are immutable, unmodifiable and value-equal so a UI can rebuild from `AsyncValue` without diffs.

### 10.11 Stats screen shell (T-28)

`statsSelectionProvider` is a plain `NotifierProvider<StatsSelection>`: it starts at Day = today, `setMode` keeps the selected date, `previous` is unlimited, and `next` is refused once the visible range reaches today. `todayStudyDayProvider` reuses T-14's study-day window, so an open Stats tab rolls over at the configured day boundary. `effectiveStatsSelectionProvider` clamps the stored selection to today when the day start changes or the clock moves backwards. Nothing is persisted, so every cold start is Day = today.

`statsViewModelProvider` watches the T-27 result and maps it to the visible summary and breakdown. Same-kind range changes use `skipLoadingOnReload` and keep the previous numbers while the new query runs, which drives the 2 px `LinearProgressIndicator`; switching Day/Week/Month has a different summary shape, so it shows the centred spinner instead. A failed stream shows the shared `Something went wrong. Please try again.` with **Try again**, which invalidates `statsDataProvider`; the selector and arrows stay outside the content area so the user can navigate away from a failing range. The pending banner sits above the selector, and the content is the only scrollable.

`StatsSummary.from` is the sealed Day/Week/Month presentation model: Day carries total + session count, Week carries total, daily average, best day and its total, Month carries the total; empty ranges hide the cards, chart, heatmap, breakdown and Day list entirely (T-37). `buildStatsBreakdown` orders plans like the calculator and gives every plan a whole-percent bar of the range total; expanding a plan reveals its subjects, whose bars are percentages of that plan's total, with `No subject` last. `allocatePercents` uses largest-remainder rounding so the display always sums to 100. `statsDateLabel` is zone-free and locale-aware for day names/month names; the Week label uses an en dash. The Month heatmap slot is filled by T-30 (section 10.13) and the Day session list by T-31 (section 10.14). T-38 inserts the read-only Day timeline between the summary and the breakdown, so the summary and breakdown themselves are unchanged.

### 10.12 Week chart (T-29)

`weekChartDataProvider` watches the same `statsDataProvider` and returns null unless the loaded result's window is a Week. It builds `WeekChartData.fromStats` from `result.window.selectedDate`, not from the live selection, so a same-kind reload keeps the chart and summary cards on the same old result until the new emission arrives; a Day/Month switch already clears the view model to a spinner. The projection has exactly seven calendar days ending on the selected date, oldest first, with zero days kept as empty bars. Week plans are sorted by total, then name/id, like the breakdown, and every day's segments are rebuilt in that same order; each `WeekChartDay.totalMs` is the sum of its segments, and `WeekChartData.totalMs` is the sum of the seven bars, which is what the tests compare with the Total card.

`WeekBarChart` is a stateless card with a `LayoutBuilder` sized to the available width (the Y-axis width scales with text scale; bar width is clamped between 20 and 36 px). It draws `fl_chart` stacked rods with a rounded top, a `surfaceContainerHighest` background track for every slot (including zero days) and a soft horizontal `outline` grid. The Y-axis uses `ChartAxisScale.forMaxMinutes`, which picks the first of `[15, 30, 60, 120, 180, 240, 360, 480, 720]` whose rounded maximum needs at most five intervals (90 minutes -> 0/30/60/90/120); labels use `formatAxisMinutes` and `AppTextStyles.label`. The bottom axis is `EEE` for each day, with the selected end day in primary/w600. `BarTouchData` enables built-in tooltips and background-rod hits; a `FlTapUpEvent` with a spot calls `onDayTap(date)`, while drags and long-presses do not. The tooltip lists `EEE, d MMM`, the total and per-plan durations, and `No study` for a zero day. The legend below uses the same plan order and 12 px colour dots. A single semantics node carries the daily totals, and the painted axes are excluded from it.

### 10.13 Month heatmap (T-30)

`buildMonthHeatmap` is pure and Flutter-free. It normalises the per-day totals from the loaded `StatsResult.days` to date-only keys, lays the calendar out Monday-first (the `firstWeekday` parameter exists, but the UI keeps Monday), pads the first and last week with blank cells, and returns immutable, value-equal `HeatmapCell`s carrying the date, total, level, `isToday` and `isFuture`. Days are 28-31 according to the real month length. Levels are integer math: zero is level 0; a positive total scales to `((total * 4 + busiest - 1) ~/ busiest)` clamped to 1-4, so the busiest day is always level 4 and small months still use the full ramp. The busiest day is found with a strict `>` scan, so ties keep the earliest day; future days are marked `isFuture` and not tappable. A future day that somehow carried data would still take part in the ramp and be drawn dimmed. `today` is the current study day supplied by `todayStudyDayProvider`, never `DateTime.now()`.

`monthHeatmapProvider` watches `statsDataProvider` and the study-day provider and maps only a loaded Month result; a Week/Day result or a first load is `AsyncLoading`, and stream errors pass through unchanged. A same-kind Month reload keeps the previous grid until the new emission, matching the summary cards that stay on screen (A14). It reads the per-day totals that T-27 already queried, so the heatmap never issues a second query.

`MonthHeatmap` is a card with a weekday header, the seven-column grid and a `Less [5 swatches] More` legend. Level 0 is exactly `surfaceContainerHighest`, level 4 exactly `primary`, and 1-3 are `Color.lerp` at 25/50/75%; the day number is `onPrimary` at level 3+ and `onSurface` below. Today carries a 2 dp `tertiary` ring; a future day is wrapped in 0.4 opacity and has no tap. Each cell keeps a 48 dp hit height with 2 dp inner padding, and the seven columns are equal `Expanded` slots. Every day is one semantics node labelled like `Tue 10 Nov, 2h 30m` / `Tue 10 Nov, no study` / `..., today`, and the legend is announced as `Less to more study time`. Tapping a past or today cell calls `onDayTap`; `StatsMonthView` forwards it to the existing `/day/yyyy-MM-dd` route, so T-30 adds no route. In the Stats screen, an empty month is replaced by the shared range empty state (T-37): the all-base calendar and legend are hidden along with the cards and breakdown, while the mode selector, arrows, date label, filter bar and pending banner stay.

### 10.14 Day view and Day Detail (T-31)

`dayDetailDateKey` projects a calendar `DateTime` to the route's `yyyy-MM-dd` key; `tryParseStudyDateKey` accepts only a real zero-padded date and rejects impossible days and year 0, and `parseStudyDateKey` falls back to the supplied study day. `formatDayDetailDate` renders the date header as `EEE, d MMM yyyy` (for example `Wed, 11 Nov 2026`). None of this reads the device zone or the clock.

`DayDetailBuilder.build` delegates to the existing `StatsCalculator` with a one-day `StatsRangeWindow` built from the requested study date, the day-start setting and the injected `ZoneRules`, so the Day view and Day Detail use exactly the Stats totals. It projects the loaded `StatsSession` list into immutable `DaySessionEntry` rows in repository order (start, id, segment) and each positive plan/subject bucket into a `DayBarSegment` carrying the plan name/colour, the optional subject name/colour and the derived display colour. Segments are ordered by total descending, then label, plan name, plan id and subject id, so a rebuilt bar is stable. `continuesPastDayEnd` compares the completed session's end with that day's end; `DayDetail` is unmodifiable, value-equal and exposes `isEmpty` plus a `DayDetail.empty` sentinel.

`dayDetailDateProvider` returns a valid key as-is and only watches `todayStudyDayProvider` when the route key is invalid, so a normal Day Detail page does not rebuild at midnight. `dayDetailProvider` watches that date, the day-start setting, the zone and `statsRepositoryProvider`, calls `watchCompletedSessions` for the one-day window and maps each emission through `DayDetailBuilder`. It is an autoDispose family, so leaving the screen cancels the stream; the Stats Day view watches it only while Day mode is selected.

`DayDetailScreen` puts the formatted date in the AppBar, then a scrolling body with the total in `AppTextStyles.display` (tertiary), the session count (`1 session`/`N sessions`), the `DaySubjectBar` and the chronological `DaySessionTile` rows. Each row shows `Plan > Subject` (or just the plan), the 12-hour range and short duration, a one-line note, the existing MANUAL / NEEDS REVIEW badges and the exact `continues past day end` caption when applicable; tapping pushes `/session/:id`. A completed row has a single semantics node combining those parts. An empty day shows `0m`, `0 sessions` and the shared `No sessions on this day.` state with one **Add a session** action that opens plain manual add (no date prefill); a failed stream shows the shared error state with **Try again**, and a first load shows the shared spinner. Loaded days have no Add action; when the Stats scope is active it adds a read-only `Filtered: Plan > Subject` (or `Filtered: Plan`) label above the total, and an empty day shows the shared filtered-empty copy instead of the rest-day copy. It has no bar of its own.

`DaySubjectBar` is a `ClipRRect`-rounded 12 dp bar of `Expanded` segments whose flex is the segment's seconds (minimum 1), each wrapped in a `Tooltip` and a keyed `ColoredBox`. The legend wraps dots, labels (plan > subject, or a plan-prefixed label when two labels collide) and short durations; the whole block is one semantics node announcing `Subject breakdown: ...`. It renders nothing for an empty day or a non-positive total. The Stats Day view appends a `Sessions` heading and the same tiles after its breakdown, hiding the section while the provider has no data; the Week chart and Month heatmap already forward their taps to this route, now through the shared `dayDetailDateKey`.

### 10.15 Totals wiring (T-32)

`EntityTotals` is the single lifetime read model. `fromSessions` feeds the whole COMPLETED list through the existing `StatsCalculator` with a synthetic window that starts at the first session's study day and ends at the last one plus a day, then folds the result into four value-equal maps: plan totals, subject totals, the per-plan `No subject` bucket and the all-time total. Because the calculator is reused, a plan total here cannot drift from the same plan's total on Stats; `fromStats` builds the same object from an existing `StatsResult` and is what the consistency test compares against. Archived plans and subjects stay in the sums, `needs_review` counts, and RUNNING/PAUSED sessions never reach the model (the repository filters them).

The repository gained two streams. `watchAllCompleted()` is the unbounded lifetime query (no window, COMPLETED only, the same join and ordering as the Stats query). `watchRecentCompletedForSubject(subjectId, limit: 10)` selects the subject's newest COMPLETED ids with a `LIMIT` subquery, then reads those sessions through the shared query builder so the rows carry the same denormalised plan/subject/segment data; `limit <= 0` returns an empty stream, and both stay reactive to session, segment, plan and subject edits.

`allCompletedSessionsProvider` wraps `watchAllCompleted`. `entityTotalsProvider` maps it through `EntityTotals.fromSessions` (watching the day-start setting and zone only because the calculator needs them) and exposes `AsyncValue`, so loading and failure are representable rather than a fake zero. The families `planTotalMsProvider`, `subjectTotalMsProvider`, `planNoSubjectTotalMsProvider`, `planSparklineProvider` and `subjectRecentSessionsProvider` project that one source; `formatTotalMs` renders a loaded value with the existing short formatter, `0m` for a real zero, and `–` while loading or failed. Widgets keep the previous number during a refresh because Riverpod's `AsyncValue` retains `value`.

`plan_sparkline.dart` is Flutter-free: it filters the loaded sessions to the requested plan, converts each to its start study day, keeps the last seven study days ending at the injected clock's day (a 04:00 day start re-buckets), orders oldest-first and fills missing days with zero. A whole session is attributed to its start day, matching the calculator. `StudySparkline` is a `Consumer`-free widget: it draws a static `CustomPaint` (a token-based baseline, the plan colour as the line, a dot on the last point, flat baseline for all-zero data) inside a `SizedBox` clamped to at least 40 dp, with one semantics label `Last 7 days: 1h 30m` and no animation or ticker.

`RecentSessionsSection` now takes a `subjectId`, watches `subjectRecentSessionsProvider` and the injected zone, and shows at most ten rows as `Wed 11 Nov · 8:00 AM – 10:15 AM · 1h 40m` (the shared 12-hour range plus the segment-sum duration); a row is an `InkWell` that pushes `/session/:id`. An empty list shows `No sessions for this subject yet.`, a load shows a compact shared spinner, and a failure shows the compact shared error state with **Try again**. The Plan Detail header shows the lifetime total and the sparkline; the Subject Detail header shows the subject's lifetime total; the Subject Picker's plan header shows the plan total through a small consumer. The dead T-13 placeholder at `lib/features/plans/presentation/subject_picker_sheet.dart` (no references, hard-coded colours/sizes, its own placeholder copy) was deleted; the live picker is `lib/features/timer/presentation/subject_picker_sheet.dart`.

### 10.16 Filters for Log and Stats (T-33)

`SessionFilter` is the single user-facing model (`lib/core/filters/domain/session_filter.dart`). It holds at most one scope, `planId` or `subjectId` (asserted), and an optional inclusive date-only range whose two ends must be set together and ordered. It normalises any `DateTime` to date-only and offers copy-style transitions (`withPlan`, `withSubject`, `withoutScope`, `withDateRange`, `withoutDateRange`). `toCriteria(dayStartMinutes, zone)` is the only conversion to instants: it turns the inclusive days into one half-open range through `StudyDay.studyDayRange`, so the 04:00 boundary and DST are respected. `SessionCriteria` is the instant form the repositories accept, with `planId`, `subjectId`, `startedFromMs` (inclusive) and `startedToMsExclusive`; `SessionCriteria.none` is the default for every repository method, so existing callers are unchanged.

`buildSessionCriteriaPredicate(db, criteria)` builds the Drift `Expression<bool>` once: a subject criteria wins over a plan, and a date criteria adds `startedAt >= from` and `startedAt < to`; an empty criteria is `const Constant(true)`. `DriftLogRepository.watchLogPage` applies it to its paged query, and `DriftStatsRepository.buildCompletedSessionsQuery` ANDs it into the COMPLETED window query, so Log and Stats cannot interpret a filter differently. The Log repository's page still fetches `limit + 1`; the Stats query stays one bounded query.

`logFilterProvider` and `statsFilterProvider` are independent `NotifierProvider<SessionFilterNotifier, SessionFilter>` instances; a `FilterTarget` plus `filterProviderFor` lets shared widgets choose one without knowing the concrete provider. The notifier exposes `selectPlan`, `selectSubject`, `clearScope`, `setDateRange`, `clearDateRange` and `clearAll`, guards every change with `==`, and never stores plan/subject names or resolves ids. `resolvedFilterProvider(target)` is the read model: it watches the live plan and subject streams (archived included), drops a scope whose id no longer exists, derives the plan for a subject-only scope, and returns `ResolvedFilter(effective, plan, subject, criteria)`. For Stats it strips the date criteria because FR-DSH-7 has no date filter, while the effective filter keeps it (the bar hides the date chip there). `scopeLabel` is `Plan`, `Subject` (while plans load) or `Plan > Subject`.

`resolvedFilterProvider` also exposes sorted `planOptionsProvider` and grouped `subjectOptionsProvider`; every plan keeps its header even with no subjects, and archived plans/subjects are marked. `showPlanFilterSheet` / `showSubjectFilterSheet` are root-navigator modal sheets (radius `kRadiusBottomSheet`, drag handle, `kSheetMaxHeightFraction` cap) that return a `FilterScopeChoice` (`ClearScopeChoice`, `PlanScopeChoice`, `SubjectScopeChoice`) and never write state themselves. `SessionFilterBar` is the shared chip row (`All`, `Plan`, `Subject`, optional `Date`): it applies a choice through the target's notifier, clears only the range from the date chip's delete icon, and formats the range as `d MMM` or `10 Nov - 11 Nov`. `dateRangeFilterPickerProvider` is the picker seam; the real implementation uses Material's `showDateRangePicker` with 2000-2100 bounds and `Filter by date` / `Apply` copy.

`AppEmptyState` is the shared panel used by Log, Stats and Day Detail only when the resolved filter is non-empty: Log and Day Detail say `No sessions match these filters.`, Stats says `Nothing matches this filter.`, with **Clear filters** / **Clear filter**. A filtered empty Log is distinct from the genuinely empty Log; the Month Stats filtered state now replaces the calendar too (T-37). `LogLimitNotifier.reset()` returns paging to `kLogPageSize`; the Log screen listens for a criteria change, resets, and schedules a post-frame jump to offset 0. `dayDetailProvider` follows the Stats criteria, and `DayDetailScreen` reads the same `ResolvedFilter` only to show the label; it never edits the filter.

### 10.17 Settings screen (T-34)

`settings_screen.dart` is a `ConsumerWidget` over the existing `appSettingsProvider`, so every write goes through `SettingsRepository` and the row rebuilds from the repository stream; there is no second copy of a setting in widget state. The body is a `ListView` keyed `settings_list`, with section headers `Study day`, `Appearance`, `Focus`, `Session handling` and `More`. The order is fixed: day start, theme, keep screen on, show timer notification, unfinished threshold, auto-stop, minimum session length, Manage Plans and Subjects, About.

`DayStartTile` reads the stored minutes, formats them as a 12-hour wall-clock value, opens Material's `showTimePicker` (minute precision, seconds set to 0) and, when the picked value differs, shows the `Change day start?` dialog with `This will regroup your existing history.` and `Cancel` / `Change`. Only `Change` calls `onChanged`; cancel and an identical time write nothing. The provider chain (`dayStartMinutesProvider` -> Today/Log/Stats window providers) recomputes the study-day windows, so the log grouping and dashboard totals regroup without a refresh. The widget test drives this through a fake picker and proves the repository call; the separate real-Drift regrouping test proves the Log/Today/Stats values, and the real `showTimePicker` is device-only.

`themeModeProvider` is now a plain `Provider<ThemeMode>` that maps `appThemeModeProvider` through `themeModeFromSetting`; `MaterialApp` already watches it, so a tap applies immediately. `appThemeModeFromThemeMode` maps a segmented-button value back to the stored enum before `setThemeMode`. While settings load or fail, the provider stays on `ThemeMode.system`, matching the repository default.

`NotificationSwitchTile` always shows `settings.showTimerNotification` as its value, even when the runtime permission is denied, so the user can see the stored preference. It disables the switch and shows `Allow notifications for StudyMate in system settings to use this.` only when `permission.runtimePermissionApplies && !permission.granted`; a null/loading permission is treated as enabled, and Android 12 and below never show the hint. The existing `TimerNotificationCoordinator` listens to the setting stream, so toggling it posts or cancels the notification while the timer keeps running.

`ValueChoiceTile` and `showSettingsChoiceDialog<T>` are generic presentation widgets, not settings logic. Each dialog adds the current stored value to its preset list (sorted, deduplicated), so a value written by an older build or outside the UI remains visible and selected. Unfinished threshold presets are 1/2/4/6/8/12/16/24 hours; auto-stop is 0/4/6/8/12/16/24 hours; minimum length is 0/30/60/120/300/600 seconds. Zero renders as `Off` for auto-stop and minimum length; hours and seconds have singular/plural copy. The dialogs save only a genuinely different value.

`Manage Plans and Subjects` pushes `AppRoutes.library`. `About` shows the `StudyMate` subtitle and, on the trailing side, `Version x.y.z (build)` from `packageInfoProvider` (`PackageInfo.fromPlatform`); the version is absent, not a placeholder, while the future is loading or has failed. The `Export all logs (CSV)` row (T-35) shows a busy progress state, then a success count or the generic failure message; the previous temp export is pruned and a failed write never opens the share sheet. The screen has a loading spinner and, if the settings stream fails, `Could not load settings.` with `Retry` (which invalidates `appSettingsProvider`); these states are presentation additions beyond the ticket.

### 10.18 Visual polish (T-38)

`lib/core/motion/reduce_motion.dart` exposes `shouldReduceMotion(context)` (`MediaQuery.disableAnimationsOf`) and `motionDuration(context, duration)` (zero when reduced). Every T-38 animation calls it; the tests use `disableAnimations` to prove the static path.

`AnimatedDurationText` renders a duration through `IntTween(0 -> target)` on first build and `current -> new` on later builds, with `kMotionCountUp` (600 ms) and `kMotionCurveTransition` (`Curves.easeOut`), tabular figures and a `Semantics(label)` carrying the final value. It is used for the Day total, all three Week cards (including the best-day duration) and the Month total; the Today total card reuses it. A zero total still renders `0m`.

`PulsingRing` wraps the Focus content: a 1500 ms `repeat(reverse: true)` controller scales a 10 dp halo from 1.00 to 1.08 and fades it from 0.22 to 0.04, while the stroke stays fully opaque. When the session is paused the controller stops, an `AnimatedOpacity` fades the halo over 250 ms and the stroke drops to 0.4 opacity; reduced motion never starts the controller. The decorative layers are excluded from semantics and the whole ring is a `RepaintBoundary`; the ring is capped at 300 dp so a tablet does not draw an enormous circle.

`lib/features/dashboard/domain/day_timeline_layout.dart` is pure Dart: `DayTimelineLayout.build` clips each closed segment to the half-open study-day range, keeps the real pause gaps, drops zero-width pieces, sorts by start time, marks a segment clipped at `rangeEndMs`, and computes label instants at 0/25/50/75%. `DayTimelineView` places a 6 dp track with 28 dp coloured blocks, a 3 dp minimum width, `min(6, width/2)` radius on the right corners only when the block is clipped, a 1 dp surface outline, hour labels via `DateFormat.j()`/`jm()` in the injected zone, a right-side chevron and the exact `continues past day end` caption. An empty day renders nothing; the whole card is one semantics node (`Timeline of the day: N study block(s) from ... to ...`). Blocks grow in over 300 ms but never animate while a session runs, and reduced motion draws them at full width immediately.

Other transitions: the Week `BarChart` defaults to 300 ms ease-out (tests may still pass `Duration.zero`), the Month cell colour/border is a 250 ms `AnimatedContainer` over a transparent Material so ink still works, the Today Start/active card swap is a 250 ms `AnimatedSize`, and the Focus `Paused` label grows/collapses over 250 ms.

---

## 11. Testing and verification

### Current result

```text
flutter analyze
  No issues found! (10.2 s, after flutter clean)

flutter test --fail-fast --reporter expanded
  2,344 tests, All tests passed! (2 min 36 s)
```

That is the complete host suite, not a subset: architecture, core, features and the root test files, 245 test files in total (44 under `test/features/dashboard`; the T-33 filter tests are under `test/core/filters`; the T-34 tests are under `test/features/settings`, `test/core/theme` and `test/core/router`; T-35 adds the CSV files under `test/features/settings`; T-36 adds `test/features/onboarding` and `test/core/router/onboarding_redirect_test.dart`; T-37 adds the four `test/core/widgets` helper tests and `test/smoke/fresh_install_screens_test.dart`; T-38 adds the motion/reduce-motion helpers, the count-up widget, the pure timeline layout, the timeline widget and the pulsing-ring widget). The T-27 benchmark test allows itself 60 s internally; the T-30 to T-33 files declare 30 s explicitly, the T-34 to T-38 widget/unit files declare 20-30 s, and the run used `--timeout 30s`. Per-file commands were run under an outer process-tree timeout (120-240 s for a test file, 300 s for the project), and the working tree contained only the T-38 changes. The final T-38 full run passed with no test-level timeout; see the note below about one suite-load flake. T-40 then reran the whole suite in one `flutter test --fail-fast --reporter expanded` command after `flutter clean` and `flutter pub get`: 2,344 tests passed in 2 min 36 s, exit 0, no timeout.

### What the suite covers

- Pure domain rules: `StudyDay` (00:00/04:00 boundaries, DST, crossing sessions), duration formatting, the timer state machine and every invalid transition, session validation/overlap, notification planning, subject-picker logic, Today aggregation, log grouping, edit rules, manual draft rules, study-day shift, pending Undo, pending-session detection and its banner formatting (including DST), the recovery planner (extend/trim/drop segments, defaults, validation order and overlap edges), the auto-stop rule (strict boundary, open-segment reference, PAUSED/COMPLETED exclusions, corrupt states), the T-27 range resolver (Day/Week/Month, DST, month clamping, shifting), the pure stats calculator (attribution, averages, tie-breaks, plan/subject ordering, empty days, defensive rows and a Today cross-check), the T-28 selection rules, date labels, summary models and breakdown percentages, the T-29 axis-scale selection, seven-day projection, plan stack order and tooltip formatters, and the T-30 calendar builder (Monday and Sunday starts, 28/29/30/31-day months, the four level boundaries, ties, today/future flags, non-normalised keys, DST and a 04:00 day-start cross-check) plus the heatmap palette, T-31's date-key parsing/formatting, the one-day `DayDetailBuilder` (totals, bar segments, ordering, the cross-day flag and the empty day), and T-32's `EntityTotals` (hand-calculated plan/subject/no-subject/all-time sums from stats and from sessions, archived and `needs_review` inclusion, value equality) plus the seven-day sparkline builder (bucketing, oldest-first order, zero-filled days, 04:00 day start, total and max), T-33's `SessionFilter` (one-scope and date-pair assertions, date normalisation, transitions, value equality, criteria conversion at 00:00/04:00 and DST), and T-34's `settings_options` (12-hour formatting at 0/270/720/1439, hour/minute conversion, `Off`/singular/plural hour and second copy, and a preset union that keeps an out-of-list current value sorted and unmodifiable).
- T-35 CSV: the encoder tests cover the exact header, quoting/line breaks, formula-escaping, BOM, decimal minutes and ordering; the builder covers a 100-minute session with 35 paused minutes, a manual session with a comma/quote/note, Bangla text, an edited gap, a midnight crossing and exclusion of RUNNING/PAUSED. The repository test seeds 300 sessions with three segments each against real in-memory Drift, including archived plans/subjects and renamed plans; the writer test proves exact bytes, old-export cleanup and unrelated files surviving; the service/controller tests prove write-only-after-build, busy guarding, success counts and one generic failure with no sharing.
- T-36 onboarding: the draft tests cover trimming, 1-40 boundaries, day-start bounds and normalization; the repository test proves one transaction creates the plan/subject, selects them, sets the day start and only then marks onboarding done, that Skip writes only the flag, and that a half-finished write rolls back. The controller tests cover step movement, skips, uniqueness checks and the busy guard; the screen tests cover exact copy, each skip path, inline errors, 48 dp targets, system back, double-tap, save failure, and light/dark at 1.3 text scale; 18 redirect-matrix tests cover loading/onboarding/done at every relevant location, and the root app tests prove a fresh install opens onboarding and an externally written flag moves it to Today.
- Drift repositories against in-memory SQLite: schema constraints, indexes, seed, case-insensitive uniqueness, delete/archive rules, I1-I7, timer transitions, completed-range queries, recent selections, logs, edit/restore transactions, recovery watch/recover/discard with rollback and final re-checks, transactional auto-stop (no-op cases, exact close instant, idempotency, race, rollback, other sessions untouched, editing afterwards), the stats query (COMPLETED-only filtering, half-open bounds, mapping, segment order, archived rows, reactivity across sessions/segments/plans/subjects and its `EXPLAIN QUERY PLAN` index use), T-32's all-completed stream plus the newest-ten-per-subject query (COMPLETED only, limit, newest-first order, non-positive limit, reactivity to insert/edit/delete), and T-33's shared criteria predicate and filtered Log/Stats queries (plan vs subject precedence, half-open date bounds at 04:00, archived plans, paging with a filter, and the cross-screen consistency test).
- Riverpod controllers/providers with fake clocks and fake repositories: start/stop flows, ticker, notification coordinator, permission providers, undo controller, session actions, pending detection (session, threshold, lifecycle and 60-second tick), the Set end time controller (defaults, date/time edits, preview, errors, double-tap safety, finish-now, discard), the launch/resume controller (order, setting 0 skip, fresh setting read, error isolation, coalescing, dry runs), the stats request/window/result providers (empty range, month span, day-start 0 -> 240 re-bucketing with the real settings repository, request equality), the Stats selection notifier and the view model's initial load/same-kind refresh/error behaviour, the T-30 month projection (busiest mapping, a 04:00 day-start re-bucket and loading/error pass-through), the T-31 day detail providers (valid and invalid keys, reactive re-bucketing, error pass-through and disposal), T-32's entity-total provider family (hand-calculated totals, archived plans, reactive insert/delete, seven-day sparkline bucketing at a fixed clock, 04:00 re-bucketing, newest-ten recents, error surfacing and the display formatter), T-33's filter notifier, resolved filter (stale ids, plan derivation, Stats date stripping, sorted options) and picker sheets (open/selection/clear, archived tags, empty/loading/error), and T-34's theme mapping both ways plus the app-level `themeModeProvider` (valid stored modes, loading/error fallback to system) and `packageInfoProvider` (success and failure).
- Widgets/screens: the shared empty/error/loading widgets and copy, Today, Focus, Stop Summary, Subject Picker, mini timer bar, Log and its rows/badges/headers/empty state, Session Detail (edit and manual add), segment sheet, Library, Plan/Subject detail, edit sheet, move sheet, colour picker, undo host, pending banner, Set end time, the Stats shell and its selector/arrows/cards/breakdown/empty widgets, the Week bar chart (stacked rods, axis labels, empty-day hit area, tap/drag/long-press and 1.3 text scale), the Month heatmap (seven headers, month lengths, busiest/base colours, today ring, taps, semantics, legend, empty line, light/dark and 1.3 text scale at 360x800), the Month view, the Day view's session list, Day Detail (stacked bar, legend, rows, badges, the exact caption, empty/error/loading and 320 dp at 1.3 text scale), the Day row widget, T-32's static `StudySparkline` (height clamp, semantics, all-zero and empty data, repaint equality, dark theme), the Library card totals, the Plan Detail header total/sparkline, subject tiles, the recent-sessions list (rows, ordering, loading/error/empty), the Subject Detail total/tap-through, the Subject Picker header totals, the Stats destination, app boot and Stats tab-state retention, T-33's filter bar (chips, labels, delete gesture, sheets), the plan/subject picker sheets, the filtered empty state, both screens' filtered/cleared states, and T-34's Settings screen (exact row order and copy, section headers, day-start cancel/same-time/confirm and repository write, theme segment, keep-screen switch, notification switch normal/denied/Android-12 states, all three preset dialogs including an out-of-list value, Manage navigation, About version loading/success, spinner, error + Retry, and 1.3 text scale).
- Integration-style Flutter tests against real in-memory Drift: manual add through the screen, undo flow, pending-banner lifecycle, recovery flow (including notification cancellation after recover/discard), launch/resume auto-stop through the real app widget (including no dialog/banner, notification cancellation and the Log NEEDS REVIEW badge), background notification actions, notification wiring, and the Stats screen over seeded in-memory Drift for Day/Week/Month values, mode switching, navigation, empty/error/loading, the pending banner, Week chart totals against the cards and a bar tap opening Day Detail, the Month heatmap in the Stats screen (order, tap into Day Detail, empty month), the Day session list and its tap into Session Detail, the real app router's Day Detail route (date key, invalid-key fallback to today, back to Stats), the Library cards' lifetime totals, the Plan Detail total/sparkline, the Subject Detail total and recent-row tap into Session Detail, the Subject Picker header totals, T-32's totals consistency test (Library totals vs a covering StatsCalculator Month result, plus an edit and a delete moving both sides together), T-33's real-Drift Log/Stats filtered agreement for six scopes, per day/plan, at a 04:00 day start and over a date range, and T-34's real-Drift day-start regrouping test (Today/Log/Stats re-bucket after `setDayStartMinutes(240)` without a refresh, and the value survives a database close/reopen).
- T-37 shared states: the four helper tests cover the exact copy constants, title/message/action contracts, compact and bounded/unbounded layouts, retry wiring and the token-sized spinner. The fresh-install smoke test boots a real in-memory database with onboarding already done and visits Today, Log, Stats, Settings, Manage Plans and Subjects and Library without exceptions.
- T-38 visual polish: the motion-token test pins the 200/250/300/600/1500 ms values, the pulse scale/opacity bounds and the timeline dimensions; the reduce-motion helper is tested for both branches; six count-up tests cover first-build 0 -> value, later current -> new, tabular figures, the final-value semantics label and the static reduced-motion path; eight pure timeline-layout tests cover clipping, gaps, sorting, continuation, labels and rejected ranges; eleven timeline-widget tests cover block positions/colours, the square clipped edge plus chevron and caption, min width, four labels at off-hour formatting, the empty-day omission, semantics, 1.3 text scale and reduced motion; seven ring tests cover the running cycle, pause fade/stroke dim, reduced motion and child/semantics isolation. The existing Focus route test now uses fixed pumps because the running ring never settles.
- Architecture test: no `package:flutter/` or `dart:ui` import in any `lib/**/domain/` file.

### Benchmark (T-27)

`test/features/dashboard/stats_benchmark_test.dart` seeds 2,500 sessions and 5,000 segments across 365 days in one transaction, warms up, then takes the median of three runs and asserts each stays under 1,000 ms. On this machine: seeding 237 ms; a 30-day Month window (180 sessions / 360 segments) 3 ms query + 0 ms calculator; the full-year stress window (2,500 sessions / 5,000 segments) 46 ms query + 5 ms calculator. This measures the data layer only, not chart rendering.

### What the tests deliberately cannot prove

These need a real Android device/emulator, and none has been run yet:

- the engine actually spawning the background isolate for a notification action and invoking the entry point;
- real `IsolateNameServer` delivery between isolates;
- the real notification shade, Android 13+ permission flow, and process death;
- the real cold-start path and resume lifecycle ordering for the T-26 sequence (widget tests pump `StudyMateApp` directly) and auto-stop across true process death;
- release-mode tree shaking of the `@pragma('vm:entry-point')` callback;
- wakelock, haptics, real Material date/time pickers (including their date bounds and 12/24-hour preference), swipe gestures, snackbar position above the mini bar/navigation, pending-banner layout, the 60-second ticker in a real app, Set end time layout/validation feedback at large text scale, and real notification cancellation after recovery;
- Settings: the real `showTimePicker` dialog and its 12/24-hour preference, the real confirmation dialog and 1.3 text scale, `PackageInfo.fromPlatform` version/build on an installed APK, the Android 13+ permission screen and revocation while Settings is open, and wakelock enforcement for Keep screen on;
- end-to-end timer correctness after killing the process or rebooting the phone;
- T-37's empty/error layouts at 1.3 text scale and 320 dp on a real device, the zero-session export path and TalkBack announcement order; the host smoke test only proves the screens build without exceptions.
- on-device rendering performance with a year of data; T-27 measures the query and calculator only, T-29 proves the chart only in the widget host, and T-30 proves the heatmap only in the widget host, not real Skia/Impeller rendering. The Stats shell, Week chart, Month heatmap, Day session list and Day Detail at large text scale, dark theme, real touch targets (including tooltip placement, the ~45.7 dp-wide heatmap cells on a 360 dp phone and the Day rows' tap/semantics behaviour), long breakdown lists, the stacked bar's proportions on a real screen and tab-state preservation under the real Android shell are unverified without an emulator/device.

`docs/manual-tests/T-18.md` lists 11 concrete notification checks for a device, including the release-build and process-death cases. `docs/manual-tests/T-25.md` lists 13 recovery checks covering all three entry points, RUNNING/PAUSED dry runs, segment trimming/dropping, validation copy, discard, long sessions, double taps, error states and accessibility layouts. `docs/manual-tests/T-26.md` lists 14 launch/resume checks covering process death, an exact auto-stop boundary, a limit above the threshold, PAUSED sessions, a fresh silent restore, Focus open across a resume, the notification Stop action, a setting changed while backgrounded, editing an auto-stopped session and the real notification shade. T-28's emulator checklist is in the ticket handoff: Day/Week/Month values against hand calculations, arrow and today clamping, tab-state retention, pending banner, empty/error states, text scale and dark theme, and reactivity after start/stop/edit/delete. T-29 adds a Week-chart device check: bar totals against the cards, tooltip placement, empty-day taps, day-column tap targets, chart animation, 1.3 text scale and dark theme. T-30 adds a Month-heatmap device check: seven equal columns on a 360 dp phone, busiest/base colours, the today ring, future dimming, tap-through to Day Detail, the empty-month line, legend, month navigation, 1.3 text scale and dark theme. T-31 adds a Day-view/Day-Detail device check: the Day total against a hand calculation, stacked-bar proportions and legend on a 360 dp phone, chronological order, tap-through to Session Detail from both Stats and Day Detail, Week/Month tap-through to the same day, the exact `continues past day end` caption for a cross-midnight session, a day-start change re-bucketing, empty/error/loading states, back behaviour, dark theme and 1.3 text scale at 320 dp. T-32 adds a totals device check: Library totals for archived and new plans, the same sessions on the Stats screen, the Plan Detail header equal to its card and to its subject rows plus `No subject`, sparkline highlight/empty states, the Subject Detail total and its ten newest rows (tap through to Session Detail), Subject Picker header totals, reactivity after start/stop/edit/delete/move, a 04:00 day start shifting the sparkline but not lifetime totals, dark theme and 1.3 text scale. T-33 adds a filter device check: plan, subject and date filtering on Log (including a range crossing 04:00 and paging with a filter), the same plan/subject scopes on Stats Day/Week/Month, the filtered empty panels and **Clear filters**, Day Detail's read-only label, archived plan/subject labels, renaming a selected plan while its chip is active, the real Material date-range picker, dark theme, 1.3 text scale and a 320 dp width, and T-34's day-start picker/confirmation and regrouping, theme switching, keep-screen-on, notification switch and Android 13+ permission states, preset dialogs including an out-of-list value, Manage/About, persistence, dark theme, 1.3 text scale and TalkBack. The complete T-34 checklist is section 14.

### Test commands

```bash
flutter analyze
flutter test --fail-fast --reporter expanded
.\run_tests.ps1        # Windows wrapper with an external process timeout
```

`dart_test.yaml` sets a 60 s per-test timeout and a 2-minute suite-load timeout. Note a small documentation inconsistency: the README says the wrapper allows five minutes, but `run_tests.ps1` currently enforces 180 seconds. Final T-38 verification ran the complete suite by directory; all 2,286 tests passed. A combined run was not used for the final count because it exceeded the agent call budget, not because of a test timeout. One earlier full run hit the 2-minute suite-load timeout while loading `plan_detail_screen_test.dart`; that file passed alone (7 tests, 3 s) and the next full run passed all 2,072 tests at that time, so treat a lone suite-load timeout under parallel load as an infrastructure flake and rerun before changing code.

---

## 12. Deviations, caveats and current limitations

### Functional gaps (this is what is missing, not a plan)

- Dashboard visuals: the Day session list and Day Detail are implemented (T-31) and the Day timeline is implemented (T-38). T-28 provides the shell, selector/arrows, summary cards, plan/subject breakdown, percentage bars and empty states; T-29 adds the Week stacked bar chart; T-30 adds the Month calendar heatmap; T-31 adds the Day rows and the Day Detail screen, T-32 adds the Library/Plan/Subject totals and the plan sparkline and T-33 adds the Log/Stats filters; the calculator, range resolver, reactive query and providers are T-27. Today keeps its own small aggregation for the home screen.
- The pending banner on Log (filters are done in T-33).
- The owner's on-device validation of the signed release (the T-39/T-40 manual checklists); the automated verification and the release build themselves are done.

### Behavioural caveats in completed work

- **Notification Stop (D1):** ends at the tap instant, no note, no minimum-session prompt, no discard choice. Documented and accepted.
- **Auto-stop (T-26):** runs only on launch and resume (D13), so a session that crosses the limit while the app stays in the foreground is completed on the next launch/resume, not at the exact limit. The comparison is strictly greater than, so exactly at the limit nothing happens; the reference is the open segment start, and PAUSED sessions are never auto-stopped. It sets `needs_review = true`; editing the session (T-20) clears that flag, and T-26 adds no dedicated clear action. `min_session_seconds` is not applied (D15) and there is no Undo (D9). Set end time on an auto-stopped session shows the existing already-finished state.
- **Undo:** one pending action app-wide; not persisted across process death; restore can fail if the restored range would now violate ownership/one-active/overlap rules.
- **Remove pause:** `SessionActions.removePause` exists and is tested, but the UI path currently removes a pause by deleting/merging in the draft and saving, which registers as `Session updated`, not `Pause removed`.
- **Set end time:** the field values use 12-hour copy (`9:30 PM`) while Session Detail/segment rows keep the existing 24-hour `formatFieldTime`; this is intentional for now because changing the shared formatter would alter unrelated screens. A user-picked time is minute precision, while the PAUSED default keeps the exact pause milliseconds. Discard is permanent and has no Undo. A missing and an already COMPLETED session show the same `This session is already finished.` state.
- **Pending banner:** non-dismissible; at most one session can be pending because only one session may be active. The 60-second tick means the banner can appear up to one minute after the exact boundary while the app stays open; a resume or threshold/session change recomputes immediately. It scrolls with the Today content rather than being pinned.
- **Log warning badge:** `Still running or missing end` is a 48 dp target that opens Set end time for that row; tapping the rest of the row still opens Session Detail.
- **Manual add:** deliberately not undoable (there is no previous stored state), and it does not write `last_plan_id`/`last_subject_id`; it only reads them as a starting pair.
- **Active sessions:** excluded from totals and read-only in Session Detail until completed or recovered.
- **Dashboard data (T-27):** a session is attributed wholly to the study day of its start, so a session crossing midnight is not split; zero-length sessions count in `sessionCount` but make no day studied and can be the longest session at 0 ms; an open segment stored on a COMPLETED row contributes 0 (the UI should not normally produce that state). The repository loads the whole window (max one month); there is no pagination or caching. The performance target is proven only for query + calculator, not chart rendering. The Stats shell, arrows, summary and breakdown are T-28; the Week chart is T-29; the Month heatmap is T-30 and T-31 adds the Day session list and Day Detail. Library/Plan/Subject totals and the Subject Picker headers are T-32.
- **Stats shell (T-28):** the selected range is not persisted, so a cold start is always Day = today. Same-kind reloads keep the previous numbers (with a thin progress bar) while a Day/Week/Month switch clears them for a spinner. Week is the 7 days ending on the selection, not a Monday-start calendar week. The breakdown is expanded per plan and starts collapsed; there is no persisted expansion state. The Day session list is implemented in T-31; the Week chart (T-29) and Month heatmap (T-30) are implemented; the All/Plan/Subject filters are T-33. The date range is Log-only.
- **Week chart (T-29):** the chart uses the result's own window date, so a same-kind Week reload shows the previous days until the new stream emission; a mode switch shows a spinner. The Y-axis rounds up to a short tick count rather than showing the exact row maximum, so the tallest bar can end below the top grid line. The chart card title and the plan legend are presentation additions. The tooltip is `fl_chart`'s built-in overlay and is only widget-tested through its content callback, not on a device.
- **Month heatmap (T-30):** the seven equal columns give a visible cell about 45.7 dp wide on a 360 dp phone (the 48 dp minimum is kept on the hit height, not the visual square). The UI fixes the weekday start at Monday even though `buildMonthHeatmap` accepts another `firstWeekday`. Future days are dimmed at 40% opacity and cannot be opened, though they still take part in the month ramp if a future session ever existed (the normal flows cannot start one in the future). The intensity ramp is relative to the month's own busiest day, so a month whose only session is short still shows a level-4 cell. Taps open the T-31 Day Detail screen; a theme or data colour change cross-fades the cell over 250 ms (T-38). The weekday header and legend are presentation additions. Dark theme and 1.3 text scale are widget-tested only.
- **Day view and Day Detail (T-31):** sessions are COMPLETED-only, so a RUNNING/PAUSED session is absent from both the Day list and Day Detail and the `continues past day end` caption is reachable only for a completed session whose end is after the study-day boundary. A session counts wholly toward its start study day and is never split. An invalid `/day/:date` key silently falls back to today's study day rather than showing an error, which is friendly for a stale deep link but hides typos. The Day view's session list comes from a second bounded reactive query (`dayDetailProvider`) over the same day, so it can appear one frame after the summary; the `Sessions` section is simply absent while that query loads. The Day Detail error state now offers Try again; back navigation remains the recovery path. The AppBar is the date header and the body starts with the total/count, so there is no separate body date line. The Day timeline is T-38 (implemented), filters are T-33 and Library/Plan/Subject totals are T-32 (both implemented).
- **Totals wiring (T-32):** every total is lifetime (all-time), not tied to the Stats range selector, because the Library has no range control; the consistency test therefore compares them with a Month window that covers every session. The all-time stream loads the whole COMPLETED table and aggregates in Dart, which is fine for a personal log but has no pagination or caching beyond the provider's lifetime. The plan sparkline remains a static painter (T-38 does not animate it), so it does not redraw at midnight by itself; it follows the injected clock and the `day_start_minutes` setting, while lifetime totals do not change when the day start changes. Recent sessions are capped at ten and use the shared 12-hour range, so a paused session's duration can be shorter than its displayed range. A genuinely unstudied plan shows `0m`; loading or failure shows `–`. The Subject Picker header reads the same provider, so opening it with a large history repeats the Dart aggregation.
- **Filters (T-33):** a filter has one scope only, so a plan and a subject can never be combined; there is no search box, no `No subject` option (select the plan instead), no date presets, and no persistence, so every cold start starts unfiltered. Log and Stats keep independent filters and switching tabs does not carry one across. Stats has no date filter (FR-DSH-7), so a date range set on Log never applies there; Day Detail shows only the Stats scope. Archived plans/subjects remain selectable and unarchiving later does not reset the filter. The picker sheets commit immediately on tap with no Apply button. An empty filtered list is visually distinct from a genuinely empty log; Month Stats now also replaces its calendar with the shared filtered state (T-37). The filter bar is horizontally scrollable, and a very long plan/subject name is ellipsized.
- **Settings (T-34):** the five section headers are presentation additions; the ticket table has no group labels. The `Change day start?` confirmation is also an addition (the ticket only requires the picker), and an identical time is a no-op. The preset lists are UI choices, not repository validation: any valid stored value still loads, and the dialog appends it to the list so it can be seen and kept. Auto-stop and minimum length render 0 as `Off`; the unfinished threshold has no Off. The notification switch always displays the stored value; only the runtime-permission-denied case disables it, so a user can see that the preference is on before granting Android's permission. Toggling it affects the notification only, never the timer. About's version is hidden during load or error rather than showing a spinner or an error. The CSV row is the T-35 export, and the temporary onboarding entry that lived on the old placeholder is gone; Onboarding is route-only through the launch gate.
- **CSV export (T-35):** the export is share-only: there is no file picker, no import, and no way to choose the filename or destination. It writes to the app cache and prunes the previous export, so a cleared cache loses the file. Free text beginning with `=`, `+`, `-` or `@` gets a leading apostrophe to protect spreadsheets, which is visible if the CSV is opened as plain text. Cancelling the Android share sheet is not treated as a failure.
- **Onboarding (T-36):** `/launch` is a deliberate neutral frame, not a branded splash. The Welcome mark is a Material `school` icon because no logo asset exists. Skip on Welcome or the day-start step completes onboarding; Skip on the plan step only advances, so a user can still set the day start. The first plan is optional and the database's seeded `General` plan is left in place when none is entered. Names are trimmed and archived plans count as duplicates. Nothing is written until Finish or a completing Skip, and system back on step 1 exits the app.
- **Empty states (T-37):** one `EmptyStateCopy` source feeds all screens, so copy and action labels cannot drift; no empty sentence contains a streak, score or ranking. `AppEmptyState` owns the icon illustration (bounded and compact variants), one message and at most one action; `AppErrorState` hides raw exceptions and offers retry; `AppLoading` uses the shared token-sized spinner. Empty Stats ranges hide every content card, the Week chart, the Month heatmap, the breakdown and the Day list, but keep the filter bar, mode selector, arrows, date label and pending banner. A range containing today sends **Start studying** to Today; a past range sends **Go to today** through `StatsSelection.goToToday`, which keeps the mode. A filtered empty Month now replaces the calendar as well (the old A13 exception is gone). Today's empty card offers **Add a past session** because the Start card is primary. Day Detail's **Add a session** opens plain manual add with no date prefill. A zero-session CSV export shows `No sessions to export yet.` and opens no share sheet. The Library no-plans state is effectively unreachable in a normal install because the General plan is seeded; the archived hint appears only while the archived view is empty. FR-PLN-2's icon picker remains consciously skipped because the UI spec has no icon control; plan icons stay fixed. The four T-37 helper tests and one fresh-install smoke test cover the host behaviour; device text scale, TalkBack and the real share sheet remain unverified.
- **Theme:** light/dark themes are fully wired through the Settings row; System is the default and the fallback while settings load or fail. Changing the selection does not rebuild or lose the active timer.
- **Long-press/tap semantics** on the mini bar and some cards are built for accessibility, but not device-verified.

### Repository/tooling caveats

- README.md is still the default Flutter template except for a testing section; the real documentation is in `docs/`.
- No CI configuration exists; verification is local.
- Release signing is the debug key; package id is unconfirmed.
- Android NDK and Kotlin incremental-compiler workarounds are pinned for this Windows machine (see section 3).
- `DateTime.now()` is confined to `systemClock()`, a few repository constructor defaults and the first-launch seed; feature code takes an injected `Clock`.
- The leftover T-13 placeholder `lib/features/plans/presentation/subject_picker_sheet.dart` was deleted in T-32; the live picker is `lib/features/timer/presentation/subject_picker_sheet.dart`.
- Documentation says five minutes for `run_tests.ps1`; the script uses 180 seconds.

### Data/backup limitation

The database lives only on the device. There is no backup/restore yet, and CSV export cannot be re-imported. Losing or uninstalling the app loses the history. This is known and should be stated to any user relying on the MVP.

---

## 13. Working conventions for anyone continuing the project

These come from `AGENTS.md` and the ticket document and were followed for every completed ticket:

1. Work on **one ticket at a time, in order**. Do not start the next ticket until the owner confirms.
2. Read only the current ticket plus the spec sections it lists; do not read all docs every time.
3. Functional spec wins for data/rules; UI spec wins for layout/visuals. If unclear, stop and ask; do not guess.
4. Definition of done: acceptance items met, `flutter analyze` clean, relevant tests passing, ticket ticked in `docs/progress.md`, commit named with the ticket id.
5. No hard-coded colours/sizes/fonts; use the tokens from `lib/core/theme/tokens.dart`.
6. Domain folders must stay Flutter-free; no business logic in widgets.
7. All timestamps UTC epoch milliseconds; never keep a running counter as timer truth.
8. Never add the INTERNET permission, network calls, accounts, analytics or runtime font downloads.
9. Run tests with `flutter test --fail-fast --reporter expanded` (or `run_tests.ps1` on Windows).

### Key files to open first

| Concern | File |
| --- | --- |
| Product rules | `docs/01-functional-spec.md` |
| Visual/layout rules | `docs/02-theme-and-ui.md` |
| Ticket order and acceptance | `docs/03-implementation-tickets.md` |
| Live status and per-ticket notes | `docs/progress.md` |
| Schema | `lib/core/db/tables.dart`, `lib/core/db/app_database.dart` |
| Timer state machine | `lib/features/timer/domain/timer_transitions.dart`, `.../data/drift_timer_repository.dart` |
| Validation | `lib/features/timer/domain/session_validator.dart`, `.../domain/validation_error.dart` |
| Dashboard stats | `lib/features/dashboard/domain/stats_range.dart`, `.../stats_range_selection.dart`, `.../stats_summary.dart`, `.../stats_breakdown.dart`, `.../stats_calculator.dart`, `.../stats_result.dart`, `.../data/drift_stats_repository.dart`, `.../presentation/stats_screen.dart`, `.../presentation/providers/stats_providers.dart`, `.../domain/entity_totals.dart`, `.../domain/plan_sparkline.dart`, `.../presentation/providers/entity_totals_providers.dart` |
| Filters | `lib/core/filters/domain/session_filter.dart`, `.../data/session_criteria_predicate.dart`, `.../presentation/session_filter_notifier.dart`, `.../resolved_filter_provider.dart`, `.../filter_picker_sheets.dart`, `.../session_filter_bar.dart` |
| Totals UI | `lib/features/dashboard/presentation/entity_total_display.dart`, `.../presentation/widgets/study_sparkline.dart`, `.../plans/presentation/widgets/plan_card.dart`, `.../plan_total_header.dart`, `.../subject_list_tile.dart`, `.../recent_sessions_section.dart` |
| Week chart | `lib/features/dashboard/domain/chart_axis_scale.dart`, `.../week_chart_data.dart`, `.../presentation/widgets/week_bar_chart.dart`, `.../week_chart_formatters.dart`, `.../week_chart_legend.dart` |
| Month heatmap | `lib/features/dashboard/domain/month_heatmap_data.dart`, `.../presentation/heatmap_palette.dart`, `.../presentation/widgets/month_heatmap.dart`, `.../presentation/providers/month_heatmap_provider.dart` |
| Study day | `lib/core/domain/time/study_day.dart` |
| Notification | `lib/features/timer/data/timer_notification_service.dart`, `.../data/notification_action_runner.dart`, `.../data/timer_notification_background.dart` |
| Logs/editing | `lib/features/logs/domain/`, `.../data/session_edit_repository_impl.dart` |
| Undo | `lib/features/logs/presentation/providers/undo_controller.dart`, `.../domain/pending_undo.dart` |
| Pending banner | `lib/features/recovery/domain/pending_session.dart`, `.../presentation/widgets/pending_session_banner.dart` |
| Recovery | `lib/features/recovery/domain/recovery_rules.dart`, `.../data/drift_recovery_repository.dart`, `.../presentation/set_end_time_screen.dart` |
| Launch/resume + auto-stop | `lib/features/recovery/domain/auto_stop.dart`, `.../presentation/providers/launch_sequence_controller.dart`, `lib/main.dart` |
| Theme | `lib/core/theme/tokens.dart`, `.../app_theme.dart`, `.../theme_mode_provider.dart` |
| Settings | `lib/features/settings/presentation/settings_screen.dart`, `.../presentation/widgets/`, `.../domain/settings_options.dart`, `.../domain/settings_repository.dart` |
| Navigation | `lib/core/router/app_router.dart`, `.../app_routes.dart` |

---

## 14. Manual emulator checklist (T-34 to T-38)

No emulator or physical device has been used. Run these on the first Android device/emulator pass before calling the Settings screen device-verified:

- [ ] Open Settings from Today, Log and Stats; the AppBar says `Settings`, back returns to the same tab, and the rows appear in this order: Study day, Appearance, Focus, Session handling, More.
- [ ] Tap the day-start row. The real Material time picker appears, shows the current 12-hour value and respects the device's 12/24-hour preference. Pick 4:00 AM, tap OK, then confirm `Change day start?` / `This will regroup your existing history.` with Change.
- [ ] After the change, Log groups the same sessions under the new day, Today's total/window moves, and Stats Day/Week/Month follow without a manual refresh. Open and cancel the dialog: the value stays. Pick the same time: nothing is written.
- [ ] Force-stop and relaunch: 4:00 AM is still selected and the regrouping persists.
- [ ] Switch Theme System -> Light -> Dark -> System. Each applies immediately across the app, including dialogs and the bottom navigation, with no flash or lost timer state. Relaunch on each mode and confirm persistence.
- [ ] With Keep screen on enabled, open Focus and let the device's normal screen timeout elapse: the screen stays awake. Disable it and repeat: the screen sleeps normally. Toggling this setting must not affect an active session or the notification.
- [ ] Start a session with Show timer notification on: the notification appears. Turn the setting off in Settings: the notification disappears but tracking and Focus continue. Turn it on: the notification comes back. Relaunch with it off/on and confirm the stored value and notification agree.
- [ ] On Android 13+, deny POST_NOTIFICATIONS: the switch is disabled and shows `Allow notifications for StudyMate in system settings to use this.` while still displaying the stored on/off value. Grant the permission in system settings and resume the app: the switch becomes enabled and the notification syncs. On Android 12 or below, no disabled hint appears.
- [ ] Change Unfinished session threshold to 1 hour, leave a RUNNING session older than one hour, and confirm Today/Stats show the pending banner. Change Auto-stop to 4 hours and confirm a forgotten RUNNING session is auto-stopped on the next launch/resume. Change Minimum session length to 5 minutes and stop a shorter session: the save/discard prompt appears. Select `Off` for auto-stop and minimum length and confirm no auto-stop and no short-session prompt.
- [ ] Set a value outside the presets through a debug repository write (for example 3 hours), reopen the dialog, and confirm 3 hours is listed and selected. Changing it back to a preset saves normally.
- [ ] Manage Plans and Subjects opens the Library, and back returns to Settings. About shows `StudyMate` and a version/build that matches the installed APK; while package info is loading no fake version is shown.
- [ ] Check a 360 dp phone and 1.3 text scale in light and dark: no overflow, clipped copy, or unreachable row; every row and switch meets the 48 dp touch target. Turn on TalkBack and confirm the switch roles/states, the day-start value and the About version are announced sensibly.
- [ ] **CSV (T-35):** export an empty log and a log with a quoted/comma/line-break note; open the share sheet, cancel it, and confirm the app stays usable. Export again and confirm the previous file is replaced, not accumulated. Confirm success reports the right session count and a forced write failure shows the generic message with no share sheet.

- [ ] **Visual polish (T-38):** open Focus on a running session. The halo pulses smoothly (about 1.5 s each way) with no bounce; Pause stops it, fades it within ~250 ms and dims the ring; Resume brings it back. Turn on the system Remove animations setting, reopen Focus: the ring is static, and the Paused label still changes without overflow.
- [ ] Stats Day with two sessions separated by a pause: the timeline sits between the total and the breakdown, shows two coloured blocks with a gap, and the hour labels read the configured day start plus 25/50/75% (e.g. 4 AM, 9 AM, 2 PM, 7 PM for a 4 AM start; a 4 AM start gives roughly 10 AM, 4 PM and 10 PM). A session that crosses the day end shows the right chevron and `continues past day end`; an empty day shows no timeline. Check 360 dp, 1.3 text scale, light and dark, and TalkBack (`Timeline of the day: ...`).
- [ ] Totals count up from `0m` on first load and from the old value when switching Day/Week/Month; TalkBack announces the final value, not intermediate numbers. With Remove animations on, they appear immediately. Week bars animate once on load and Month cells cross-fade on theme or range changes; the Today Start/active card swap does not jump.
- [ ] **Onboarding (T-36):** fresh install shows `StudyMate` / `Track your study time, calmly.` and no bottom navigation. Tap `Get started`, enter a plan and subject, pick a colour, tap `Next`, pick 4:00 AM, tap `Finish`: Today opens, the plan is selected, a post-midnight session counts to the previous day, and a relaunch stays on Today. Repeat with Skip on Welcome, Skip on the plan step, and Skip on the day-start step; each ends on Today (or advances) and does not crash. Enter a duplicate and a 41-character name: the inline errors appear and no rows are written. Press system back on steps 2 and 3: it returns one step. Double-tap Finish: exactly one plan is created. Kill the app mid-flow and relaunch: no partial plan/subject. Check 360 dp, 1.3 text scale, light/dark, keyboard and TalkBack.

- [ ] **Empty states and error states (T-37):** fresh install with onboarding done. Today shows `No sessions yet today. Ready when you are.` and **Add a past session**; tapping it opens manual add. Log shows the shared empty log and **Add a session**. Stats Day today shows `No study time yet today. Ready when you are.` and **Start studying**, which opens Today; navigate to a past day and check **Go to today** keeps Day mode, and repeat for Week and Month (Month hides the heatmap). Filter Log and Stats until nothing matches: the shared filtered state and one Clear action replace the list, including Month Stats. Open a Day Detail with no sessions, check **Add a session** opens plain manual add (no date prefill), then check the Day Detail error state shows the generic line and **Try again** (it hides the raw error). Export CSV with zero sessions: snackbar only, no share sheet. Check Library's archived-only hint while showing archived items. Force a repository/widget failure where possible and confirm the shared generic message plus retry, never a raw exception. Check 320 dp, 1.3 text scale, light/dark and TalkBack announcement order.

---

## 15. Bottom line

StudyMate currently has a working, well-tested foundation and a complete timer/log/edit/recovery loop. The data model and invariants are the strongest part: duration is derived, timestamps are authoritative, edits and recovery are transactional, and the notification background path was designed for a killed app. The dashboard, settings, CSV export, first-run onboarding and shared empty/error/loading states now have real UIs; the only remaining gap is the owner's on-device validation of the signed release. Confidence is currently limited to the host: 2,344 automated tests, a clean analyzer and a signed release build, with no emulator or device run yet. Phase 5 is complete: T-26 (launch/resume sequence and auto-stop) is done. Phase 6 is complete: T-27 (dashboard data layer), T-28 (Stats screen shell), T-29 (Week chart), T-30 (Month heatmap), T-31 (Day view and Day Detail) and T-32 (totals in Library, details and pickers) are done. Phase 7 is complete: T-33 (filters), T-34 (Settings), T-35 (CSV export), T-36 (onboarding), T-37 (empty states and SHOULD-item sweep), T-38 (visual polish and timeline), T-39 (verification) and T-40 (signed release build) are done; only the owner's on-device checks remain.

---

## 16. App icon (early part of T-40, added before T-39)

The launcher icon half of T-40 is done ahead of T-39. No signing, release build, emulator or device run was involved, and no app logic or UI code changed.

**Assets and render tool**

- `assets/icon/src/ic_foreground.svg`, `ic_monochrome.svg`, `ic_full.svg` — fixed artwork (geometry untouched): an open white ring with an amber dot on `#5B5BD6`; the foreground already carries its own safe-zone padding.
- `tool/generate_icons.mjs` + root `package.json` (dev dependency `@resvg/resvg-js` 2.6.2) render the SVG sources to PNG. `node_modules/` is git-ignored and no app package or permission was added.
- Rendered outputs: `assets/icon/ic_foreground.png` (432x432), `assets/icon/ic_monochrome.png` (432x432), `assets/icon/icon_full_1024.png` (1024x1024) and `assets/icon/play_store_512.png` (512x512, for the store listing).

**flutter_launcher_icons**

- `flutter_launcher_icons: 0.14.4` added to `dev_dependencies` (exact pin like the other packages) and configured in `pubspec.yaml` with `android: true`, `ios: false`, `image_path: assets/icon/icon_full_1024.png`, `min_sdk_android: 26`, `adaptive_icon_background: "#5B5BD6"`, `adaptive_icon_foreground: assets/icon/ic_foreground.png`, `adaptive_icon_monochrome: assets/icon/ic_monochrome.png` and `adaptive_icon_foreground_inset: 0`. The installed 0.14.4 does support the inset key (its default is 16); 0 keeps the artwork's own padding, so nothing is shrunk twice.
- Generated Android resources:
  - `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` — `<background android:drawable="@color/ic_launcher_background"/>`, a `<foreground>` and a `<monochrome>`, both inset `0%`.
  - `android/app/src/main/res/values/colors.xml` — `ic_launcher_background = #5B5BD6` (new file).
  - `ic_launcher_foreground.png` and `ic_launcher_monochrome.png` in `drawable-mdpi/hdpi/xhdpi/xxhdpi/xxxhdpi`.
  - `ic_launcher.png` replaced in all five `mipmap-*` buckets (legacy icon).

**Unchanged:** `AndroidManifest.xml` still says `android:label="StudyMate"` and `android:icon="@mipmap/ic_launcher"`; the main manifest still declares only `POST_NOTIFICATIONS` and no INTERNET permission (only the pre-existing debug/profile manifests keep Flutter's development INTERNET permission). No graded/resource-shrinking change, no `raw/keep.xml` change, and no runtime asset registration was needed.

**Commands and results (all with an external timeout)**

| Command | Result |
| --- | --- |
| `npm install` | 2 packages added, 0 vulnerabilities (8 s) |
| `node tool/generate_icons.mjs` | wrote all four PNGs; dimensions verified 432/432/1024/512 |
| `flutter pub get` | resolved `flutter_launcher_icons 0.14.4` (+ `image`, `archive`, `posix`); `cli_util` moved to 0.4.2 for the tool |
| `dart run flutter_launcher_icons` | `Successfully generated launcher icons` |
| `flutter analyze` | `No issues found!` (114 s, cold cache) |
| `flutter test --fail-fast --reporter compact --timeout 30s` | **2,286 tests passing** across the whole host suite in 2 min 04 s; no test hung or timed out |

The legacy icon and a host-side composite of the adaptive layers (background colour plus foreground at inset 0) were inspected as images: the ring and amber dot are centred inside the safe zone with no clipping or extra shrink. The icon still needs the owner's on-device check (launcher, themed icons on Android 13+, round/squircle masks) as part of T-39/T-40.
---

## 17. T-34b — Restore default settings (28 Nov 2026)

**Status:** done. This section records the ticket that follows the T-38 snapshot above; the rest of the report is otherwise unchanged.

**What it does.** Settings now ends with a normal, non-destructive `Restore default settings` row in its own `Defaults` section below About. Its subtitle is `Reset preferences. Your study data is not affected.` Tapping it consults one pure helper over the seven resettable values. When every value is already default it shows `Settings are already at their defaults` and opens no dialog. Otherwise it opens the confirmation dialog with the exact UI-spec copy; the extra line `Your history will be regrouped to match the 12:00 AM day start.` appears only when the current day start is not 12:00 AM. Cancel changes nothing; Restore runs one Drift transaction that deletes the seven stored rows so every typed accessor falls back to `SettingDefaults`. Success shows `Settings restored to defaults`; a thrown repository error shows `Couldn't restore settings. Try again.` and leaves the data unchanged. There is no Undo and the row is not red. A second tap while the dialog is open or the write is running is ignored.

The seven resettable keys are `day_start_minutes`, `theme_mode`, `keep_screen_on`, `show_timer_notification`, `unfinished_threshold_hours`, `auto_stop_hours` and `min_session_seconds`. `last_plan_id`, `last_subject_id`, `onboarding_done`, `notification_permission_asked`, `notification_hint_dismissed`, plans, subjects, sessions and session segments are never touched. No defaults are written: a missing row is the default.

**Files added/modified.**

- Added `lib/features/settings/presentation/restore_defaults_controller.dart` (`RestoreDefaultsController`, `RestoreDefaultsOutcome`, provider) and its test.
- Added `lib/features/settings/presentation/widgets/restore_defaults_dialog.dart` and its widget test. Dialog strings are generated from `SettingDefaults` and the existing formatters.
- `lib/features/settings/domain/setting_keys.dart`: one `resettablePreferenceKeys` list next to the key definitions, with the exclusion comment.
- `lib/features/settings/domain/settings_repository.dart`: `restoreDefaults()` and the pure `appSettingsAtDefaults(AppSettings)` helper.
- `lib/features/settings/data/settings_repository_impl.dart`: transactional delete of only the resettable keys.
- `lib/features/settings/domain/settings_options.dart`: `formatOnOff`, `formatThemeMode` and `formatSecondsExact` for the dialog copy.
- `lib/features/settings/presentation/settings_screen.dart`: the `Defaults` section, tile, dialog wiring and outcome snackbars; no business logic in the widget.
- Tests extended: `test/features/settings/data/settings_repository_impl_test.dart` (7), `test/features/settings/domain/settings_options_test.dart` (3), `test/features/settings/presentation/settings_screen_test.dart` (3 new, including failure and notification-preservation checks), `test/features/timer/presentation/providers/timer_notification_coordinator_test.dart` (2).
- Docs: `01-functional-spec.md` v1.4 with FR-SET-10, `02-theme-and-ui.md` v1.4 with the Settings row and exact dialog copy, `03-implementation-tickets.md` v1.4 with T-34b, and `docs/progress.md` ticked.

**Verification (host only).**

- Whole-project `flutter analyze`: `No issues found!`
- Whole host suite: **2,334 tests passing** in 1 min 55 s, 0 failures (`flutter test --fail-fast --timeout 60s --reporter expanded`, external timeout).
- New tests: 27 (7 repository, 3 formatter, 7 controller, 5 dialog, 3 screen, 2 notification integration).
- Domain purity holds (no Flutter imports under `domain/`); only `lib/core/theme/tokens.dart` contains `Color(0x...)`; `schemaVersion` remains 1; no new package, permission, network call or `DateTime.now()` in feature code.
- No emulator, device, `flutter run` or integration test on a device was run. T-17 wiring needed no fix: the existing coordinator already re-syncs on `show_timer_notification` stream changes.

**Deviations / open issues.**

- `formatSeconds(60)` returns `1 minute`, but the required dialog line is `Minimum session length: 60 seconds`. Added `formatSecondsExact` so the dialog uses the exact spec copy; the Settings row still uses the existing `1 minute` format.
- The dialog deliberately uses the spec's short labels (`Keep screen on`, `Unfinished session limit`) even though the Settings rows use `Keep screen on during focus` and `Unfinished session threshold`.
- The restore row has no loading indicator or disabled state; the controller's `isRunning` guard makes extra taps no-ops, which is sufficient for this dialog-sized operation.

**Manual checks still needed (owner, on device).**

- [ ] Change the day start, theme, keep-screen-on, notification switch, unfinished threshold, auto-stop and minimum length; tap Restore and confirm all seven return to their defaults and the values rebuild immediately.
- [ ] With a 4:00 AM day start, open the dialog and confirm the extra `Your history will be regrouped to match the 12:00 AM day start.` line; with 12:00 AM, confirm the line is absent.
- [ ] With everything already default, tap the row and confirm only `Settings are already at their defaults` appears and no dialog opens.
- [ ] Start a session, turn Show timer notification off, then restore: the RUNNING notification returns. With Android 13+ notification permission denied, restore keeps the stored switch true but disabled and posts nothing.
- [ ] Cancel the dialog and confirm nothing changes; tap Restore twice quickly and confirm one write. Confirm there is no Undo action and the row is not styled as destructive.
- [ ] Confirm plans, subjects, logs and onboarding state are unchanged after a restore (onboarding is not shown again and the last-used plan/subject are kept).
- [ ] Check the row, dialog and snackbars at 360 dp, 1.3 text scale, light and dark, and with TalkBack.

---

## 18. T-40 — Signed release build (30 Nov 2026)

**Result:** a signed 1.0.0+1 release exists for all three ABIs and as an AAB. No app code or behaviour changed; the only changes are Gradle signing/R8 configuration, `.gitignore`, `android/app/proguard-rules.pro` and documentation.

**Steps, commands and host timings**

| Step | Command | Result | Time | Timeout |
| --- | --- | --- | --- | --- |
| Preflight | read `build.gradle.kts`, manifests, `pubspec.yaml`, icon resources and ProGuard state; `git status`; file-existence check on the keystore and `key.properties` (contents never printed) | Kotlin DSL; app id/namespace/label already correct; version `1.0.0+1`; upload key present; release previously fell back to debug signing | — | — |
| Clean | `flutter clean` | build output removed | 3.7 s | 120 s |
| Dependencies | `flutter pub get` | resolved; 23 packages reported newer but constrained | 2.9 s | 120 s |
| Analyze | `flutter analyze` | 0 issues | 10.2 s | 180 s |
| Tests | `flutter test --fail-fast --reporter expanded` | 2,344 passed, exit 0 | 2 min 36 s | 600 s |
| Universal APK | `flutter build apk --release` | 64.19 MiB APK | 136.8 s | 1,200 s |
| Split APKs | `flutter build apk --release --split-per-abi` | arm64 22.66 MiB, armv7 20.33 MiB, x86_64 24.08 MiB | 31.4 s | 1,200 s |
| App bundle | `flutter build appbundle --release` | 61.77 MiB AAB | 23.7 s | 1,200 s |

`build_runner` was skipped: `lib/core/db/app_database.g.dart` is committed, tracked and unmodified in `git status`, and the schema version did not change.

**Artifacts (git-ignored `release/`)**

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `studymate-1.0.0-universal.apk` | 67,307,383 (64.19 MiB) | `a5479f96bc8e9f9dda6636950a036b7cd19ed8e2178e1746ccc7f11725b18403` |
| `studymate-1.0.0-arm64-v8a.apk` | 23,764,575 (22.66 MiB) | `2d558a7819fe7c4f1b9de41d76f3418b0bb2ba93de58ce2c2b04ad6f49900b80` |
| `studymate-1.0.0-armeabi-v7a.apk` | 21,321,127 (20.33 MiB) | `28b3960af5feeb374b4a8c9577b720344b44b8af6746b0ca13b31a26c9515852` |
| `studymate-1.0.0-x86_64.apk` | 25,249,075 (24.08 MiB) | `5fdcaea23eaea58c418b2e8600364075760a9557edec446a4772bead9116c3c6` |
| `studymate-1.0.0.aab` | 64,774,429 (61.77 MiB) | `4f90e5aa283cca5cbfd19cd8e9b6efae51e751817e4ad4727764c320f4e5e604` |

The build commands and version-bump procedure are in [docs/RELEASE.md](RELEASE.md).

**Signing**

- Upload keystore at `D:/StudyMate-keys/studymate-upload.jks`, referenced by the git-ignored `android/key.properties`. The APK/AAB are signed with `CN=Hasibul Hasan, OU=Development, O=StudyMate, L=Meherpur, ST=Khulna, C=BD`, SHA-256 `22:79:94:01:FF:49:BD:8B:94:6B:4F:B9:85:D4:0D:03:36:69:5C:C2:FD:52:81:2B:E4:CF:FE:CF:62:09:E7:DD` (not the Android debug key).
- APK signature schemes: v2 only, one signer. The AAB passes `jarsigner -verify` (JAR signature; the self-signed chain warning is expected).
- `android/key.properties`, the keystore and `release/` are absent from `git ls-files`; `git check-ignore` confirms both ignore layers.

**Built release manifest**

Permissions in the artifact: `android.permission.POST_NOTIFICATIONS` (app), `android.permission.VIBRATE` and the app-private signature permission `com.hasibul.studymates.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (androidx.core). There is **no INTERNET** permission. `RECEIVE_BOOT_COMPLETED` and `WAKE_LOCK` are also absent, correctly: the app schedules no notifications, and `wakelock_plus` uses `FLAG_KEEP_SCREEN_ON` rather than a wake lock. `android:debuggable` is not present. `android:extractNativeLibs` is `false`, label `StudyMate`, icon `@mipmap/ic_launcher`; minSdk 26, targetSdk 36, versionCode 1, versionName 1.0.0. Components are the Flutter `MainActivity`, the `ActionBroadcastReceiver` (notification actions), the `share_plus` provider/receiver, `androidx.startup` and the profile installer.

**R8 decision: kept on**

- Flutter's Gradle plugin forces `isMinifyEnabled = true` and `isShrinkResources = true` for release; disabling them would need an explicit override. They were left at the plugin defaults.
- `flutter_local_notifications` 23.0.1 auto-supplies Gson's rules (documented since v19) and annotates its models/receivers with `@Keep`; `res/raw/keep.xml` already keeps `@drawable/ic_stat_timer`. `android/app/proguard-rules.pro` adds a belt-and-braces package keep for `com.dexterous.flutterlocalnotifications.**` and `-keepattributes Signature`.
- Artifact evidence: `mapping.txt` keeps the plugin class names, `apkanalyzer dex packages` shows `ActionBroadcastReceiver` with `onReceive`/`startEngine`, and `resources.arsc` contains `drawable/ic_stat_timer`. No `--obfuscate` flag was used.

**Warnings and problems**

- The first Gradle attempt failed to compile the new signing check (`it.allTasks` inside the `whenReady` receiver lambda). Fixed to `allTasks` and rebuilt; no behaviour change.
- Non-blocking warnings: AGP 9 deprecation of the old `android` DSL (`android.newDsl=false`, pre-existing), a CupertinoIcons font-tree-shake warning (no `CupertinoIcons` reference exists in `lib/` or `pubspec.yaml`, so it comes from a transitive package), Java 25 native-access warnings and an SDK XML v4 warning. None changed the artifacts.

**Not done**

No emulator, device, `flutter run`, install or integration test was used. The release notification path, install/upgrade and layout therefore remain owner-verified only.

**Owner on-device checklist**

1. Uninstall the debug build, install `release/studymate-1.0.0-arm64-v8a.apk`, launch it and confirm the `StudyMate` label and new icon, with no debug banner.
2. Start a session, background the app and swipe it away from recents; confirm the timer notification still appears and that Pause/Resume/Stop work and update the app, including after the app was killed.
3. On Android 13+, test notification permission allow, deny and Don't ask again; confirm the Settings switch/notice and that nothing is posted when denied.
4. Force-stop the app mid-session, reopen it and confirm elapsed time is correct (no reset, no double count) and that recovery/auto-stop behaves.
5. Export CSV, open the share sheet and the file; check the name, BOM, columns and Bangla text. Confirm a failure never shares a partial file.
6. Switch System/Light/Dark, toggle keep-screen-on and confirm the active timer keeps the screen awake and the choice survives a restart.
7. Turn on airplane mode and confirm the whole app still works (no network, no INTERNET permission).
8. Smoke-test at 360 dp, 1.3 text scale, rotation and TalkBack on Today, Log, Stats and Settings for overflow and unreadable labels.

