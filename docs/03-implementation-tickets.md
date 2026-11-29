# StudyMate: MVP Implementation Tickets

Version 1.4 | 28 Nov 2026 | Replaces the first ticket list. Written against `01-functional-spec.md` v1.4 and `02-theme-and-ui.md` v1.4.

Build the tickets **in the order listed**. Each ticket depends only on earlier ones, so there is never a choice to make about what comes next. Tick each one off in `docs/progress.md`.

## How to use this document

1. Read only the ticket you are on, plus the spec sections it lists.
2. Do not start a phase until the previous phase's done criteria pass (the functional spec §1 rule).
3. For data, rules and behavior the functional spec wins. For layout, navigation, copy and visuals the UI spec wins. If they still disagree, stop and ask the owner.
4. Definition of done for every ticket: acceptance items met, `flutter analyze` clean, relevant tests written and passing, committed with the ticket ID (for example `T-11: timer repository`).
5. Out of scope for the whole build: accounts, follow or sharing, backend or sync, goals, streaks, leaderboards, Pomodoro, iOS or web, widgets, edit history.

## Phase overview

| Phase | Tickets | Done when |
| --- | --- | --- |
| Phase 0: Foundation | T-01 to T-07, T-07b | App runs, themed, database created, three-tab shell with every screen reachable. |
| Phase 1: Plans and Subjects | T-08 to T-10 | You can create BCS > English, archive it, and the delete rules behave. |
| Phase 2: Timer core | T-11 to T-16, T-16b | Killing the app mid-session keeps the correct elapsed time and pauses are excluded. |
| Phase 3: Notification | T-17 to T-18 | Pause and Stop work from the notification with the app killed. |
| Phase 4: Logs and editing | T-19 to T-23 | Edit dry runs A and B pass. |
| Phase 5: Recovery | T-24 to T-26 | Forgotten RUNNING and PAUSED scenarios work. |
| Phase 6: Dashboard | T-27 to T-32 | Totals match hand calculations and the day-start setting works. |
| Phase 7: Settings, polish and release | T-33 to T-40 (includes T-34b) | All MUST items verified, release build installed on a real phone. |

## Contradictions between the specs (already fixed in v1.1)

These were resolved before the tickets were written. Both spec files already contain the fix, so the agent will not see the old text.

| Topic | The conflict | Resolution |
| --- | --- | --- |
| Day attribution | Func spec split sessions across study days; UI spec and your decision: whole session counts toward its start day. | Whole session counts toward its start day. Removed DaySplitter, rewrote §11 and §12 of the functional spec. |
| Editing model | Func spec edited session start and end with trim rules; UI spec edits segments. | Segment-level editing. §10 of the functional spec rewritten; dry runs A and B kept as tests. |
| Tab and screen names | Home, Logs, Dashboard vs Today, Log, Stats. | Today, Log, Stats. Mapping added to the functional spec. |
| Visual design | Func spec said stock Material 3, no custom design system; UI spec defines a full theme. | UI spec wins. Func spec line replaced. |
| Active session in Today total | UI spec included a running session; func spec excludes active sessions. | Excluded until completed. UI spec line changed. |
| User name on Today | UI spec greeted by name; the app has no accounts. | No name. Gear icon on every tab replaces the profile icon. |
| Subject color | UI spec: subjects can override the plan color; schema had no column. | Added nullable `color` to `subjects` in schema v1. |
| Dashboard ranges and cards | Func spec had Custom range and four cards; UI spec has Day, Week, Month and its own cards. | UI spec wins. Month heatmap promoted from SHOULD to MUST. |
| Relaunch while running | UI spec prompted on every relaunch; func spec shows a banner only past the threshold. | Restore silently; banner only past the threshold. |
| Export format | UI spec said CSV or JSON; func spec says CSV. | CSV only. |
| Fonts and offline | UI spec's custom fonts vs no INTERNET permission. | Fonts bundled as assets, no runtime download. |
| Stop behavior | UI spec has a Stop Summary sheet; func spec stopped immediately. | Stop opens the sheet; end time is the moment Stop was pressed. |
| Notification tap | Func spec opened Home; UI spec has a Focus Screen. | Opens the Focus Screen when a session is active. |

---

## Phase 0: Foundation

**Source:** Func spec §18 phase 0 + UI spec §2  
**Phase done when:** App runs, themed, database created, three-tab shell with every screen reachable.

### T-01 · Scaffold the Flutter project

**Spec:** 01-functional-spec.md §5 (A2), §16 Offline, §21  
**Depends on:** none

**Tasks**

1. In `D:\StudyMate` run `flutter create . --project-name studymate --org com.hasibul --platforms android`. The app was scaffolded as project `studymates` with application id `com.hasibul.studymates`; the StudyMate rename changed the Flutter project name to `studymate` but deliberately kept the application id (changing it would install a separate app and cut off existing data; the owner confirms it before publishing anywhere). Run it in the folder that already holds `docs/` and `AGENTS.md`.
2. Set `minSdk 26`, `targetSdk` to the latest stable, and the app label to `StudyMate`.
3. Add `flutter_lints`. In `analysis_options.yaml` enable `strict-casts`, `strict-inference`, `strict-raw-types`.
4. Do not add the INTERNET permission to the main manifest (debug and profile manifests add it for tooling; leave those alone).
5. `git init`, add `.gitignore`, first commit.

**Done when**

- App runs on an emulator or device
- `flutter analyze` reports zero issues

