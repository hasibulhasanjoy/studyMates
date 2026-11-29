# StudyMate: Personal Study Tracking MVP Specification

Version 1.4 | 28 Nov 2026 | Owner: Hasibul | Audience: AI coding agent (builder) and future reference

## 1. How to use this document

- This is the single source of truth for building the personal tracking MVP of StudyMate, an Android study time tracker written in Flutter.
- Requirements have IDs (FR-...). MUST items are required for the MVP. SHOULD items are built after every MUST item of the same phase passes.
- Build in the phase order of section 18. Do not start a phase until the previous phase's done criteria pass.
- Do not build anything listed as out of scope in section 3. Add no network calls, accounts, analytics or cloud services.
- Follow `02-theme-and-ui.md` for all visual design: custom Material 3 ColorScheme, bundled fonts, design tokens, light and dark themes. Use standard Material 3 widgets otherwise and put the effort into correctness of the logic.
- Precedence: for layout, navigation, copy and visual design the UI spec (`02-theme-and-ui.md`) wins. For data, rules, behavior and validation this document wins. Revision 1.1 removed the known contradictions (see the revision log at the end).
- If something is ambiguous or contradictory, prefer the invariants in section 7 and the decision log in section 20, then ask the owner.

## 2. Product summary

StudyMate lets one user record how long they study each day, organised as Plan > Subject (example: BCS > English). Time is tracked with a start, pause, resume and stop timer that survives the app being killed. Every session is kept as an editable log, including the ability to set the end time later when the user forgot to stop. A dashboard shows study time per day and what was studied. A social layer (follow friends, see their hours) is planned for later and is out of scope now.

## 3. Scope

- **In scope:** plans and subjects, timer with pause and resume, session logs, manual entry, editing, unfinished-session recovery, dashboard, settings, first-run onboarding, CSV export, local storage.
- **Out of scope:** accounts and login, following or sharing, backend or cloud sync, goals, streaks, leaderboards, Pomodoro, iOS or web, home-screen widgets, localisation beyond English.

## 4. Glossary

| Term | Meaning |
| --- | --- |
| Plan | Parent study plan the user studies for (BCS, Interview Prep). |
| Subject | Topic inside exactly one plan (English, DSA). |
| Session | One study block with a start and an end, made of one or more segments. |
| Segment | A continuous running interval inside a session. A pause is the gap between two segments. |
| Study log | The stored record of a session. |
| Active session | A session with status RUNNING or PAUSED. |
| Study day | A calendar day shifted by the day-start setting (default midnight). With day start 04:00, 01:30 AM belongs to the previous study day. |
| Day attribution | A session counts wholly toward the study day of its started\_at. Sessions are never split across days. |
| Screen names | The UI spec names the tabs Today, Log and Stats. They are the screens this document also calls Home, Logs and Dashboard. |
| Pending session | An active session older than the unfinished threshold (section 8.4). |

## 5. Constraints and assumptions

| ID | Item |
| --- | --- |
| A1 | Local-first: all data in on-device SQLite, fully offline. |
| A2 | Android only. minSdk 26, targetSdk latest stable. |
| A3 | Timestamps are UTC epoch milliseconds (INTEGER). Convert to local time only for display and day bucketing. |
| A4 | IDs are UUID v4 strings. Every table has created\_at and updated\_at (sync readiness). |
| A5 | At most one active session at a time. |
| A6 | Sessions never overlap in time. |
| A7 | Hierarchy is exactly two levels: Plan > Subject. |
| A8 | Edits overwrite the old values. No edit history. |
| A9 | Single user, no login. |
| A10 | Time pickers for manual entry and edits use minute precision (seconds set to 0). The timer records exact milliseconds. |

## 6. Tech stack and architecture

| Concern | Choice |
| --- | --- |
| Framework | Flutter (stable), Dart null safety |
| State management | flutter\_riverpod |
| Database | drift + drift\_flutter (SQLite), WAL mode enabled |
| Navigation | go\_router |
| Charts | fl\_chart for bar charts. The month heatmap and the day timeline are small custom widgets. |
| Notifications | flutter\_local\_notifications |
| Keep screen awake | wakelock\_plus |
| Fonts | Plus Jakarta Sans, Inter and Noto Sans Bengali bundled as asset files. Do not download fonts at runtime (the app has no INTERNET permission). |
| IDs, dates | uuid, intl |
| CSV export | share\_plus (write CSV to a temp file and share) |
| Tests | flutter\_test, mocktail |
| Lints | flutter\_lints plus strict analysis (strict-casts, strict-inference, strict-raw-types) |

