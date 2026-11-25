# Progress

Update this file after every ticket. Do not edit the other docs to record progress.

## Phase 0: Foundation

- [x] T-01 Scaffold the Flutter project
- [x] T-02 Packages and folder structure
- [x] T-03 Design tokens and themes
- [x] T-04 Drift schema v1 and database setup
- [x] T-05 Pure time and validation logic
- [x] T-06 Settings repository
- [x] T-07 App shell and navigation skeleton
- [x] T-07b Rename Project to Plan in the existing code

## Phase 1: Plans and Subjects

- [x] T-08 Plan and subject repositories
- [x] T-09 Library screen and Add/Edit sheet
- [x] T-10 Plan Detail and Subject Detail

## Phase 2: Timer core

- [x] T-11 Timer repository and state machine
- [x] T-12 Timer providers and elapsed time
- [x] T-13 Subject Picker sheet
- [x] T-14 Today screen
- [x] T-15 Focus Screen and Stop Summary
- [x] T-16 Mini timer bar
- [x] T-16b Add show_timer_notification setting

## Phase 3: Notification

- [x] T-17 Timer notification
- [x] T-18 Notification actions in a background isolate

## Phase 4: Logs and editing

- [x] T-19 Log screen
- [x] T-20 Segment edit rules (domain and repository)
- [x] T-21 Session Detail / Edit screen
- [x] T-22 Manual add session
- [x] T-23 Undo snackbar (S)

## Phase 5: Recovery

- [ ] T-24 Pending detection and banner
- [ ] T-25 Set end time screen and recovery logic
- [ ] T-26 Launch and resume sequence, auto-stop

## Phase 6: Dashboard

- [ ] T-27 StatsCalculator and range queries
- [ ] T-28 Stats screen shell
- [ ] T-29 Week view chart
- [ ] T-30 Month view heatmap
- [ ] T-31 Day view and Day Detail
- [ ] T-32 Wire totals into Library, details and pickers

## Phase 7: Settings, polish and release

- [ ] T-33 Filters (S)
- [ ] T-34 Settings screen
- [ ] T-35 CSV export (S)
- [ ] T-36 Onboarding
- [ ] T-37 Empty states and SHOULD-item sweep
- [ ] T-38 Visual polish (optional, do last)
- [ ] T-39 Verification pass
- [ ] T-40 Release build

## Notes and deviations

(Write anything that differs from the specs here, with the ticket ID.)