### T-02 · Packages and folder structure

**Spec:** 01-functional-spec.md §6  
**Depends on:** T-01

**Tasks**

1. Add dependencies: `flutter_riverpod`, `drift`, `drift_flutter`, `go_router`, `fl_chart`, `flutter_local_notifications`, `uuid`, `intl`, `share_plus`, `wakelock_plus`, `path_provider`, `package_info_plus`. Dev: `drift_dev`, `build_runner`, `mocktail`. Pin the versions in `pubspec.yaml`.
2. Create the feature-first structure of §6: `lib/core/` and `lib/features/{plans,timer,logs,recovery,dashboard,settings,onboarding}/{data,domain,presentation}`.
3. Wrap the app in `ProviderScope`.
4. Add a small test that fails if any file under a `domain/` folder imports `package:flutter`.

**Done when**

- `flutter pub get` and `dart run build_runner build` succeed
- The domain-purity test passes

### T-03 · Design tokens and themes

**Spec:** 02-theme-and-ui.md §2, §8  
**Depends on:** T-02

**Tasks**

1. Bundle fonts under `assets/fonts` and declare them in `pubspec.yaml`: Plus Jakarta Sans (600, 700), Inter (400, 500, 600), Noto Sans Bengali (regular, medium) as the fallback family. Do not use runtime font downloading.
2. Create `core/theme/tokens.dart` with: the light and dark palettes of §2.1, the 10 subject colors of §2.2, spacing (4, 8, 12, 16, 24, 32), radii (card 20, button 14, chip fully rounded, bottom sheet 28 top corners), screen padding 20, minimum touch target 48.
3. Build `ColorScheme.light` and `ColorScheme.dark` from the palette. Put Success, Warning and Text Secondary in a `ThemeExtension`.
4. Text styles per §2.3: Timer 64/600 Inter with `FontFeature.tabularFigures()`, Display 40/700, Headline 24/600, Title 18/600, Body 15/400, Label 13/500 (headings Plus Jakarta Sans, body Inter).
5. Component themes (`useMaterial3: true`): card, chip, bottom sheet, buttons, input decoration, navigation bar. Primary action button is a pill at least 64 high with a soft shadow.
6. `MaterialApp` reads a `themeModeProvider` (System for now; the setting is wired in T-34).
7. Use a throwaway gallery screen to check both themes, then delete it.

**Done when**

- Light and dark both render correctly
- No hard-coded colors or sizes outside the tokens file (grep for `Color(0x`)

### T-04 · Drift schema v1 and database setup

**Spec:** 01-functional-spec.md §7, §5 (A1, A3, A4), §16  
**Depends on:** T-02

**Tasks**

1. Tables `plans`, `subjects` (with the nullable `color` column), `sessions`, `session_segments`, `settings` exactly as §7.1. UUID text primary keys, `created_at` and `updated_at` everywhere, UTC epoch milliseconds for every timestamp.
2. Indexes from §7.1. Unique indexes on `lower(name)` for plans and on `(plan_id, lower(name))` for subjects. Foreign keys RESTRICT or CASCADE as specified.
3. Open the database with `drift_flutter`, enable `PRAGMA foreign_keys = ON` and WAL mode. The `AppDatabase` constructor takes an executor so tests can use an in-memory database and T-18 can open a second connection.
4. `schemaVersion = 1` with a migration strategy skeleton.
5. On first creation seed the plan General (`is_default = true`, color Indigo `#5B5BD6`, icon key `book`).

**Done when**

- Database is created on a device and General exists
- In-memory test inserts plan, subject, session and segments
- Deleting a plan that has a session is rejected (RESTRICT)

### T-05 · Pure time and validation logic

**Spec:** 01-functional-spec.md §5 (A3, A10), §7.2, §11, §15; 02-theme-and-ui.md §6  
**Depends on:** T-04

**Tasks**

1. In `domain/` (no Flutter imports) create the `Segment` and `Session` entities.
2. `sessionDuration(segments, now)` per I5: closed segments by their length, an open segment up to `now`.
3. `StudyDay.studyDayOf(startedAtMs, dayStartMinutes, zone)` and `StudyDay.studyDayRange(date, dayStartMinutes)` returning `[start, end)` in UTC, built from local date components so daylight-saving days work.
4. `SessionValidator`: segment rules (start < end, ordered, no overlap, only the last segment may be open), not in the future, at least one segment, overlap against other sessions including an active one `[started_at, now]`. Error codes and messages exactly as §15.
5. `SessionState` derived from segments and `ended_at` (I3).
6. Duration formatters: `2h 30m` and `HH:MM:SS`.

**Done when**

- Unit tests: duration for 1, 2 and 3 segments (the 100 min example in UI §6.1), running session uses `now`
- Unit tests: the four study-day rows of §11 plus day start 00:00, a non-UTC zone and a daylight-saving day
- Unit tests: every error code of §15

### T-06 · Settings repository

**Spec:** 01-functional-spec.md §7.1 (settings keys), FR-SET, FR-DSH-9, FR-DSH-10  
**Depends on:** T-04

**Tasks**

1. Typed accessors with defaults: `day_start_minutes` 0, `unfinished_threshold_hours` 8, `auto_stop_hours` 0, `min_session_seconds` 60, `last_plan_id`, `last_subject_id`, `theme_mode` system, `keep_screen_on` true, `onboarding_done` false. (`show_timer_notification` is added later in T-16b.)
2. Range checks (`day_start_minutes` 0 to 1439).
3. Riverpod stream providers so screens react to changes.
4. Decision, already made: study-day grouping is computed at read time from `started_at` and the current `day_start_minutes`, so changing it regroups all history. Never store a day key.