Use the latest stable compatible versions and pin them in pubspec.yaml.

Feature-first layered structure:

```
lib/
  core/          # db setup, time utils, constants, theme, router
  features/
    plans/       # plans + subjects
    timer/       # state machine, notification
    logs/        # list, detail, manual add, edit
    recovery/    # unfinished-session flow
    dashboard/   # summary, charts, day detail
    settings/
    onboarding/  # first-run flow
    (each feature: data/ domain/ presentation/)
```

- **data:** Drift tables, DAOs, repository implementations.
- **domain:** entities, repository interfaces, pure logic (SessionValidator, StudyDay, StatsCalculator, EditRules). No Flutter imports.
- **presentation:** screens, widgets, Riverpod providers. No business logic in widgets. Lists and dashboards read from Drift watch streams so the UI updates reactively.

## 7. Data model

All timestamps are INTEGER UTC epoch milliseconds. Schema version starts at 1 with proper migrations.

### 7.1 Tables

| Table | Columns |
| --- | --- |
| plans | id TEXT PK; name TEXT NOT NULL (unique, case-insensitive, 1-40 chars); color INTEGER NOT NULL (ARGB); icon TEXT NOT NULL (icon key); is\_archived BOOL default false; is\_default BOOL default false; created\_at; updated\_at |
| subjects | id TEXT PK; plan\_id FK plans (RESTRICT); name TEXT NOT NULL (1-40 chars); color INTEGER NULL (ARGB override, null means inherit the plan color); is\_archived BOOL default false; created\_at; updated\_at. UNIQUE (plan\_id, lower(name)) |
| sessions | id TEXT PK; plan\_id FK plans (RESTRICT); subject\_id FK subjects nullable (RESTRICT); started\_at INTEGER NOT NULL; ended\_at INTEGER NULL (null while active); status TEXT (RUNNING, PAUSED, COMPLETED); source TEXT (TIMER, MANUAL); note TEXT NULL (max 280 chars); needs\_review BOOL default false; created\_at; updated\_at. Indexes on started\_at and status |
| session\_segments | id TEXT PK; session\_id FK sessions (CASCADE); start\_at INTEGER NOT NULL; end\_at INTEGER NULL (null means open). Indexes on (session\_id, start\_at) and (start\_at) |
| settings | key TEXT PK; value TEXT |

Settings keys and defaults: day\_start\_minutes = 0 (minutes after midnight, 0-1439); unfinished\_threshold\_hours = 8; auto\_stop\_hours = 0 (off); min\_session\_seconds = 60; last\_plan\_id; last\_subject\_id; theme\_mode = system; keep\_screen\_on = true; show\_timer\_notification = true; onboarding\_done = false.

