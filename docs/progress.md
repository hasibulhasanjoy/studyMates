# Progress

Update this file after every ticket. Do not edit the other docs to record progress.

## Phase 0: Foundation

- [x] T-01 Scaffold the Flutter project
- [x] T-02 Packages and folder structure
- [ ] T-03 Design tokens and themes
- [ ] T-04 Drift schema v1 and database setup
- [ ] T-05 Pure time and validation logic
- [ ] T-06 Settings repository
- [ ] T-07 App shell and navigation skeleton

## Phase 1: Projects and Subjects

- [ ] T-08 Project and subject repositories
- [ ] T-09 Library screen and Add/Edit sheet
- [ ] T-10 Project Detail and Subject Detail

## Phase 2: Timer core

- [ ] T-11 Timer repository and state machine
- [ ] T-12 Timer providers and elapsed time
- [ ] T-13 Subject Picker sheet
- [ ] T-14 Today screen
- [ ] T-15 Focus Screen and Stop Summary
- [ ] T-16 Mini timer bar

## Phase 3: Notification

- [ ] T-17 Timer notification
- [ ] T-18 Notification actions in a background isolate

## Phase 4: Logs and editing

- [ ] T-19 Log screen
- [ ] T-20 Segment edit rules (domain and repository)
- [ ] T-21 Session Detail / Edit screen
- [ ] T-22 Manual add session
- [ ] T-23 Undo snackbar (S)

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