**Done when**

- Defaults on a fresh database
- Updating a setting emits on its stream
- Values survive an app restart

### T-07 · App shell and navigation skeleton

**Spec:** 02-theme-and-ui.md §3, §4; 01-functional-spec.md §13  
**Depends on:** T-03, T-06

**Tasks**

1. `go_router` with a stateful shell: bottom `NavigationBar` with Today, Log, Stats (filled icon when selected, outline otherwise, Material Symbols Rounded). Keep the destination list in one place so a fourth Friends slot can be added later. Do not build it.
2. A settings (gear) icon in the app bar of each tab, opening Settings.
3. Reserve a slot above the bottom nav for the mini timer bar on Log and Stats (empty for now).
4. Placeholder screens and route constants for every screen in UI §4 plus the Set end time screen of 01-functional-spec.md §13.
5. Tab state is preserved when switching. Android back behaves sensibly.

**Done when**

- Every screen is reachable from where UI §3 says it should be
- Tab state survives switching tabs

### T-07b · Rename Project to Plan in the existing code

**Spec:** 01-functional-spec.md §7.1, §6 (v1.2 rename); 02-theme-and-ui.md (v1.2 rename)  
**Depends on:** T-07

The owner renamed the parent level from Project to Plan after Phase 0 was built. The specs already use the new name. This ticket brings the Phase 0 code in line before Phase 1 builds on it. It changes names only, no behavior.

**Tasks**

1. Schema (T-04): rename the table `projects` to `plans`, and the column `project_id` to `plan_id` in `subjects` and `sessions`, including foreign keys, index names and the General seed. Stay on `schemaVersion = 1`: nothing has been released, so no migration is needed. Regenerate with `dart run build_runner build --delete-conflicting-outputs` and uninstall the app from the device or emulator so the old database file is removed. If the owner has real logged data to keep, stop and ask before doing this.
2. Settings (T-06): rename the key `last_project_id` to `last_plan_id`, with its accessor and provider.
3. Code names: rename the folder `lib/features/projects/` to `lib/features/plans/`, and rename files, classes, providers, route constants and variables that contain `project` or `Project` (for example `ProjectDetailScreen` becomes `PlanDetailScreen`, `project_subject_edit_sheet.dart` becomes `plan_subject_edit_sheet.dart`).
4. Visible text: change any placeholder or UI string that says Project to Plan.
5. Tests: update names and expectations in existing tests.
6. Leave unchanged: the Flutter project itself, `--project-name studymate`, and the word project where it means the codebase.

**Done when**

- A case-insensitive search for `project` in `lib/` and `test/` finds nothing
- `flutter analyze` is clean, all tests pass, the app runs and the General plan exists
- Committed as `T-07b: rename Project to Plan`

---

## Phase 1: Plans and Subjects

**Source:** Func spec §18 phase 1  
**Phase done when:** You can create BCS > English, archive it, and the delete rules behave.

### T-08 · Plan and subject repositories

**Spec:** 01-functional-spec.md FR-PLN-1 to 6, FR-SUB-1 to 6, I7, §15  
**Depends on:** T-05, T-06

**Tasks**

1. Repository interfaces in `domain/`, Drift implementations in `data/`, exposed through Riverpod with watch streams.
2. Names: trimmed, 1 to 40 characters. Plan names unique case-insensitively across archived ones too. Subject names unique within a plan. Errors E_NAME_EMPTY and E_NAME_TAKEN.
3. Rename, archive, unarchive. General can be renamed but not deleted or archived (FR-PLN-6).
4. Delete only with zero sessions, otherwise E_HAS_SESSIONS (offer archive). Deleting a plan deletes its subjects, in one transaction.
5. A session may have no subject (FR-SUB-5).
6. Move a subject to another plan (S): update `plan_id` on its sessions in one transaction, reject a name conflict.
7. Helper `subjectDisplayColor(planColor, subjectOverride)`: the plan color (a lighter or darker shade) unless the subject has its own color (UI §2.2).

**Done when**

- Repository tests (in-memory Drift) cover uniqueness, delete and archive rules, the default plan, I7

### T-09 · Library screen and Add/Edit sheet

**Spec:** 02-theme-and-ui.md §5.10, §2.2; 01-functional-spec.md FR-SET-5, FR-PLN-2  
**Depends on:** T-07, T-08

**Tasks**

1. Library (opened from Settings): plan cards with color, name, subject count. Total time shows `0m` until T-32. FAB to add a plan. Archived items behind a toggle.
2. Add/Edit bottom sheet: name, color picker with the 10 swatches, parent plan (subjects only), Archive. Inline errors with the §15 messages.
3. Deleting something with history is blocked and Archive is offered.

**Done when**

- You can create the plan BCS from the UI, rename it, archive it, and a delete attempt on General is refused

### T-10 · Plan Detail and Subject Detail

**Spec:** 02-theme-and-ui.md §5.10  
**Depends on:** T-09

**Tasks**

1. Plan Detail: list of subjects, add subject, edit, archive.
2. Subject Detail: edit, archive, move to another plan (S).
3. Totals, sparkline and recent sessions are placeholders until T-32.

**Done when**