Seed on first launch: one plan named General with is\_default = true, color Indigo (#5B5BD6) and icon key `book`. The icon column is kept for later; the MVP UI has no icon picker.

### 7.2 Invariants (enforce in repositories, inside DB transactions)

| ID | Invariant |
| --- | --- |
| I1 | At most one session has status RUNNING or PAUSED. |
| I2 | Segments of a session are ordered and non-overlapping, and every closed segment has start\_at < end\_at. |
| I3 | RUNNING: exactly one open segment and it is the last one. PAUSED: no open segment. COMPLETED: no open segment and ended\_at is set. |
| I4 | started\_at equals the start\_at of the first segment. For COMPLETED sessions ended\_at equals the end\_at of the last segment. Active sessions have ended\_at null. |
| I5 | Duration = sum of (end\_at - start\_at) over segments. An open segment uses the current time. Duration is never stored separately and never typed by the user. |
| I6 | No two sessions overlap. A session occupies \[started\_at, ended\_at\], so pauses inside it still occupy time. An active session occupies \[started\_at, now\]. |
| I7 | A session's subject belongs to the session's plan. |

## 8. Timer and session state machine

### 8.1 Transitions

| From | Action | To | Effect |
| --- | --- | --- | --- |
| none | start(plan, subject?) | RUNNING | Create session (source TIMER) with an open segment at now. Reject if an active session exists. Save last used plan and subject. |
| RUNNING | pause | PAUSED | Close the open segment at now. |
| PAUSED | resume | RUNNING | Open a new segment at now. |
| RUNNING | stop(note?) | COMPLETED | Close the open segment at now, set ended\_at = now. |
| PAUSED | stop(note?) | COMPLETED | Set ended\_at = end\_at of last segment (the pause time). |
| RUNNING or PAUSED | discard | deleted | Delete the session and its segments after confirmation. |
| RUNNING or PAUSED | recover(endAt) | COMPLETED | See 8.5. |

Any other transition is invalid and must be rejected without changing data.

### 8.2 Elapsed time

Elapsed = sum of closed segment lengths + (now - open segment start\_at, if RUNNING). It is always computed from stored data, never from an in-memory counter, so it stays correct after the app is killed or the phone reboots. The UI recomputes every second while visible and on app resume.

### 8.3 App launch and resume

1. Load the active session if any and restore the Home screen and, when show\_timer\_notification is on, the notification.
2. Run the auto-stop check (FR-EDT-10) if enabled.
3. Run the pending check (8.4) and show the unfinished-session banner if needed.

The active session is restored silently. The unfinished-session banner appears only when the session is pending (older than the threshold).

### 8.4 Pending (unfinished) detection

- RUNNING is pending when now - open segment start\_at > unfinished\_threshold\_hours.
- PAUSED is pending when now - last segment end\_at > unfinished\_threshold\_hours.

### 8.5 Recovery (set end time later)

Input: endAt chosen by the user. Validate per section 15.

- **PAUSED session:** the default endAt is the pause time (end\_at of the last segment). Complete the session. If the user chose a different endAt, move the end of the session to it afterwards per section 10 (extend the last segment, or trim segments that extend past it).
- **RUNNING session:** if endAt > start\_at of the open segment, close the open segment at endAt. Otherwise discard the open segment, then trim the remaining closed segments so none extends past endAt (a segment that spans endAt is shortened to endAt). The session must keep positive studied time, else E\_NO\_TIME.
- Result: status COMPLETED, ended\_at = end\_at of last segment, updated\_at set. The session now counts in the dashboard.

**Dry run:** the user starts BCS > English at 8:00 PM and forgets to stop. At 7:00 AM the banner appears. The user sets end = 10:30 PM. The open segment closes at 10:30 PM, the log shows 2h 30m, and the dashboard counts it on yesterday's study day.

## 9. Functional requirements

Priority: M = must, S = should.

### 9.1 Plans (FR-PLN)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-PLN-1 | Create a plan with a name (trimmed, 1-40 chars, unique case-insensitive across all plans including archived). | M |
| FR-PLN-2 | Choose a color and icon, with defaults. | S |
| FR-PLN-3 | Rename a plan. Existing logs show the new name. | M |
| FR-PLN-4 | Archive and unarchive. Archived plans are hidden from pickers but stay in logs and the dashboard. | M |
| FR-PLN-5 | Delete only a plan with zero sessions (its subjects are deleted with it). Otherwise offer archive instead. | M |
| FR-PLN-6 | The default plan General exists from first launch. It can be renamed but not deleted or archived. | M |

### 9.2 Subjects (FR-SUB)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-SUB-1 | Every subject belongs to exactly one plan. | M |
| FR-SUB-2 | Add a subject to a plan. Name 1-40 chars, unique within the plan (case-insensitive). | M |
| FR-SUB-3 | The same name may exist in different plans (BCS > English, IELTS > English) and is tracked separately. | M |
| FR-SUB-4 | Rename, archive and unarchive a subject. Delete only if it has zero sessions. | M |
| FR-SUB-5 | A session may have no subject. Subject is optional. | M |
| FR-SUB-6 | Move a subject to another plan. Updates the plan\_id of its sessions. Reject on name conflict. | S |

### 9.3 Timer (FR-TMR)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-TMR-1 | Start a session from Today with a required plan and optional subject. | M |
| FR-TMR-2 | Pause and resume create and close segments per section 8. | M |
| FR-TMR-3 | Elapsed time is derived from stored segments (8.2) and survives app kill and reboot. | M |
| FR-TMR-4 | Stop opens the Stop Summary sheet (UI spec 5.5) with an optional note (max 280 chars). Save completes the session with ended\_at = the moment Stop was pressed, not the moment Save is tapped. Keep going dismisses the sheet and changes nothing. | M |
| FR-TMR-5 | Starting is rejected while an active session exists (E\_ACTIVE\_EXISTS). | M |
| FR-TMR-6 | Discard an active session after a confirmation dialog. | M |
| FR-TMR-7 | If total duration at stop is below min\_session\_seconds, prompt Save or Discard. | S |
| FR-TMR-8 | Pre-select the last used plan and subject. | S |
| FR-TMR-9 | The elapsed display ticks every second while the Focus Screen, the Today card or the mini timer bar is visible. | M |
| FR-TMR-10 | While show\_timer\_notification is on, a persistent notification reflects the timer state (section 14). | M |

### 9.4 Logs (FR-LOG)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-LOG-1 | Every session is a log with the fields of section 7. | M |
| FR-LOG-2 | Logs are kept until the user deletes them. | M |
| FR-LOG-3 | List logs grouped by the study day of started\_at, newest first, with a day total in each group header. | M |
| FR-LOG-4 | Filter the list by plan, subject and date range. | S |
| FR-LOG-5 | Tapping a log opens a detail screen with all fields and the segment list (pauses visible). | M |
| FR-LOG-6 | Delete a log after confirmation. | M |
| FR-LOG-7 | Show badges MANUAL and NEEDS REVIEW on list items. | S |

### 9.5 Editing and recovery (FR-EDT)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-EDT-1 | Edit a completed session: plan, subject, the start and end of each segment (add or delete segments), note. | M |
| FR-EDT-2 | Time edits follow the rules of section 10. Duration, logs and dashboard update immediately. | M |
| FR-EDT-3 | Add a manual session (plan, optional subject, start, end, note). Stored as one segment with source MANUAL. | M |
| FR-EDT-4 | Detect pending sessions (8.4) and show a banner on Today and Stats: Unfinished session from {date, time}. | M |
| FR-EDT-5 | The banner opens a Set end time screen implementing 8.5. | M |
| FR-EDT-6 | All saves are validated per section 15 with specific messages. | M |
| FR-EDT-7 | Active sessions are never counted in dashboard totals. Pending ones are shown as pending. | M |
| FR-EDT-8 | For a forgotten PAUSED session the default end time is the pause time. | M |
| FR-EDT-9 | Edits and deletes overwrite previous data. After an edit or delete show an Undo snackbar for about 5 seconds that restores the previous state in one transaction. | S |
| FR-EDT-10 | Optional auto-stop: if auto\_stop\_hours > 0 and the open segment of a RUNNING session is longer than that, on app launch or resume close the segment at start\_at + limit, complete the session and set needs\_review = true. | S |
| FR-EDT-11 | Remove a pause from the detail screen by merging two adjacent segments into one. | S |

### 9.6 Dashboard (FR-DSH)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-DSH-1 | Range selector: Day, Week, Month (no Custom range in the MVP). Default is Day = today. Week = 7 study days ending on the selected date. Month = calendar month of the selected date. Previous and next arrows move the range. | M |
| FR-DSH-2 | Summary cards. Day: total time and session count. Week: total, daily average (per studied day), best day. Month: month total. | M |
| FR-DSH-3 | Daily bar chart for the Week view, stacked by plan color. | M |
| FR-DSH-4 | Breakdown by plan (ranked, with percent). Tapping a plan drills into its subjects, with a No subject bucket. | M |
| FR-DSH-5 | Day detail: tapping a bar or a day shows that day's sessions with plan > subject, start-end, duration and note. In Day range this is the main list. | M |
| FR-DSH-6 | Month view shows a calendar heatmap, color intensity relative to the busiest day. Tapping a date opens Day Detail. | M |
| FR-DSH-7 | Filter the dashboard by plan or subject. | S |
| FR-DSH-8 | A session counts wholly toward the study day of its started\_at. Sessions are never split across days (section 11). | M |
| FR-DSH-9 | Day-start setting applies to all daily totals. | M |
| FR-DSH-10 | Changing day start re-buckets all history. Settings shows a one-line note saying so. | M |
| FR-DSH-11 | Show a pending indicator linking to the Set end time screen when a pending session exists. | M |
| FR-DSH-12 | Friendly empty states when a range has no data. | M |
| FR-DSH-13 | The dashboard updates reactively after start, stop, edit and delete. | M |
| FR-DSH-14 | Day view shows a horizontal timeline with one block per segment and real gaps for pauses (UI spec 5.8). | S |

### 9.7 Settings (FR-SET)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-SET-1 | Day starts at: time picker, default 12:00 AM. | M |
| FR-SET-2 | Unfinished threshold in hours (default 8). | S |
| FR-SET-3 | Auto-stop hours (default off). | S |
| FR-SET-4 | Minimum session length in seconds (default 60). | S |
| FR-SET-5 | Manage plans and subjects screen (create, rename, archive, delete, move). | M |
| FR-SET-6 | Export all logs to CSV through the share sheet. Columns: session\_id, plan, subject, started\_at (ISO local), ended\_at, duration\_minutes, paused\_minutes, note, source. | S |
| FR-SET-7 | Theme mode: System, Light, Dark (default System). | S |
| FR-SET-8 | Keep screen on while the Focus Screen is open (default on). | S |
| FR-SET-9 | Show timer notification switch (default on). Turning it off removes the timer notification and stops it from being posted. Tracking is unaffected. See section 14. | S |
| FR-SET-10 | Restore default settings: deletes the stored values for day\_start\_minutes, theme\_mode, keep\_screen\_on, show\_timer\_notification, unfinished\_threshold\_hours, auto\_stop\_hours and min\_session\_seconds in one transaction, so every one falls back to its default. last\_plan\_id, last\_subject\_id, onboarding\_done and the one-time notification flags are not changed; plans, subjects, sessions and session segments are never touched. When every resettable value already equals its default, show the already-default message and no dialog; otherwise show the confirmation dialog from UI spec 5.11. | S |

### 9.8 Onboarding (FR-ONB)

| ID | Requirement | Pri |
| --- | --- | --- |
| FR-ONB-1 | On first launch show the three-step onboarding of the UI spec (section 5.1): welcome; optionally create a first plan and subject; choose the day start (default 12:00 AM). Every step can be skipped. Show it once (setting onboarding\_done). The General plan exists regardless. | M |

## 10. Edit rules for completed sessions

Editing works on the segment list (UI spec 5.7). Inputs: the edited list of segments, plus plan, subject and note.

1. Validate (section 15): every segment has start < end; segments are ordered and do not overlap; no time is in the future; at least one segment remains (else E\_NO\_TIME); the new range [first start, last end] does not overlap any other session (E\_OVERLAP); the subject belongs to the plan (I7).
2. Replace the session's segments with the edited list.
3. Set `started_at` to the start of the first segment and `ended_at` to the end of the last segment (I4).
4. Update plan, subject, note and `updated_at`. Everything runs in one transaction.

Moving the end or the start of the whole session means editing the end of the last segment or the start of the first one. A pause is the gap between two segments and is edited the same way. Removing a pause merges two adjacent segments into one (FR-EDT-11). Times use minute precision (A10).

If the start of the first segment moves across the day-start boundary, the session moves to another study day (section 11). The edit screen shows a note such as Moves to Tue 10 Nov.

**Dry run A (extend):** segments [8:00-8:40], [9:10-10:00] (90 min). Set the end of the last segment to 10:30. It becomes [9:10-10:30]. Duration = 40 + 80 = 120 min.

**Dry run B (trim):** same session. Delete [9:10-10:00] and set the end of [8:00-8:40] to 8:20. Duration = 20 min.

## 11. Study-day attribution (StudyDay)

Pure functions in the domain layer. Inputs: UTC epoch milliseconds, dayStartMinutes, device local zone.

- `studyDayOf(startedAt)`: convert to local time, subtract dayStartMinutes, take the calendar date. That date is the study day.
- `studyDayRange(date)`: the half-open interval [start, end) of instants for a study day: local `date` at dayStartMinutes up to local `date + 1` at dayStartMinutes. Build both ends from local date and time components, then convert to UTC, so daylight-saving changes are handled.

A session counts wholly toward `studyDayOf(session.started_at)`. Its duration (I5) is never split across days, even if it runs past the end of that study day. Logs and the dashboard use the same attribution. Grouping is computed at read time from `started_at` and the current day-start setting, so changing the setting re-buckets all history (FR-DSH-10).

| Day start | Session | Counts toward |
| --- | --- | --- |
| 00:00 | Mon 23:00 to Tue 01:30 | Monday (2h 30m) |
| 04:00 | Tue 23:00 to Wed 01:30 | Tuesday (2h 30m) |
| 04:00 | Wed 03:00 to Wed 05:00 | Tuesday (started before the cutoff) |
| 04:00 | Wed 04:30 to Wed 06:00 | Wednesday |

## 12. Dashboard computation

1. Convert the selected range of study days to instants [rangeStart, rangeEnd) with `studyDayRange`.
2. Query COMPLETED sessions with `started_at` in [rangeStart, rangeEnd), joined with their segments, plan and subject. Query only the visible range.
3. Group sessions by `studyDayOf(started_at)`. A session's duration is the sum of its segment lengths (I5).
4. Aggregate in Dart (StatsCalculator):
   - total = sum of session durations
   - session count = number of sessions in range
   - studied days = number of study days with total > 0
   - average per studied day = total / studied days (0 if none)
   - best day = the study day with the largest total
   - longest session = maximum session duration
   - per-day stack by plan, plan totals, subject totals within a plan (null subject = No subject)
5. Day detail lists sessions sorted by start. A session that runs past the end of its study day is marked continues past day end.

## 13. Screens and navigation

Layouts, navigation and copy are defined in `02-theme-and-ui.md` (sections 3 to 5). That document wins for anything visual. Summary:

Bottom navigation with three tabs: Today, Log, Stats. A fourth slot is reserved for Friends later and is not built. A settings (gear) icon sits in the app bar of each tab.

| Screen | UI spec | Functional notes |
| --- | --- | --- |
| Onboarding | 5.1 | FR-ONB-1. |
| Today | 5.2 | Pending banner, start card, today's completed total (study day of started\_at). |
| Subject Picker | 5.3 | Non-archived subjects grouped by plan. Subject is optional. |
| Focus Screen | 5.4 | Opens on Start. Elapsed HH:MM:SS, Pause or Resume, Stop. |
| Stop Summary | 5.5 | Save, Keep going, Discard. Note max 280 chars. |
| Log | 5.6 | FR-LOG. Add session button. |
| Session Detail / Edit | 5.7 | Segment editing (section 10). Also used for manual add (FR-EDT-3). |
| Set end time | none | Section 8.5: session info, default end time, date-time picker, Save, Discard session. Opened from the pending banner, the Log row warning and the Session Detail banner. Use the same visual style. |
| Stats | 5.8 | FR-DSH. Day, Week, Month. |
| Day Detail | 5.9 | FR-DSH-5. |
| Library, Plan and Subject Detail | 5.10 | FR-PLN, FR-SUB, FR-SET-5. |
| Settings | 5.11 | FR-SET. |

Durations are shown as 2h 30m in lists and HH:MM:SS on the timer.

## 14. Notification specification

- Channel id study\_timer, low importance, no sound.
- **RUNNING:** ongoing notification with the chronometer enabled and the when value set to now minus elapsed milliseconds, so it shows elapsed time excluding pauses. Title: Studying: Plan > Subject. Actions: Pause, Stop.
- **PAUSED:** ongoing notification without chronometer, text Paused with the elapsed time at pause. Actions: Resume, Stop.
- Tapping the notification opens the app on the Focus Screen when a session is active, otherwise on Today.
- Actions run in a background isolate. That isolate opens its own Drift connection to the same database file (WAL mode) and calls the same timer repository methods, then updates the notification. It must work while the app is killed.
- Update the notification on every state change from the UI too. Remove it on completion or discard. Every post or update goes through the show\_timer\_notification check below.
- On Android 13 and above request POST\_NOTIFICATIONS on first launch. If denied, the timer still works and Today shows a one-time hint. The hint is not shown when show\_timer\_notification is off.
- **Setting show\_timer\_notification (default true, FR-SET-9):**
  - A notification is posted only when the setting is on AND, on Android 13 and above, POST\_NOTIFICATIONS is granted.
  - Off: nothing is posted and any existing timer notification is cancelled immediately. Timer, segments and recovery are unaffected, because elapsed time is derived from stored data.
  - Turned on while a session is active: post immediately for the current state (RUNNING or PAUSED).
  - The UI isolate and the background isolate post through one shared function. It reads the setting from the database on every call and never caches it in memory.
  - If the permission is denied on Android 13 and above, the Settings switch keeps its stored value but is disabled, with the hint "Allow notifications for StudyMate in system settings to use this." A denial never changes the stored value. The permission state is re-checked when the app resumes. On Android 12 and below there is no runtime permission and the switch is always enabled.
- Do not use a foreground service initially. On Android 14 and above the user may swipe the notification away. That is acceptable because tracking stays correct and the state is restored when the app opens. Fallback only if the owner reports unreliability: flutter\_foreground\_task.

## 15. Validation rules and messages

| Code | Condition | Message |
| --- | --- | --- |
| E\_END\_BEFORE\_START | End is not after start | End time must be after start time. |
| E\_FUTURE | Any time is after now | Time cannot be in the future. |
| E\_OVERLAP | Range overlaps another session (invariant I6) | This overlaps your session on {date}, {start}-{end}. |
| E\_NO\_TIME | Edit would leave no positive-length segment | The session must keep some studied time. |
| E\_ACTIVE\_EXISTS | Start while an active session exists | Finish or discard your current session first. |
| E\_NAME\_EMPTY | Name empty after trim or longer than 40 | Enter a name of 1 to 40 characters. |
| E\_NAME\_TAKEN | Duplicate plan name, or subject name within a plan | This name already exists. |
| E\_HAS\_SESSIONS | Delete requested for a plan or subject with sessions | This has study logs. Archive it instead. |

Manual sessions that overlap an active session's range \[started\_at, now\] are rejected with E\_OVERLAP.

## 16. Non-functional requirements

| Area | Requirement |
| --- | --- |
| Reliability | Timer is correct after app kill and reboot. All multi-row writes use transactions. |
| Performance | Dashboard renders in under 1 second with a year of data (about 5000 segments). Query only the visible range and aggregate in Dart. |
| Battery | No polling while the app is closed. The UI ticker runs only while the screen is visible. |
| Time | Store UTC. Convert with the device's current zone at display and bucketing time. Changing zone or day start re-buckets history. This is documented, expected behavior. |
| Offline | Do not declare the INTERNET permission. |
| Quality | Null safety, strict analysis, zero analyzer warnings, domain layer free of Flutter imports, no business logic in widgets. |
| Accessibility | 48dp minimum tap targets, system text scaling supported. |
| Data | Versioned Drift migrations from schema version 1. |

## 17. Required tests

- **StudyDay:** studyDayOf and studyDayRange at day start 00:00 and 04:00 (the table in section 11); session starting exactly on the boundary; a session crossing the boundary stays whole on its start day; changing day start re-buckets; daylight-saving day.
- **Timer state machine:** every valid transition; invalid transitions rejected; elapsed with pauses; stop while paused; start rejected when active; state restored after a simulated restart.
- **Edit rules:** dry runs A and B as segment edits; moving the first segment start across the day boundary changes the study day; merging two segments removes a pause; no positive time rejected; overlap rejected; future rejected.
- **Recovery:** forgotten RUNNING; forgotten PAUSED default; RUNNING with endAt earlier than the open segment start.
- **StatsCalculator:** total, session count, average per studied day, best day, longest session, subject buckets including No subject; a session crossing the day boundary counts fully on its start day.
- **Repositories (in-memory Drift):** uniqueness, delete and archive rules, default plan, invariants I1 to I7.
- **Notification setting:** with show\_timer\_notification off nothing is posted and an existing notification is cancelled; turning it on during an active session posts the current state; the shared function reads the setting on every call (fake notification plugin); Settings switch is disabled when permission is denied (widget test).

## 18. Build phases

Every phase ends with all its tests passing and flutter analyze clean.

| Phase | Deliverable | Done when |
| --- | --- | --- |
| 0 | Project setup (suggested package id com.hasibul.studymates), packages, lints, folder structure, design tokens and themes (UI spec 2), Drift schema v1, settings repository, General seed, app shell with three tabs | App runs and creates the database |
| 1 | Plans and subjects: FR-PLN, FR-SUB, manage screens | You can create BCS > English, archive it, and delete rules behave |
| 2 | Timer core: FR-TMR-1 to 9, state machine, segments, Today, Subject Picker, Focus Screen, Stop Summary, mini timer bar | Killing the app mid-session keeps correct elapsed time and pauses are excluded |
| 3 | Notification (section 14) | Pause and stop work from the notification with the app killed |
| 4 | Logs and editing: FR-LOG, FR-EDT-1, 2, 3, 6, 7, 9, 11 | Edit dry runs A and B pass |
| 5 | Recovery: FR-EDT-4, 5, 8, 10 | Forgotten RUNNING and PAUSED scenarios work |
| 6 | StudyDay attribution and dashboard: FR-DSH | Totals match hand calculations and day start works |
| 7 | Settings and polish: FR-SET, CSV export, onboarding (FR-ONB-1), empty states, remaining SHOULD items | All MUST items verified |

## 19. Future (not part of this build)

- **Social layer:** follow with approval, privacy tiers (hours only; hours and subjects; hours, subjects and notes), per-session private toggle, live studying status, weekly recap with no ranking. Firebase (Auth and Firestore) is the leading backend option.
- **Preparation already in this spec:** UUID ids, updated\_at on every table, repository interfaces in the domain layer. When sync is added, introduce deleted\_at tombstones and an owner user id.
- Other ideas: goals, streaks, Pomodoro mode, session notes enhancements.

## 20. Decision log

| Decision | Choice | Reason |
| --- | --- | --- |
| App name | StudyMate | Fits the supportive friend-circle social layer. Renamed from StudyMates; the Android application id stays `com.hasibul.studymates` and the database file stays `studymates.sqlite` so existing installs and data are untouched. |
| Storage | Local-first SQLite | Social layer is later. Faster MVP, works offline. |
| Framework | Flutter | Owner's choice. |
| Database | Drift | Typed queries, migrations, works across isolates. |
| State management | Riverpod | Testable, works well with database streams. |
| Pause model | Segments table, not a paused\_seconds number | Segments give exact pause times for the timeline and the editor, and keep the elapsed time derivable after a kill. |
| Duration | Derived from segments | Keeps data consistent. |
| Edits | Overwrite, no history | Owner's choice for simplicity, with a short Undo. |
| Day start | Configurable, default midnight | Owner studies at night. |
| Subject | Optional | Less friction when starting. |
| Hierarchy | Two levels only | Finer detail goes in the session note. |
| Overlap | Not allowed | Keeps totals trustworthy. |
| Timer in background | Derived from timestamps plus notification with chronometer | No service needed for correctness. Foreground service is the fallback. |
| Dashboard aggregation | In Dart on the visible range | Day-start grouping is easier to unit-test in Dart than in SQL. |
| Active sessions in totals | Excluded until completed | Prevents inflated numbers from forgotten timers. |
| Day attribution | A session counts wholly toward the study day of its start | Owner decision. Replaces the earlier day-splitting design. Simpler, and matches the UI spec. |
| Changing day start | Re-buckets all history, computed at read time | No stored day keys to go stale. Settings warns the user. |
| Edit model | Segment-level editing | Matches the UI spec. One model covers extend, trim, add and remove pause. |
| Visual design | UI spec theme (custom Material 3 scheme, bundled fonts) | Replaces the earlier stock-Material line. Fonts are bundled because the app has no INTERNET permission. |

## 21. Open items

- Android version of the owner's test phone is not yet known. Support API 26 to the latest, and test the POST\_NOTIFICATIONS flow on Android 13 and above.
- The package id com.hasibul.studymates is a suggestion and needs owner confirmation before publishing anywhere.

## 22. Revision log

**1.1 (11 Nov 2026)** aligned with the UI spec and the owner's decisions:

- Day attribution: a session counts wholly toward the study day of its start. Removed DaySplitter and the splitting rules (sections 11, 12, FR-DSH-8, tests, phases).
- Edit rules (section 10) rewritten for segment-level editing, as in the UI spec.
- Tabs are Today, Log and Stats. Added section 13 mapping to the UI spec and the Set end time screen.
- Dashboard: Day, Week and Month only (Custom removed). Summary cards follow the UI spec. Month heatmap promoted to MUST. Added the Day timeline as a SHOULD (FR-DSH-14).
- Subjects have an optional color override (schema v1). Added settings keys theme\_mode, keep\_screen\_on, onboarding\_done.
- Added onboarding (FR-ONB-1), theme mode and keep-screen-on settings (FR-SET-7, 8).
- Stop now opens the Stop Summary sheet and the end time is the moment Stop was pressed (FR-TMR-4).
- Visual design follows the UI spec instead of stock Material. Fonts are bundled assets.
- Notification tap opens the Focus Screen when a session is active.

**1.2 (12 Nov 2026)** Renamed the parent level from Project to Plan everywhere: UI copy, tables and columns (`plans`, `plan_id`), settings key `last_plan_id`, requirement IDs (FR-PRJ became FR-PLN) and the folder `features/plans/`. No behavior changed.

**1.3 (23 Nov 2026)** Added the show\_timer\_notification setting (default on): settings key (7.1), FR-SET-9, FR-TMR-10 and 8.3 wording, notification rules in section 14, tests in section 17. No other behavior changed.

**1.4 (28 Nov 2026)** Added FR-SET-10 (restore default settings): one transaction deletes the seven user-preference values so they fall back to their defaults; history, plans, subjects, sessions, the last-used pair and the one-time flags are untouched, and the confirmation copy lives in UI spec 5.11. No other behavior changed.