- **T-01:** `android/app/build.gradle.kts` pins `ndkVersion = "30.0.16248370"` instead of `flutter.ndkVersion` (28.2.13676358). On this build machine the 28.2 NDK is a broken stub (only a `.installer` folder, no `source.properties`) and `sdkmanager` cannot fetch packages, so Gradle failed at configuration time. Restore `ndkVersion = flutter.ndkVersion` once the Android SDK is repaired.
- **T-02:** `android/app/build.gradle.kts` pins `compileSdk = 37` and enables `isCoreLibraryDesugaringEnabled = true` with `desugar_jdk_libs:2.1.4`, as required by `flutter_local_notifications` 23.x. `minSdk` and `targetSdk` are unchanged from T-01 (26 / Flutter default). Revisit when `flutter_local_notifications` lowers its `compileSdk` floor.
- **T-02:** `android/gradle.properties` sets `kotlin.incremental=false`. The Kotlin incremental compiler crashes on this machine because the project (`D:`) and the pub cache (`C:`) are on different drives ("this and base files have different roots"). Windows-only workaround; harmless elsewhere, but remove it if you settle on a single drive.
- **T-02:** `claude.ps1` in the repo root is ignored via `.gitignore` and is not part of the build.
- **T-05:** Dev dependency `timezone: 0.11.2` pinned for test-only zone/timezone support (ZoneRules abstraction).
- **T-05:** `ZoneRules` interface + `DeviceZone` (device local time) in `lib/core/domain/time/`, and `TzZoneRules` in `test/support/` using `package:timezone`. All local-time conversion goes through `ZoneRules`.
- **T-05:** New validation code `E_SEGMENT_ORDER` added (spec §15 has no code for misordered/overlapping segments).
- **T-05:** Touching segment endpoints do NOT overlap (strict `<` comparison in I6 overlap check).
- **T-05:** `E_FUTURE` triggers only for times strictly after `now` (equal to now is valid).
- **T-05:** `formatDurationShort` truncates (floors) seconds to whole minutes; exact hour shows `1h 0m`.
- **T-05:** `formatDurationClock` zero-pads hours to 2 digits (so `00:00:00`, `01:24:05`, but `100:00:00` for 100+ hours).
- **T-05:** `pausedDuration` uses `last.effectiveEnd(nowMs)` — last segment's own `endAt` when closed, not `nowMs` (per spec formula: "last end, or nowMs if last is open").
- **T-05:** Domain tests use `late` zone variables initialized inside `setUpAll` to avoid top-level variable initializer ordering issues (Dart runs top-level variables before `setUpAll`).
- **T-05:** `DateOnly` uses `DateTime.utc(y, m, d + n)` in `addDays` so it is immune to DST.
- **T-07:** Fixed `material_symbols_icons` import from `material_symbols_rounded.dart` to `material_symbols_icons.dart` (the latter exports the `Symbols` class).
- **T-07:** Symbols outlined icons don't have `_outlined` suffix — `Symbols.today`, `Symbols.list_alt`, `Symbols.bar_chart`.
- **T-07:** go_router 18.1.4 uses `navigatorKey` instead of `rootNavigatorKey` in the `GoRouter` constructor.
- **T-07:** Added missing `DayDetailScreen` placeholder in `lib/features/dashboard/presentation/day_detail_screen.dart`.
- **T-07:** Added screen imports to `app_router.dart` for OnboardingScreen, FocusScreen, SetEndTimeScreen, LibraryScreen, ProjectDetailScreen, SubjectDetailScreen, SessionDetailScreen, DayDetailScreen, SettingsScreen.
- **T-07:** Fixed `settings_action.dart` to use `GoRouter.of(context).push()` instead of `context.push()` extension method.
- **T-07:** Added `<void>` type argument to `showModalBottomSheet` calls in focus_screen.dart, today_screen.dart, project_subject_edit_sheet.dart, subject_picker_sheet.dart.
- **T-07:** Updated widget test to check for placeholder text instead of app title.
- **T-07b:** Test renames: `seedProject` → `seedPlan`, `db.projects` → `db.plans`, `ProjectsCompanion` → `PlansCompanion`, all `projectId`/`project_id` → `planId`/`plan_id`, `lastProjectId` → `lastPlanId`, test descriptions and comment "project" → "plan". One test in `app_settings_test.dart` expected `'last_project_id'` as the key value — updated to `'last_plan_id'` to match the renamed key.
- **T-12:** Reused the clock abstraction that already exists from T-11 (`typedef Clock = int Function()`, `int systemClock()`, and `clockProvider` in `lib/features/timer/data/timer_providers.dart`) instead of the spec's `abstract class Clock`/`SystemClock`/`clockProvider` in `lib/core/time/clock.dart`. It is the same single source of "now"; no second abstraction was added.
- **T-12:** The `elapsedProvider`/`pausedTotalProvider` listeners in the real-Drifts tests keep the one-second ticker alive so reads reflect the current clock; the ticker is still `autoDispose` and only runs while a timer widget listens.
- **T-12:** `DateTime.now()` outside `lib/core/time/clock.dart` (`systemClock`) is pre-existing T-04/T-05/T-08/T-11 code (default clocks and DB seeding), not introduced by T-12.
- **T-13:** New API for T-14: `showSubjectPicker(context, current: ...)` in `lib/features/timer/presentation/subject_picker_sheet.dart` returns `Future<SubjectSelection?>`, and `initialSubjectSelectionProvider` (same feature) gives the pre-selected pair. All picker logic is pure in `lib/features/timer/domain/subject_picker_logic.dart`.
- **T-13:** Added one read-only method to `TimerRepository`/`DriftTimerRepository`: `watchRecentSelections({int limit = 30})` (a grouped `MAX(started_at)` query over `sessions`) for the Recent row. No timer invariants changed.
- **T-13:** Added one read-only method to `SubjectRepository`/`DriftSubjectRepository`: `watchAllSubjects({bool includeArchived})`. The picker needs subjects across all plans; the existing interface only exposed per-plan streams. Not in the ticket's modify list, but required for C2/C3. Reported as a deviation.
- **T-13:** Added one token `kSheetMaxHeightFraction = 0.85` to `core/theme/tokens.dart` (the sheet's height cap) so no size is inlined.
- **T-13:** The `subjectPickerDataProvider` drops subjects whose plan is archived (a one-line join) so its data is fully D4-visible; `buildPickerGroups` still re-applies D4 defensively. The old placeholder `showSubjectPickerSheet` (in `today_screen.dart` and `lib/features/plans/presentation/subject_picker_sheet.dart`) is left untouched for T-14 to replace.
- **T-15:** Focus Screen (`lib/features/timer/presentation/screens/focus_screen.dart`) renders plan › subject label, clock, Pause/Resume/Stop/Minimize controls, FocusRing, optional note field (280 max), and opens the StopSummarySheet on Stop. Wakelock is enabled/disabled via `listenManual(keepScreenOnProvider, fireImmediately: true)`; the `WakelockService` is captured in `initState` and reused in `dispose()` to avoid `ref.read` on a disposed context. All timestamps use UTC epoch ms via `clockProvider`; no running counter is kept.
- **T-15:** `TimerRepository.stop()` gained `PlanSubjectSelection? selection` and `int? stopAtMs` params (`stopAt` kept as compatibility alias). `DriftTimerRepository.stop()` writes the session end + segments + optional subject change + settings last-used subject in a single drift transaction.
- **T-15:** `StopFlowController.prepare(stopAtMs)` builds `StopSummaryData` from `activeSessionProvider` + `minSessionSecondsProvider`; `save()` calls `repo.stop()` then clears the note draft. Sheet Save maps `StopResult.saved` → `context.go(AppRoutes.today)`.
- **T-15:** Pre-existing bug fixed (unrelated to T-15 but blocked router tests): `session_detail_screen.dart` called undefined `showSubjectPickerSheet(context)`; replaced with import of `showSubjectPickerSheet` from `plans/presentation/subject_picker_sheet.dart`. Removed now-unused `today_screen.dart` import from the same file.
- **T-15:** `widget_test.dart` now overrides `appDatabaseProvider` with an in-memory DB (the app listens to `activeSessionProvider` at startup, which needs the DB). Changed "Placeholder" assertion to `findsNothing` since T-14 replaced placeholder text with real greeting/date content.
- **T-15:** `timer_providers_ticker_test.dart` fake `TimerRepository.stop()` signature updated to match the new `stop({stopAtMs?, stopAt?, note?, selection?})` interface. `stop_summary_sheet_test.dart` removed unused `segment.dart` import.
- **T-15:** `router_plan_routes_test.dart` added Focus route test (renders `FocusScreen` via `MaterialApp.router` + `GoRouter`, with all providers overridden).
- **T-16:** No new provider was needed for the label: `activeSessionLabelProvider` was added in `lib/features/timer/presentation/providers/active_session_label_provider.dart` as the single derived provider combining `activeSessionProvider` with the live plan/subject streams, so renames update the bar immediately.
- **T-16:** The `showsMiniTimerBar` flag already existed on `AppDestination` (Log/Stats true, Today false); `AppShell` already conditionally rendered `MiniTimerBarSlot`. T-16 replaced the slot stub (`lib/core/widgets/mini_timer_bar_slot.dart`) with the real `MiniTimerBar` and focused route is a root-navigator route (`AppRoutes.focus` uses `parentNavigatorKey: rootNavigatorKey`), so the bar never appears on Today or Focus.
- **T-16:** `elapsedProvider` is autoDispose and frozen while PAUSED; no new ticker or counter was added. Loading/error states render nothing (no flicker).
- **T-16:** Files: `lib/features/timer/presentation/widgets/mini_timer_bar_view.dart` (pure presentational), `lib/features/timer/presentation/widgets/mini_timer_bar.dart` (thin ConsumerWidget), `lib/features/timer/presentation/providers/active_session_label_provider.dart`, `lib/core/widgets/mini_timer_bar_slot.dart` (wiring). Tests under `test/features/timer/presentation/` and `test/core/widgets/`.
- **T-16:** `FontFeature.tabularFigures()` asserted on the time text; `ExcludeSemantics` wraps the card contents so the whole bar is one `Semantics(button: true)` and the ticking digits are never a live region.
- **T-19:** Files: `lib/features/logs/domain/log_session_item.dart` (row model: incomplete flag, active duration, MANUAL/NEEDS REVIEW), `log_grouper.dart` (study-day buckets, newest day first, day totals, drops the oldest group while `hasMore`), `log_repository.dart` (interface + `LogPage`), `lib/features/logs/data/drift_log_repository.dart` (one `limit + 1` query over sessions/plans/subjects plus one segments query per page), `lib/features/logs/presentation/log_formatters.dart`, `log_providers.dart`, `log_screen.dart`, and widgets `log_day_header.dart`, `log_session_row.dart`, `log_badge.dart`, `log_empty_state.dart`.
- **T-19:** Decision D2/D3: a session is incomplete when its status is not COMPLETED, `ended_at` is null, it has no segments, or its last segment is open. Incomplete rows show `8:00 AM – …` with no duration and are left out of the day total; complete rows show `8:00 AM – 10:15 AM · 1h 40m`. Times use an explicit `DateFormat('h:mm a')` (never `DateFormat.jm()`, which would switch to the locale's 24-hour pattern).
- **T-19:** Badge copy from UI spec §5.6: `MANUAL`, `NEEDS REVIEW` and the warning badge `Still running or missing end`. MANUAL/NEEDS REVIEW are neutral (surface container + onSurfaceVariant); the warning badge uses `context.appColors.warning` at `kWarningBadgeBackgroundAlpha`. Tapping the warning does nothing; Set end time is T-25.
- **T-19:** Grouping happens at read time from `dayStartMinutesProvider` and `ZoneRules`, so changing the day-start setting re-buckets the loaded rows without a new query. The list refreshes from the Drift streams for sessions, segments, plans and subjects.
- **T-19:** Lazy loading: page size `kLogPageSize = 50`; the repository fetches `limit + 1` rows to compute `hasMore`; `LogGrouper` drops the oldest day while `hasMore` is true because a page boundary can split a day; the screen loads one more page when the user is within `kLogLoadMoreThreshold` of the end, and immediately when grouping dropped every day, so the empty state never flashes. `LogLimitNotifier` ignores requests while a page is in flight.
- **T-19:** `app_destinations.dart` now builds `const LogScreen()`. The FAB (`Add session manually`) and the empty-state `Add a session` button push `AppRoutes.sessionNew` (implemented by T-22); rows push `AppRoutes.sessionDetailPath(id)` to the T-21 screen. Filter chips (T-33) and the pending banner (T-24) are not implemented here.
- **T-19:** New tokens: `kLogRowMinHeight`, `kLogDotSize`, `kLogRowGap`, `kLogListBottomPadding`, `kLogLoadMoreThreshold`, `kBadgePaddingV`, `kBadgePaddingH`, `kWarningBadgeBackgroundAlpha`. Row tap target is at least `kMinTouchTarget` (the card has `kLogRowMinHeight`).
- **T-19:** Riverpod 3.5 `ref.listen` has no `fireImmediately`; the fill-in auto-load is scheduled from `build` with a guarded post-frame callback instead. `Stream.handleError` swallows the error, so `logPageProvider` clears its in-flight marker with `StreamTransformer.fromHandlers` and re-emits the error for the screen's retry state.
- **T-19:** `Today`/`Yesterday` are relative to the current study day (`currentStudyDayWindowProvider`), so the labels roll over at 04:00 without a reload; other days show `Wed, 4 Nov` (plus the year when it differs).

**Verification (T-19)**: `flutter analyze` clean; full `flutter test --timeout 30s` suite 957 tests passing (56 s). New tests: `log_session_item_test.dart` (10), `log_grouper_test.dart` (16), `drift_log_repository_test.dart` (12), `log_formatters_test.dart` (12), `log_providers_test.dart` (7), `log_badge_test.dart` (5), `log_session_row_test.dart` (12), `log_day_header_test.dart` (5), `log_empty_state_test.dart` (4), `log_screen_test.dart` (13). No test timed out; no emulator, device or integration test was run.

- **Phase 1 (T-08 to T-10):** Placeholders kept for T-32: PlanTotalHeader (total and sparkline), subject time in SubjectListTile, Subject Detail total, RecentSessionsSection.

### T-18 findings (names and paths used)

- Database: `lib/core/db/app_database.dart` currently owns `appDatabaseName = 'studymates'`, `configureConnection` (WAL + `busy_timeout`, no foreign keys) and `openAppConnection()` via `driftDatabase(name: ...)`; `foreign_keys = ON` is applied in `beforeOpen`. T-18 moves all of this into `lib/core/db/database_location.dart`; the same `connectionPragmas` list is applied by the main setup, the background `NativeDatabase(File, setup:)` and `beforeOpen` (covers in-memory test executors).
- `drift_flutter` 0.3.1 resolves the main file as `getApplicationDocumentsDirectory()/studymates.sqlite`. `openAppConnection()` now also passes `DriftNativeOptions.databasePath` using the new `resolveDatabaseFile()`, so both connections resolve one helper and one name constant.
- drift 2.35.4: `NativeDatabase(File, setup: ...)`, `GeneratedDatabase.notifyUpdates(Set<TableUpdate>)`, `TableUpdate.onTable(GeneratedTable)`, `UpdateKind`.
- flutter_local_notifications 23.0.1: `Future<bool?> initialize({settings, onDidReceiveNotificationResponse, onDidReceiveBackgroundNotificationResponse})`; `NotificationResponse.notificationResponseType` and `.actionId`; `NotificationResponseType.selectedNotificationAction`; `AndroidNotificationAction(id, label, showsUserInterface:, cancelNotification:)` (already false in T-17). The `ActionBroadcastReceiver` is already in `android/app/src/main/AndroidManifest.xml` and no ProGuard rules are needed for v19+ (the plugin README says GSON provides them); `res/raw/keep.xml` keeps `ic_stat_timer`.
- Cross-isolate signal: `IsolateNameServer` from `dart:ui` (port name `studymates_timer_changed`). Drift streams do not cross isolates, hence `notifyUpdates({sessions, session_segments})` on resume or signal.
- Entry point/bootstrap: `lib/features/timer/data/timer_notification_background.dart` (`notificationTapBackground`, `handleBackgroundNotificationAction`, `BackgroundDeps`); testable orchestration in `notification_action_runner.dart`; UI-side registration in `lib/features/timer/presentation/timer_external_change_listener.dart`.
- Known gap (D1): Stop from the notification completes immediately with `ended_at = tap instant`, no note, and does not apply the FR-TMR-7 minimum-session rule or the discard choice.

**Verification (T-18)**: `flutter analyze` clean; full `flutter test` suite 861 tests passing (90 s per-test timeout). New test files: `database_location_test.dart` (3), `timer_ui_signal_test.dart` (6), `notification_action_runner_test.dart` (12), `timer_notification_background_test.dart` (8), `notification_background_wiring_test.dart` (2), `android_manifest_test.dart` (3), `timer_external_change_listener_test.dart` (4), `background_action_integration_test.dart` (6). `focus_screen_test.dart` added 1 (14 total). Existing `connection_test.dart`, T-17 notification tests, and `widget_test.dart` still pass.

**Assumptions beyond D1-D12 (T-18):**

- If plugin initialization fails in the background, the action is aborted and logged; no data is changed. D9 only says the handler must not throw.
- The background handler ignores every response except `selectedNotificationAction` with a known pause/resume/stop action id, including a plain notification tap (D11).
- A missing database file is logged and ignored; the handler never creates a new database.
- The UI signal is best effort. A missed signal is recovered by the `resumed` refresh; registration failures are swallowed so app startup is never blocked.
- The UI refresh notifies only `sessions` and `session_segments`; other Drift streams that read these tables are refreshed by Drift's normal table dependency tracking.
- Two actions racing against each other are serialized by SQLite/WAL and `busy_timeout`; a losing invalid transition is logged and ignored, and both attempts still run `sync` and the UI signal.
- The background handler uses the real wall-clock tap instant captured before opening the database; it does not read a cached `show_timer_notification` value (D4, D10).

Manual device checks: [docs/manual-tests/T-18.md](manual-tests/T-18.md) (11 checks, including release-mode callback and process-death cases).

### T-20 notes (segment edit rules: domain + repository)

- Files: `lib/features/logs/domain/edit_models.dart` (immutable `EditedSegment`, `OccupiedRange`, `EditValid`/`EditInvalid`, `SegmentSnapshot`/`SessionSnapshot`, `SessionEditInput`, `EditOutcome`), `lib/features/logs/domain/edit_rules.dart` (`EditRules.validate` + `mergeAdjacent`), `lib/features/logs/domain/session_edit_repository.dart` (interface + `SessionEditException`), `lib/features/logs/data/session_edit_repository_impl.dart` (`DriftSessionEditRepository`), `lib/features/logs/data/session_edit_providers.dart` (`sessionEditRepositoryProvider`). Changed `lib/features/timer/domain/validation_error.dart` (3 new codes) and its test. No schema, table, package or UI change.
- Decisions D1–D15: (1) all times are UTC epoch ms; (2) no minute rounding; (3) touching endpoints do not overlap; (4) input order is kept, nothing is auto-sorted, and out-of-order/overlapping input fails; (5) only the first failure is returned; (6) only COMPLETED sessions can be edited, deleted or merged; (7) an edit keeps id/source/created_at/status, clears needs_review and sets updated_at = now; (8) archived plans/subjects are allowed; (9) the note is trimmed, blank becomes null, max 280 runes; (10) Undo restores the exact snapshot; (11) overlap compares whole session ranges, the edited session excluded; (12) an active session occupies `[started_at, now]`; (13) existing segment ids are kept and new segments get a generated id; (14) the previous snapshot is read inside the same transaction as the write; (15) the clock and id generator are injected (no real clock/random id in the repository).
- Error codes: new `E_NOTE_TOO_LONG` — “Note must be 280 characters or fewer.”; new `E_SESSION_NOT_COMPLETED` — “Finish this session before editing it.”; new `E_SUBJECT_PLAN_MISMATCH` — “This subject does not belong to the selected plan.”; reused `E_SEGMENT_ORDER` — “Segments must be in order and must not overlap, and only the last one can be open.” (T-05 text); reused `E_NOT_FOUND` — “This item no longer exists.”
- Save runs in one Drift transaction: load the session and its segments, capture `previous`, check plan/subject existence and plan match, fetch overlapping candidates with a bounded query, run `EditRules.validate`, update the session row, replace the segment rows, then re-read and assert I2/I3/I4. Any throw rolls everything back, so a duplicate segment id or a failed validation leaves the database byte-identical.
- `E_OVERLAP` carries the conflicting range in `SessionEditException.conflict`; its message stays the template (the repository has no `ZoneRules` to format times). `mergeAdjacentSegments(sessionId, firstSegmentIndex)` merges the pair starting at that index into the earlier segment and keeps the earlier id.
- Deviations: `getSnapshot` returns null for RUNNING/PAUSED sessions because `SegmentSnapshot` cannot represent an open segment (documented on the interface); editing or merging stamps segment `created_at`/`updated_at` with `now` and the snapshot does not carry segment timestamps, so Undo restores segment ids/times but not their old row timestamps; `deleteSession` relies on `ON DELETE CASCADE` and throws `StateError` if orphan segments remain. No UI exists yet: dry runs A (120 min) and B (20 min) are covered at repository level, and manual UI verification belongs to T-21.

**Verification (T-20)**: `flutter analyze` clean (full project, 0 issues); full `flutter test` suite 1065 tests passing (80 s); changed test files 136 tests: `session_validator_test.dart` (32), `edit_models_test.dart` (19), `edit_rules_test.dart` (43), `session_edit_repository_test.dart` (42). No test timed out; no emulator, device or integration test was run.

### T-21 notes (Session Detail / Edit screen)

- Files: `lib/core/time/minute_precision.dart`; `lib/features/logs/domain/session_draft.dart`, `study_day_shift.dart`, `draft_validation.dart`; `lib/features/logs/presentation/session_detail_providers.dart`, `session_detail_formatters.dart`, `segment_field_pickers.dart`, `session_detail_screen.dart` (replaced the placeholder); widgets `missing_end_banner.dart`, `session_header_card.dart`, `segment_edit_sheet.dart`, `segment_list_section.dart`; `lib/core/theme/tokens.dart` (T-21 section). Added `LogRepository.getSession` (session/plan/subject join plus segments; active sessions included) and `SessionEditRepository.findOverlappingSession` (excludes the edited session; an active session occupies `[start, now]`). No schema, package or permission change.
- Layout: read-only header (subject tap opens the existing Subject Picker), derived study-day date, auto-summed active duration; two or more segments start collapsed as `3 segments · 8:00 – 10:15`; rows `8:00 → 8:40 (40m)` with a `Wed 11 Nov ` prefix when the row date differs from the first row; pause rows `Paused 30m` with `Remove pause`; swipe end-to-start or the trash icon deletes; the last segment shows `To remove the last segment, delete the session.`; `+ Add segment` opens the same sheet and appends on Done.
- Sheet: four fields (start/end × date/time), real Material pickers behind `dateFieldPickerProvider`/`timeFieldPickerProvider`, minute precision with seconds 0, an end-after-start check, and Done disabled for an invalid range.
- Decisions D1–D19: (1) all times UTC epoch ms; (2) RUNNING/PAUSED sessions are read-only with the missing-end banner and `Set end time`, and no Delete overflow; (3) sheet radius 28 with four fields; a new segment starts at the last end and lasts 15 min, clamped to now, falling back to now−15m→now; (4) pickers use minute precision, seconds 0; (5) the draft is kept sorted; (6) delete by swipe end-to-start or icon, hidden when one segment remains; (7) a pause row merges the earlier segment in the draft only; (8) validation is synchronous on every change, plus a revision-guarded async overlap check; (9) segment issues under their row, session issues above the list; (10) Save needs dirty, no issues and idle; (11) a dirty back asks first; (12) saved/deleted pops the screen; (13) the study-day shift shows `Moves to Tue 10 Nov`; (14) a row date prefix appears when the date differs from the first segment; (15) the summary collapses at 2+ segments; (16) the header reads `Plan › Subject` or `Plan › No subject` and its picker is disabled read-only; (17) the note is trimmed, empty becomes null; (18) `SessionDraftFactory` is the T-22 extension point; (19) the Material date/time pickers are injectable providers.
- §§15 messages used verbatim: `End time must be after start time.`; `Time cannot be in the future.`; `This overlaps your session on {date}, {start}-{end}.`; `The session must keep some studied time.`; `This item no longer exists.` (the session-level overlap message is built with the same `DateFormat` as the timer).
- Deviations/limits: T-22 manual-add mode was a placeholder (`Manual add arrives in T-22.`) until T-22 replaced it; `Set end time` pushes `AppRoutes.setEndTimePath(id)`, whose route and screen belong to T-25; a paused session uses `This session is paused. Finish it to update your log.` because §5.7 only specifies the open-segment copy; the Subject Picker excludes archived plans (T-13), so an archived current plan cannot be re-selected there while the header still shows its name/color; no Undo snackbar (T-23); delete is permanent; the Save/Delete failure snackbar uses generic copy not defined by §15.
- Manual checks still needed on an emulator/device: dry runs A (120 min) and B (20 min) through the real UI, real date/time pickers, swipe delete, dirty-back dialog, the `Moves to ...` note, and light/dark at text scale 1.3.

**Verification (T-21)**: `flutter analyze` clean (full project, 0 issues); full `flutter test` suite 1221 tests passing (~59 s); T-21 tests 155: `session_draft_test.dart` (27), `draft_validation_test.dart` (13), `session_detail_controller_test.dart` (31), `session_detail_screen_test.dart` (14), `segment_list_section_test.dart` (12), `session_detail_formatters_test.dart` (11), `segment_edit_sheet_test.dart` (8), `minute_precision_test.dart` (7), `study_day_shift_test.dart` (6), `session_header_card_test.dart` (6), `segment_field_pickers_test.dart` (5), `missing_end_banner_test.dart` (5), `drift_log_repository_test.dart` (+3), `session_edit_repository_test.dart` (+6), `router_plan_routes_test.dart` (+1). No test timed out; no emulator, device or integration test was run.

### T-22 notes (Manual add session)

- Files: `lib/features/logs/domain/manual_session_draft.dart`; `lib/features/logs/domain/edit_rules.dart` (`validateManualSession`); `lib/features/logs/domain/session_edit_repository.dart` and `lib/features/logs/data/session_edit_repository_impl.dart` (`createManualSession`); `lib/features/logs/presentation/manual_session_providers.dart`; `lib/features/logs/presentation/session_detail_screen.dart` (create mode); `lib/features/logs/presentation/widgets/segment_list_section.dart` (`singleSegmentMode`); `lib/features/logs/presentation/log_screen.dart` (awaits the route result and shows `Session added`). Tests: `manual_session_draft_test.dart` (12), `edit_rules_test.dart` (55, 13 manual), `session_edit_repository_test.dart` (63, 17 manual), `manual_session_controller_test.dart` (20), `session_detail_screen_test.dart` (25, 11 manual), `log_screen_test.dart` (15, 2 manual), `router_plan_routes_test.dart` (7, 1 manual), `manual_add_integration_test.dart` (2). No schema, package, permission or route change.
- Decisions: (1) defaults end at the floored current minute and start 30 minutes earlier; the last plan/subject are only a starting pair and are never written back (`last_plan_id`/`last_subject_id` stay untouched); an archived last plan falls back to the default plan, and a foreign or archived subject becomes `No subject`; (2) a manual session is one `COMPLETED`, `MANUAL`, `needsReview: false` session with exactly one segment; (3) start/end are floored to minute precision and the note is trimmed (blank becomes null) on save (A10); (4) no subject is valid (FR-SUB-5) and the header says `No subject`; (5) live validation covers time shape, the future bound and the note; overlap is authoritative in the repository, and an overlap issue clears only when the range changes; (6) Save is enabled whenever the draft is valid, not only after a change; create mode asks no discard confirmation on back; (7) a saved create pops `true` and the Log shows `Session added`, while a dismissed create shows nothing; (8) the single segment hides delete/swipe/merge and the Add segment block; (9) study-day attribution is display-only (`StudyDay.studyDayOf`), with the 04:00 boundary proven in integration.
- Deviations/limits: the controller test is `manual_session_controller_test.dart` rather than the ticket's suggested `manual_session_providers_test.dart`; the integration test asserts `isManual` but does not render a badge (the MANUAL label is covered by `log_session_row_test.dart`); the segment sheet prevents end <= start client-side, so the screen-level invalid-range path is proven in the controller tests while E_FUTURE proves a blocked Save in the screen test.
- Manual checks still needed on an emulator/device: add a session for today from the Log FAB and confirm the MANUAL row plus the Today total; an evening range crossing midnight and a 01:30 range (belongs to the previous study day at 04:00); an overlap with an existing session and with the running timer (exact message, Save blocked, timer untouched); saving with No subject; a Bangla note; back from Add session without saving (no dialog, no snackbar); Today and Stats totals after saving.

**Verification (T-22)**: `flutter analyze` clean (full project, 0 issues); full `flutter test` suite 1296 tests passing (~61 s); domain purity test passing; no INTERNET permission or schema change (`schemaVersion` remains 1); no new `DateTime.now()` outside the existing clock seams. Final test runs had no timeouts; no emulator, device or integration test on a device was run.

### T-23 notes (Undo snackbar)

- Files: `lib/features/logs/domain/pending_undo.dart`; `lib/features/logs/domain/edit_models.dart` (`SegmentSnapshot.endAt` is now nullable and the snapshot docs no longer claim COMPLETED only); `lib/features/logs/domain/session_edit_repository.dart` and `lib/features/logs/data/session_edit_repository_impl.dart` (`getSessionSnapshot` for any status and a transactional `restoreSession`); `lib/features/logs/presentation/providers/undo_controller.dart`, `session_actions.dart`; `lib/features/logs/presentation/session_detail_providers.dart` (Save/Delete go through `SessionActions`); `lib/core/widgets/undo_snackbar_host.dart`; `lib/core/theme/app_theme.dart` (token-based `SnackBarThemeData`); `lib/main.dart` (`MaterialApp.builder` mounts the host). Tests: `session_snapshot_test.dart` (5), `pending_undo_test.dart` (7), `session_edit_repository_test.dart` (15 new `restoreSession (T-23)` tests; 72 total), `undo_controller_test.dart` (9), `session_actions_test.dart` (6), `undo_snackbar_host_test.dart` (8), `session_detail_controller_test.dart` (31, snapshot stub added), `session_detail_screen_test.dart` (28, 3 Undo-registration tests added), `undo_flow_test.dart` (5, real in-memory Drift). No schema, package, route or permission change.
- Decisions: (1) one pending Undo app-wide, held by a non-autoDispose `UndoController`, with a monotonically increasing token; a newer registration replaces the old snackbar and `expire(token)` clears only the current token; (2) the pre-change snapshot is read before the write and registered only when the write succeeded, so a rejected Save/Delete leaves no Undo (manual add has no stored row, so it is not undoable); (3) `restoreSession` restores the row (every column, the original segment ids and `created_at`/`updated_at`) plus all segments in one transaction, then re-reads and re-checks I2/I3/I4; it re-validates plan/subject ownership (`UndoFailedException` if missing), the one-active-session rule (`E_ACTIVE_EXISTS`) and overlap with other sessions, including active ones; (4) an overlap rejection formats `E_OVERLAP` with the injected clock and zone, exactly like the timer; (5) `undo()` clears the state before awaiting so a double tap can never write twice; (6) timeout or manual dismissal of the snackbar expires the token; (7) the host sits in `MaterialApp.builder`, below the root `ScaffoldMessenger`, so the snackbar survives route changes and is shared by every screen; (8) the snackbar lasts exactly 5 s and passes `persist: false` because an action otherwise makes a SnackBar persistent; (9) copy is fixed: `Session updated`, `Session deleted`, `Pause removed`, action `Undo`, failure `Couldn't undo. Your logs were left as they are.`; no success toast after a successful Undo; (10) a rejected Undo shows the §15/failure message in a second, action-less snackbar.
- Deviations/limits: the host lives in `lib/core/widgets/` (the existing widget folder) instead of a new `lib/core/ui/`; Session Detail's `Remove pause` is a draft merge persisted by Save, so it registers `edited` (`Session updated`) and `SessionActions.removePause` (`Pause removed`) is implemented and tested but not reachable from the UI yet; the snackbar is placed by the current route's Scaffold, so its exact position relative to the T-16 mini timer bar and the bottom navigation must be verified on a device; undo re-checking means a delete cannot be undone if its plan or subject row no longer exists (the failure snackbar then explains that nothing was restored); a pending Undo is not persisted across process death.
- Manual checks still needed on an emulator/device: edit a session, confirm `Session updated` for 5 s and Undo restores the old note/times exactly; delete a session, confirm `Session deleted` and Undo restores it with both segments; make two changes in a row and confirm only the latest is undoable; tap Undo twice quickly and confirm one restore; check the snackbar above the mini timer bar and bottom navigation, in light and dark at text scale 1.3; check that a rejected Undo (new overlapping session) shows the overlap message and leaves the data untouched.

**Verification (T-23)**: `flutter analyze` clean (full project, 0 issues); full `flutter test` suite 1348 tests passing (~66 s) with no timeouts; domain purity test passing; only `lib/core/theme/tokens.dart` contains `Color(0x...)`; `schemaVersion` remains 1; no new package, INTERNET permission, debug print or skipped test; no emulator, device or integration test on a device was run.