- Library to Plan to Subject navigation works and you can create BCS > English

---

## Phase 2: Timer core

**Source:** Func spec §18 phase 2  
**Phase done when:** Killing the app mid-session keeps the correct elapsed time and pauses are excluded.

### T-11 · Timer repository and state machine

**Spec:** 01-functional-spec.md §8.1, §8.2, I1, I3, I4, I6, FR-TMR-1 to 6, E_ACTIVE_EXISTS  
**Depends on:** T-05, T-08

**Tasks**

1. `TimerRepository` with `start(planId, subjectId?)`, `pause`, `resume`, `stop(note?, stopAt)`, `discard`. Each runs in one database transaction and enforces the invariants. Invalid transitions throw and change nothing.
2. `start` creates the session (source TIMER) with an open segment and saves the last used plan and subject. It is rejected with E_ACTIVE_EXISTS when an active session exists.
3. `stop` takes the stop instant from the caller (needed by the Stop Summary sheet, T-15). Stopping a PAUSED session uses the end of the last segment.
4. `watchActiveSession()` stream.
5. Query: completed sessions with their segments whose `started_at` lies in an instant range (used by Today, Log and Stats).

**Done when**

- Tests per §17: every valid transition, invalid ones rejected, elapsed with pauses, stop while paused, start rejected when active, state restored after reopening the database

### T-12 · Timer providers and elapsed time

**Spec:** 01-functional-spec.md §8.2, §8.3 step 1, FR-TMR-3, FR-TMR-9  
**Depends on:** T-11

**Tasks**

1. `activeSessionProvider` (stream) and an `elapsedProvider` derived from stored segments plus `now`. Never keep a running counter as the source of truth.
2. A one-second ticker that only runs while a timer widget is visible (autoDispose). Recompute on `AppLifecycleState.resumed`.
3. Expose the paused total for display (derived, not stored).
4. On launch restore the active session silently (the pending and auto-stop checks come in T-24 to T-26).

**Done when**

- Widget or provider tests for the derived values
- Manual: kill the app while running, reopen, the elapsed time is correct

### T-13 · Subject Picker sheet

**Spec:** 02-theme-and-ui.md §5.3; 01-functional-spec.md FR-TMR-8, FR-SUB  
**Depends on:** T-09, T-12

**Tasks**

1. Bottom sheet (radius 28) with a search field and a Recent row of 3 or 4 chips.
2. Subjects grouped under collapsible plan headers with plan color. Plan totals are placeholders until T-32.
3. Only non-archived items. Include a No subject choice.
4. + New subject opens the Add sheet of T-09 and returns the new selection.

**Done when**

- Picking returns plan and optional subject; the last used pair is pre-selected

### T-14 · Today screen

**Spec:** 02-theme-and-ui.md §5.2; 01-functional-spec.md FR-TMR-1, 5, 8, FR-EDT-7  
**Depends on:** T-11, T-13

**Tasks**

1. Greeting by time of day (no user name), date, gear icon.
2. Today card: 40sp amber total of completed sessions whose `started_at` is in the current study day (including ones that ended after the boundary, excluding active sessions). Thin stacked bar by subject color.
3. Start card: remembered Plan > Subject chip (opens the picker) and the large Start pill. Start creates the session and pushes the Focus Screen. Light haptic on Start.
4. When a session is active the card becomes Session running, HH:MM:SS, Open (opens the Focus Screen).
5. Today's sessions list and the empty state `No sessions yet today. Ready when you are.`

**Done when**

- Starting from Today opens the Focus Screen route
- Today total respects the day-start setting

### T-15 · Focus Screen and Stop Summary

**Spec:** 02-theme-and-ui.md §5.4, §5.5; 01-functional-spec.md FR-TMR-2, 4, 6, 7, 9  
**Depends on:** T-14

**Tasks**

1. Full-screen: minimize (X or back), Plan > Subject, ring (static for now), 64sp tabular timer, a line like `Started 8:00 AM · Paused 25m`, Pause or Resume and Stop pills at least 64 high, optional note field.
2. Paused state: ring dimmed, label Paused, primary button Resume.
3. Keep the screen awake with `wakelock_plus` while open, controlled by `keep_screen_on` (default on).
4. Haptics: light on Start, Pause, Resume; medium on Stop.
5. Stop captures `stopAt = now` and opens the Stop Summary sheet: active duration (large), `Started · Ended · Paused` line, change subject, note (max 280). Save completes the session with `ended_at = stopAt`. Keep going dismisses and changes nothing. Discard asks for confirmation. If the duration is below `min_session_seconds` show the short-session notice with Save and Discard (FR-TMR-7). After Save return to Today.
6. Closing the Focus Screen without stopping leaves the session running.

**Done when**

- Full run: start, pause, resume, stop, save
- Kill the app mid-session and reopen: elapsed time is right and pauses are excluded (the Phase 2 done criterion)

### T-16 · Mini timer bar

**Spec:** 02-theme-and-ui.md §3 (Global element)  
**Depends on:** T-15, T-07

**Tasks**

1. Bar above the bottom nav on Log and Stats while a session is running or paused: plan > subject and the time. Soft shadow.
2. Tap opens the Focus Screen.

**Done when**

- The bar appears and disappears with the session state and stays in sync with the Focus Screen

---

### T-16b · Add show_timer_notification setting

**Spec:** 01-functional-spec.md §7.1, §14, FR-SET-9  
**Depends on:** T-06

Phase 0 is already built, so this adds one key to the existing settings repository. No UI yet (the switch comes in T-34).

**Tasks**

1. Add the key `show_timer_notification`, boolean, default `true`, stored like the other boolean settings.
2. Add a typed accessor, an update method and a stream provider, matching the existing pattern.
3. Add a one-shot read method that works from a plain `AppDatabase` without Riverpod, so the background isolate in T-18 can call it.

**Done when**

- Fresh database returns `true`
- Updating the value emits on the stream
- The value survives reopening the database
- The one-shot read works with a second `AppDatabase` on the same file

---

## Phase 3: Notification

**Source:** Func spec §18 phase 3, §14  
**Phase done when:** Pause and Stop work from the notification with the app killed.

### T-17 · Timer notification

**Spec:** 01-functional-spec.md §14, FR-TMR-10, FR-SET-9  
**Depends on:** T-15, T-16b

**Tasks**

1. Channel `study_timer`, low importance, no sound.
2. Create one shared function (for example `TimerNotificationService.sync`) that is the only place that posts, updates or cancels the notification. It takes the database or repositories as parameters so T-18 can call it from a background isolate. On every call it: reads `show_timer_notification` from the database (never cached), checks notification permission, then posts, updates or cancels. It cancels when there is no active session, when the setting is off, or when permission is denied.
3. RUNNING: ongoing notification with the chronometer on and `when = now - elapsedMs`; title `Studying: Plan > Subject`; actions Pause and Stop.
4. PAUSED: ongoing, no chronometer, text `Paused` and the elapsed time; actions Resume and Stop.
5. Call `sync` from the UI on every state change. Remove the notification on completion or discard.
6. Listen to the setting stream in the UI isolate. When it changes, call `sync` immediately: off cancels the notification, on posts it for the active session.
7. Tapping opens the Focus Screen when a session is active, otherwise Today.
8. Request `POST_NOTIFICATIONS` on first launch (Android 13+) with `flutter_local_notifications` (no extra package). If denied the timer still works and Today shows a one-time hint (store a flag), but never when `show_timer_notification` is off. Expose a provider with the current permission state, re-checked on `AppLifecycleState.resumed`, for the Settings switch in T-34.
9. No foreground service. The Stop action completes the session immediately with `ended_at = now` and no note.

**Done when**

- Notification mirrors the timer state
- Denying the permission does not affect tracking
- With the setting off nothing is posted and an existing notification is removed
- Turning the setting on mid-session posts the current state
- Unit tests with a fake notification plugin cover off, on and mid-session toggling

### T-18 · Notification actions in a background isolate

**Spec:** 01-functional-spec.md §14 (background isolate), FR-SET-9  
**Depends on:** T-17

**Tasks**

1. Register a top-level `@pragma('vm:entry-point')` handler for notification actions.
2. The handler opens its own `AppDatabase` on the same database file (WAL), calls the same `TimerRepository` methods, updates the notification and closes the connection.
3. When the UI isolate is alive, make it notice the change (re-read on resume or invalidate providers) because Drift streams do not cross isolates by themselves.
4. This is the riskiest ticket of the project. Budget extra time and test on a real device.
5. The handler must call the same `sync` function from T-17, which reads `show_timer_notification` from the handler's own database connection. Do not cache the setting in the isolate.

**Done when**

- App swiped away, tap Pause in the notification, open the app: it shows Paused with the correct time
- Tap Stop with the app killed: the session is completed and later shows in the Log
- With the setting off, a background action never posts a notification

---

## Phase 4: Logs and editing

**Source:** Func spec §18 phase 4  
**Phase done when:** Edit dry runs A and B pass.

### T-19 · Log screen

**Spec:** 02-theme-and-ui.md §5.6; 01-functional-spec.md FR-LOG-1, 2, 3, 5, 7  
**Depends on:** T-11, T-05

**Tasks**

1. List grouped by `studyDayOf(started_at)`, newest first. Day header shows the date and the day total.
2. Row: color dot (subject display color), `Plan > Subject`, `8:00 – 10:15 · 1h 40m` (first start to last end, active duration).
3. Badges MANUAL and NEEDS REVIEW (S). A session with an open last segment, or an active one, shows a warning badge `Still running or missing end` and is not counted in the day total.
4. FAB (+) goes to the manual add screen (T-22). Tapping a row opens Session Detail.
5. Lazy loading for long histories. Filter chips are added in T-33.

**Done when**

- With day start 04:00 a session at 01:30 AM groups under the previous day
- A session crossing the boundary appears once, under its start day

### T-20 · Segment edit rules (domain and repository)

**Spec:** 01-functional-spec.md §10, §15, I2, I4, I6, I7  
**Depends on:** T-05, T-11

**Tasks**

1. Pure `EditRules` that takes the edited segment list and returns a validated result or an error code.
2. Repository `saveEditedSession(...)` in one transaction: replace the segments, recompute `started_at` and `ended_at` from the first and last segment (I4), check I7, set `updated_at`.
3. `deleteSession`, `mergeAdjacentSegments` (remove a pause, S), and `restoreSession(snapshot)` for Undo.

**Done when**

- Tests: dry run A gives 120 min, dry run B gives 20 min
- Tests: overlap, future, end before start, no positive time, merging, first start moved across the day boundary changes the study day

### T-21 · Session Detail / Edit screen

**Spec:** 02-theme-and-ui.md §5.7, §6.3; 01-functional-spec.md FR-LOG-5, 6, FR-EDT-1, 2, 6  
**Depends on:** T-19, T-20

**Tasks**

1. Header: subject (opens the picker), derived study date, total duration (read-only, auto-summed).
2. Collapsed summary `3 segments · 8:00 – 10:15` with an expand arrow. Segment rows `8:00 → 8:40 (40m)`; tap to edit start and end with date and time pickers (minute precision, seconds 0).
3. `+ Add segment`. Delete a segment by swipe or icon; the last remaining segment can only be removed by deleting the session.
4. Note (max 280). Inline validation with the exact §15 messages. Inline note such as `Moves to Tue 10 Nov` when the study day changes.
5. Save overwrites the old values. Delete lives in the overflow menu with a confirmation.
6. Banner when the last segment is open: `This session has no end time. Set it to update your log.` (links to T-25). Remove-pause action (S).

**Done when**

- Dry runs A and B can be reproduced through the UI
- The Log and Stats update immediately after a save

### T-22 · Manual add session

**Spec:** 01-functional-spec.md FR-EDT-3; 02-theme-and-ui.md §5.7 (last bullets)  
**Depends on:** T-21

**Tasks**

1. Reuse the Session Detail screen with empty fields: plan (default last used), optional subject, one segment with start and end, note.
2. Save creates a COMPLETED session, source MANUAL, one segment.
3. Overlap with another session or with an active session `[started_at, now]` gives E_OVERLAP. Future time gives E_FUTURE.

**Done when**

- A manual session shows in Log with the MANUAL badge and counts in the totals

### T-23 · Undo snackbar (S)

**Spec:** 01-functional-spec.md FR-EDT-9  
**Depends on:** T-20, T-21

**Tasks**

1. After an edit or a delete show a snackbar for about 5 seconds with Undo.
2. Undo restores the previous session and segments in one transaction using a snapshot.

**Done when**

- Undo after delete and after edit restores exactly the previous state

---

## Phase 5: Recovery

**Source:** Func spec §18 phase 5, §8.4, §8.5  
**Phase done when:** Forgotten RUNNING and PAUSED scenarios work.

### T-24 · Pending detection and banner

**Spec:** 01-functional-spec.md §8.4, FR-EDT-4, FR-DSH-11; 02-theme-and-ui.md §7  
**Depends on:** T-12, T-06

**Tasks**

1. Pure `isPending(session, now, thresholdHours)`: RUNNING compares against the open segment start, PAUSED against the last segment end.
2. Banner (warning color) on Today and Stats: `Unfinished session from {date, time}`. It opens Set end time.
3. The Log row badge already exists from T-19.

**Done when**

- A session older than the threshold shows the banner and a recent one does not
- Changing the threshold changes the result

### T-25 · Set end time screen and recovery logic

**Spec:** 01-functional-spec.md §8.5, FR-EDT-5, FR-EDT-8, §15; 02-theme-and-ui.md §7  
**Depends on:** T-24, T-20

**Tasks**

1. `recover(sessionId, endAt)` per §8.5. PAUSED: default end is the pause time. RUNNING: if `endAt` is after the open segment start, close the segment at `endAt`; otherwise discard the open segment and trim the remaining segments to `endAt`, failing with E_NO_TIME if nothing remains.
2. Result: COMPLETED with `ended_at` equal to the end of the last segment.
3. Screen: session info, default end time, date-time picker, Save, Discard session (with confirmation). One-tap `Finish session` for a forgotten PAUSED session.
4. Reachable from the banner, the Log row warning and the Session Detail banner.
5. Validation: end after start, not in the future, no overlap (E_END_BEFORE_START, E_FUTURE, E_OVERLAP).

**Done when**

- Tests per §17: forgotten RUNNING, forgotten PAUSED default, RUNNING with `endAt` earlier than the open segment start
- Dry run: start 8:00 PM, set end 10:30 PM next morning, log shows 2h 30m under the start day

### T-26 · Launch and resume sequence, auto-stop

**Spec:** 01-functional-spec.md §8.3, FR-EDT-10 (S), FR-LOG-7  
**Depends on:** T-25

**Tasks**

1. On launch and on resume run in order: restore the active session silently, run the auto-stop check, run the pending check.
2. Auto-stop (only when `auto_stop_hours > 0`): if the open segment of a RUNNING session is longer than the limit, close it at `start + limit`, complete the session and set `needs_review = true`. The Log shows NEEDS REVIEW.
3. Per the UI edge cases: a running session found on relaunch is restored without a prompt; the banner appears only past the threshold.

**Done when**

- Auto-stop test with a simulated clock
- Relaunch order is correct and no prompt appears for a fresh session

---

## Phase 6: Dashboard

**Source:** Func spec §18 phase 6, §11, §12  
**Phase done when:** Totals match hand calculations and the day-start setting works.

### T-27 · StatsCalculator and range queries

**Spec:** 01-functional-spec.md §11, §12, FR-DSH-1, 2, 8, 9; 02-theme-and-ui.md §6.2  
**Depends on:** T-05, T-11

**Tasks**

1. Range to instants with `studyDayRange`: Day is the selected study day, Week is 7 study days ending on the selected date, Month is the calendar month.
2. Repository query: COMPLETED sessions with `started_at` in `[rangeStart, rangeEnd)` with segments, plan and subject. Never query the whole table.
3. Pure `StatsCalculator`: group by `studyDayOf`, total, session count, studied days, average per studied day, best day, longest session, per-day stack by plan, plan totals, subject totals per plan with No subject for null.

**Done when**

- Tests: the §11 table cases, day start 04:00, changing day start re-buckets, empty range, a session crossing the boundary counts fully on its start day
- Benchmark test with about 5000 segments renders in under 1 second

### T-28 · Stats screen shell

**Spec:** 02-theme-and-ui.md §5.8; 01-functional-spec.md FR-DSH-1, 2, 4, 11, 12, 13  
**Depends on:** T-27, T-24

**Tasks**

1. Segmented control Day, Week, Month with previous and next arrows and a date label. Selected date resets to today on a cold start.
2. Summary cards: Day shows total and session count; Week shows Total, Daily average, Best day; Month shows the month total.
3. Breakdown list Plan then Subject with time and percentage bars. Tapping a plan drills into its subjects, including a No subject bucket.
4. Friendly empty states. Pending banner. Everything updates reactively after start, stop, edit and delete.

**Done when**

- Numbers match hand calculations
- Editing a session changes the dashboard without a manual refresh

### T-29 · Week view chart

**Spec:** 02-theme-and-ui.md §5.8 (Week), §2.5; 01-functional-spec.md FR-DSH-3  
**Depends on:** T-28

**Tasks**

1. `fl_chart` stacked bar chart, one bar per study day, stacked by plan color. Rounded bar tops, soft grid lines, tooltip on tap, Label 13sp axes.
2. Tapping a bar opens Day Detail.

**Done when**

- Chart totals equal the summary cards

### T-30 · Month view heatmap

**Spec:** 02-theme-and-ui.md §5.8 (Month); 01-functional-spec.md FR-DSH-6  
**Depends on:** T-28

**Tasks**

1. Custom calendar grid for the selected month. Darker indigo means more study time, relative to the busiest day of the month. Weekday headers.
2. Month total above, breakdown list below. Tapping a date opens Day Detail.

**Done when**

- The busiest day is the darkest cell and an empty day has the base color

### T-31 · Day view and Day Detail

**Spec:** 02-theme-and-ui.md §5.8 (Day), §5.9; 01-functional-spec.md FR-DSH-5  
**Depends on:** T-28

**Tasks**

1. Day view: total, breakdown list, and the session list for the day.
2. Day Detail screen: date header, day total, stacked bar by subject, chronological session list; tap opens Session Detail.
3. A session that runs past the end of its study day shows the label `continues past day end`. The graphical timeline is T-38.

**Done when**

- Opening Day Detail from Week and from Month shows the same sessions

### T-32 · Wire totals into Library, details and pickers

**Spec:** 02-theme-and-ui.md §5.10, §5.3  
**Depends on:** T-27, T-10, T-13

**Tasks**

1. Library plan cards show total time. Plan Detail shows total, subject totals and a small 7-day sparkline. Subject Detail shows total and recent sessions.
2. Subject Picker shows plan totals.
3. All numbers come from the StatsCalculator providers.

**Done when**

- Totals in Library match the Stats screen for the same range

---

## Phase 7: Settings, polish and release

**Source:** Func spec §18 phase 7  
**Phase done when:** All MUST items verified, release build installed on a real phone.

### T-33 · Filters (S)

**Spec:** 01-functional-spec.md FR-LOG-4, FR-DSH-7; 02-theme-and-ui.md §5.6  
**Depends on:** T-19, T-28

**Tasks**

1. Log: chips All, Plan, Subject and a date-range chip.
2. Stats: filter by plan or subject.

**Done when**

- Filtered lists and totals agree

### T-34 · Settings screen

**Spec:** 02-theme-and-ui.md §5.11; 01-functional-spec.md FR-SET-1 to 5, 7 to 9, FR-DSH-9, 10  
**Depends on:** T-06, T-17, T-32

**Tasks**

1. Day starts at: time picker (default 12:00 AM), hint `Sessions count toward the day they start.`, and a confirmation `This will regroup your existing history.` when changed.
2. Theme System, Light, Dark applied immediately. Keep screen on during focus.
2b. Show timer notification switch (default on), directly below Keep screen on. Changing it takes effect immediately (T-17 reacts to the stream). On Android 13+ with notification permission denied, show the stored value but disable the switch, with the hint "Allow notifications for StudyMate in system settings to use this." Use the permission provider from T-17.
3. Unfinished threshold (S), auto-stop hours (S, off by default), minimum session seconds (S).
4. Manage Plans and Subjects opens the Library. About shows the app version (`package_info_plus`).

**Done when**

- Changing the day start regroups Log and Stats immediately
- Settings survive a restart
- Turning the switch off removes the notification during a running session and turning it on brings it back
- With permission denied the switch is disabled with the hint

### T-34b · Restore default settings (S)

**Spec:** 01-functional-spec.md FR-SET-10; 02-theme-and-ui.md §5.11

**Depends on:** T-34, T-17

**Tasks**

1. Add a `Restore default settings` item as the very last Settings row, below About, in its own `Defaults` section. Subtitle: `Reset preferences. Your study data is not affected.` Icon: `restart_alt`.
2. Delete the stored rows for `day_start_minutes`, `theme_mode`, `keep_screen_on`, `show_timer_notification`, `unfinished_threshold_hours`, `auto_stop_hours` and `min_session_seconds` in one transaction, so every typed accessor falls back to its default. Never write the defaults, and never touch `last_plan_id`, `last_subject_id`, `onboarding_done` or the one-time notification flags. Plans, subjects, sessions and session segments are untouched.
3. If every resettable value already equals its default, show `Settings are already at their defaults` and no dialog. Otherwise show the dialog from UI spec 5.11, with the extra regroup line only when the day start differs. Cancel changes nothing. Restore shows `Settings restored to defaults` or `Couldn't restore settings. Try again.` Ignore a second tap while the dialog is open or the restore is running. No Undo.
4. Existing reactions must work unchanged: the theme switches immediately, Log and Stats regroup after a day-start change, T-17 re-posts the timer notification when `show_timer_notification` returns to on, and a running session is unaffected.

**Done when**

- All seven settings revert and the settings streams emit afterwards
- Excluded keys and every study-data table are unchanged
- The already-default, cancel, success and failure paths are covered
- A running session's notification is posted again after the restore when permission is granted, and nothing is posted when it is denied

### T-35 · CSV export (S)

**Spec:** 01-functional-spec.md FR-SET-6  
**Depends on:** T-34

**Tasks**

1. Columns exactly: `session_id, plan, subject, started_at (ISO local), ended_at, duration_minutes, paused_minutes, note, source`. `paused_minutes` = (ended minus started) minus the active duration.
2. Quote notes that contain commas, quotes or line breaks. Write UTF-8 with a BOM so Excel shows Bangla text correctly.
3. Write to a temp file with `path_provider` and share it with `share_plus`.
4. This is an export, not a backup: there is no import in the MVP.

**Done when**

- The file opens in a spreadsheet with correct columns and Bangla text

### T-36 · Onboarding

**Spec:** 02-theme-and-ui.md §5.1; 01-functional-spec.md FR-ONB-1  
**Depends on:** T-34, T-10

**Tasks**

1. Three steps: welcome; create a plan and its first subject (skip allowed); day start time picker (default 12:00 AM, with the hint about late-night study).
2. Set `onboarding_done` and redirect to Today. Show only on first launch. General exists regardless.

**Done when**

- A fresh install shows it once; skipping everything still leaves a usable app

### T-37 · Empty states and SHOULD-item sweep

**Spec:** 02-theme-and-ui.md §2.5; 01-functional-spec.md §9  
**Depends on:** T-36

**Tasks**

1. One reusable empty-state widget: simple icon-based illustration, one friendly line, one action. Supportive copy, no ranking or `behind` language.
2. Go through every requirement row in §9, tick it off in `docs/progress.md`, and implement or consciously skip each unfinished SHOULD item with a note.

**Done when**

- A fresh install never shows a blank or broken screen

### T-38 · Visual polish (optional, do last)

**Spec:** 02-theme-and-ui.md §2.5, §5.8 (Day)  
**Depends on:** T-37

**Tasks**

1. Pulsing ring on the Focus Screen while running, 200 to 300 ms ease-out transitions, count-up on dashboard totals.
2. Day timeline in the Stats Day view: horizontal, one colored block per segment, real gaps for pauses, a marker where a session continues past the day end (FR-DSH-14).
3. Skip or trim this ticket if time is short. Nothing else depends on it.

**Done when**

- Animations are smooth and no logic changed

### T-39 · Verification pass

**Spec:** 01-functional-spec.md §16, §17  
**Depends on:** T-37

**Tasks**

1. Check that every test listed in §17 exists and passes. Run `flutter analyze` and the whole suite.
2. Manual device checklist: kill the app mid-session; reboot the phone mid-session; leave it in the background for an hour; change the timezone; change the day start; Android 13 or later notification permission both denied and allowed; swipe the notification away; font scale 1.3; 48dp targets; light and dark; a Bangla subject name; airplane mode; toggle Show timer notification off and on during a running session; permission denied shows the disabled switch; grant the permission in system settings, return to the app, the switch is enabled.
3. Confirm the release manifest has no INTERNET permission (inspect the merged release manifest).
4. Performance check with a year of seeded data.

**Done when**

- All MUST items verified and ticked in `docs/progress.md`

### T-40 · Release build

**Spec:** 01-functional-spec.md §21  
**Depends on:** T-39

**Tasks**

1. App icon and launcher name StudyMate. Version name and code.
2. Create a signing keystore and back it up somewhere safe. Configure signing.
3. Build a release APK or AAB and install it on a real phone.
4. Owner confirms the package id `com.hasibul.studymates` before publishing anywhere.

**Done when**

- A signed release build installs and runs with no debug tooling

---

## Risks to watch

| Risk | Why it matters | Mitigation |
| --- | --- | --- |
| Counting seconds in memory | Android kills background apps and time is lost | Timestamp-based segments (T-11, T-12) |
| Background notification isolate | A second database connection and no shared streams | Own ticket (T-18), real-device testing, re-read on resume |
| Study-day bugs | Late-night sessions land on the wrong day | Isolated in T-05 with heavy tests |
| Timezone or daylight-saving change | Local-time math drifts | Store UTC, build day ranges from local components |
| Overwrite with no history | A wrong edit cannot be undone | Validation, confirmations, Undo snackbar (T-23) |
| Data lives on one phone | A lost phone loses everything; CSV cannot be re-imported | Know this before relying on it. A JSON backup and restore is a sensible first post-MVP ticket, and the social layer will need a backend anyway |
| Over-investing in visuals | Custom visuals take time away from correctness | Heavy visuals are isolated in T-38 and can be skipped |
