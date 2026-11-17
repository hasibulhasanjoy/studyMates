# T-10 Implementation Plan: Plan Detail and Subject Detail

Written against `01-functional-spec.md` v1.2, `02-theme-and-ui.md` v1.2 and `03-implementation-tickets.md` v1.2.

## How to use this file

The owner will tell you: **"Implement step N of T-10-implementation-plan.md"**.

When that happens:

1. Read the **Rules for the agent** and **Strings** sections below (they apply to every step).
2. Do **only** step N. Do not look ahead and do not build parts of later steps.
3. Run the step's **Gate**. Only when every gate item passes, commit and report back.
4. Stop and wait for the owner to ask for the next step.

If the owner asks for several steps at once, still do them one at a time, in order, with the gate after each.

---

## Rules for the agent (applies to every step)

1. **Work one step at a time, in the exact order below.** Finish a step, run its gate, then stop or move on. Never start step N+1 while step N has analyzer issues or failing tests.
2. **Do not run the app, an emulator or `flutter run`.** The owner will test on the emulator later. Verify everything with `flutter analyze` and `flutter test` only.
3. **Gate after every step** (all must pass):
   - `flutter analyze` reports zero issues
   - the test files named in that step pass
   - `flutter test` (the full suite) still passes, so nothing earlier broke
   - commit with the message format `T-10: step N <short title>`
4. After creating or modifying any file, run `flutter analyze` right away, and run the matching test file if there is one. Do not batch up many edits before checking.
5. If a gate fails, fix it inside the same step. If it cannot be fixed without changing the spec or an earlier ticket's behavior, stop and report to the owner.
6. **Do not add packages.** No `fl_chart`, no new dependencies. Do not query sessions or use the StatsCalculator. Totals, sparkline and recent sessions are **placeholders** until T-32.
7. **No hard-coded colors or sizes.** Use only tokens from `core/theme/tokens.dart` and the theme. At the end `grep -rn "Color(0x" lib/` must find nothing outside the tokens file.
8. **Domain stays pure.** Anything under a `domain/` folder must not import Flutter (the T-02 purity test enforces this).
9. Business logic belongs in repositories and providers, never in widgets. Screens read from watch streams by id.
10. Use the exact user-facing strings from the Strings table.
11. **Do not guess names.** Use the names that already exist in the code (Step 0 finds them). If something is missing, add it in the smallest way and test it.
12. Specs: for data, rules and behavior the functional spec wins. For layout, navigation, copy and visuals the UI spec wins. If they disagree, stop and ask the owner.

## Strings (exact copy)

| Situation | Text |
| --- | --- |
| Delete blocked (E_HAS_SESSIONS) | `This has study logs. Archive it instead.` |
| Name taken (E_NAME_TAKEN) | `This name already exists.` |
| Name empty or too long (E_NAME_EMPTY) | `Enter a name of 1 to 40 characters.` |
| Empty plan | `No subjects yet. Add the first one.` (action button: `Add subject`) |
| Placeholder total | `0m` |

## What T-10 builds (summary)

Two drill-down screens under the Library: **Plan Detail** and **Subject Detail**. After this ticket you can go Settings → Library → Plan → Subject and manage BCS > English from the UI. The logic (repositories, validation, delete rules, move subject) came from T-08 and the Add/Edit sheet from T-09. T-10 wires them into two screens.

| From | What to reuse |
| --- | --- |
| T-07 / T-07b | Placeholder routes and screens (`PlanDetailScreen`, `SubjectDetailScreen`) |
| T-08 | Plan and subject repositories with watch streams, rename, archive, unarchive, delete rules (E_HAS_SESSIONS), move subject, `subjectDisplayColor()` |
| T-09 | Library screen, Add/Edit bottom sheet (name, 10-swatch color picker, parent plan, Archive, inline §15 errors) |
| T-03 | Design tokens and themes |

Rules these screens must respect:

| Rule | Source |
| --- | --- |
| General can be renamed, never archived or deleted | FR-PLN-6 |
| Delete only with zero sessions, otherwise offer Archive | FR-PLN-5, FR-SUB-4, E_HAS_SESSIONS |
| Subject names unique within a plan, case-insensitive | FR-SUB-2, E_NAME_TAKEN |
| The same subject name may exist in different plans | FR-SUB-3 |
| Subject inherits the plan color unless overridden (always use `subjectDisplayColor`) | UI §2.2 |
| Archiving never touches sessions; archived items stay in logs and stats | FR-PLN-4 |
| Name is trimmed, 1 to 40 characters | §15 E_NAME_EMPTY |

---

## Step 0: Orient (no code changes)

**Goal:** know exactly what exists before writing anything.

**Do:**

1. Read the T-10 ticket in `03-implementation-tickets.md`, `02-theme-and-ui.md` §5.10 and §2.2, and `01-functional-spec.md` FR-PLN-1 to 6, FR-SUB-1 to 6, I7 and §15.
2. Inspect the code and write down (in a scratch note, **not committed**) the real names of:
   - the router file, the route constants, and the existing placeholder `PlanDetailScreen` and `SubjectDetailScreen`
   - the plan and subject repository interfaces (`domain/`), their Drift implementations, and their Riverpod providers
   - the exact methods for: watch plans, watch subjects of a plan, rename, archive, unarchive, delete, move subject
   - `subjectDisplayColor(...)`
   - the T-09 Add/Edit bottom sheet: how it is opened, its modes (plan or subject, create or edit), whether it can fix the parent plan, whether a subject can clear its color override, and how it shows the E_HAS_SESSIONS blocked-delete flow
   - the Library screen and how a plan card currently navigates
   - the existing test helpers for an in-memory `AppDatabase`
3. Run `flutter analyze` and `flutter test` to get a baseline.

**Gate:** baseline is clean and green. If it is not, stop and report. Do not build on a broken base.

---

## Step 1: Watch-by-id providers (and repository gaps)

**Goal:** each detail screen watches one item by id and updates reactively.

**Files:**

- `lib/features/plans/presentation/providers/plan_detail_providers.dart` (create)
- Only if a method is missing: the repository interface in `domain/` and its Drift implementation in `data/`

**Do:**

1. Provide these as `StreamProvider.autoDispose.family`, keyed by id:
   - `planByIdProvider(planId)`: a plan, or `null` if it no longer exists
   - `subjectsOfPlanProvider(planId)`: all subjects of the plan, **including archived ones** (the UI filters them, so the toggle needs no new query), ordered by name
   - `subjectByIdProvider(subjectId)`: a subject, or `null`
2. Do not add a session query. For delete, call the repository delete and handle E_HAS_SESSIONS, as T-08 and T-09 already do.
3. If any repository method above is missing, add it to the interface and the implementation (no Flutter imports in `domain/`).

**Tests:** `test/features/plans/data/plan_detail_queries_test.dart` (in-memory Drift):

- the plan stream emits the plan, then the new name after a rename
- the plan stream emits `null` after the plan is deleted
- the subjects stream emits a new subject after one is added
- an archived subject still appears in the stream with `isArchived == true`
- the subject stream emits `null` after delete
- after a subject is moved, it disappears from the old plan's stream and appears in the new one

**Gate:** analyze clean, this test file passes, full suite green, commit `T-10: step 1 watch-by-id providers`.

---

## Step 2: Routes with id path parameters

**Goal:** both screens are reachable by id.

**Files:** the router file and route constants (modify).

**Do:**

1. Replace the placeholder routes with `…/library/plan/:planId` and `…/library/plan/:planId/subject/:subjectId`, nested under the Library route so back navigation returns to the previous screen.
2. Add typed helper functions that build these paths, so no screen concatenates strings.
3. Make the Library plan card navigate to Plan Detail (if T-09 did not already). Subject row navigation is wired in Step 5.
4. Screens read `planId` and `subjectId` from the route and use the Step 1 providers. Do not pass entity objects through the router.

**Tests:** `test/core/router_plan_routes_test.dart`:

- the path helpers produce the expected strings
- navigating to the Plan Detail route with the seeded General id builds `PlanDetailScreen`
- navigating with an unknown id does not throw (the screen handles it properly in Step 10; here only assert no exception)

**Gate:** analyze, test file, full suite, commit `T-10: step 2 routes`.

---

## Step 3: Widget-test harness

**Goal:** one reusable helper so all later widget tests are short and consistent.

**File:** `test/features/plans/presentation/helpers/pump_plans_app.dart` (create)

**Do:**

1. Build a helper that creates an in-memory `AppDatabase` (reuse the T-04 test setup, with General seeded), wraps the app's real theme and router in a `ProviderScope` with the database override, and returns the database and a container so tests can seed data (for example create BCS and English through the repositories).
2. Provide `pumpAt(tester, route)` that starts the router at a given path.
3. Close the database in `addTearDown`.
4. Drift streams in widget tests can leave pending timers. If the framework reports a pending-timer failure, close the database in `addTearDown` and wrap database work in `tester.runAsync`. Do not hide it with sleeps. If this still burns time, fall back to fake repositories backed by `StreamController` for the pure UI tests, and keep the in-memory Drift tests for the repository and scenario layers.

**Tests:** `test/features/plans/presentation/helpers/harness_smoke_test.dart`: pump the Library route and find the General plan card.

**Gate:** analyze, smoke test, full suite, commit `T-10: step 3 test harness`.

---

## Step 4: Small reusable widgets

**Goal:** the building blocks, including the placeholder widgets T-32 will later fill.

**Files** (all under `lib/features/plans/presentation/widgets/`):

- `subject_list_tile.dart`: color dot (via `subjectDisplayColor(planColor, subject.color)`), name, trailing time text `0m` (placeholder), an "Archived" label when archived. The whole row is at least 48dp high. Text must not overflow at font scale 1.3 (ellipsis or wrapping).
- `plan_total_header.dart`: plan color dot, plan name, total `0m`, and an empty box where the sparkline will go. Keep the sparkline area in its own private widget so T-32 swaps only its content. No `fl_chart`.
- `recent_sessions_section.dart`: a card titled "Recent sessions" with a friendly empty line. Placeholder only.
- `subjects_empty_state.dart`: icon, the empty-plan line from the Strings table, and an `Add subject` button taking a callback. Keep it simple. The reusable empty-state widget belongs to T-37, so do not build a generic one now.

**Tests** (`test/features/plans/presentation/widgets/`, one file per widget):

- tile shows the name and `0m`
- tile dot color equals the plan color without an override, and the override when there is one
- archived tile shows the label
- tile height is at least 48dp
- no overflow with a long name and a Bangla name at text scale 1.3
- header shows name and `0m`
- recent sessions section renders its placeholder text
- empty state fires the callback when the button is tapped

**Gate:** analyze, these tests, full suite, commit `T-10: step 4 reusable widgets`.

---

## Step 5: Plan Detail screen (read-only display)

**Goal:** Plan Detail shows data and navigates, with no actions yet.

**File:** `lib/features/plans/presentation/plan_detail_screen.dart` (replace the placeholder)

**Do:**

1. Watch `planByIdProvider` and `subjectsOfPlanProvider` with `AsyncValue.when` (loading, error and data all handled).
2. Layout: app bar with the plan name; body with `PlanTotalHeader`, then a "Subjects" section. Do not show `RecentSessionsSection` here (Plan Detail only has total, subjects and sparkline per the spec).
3. Subject list: non-archived subjects by default, using `SubjectListTile`. Add a "Show archived" toggle (same pattern as the Library). Archived subjects appear below with the archived label.
4. If the plan has no visible subjects, show `SubjectsEmptyState`.
5. Tapping a subject row navigates to Subject Detail using the Step 2 helper.
6. An archived plan shows an "Archived" label in the header.

**Tests:** `plan_detail_screen_test.dart`:

- shows the plan name and its subjects, seeded through repositories
- an empty plan shows the empty state
- an archived subject is hidden by default and visible after the toggle
- tapping a subject row lands on the Subject Detail route
- the screen updates when a subject is added through the repository while open (stream reactivity)

**Gate:** analyze, test file, full suite, commit `T-10: step 5 plan detail display`.

---

## Step 6: Plan Detail actions

**Goal:** add subject, edit plan, archive and unarchive, delete.

**Files:** `plan_detail_screen.dart` (modify), `test/features/plans/presentation/plan_detail_actions_test.dart` (create)

**Do:**

1. **Add subject:** a FAB (or the empty-state button) opens the T-09 Add/Edit sheet in subject-create mode with the parent plan **pre-filled and not changeable**. If the sheet cannot lock the parent plan, add a small parameter for that rather than duplicating the sheet. Hide the FAB for an **archived** plan.
2. **Edit plan:** an app bar action opens the same sheet in plan-edit mode (rename, color). Inline errors come from the sheet (E_NAME_EMPTY, E_NAME_TAKEN).
3. **Overflow menu:**
   - `Archive` for an active plan, `Unarchive` for an archived plan
   - `Delete plan`
   - For **General (`is_default == true`)**: do not show Archive or Delete at all. Rename stays available.
4. **Delete flow:** confirm dialog, then call the repository delete. If it fails with E_HAS_SESSIONS, show `This has study logs. Archive it instead.` with an Archive action. On success pop back to the Library. Reuse T-09's flow and strings. Do not write a second version.
5. Archiving does not pop the screen (it stays and now shows Unarchive).

**Tests:**

- Add subject: tapping the FAB opens the sheet showing this plan as the fixed parent; saving `English` makes it appear in the list
- adding `english` (lowercase) when `English` exists shows `This name already exists.`
- Edit plan: rename changes the app bar title live
- Archive then Unarchive toggles the menu item and the header label
- General: the overflow menu contains no Archive or Delete entry
- Delete an empty plan: the screen pops and the plan is gone (check the repository)
- Delete a plan that has a session (insert one session directly in the test database): the blocked message appears and the plan still exists
- Archived plan: no FAB

**Gate:** analyze, test file, full suite, commit `T-10: step 6 plan detail actions`.

---

## Step 7: Subject Detail screen (read-only display)

**File:** `lib/features/plans/presentation/subject_detail_screen.dart` (replace the placeholder)

**Do:**

1. Watch `subjectByIdProvider(subjectId)` and the parent plan via `planByIdProvider(subject.planId)`.
2. Layout: app bar with the subject name; a header with the display color dot (`subjectDisplayColor`), a `Plan › Subject` breadcrumb, an Archived label if archived, and total `0m` (placeholder, reuse a small total widget or a `PlanTotalHeader`-style header); then `RecentSessionsSection` (placeholder).
3. No actions yet.

**Tests:** `subject_detail_screen_test.dart`:

- shows the subject name, the parent plan name, and `0m`
- the color dot uses the plan color without an override and the override when set
- an archived subject shows the label

**Gate:** analyze, test file, full suite, commit `T-10: step 7 subject detail display`.

---

## Step 8: Subject Detail actions (edit, archive, delete)

**Files:** `subject_detail_screen.dart` (modify), `test/features/plans/presentation/subject_detail_actions_test.dart` (create)

**Do:**

1. **Edit:** opens the Add/Edit sheet in subject-edit mode (name, optional color override). The user must be able to **clear the override** and return to inheriting the plan color. If the T-09 sheet has no "Use plan color" option, add one (small change, with its own test in the sheet's test file).
2. **Archive / Unarchive** in the overflow menu, calling the repository.
3. **Delete subject** in the overflow menu with the same confirm and blocked flow as Step 6. Success pops back to Plan Detail.
4. Rename conflicts show `This name already exists.` inline in the sheet.

**Tests:**

- rename updates the title live; renaming to a name that exists in the same plan is rejected inline
- renaming to a name that exists only in a **different plan** succeeds (FR-SUB-3)
- set a color override: the dot changes; "Use plan color": the dot returns to the plan color
- archive and unarchive toggle the label and the menu item
- delete an empty subject: pops and the subject is gone
- delete a subject with a session: blocked message, subject still exists

**Gate:** analyze, test file, full suite, commit `T-10: step 8 subject detail actions`.

---

## Step 9: Move subject to another plan (SHOULD item)

**Files:**

- `lib/features/plans/presentation/widgets/move_subject_sheet.dart` (create)
- `subject_detail_screen.dart` (modify)
- `test/features/plans/presentation/move_subject_test.dart` (create)

**Do:**

1. Add `Move to another plan` to the Subject Detail overflow menu.
2. The sheet (radius 28 from the theme) lists **non-archived plans except the current one**, each with its color dot. If there are none, show a short message instead of an empty list.
3. Selecting a plan shows a confirm step, then calls the existing T-08 move method (it updates `plan_id` on the subject and on its sessions in one transaction, rejects name conflicts, and keeps I7).
4. On a name conflict show `This name already exists.` and change nothing. On success close the sheet. The subject now shows the new plan in its breadcrumb (the stream does this), and the old plan's Plan Detail no longer lists it.

**Tests:**

- the sheet excludes the current plan and archived plans
- successful move: breadcrumb changes to the new plan; the old plan's subject stream no longer contains it
- a subject with a session: after the move the session's `plan_id` equals the new plan (I7); assert both the subject and the session
- conflict: the target plan already has a subject with the same name (any letter case): error shown, the subject is still in the old plan, its sessions unchanged
- with a color override set, the dot color is unchanged after the move; without an override, it follows the new plan's color

**Gate:** analyze, test file, full suite, commit `T-10: step 9 move subject`.

---

## Step 10: Edge cases and robustness

**Files:** both screens (modify), `test/features/plans/presentation/detail_edge_cases_test.dart` (create)

**Do and test each:**

1. **Item disappears while the screen is open** (stream emits `null`): the screen pops back safely instead of showing an error or crashing. Test by deleting the item through the repository while the screen is displayed.
2. **Unknown or malformed id in the route:** show a small "not found" state with a back button, no exception.
3. **Archived plan opened from the Library's archived toggle:** works and offers Unarchive.
4. **Archiving a plan** leaves its subjects attached and untouched (check through the repository).
5. **Text scale 1.3 and a Bangla name** on both screens: no overflow errors (`tester.takeException()` is null).
6. **Tap targets:** menu buttons and rows are at least 48dp.
7. **Loading and error states** render without exceptions (override a provider with a loading stream and an error stream).

**Gate:** analyze, test file, full suite, commit `T-10: step 10 edge cases`.

---

## Step 11: End-to-end scenario test (logic, no emulator)

**File:** `test/features/plans/presentation/t10_scenario_test.dart` (create)

One long widget test (using the harness) that walks the ticket's manual check:

1. Start at Library. Create plan `BCS` (through the sheet or repository).
2. Open BCS → Plan Detail → add subject `English`.
3. Open English → Subject Detail → edit the name, archive, unarchive.
4. Create a second plan `IELTS` with subject `English` (same name, allowed).
5. Move BCS > English to IELTS: expect the conflict message and no change.
6. Rename IELTS's English to `Reading`, then move BCS > English to IELTS: expect success and the new breadcrumb.
7. Open General: no Archive or Delete in the menu.
8. Insert a session for a subject, then try to delete that subject and its plan: both blocked with the study logs message.

**Gate:** analyze, this test, full suite, commit `T-10: step 11 scenario test`.

---

## Step 12: Final checks and wrap-up

1. `flutter analyze` → zero issues. `flutter test` → everything green (including the domain-purity test).
2. `grep -rni "project" lib/ test/` finds nothing (the T-07b rename stays clean).
3. `grep -rn "Color(0x" lib/` finds nothing outside `core/theme/tokens.dart`.
4. Confirm `pubspec.yaml` has no new dependencies and no file from this ticket imports `fl_chart`.
5. Mark T-10 in `docs/progress.md`. In the notes, list the placeholders T-32 must replace: `PlanTotalHeader` (total and sparkline), the subject time in `SubjectListTile`, the Subject Detail total, and `RecentSessionsSection`.
6. Commit: `T-10: plan and subject detail screens`.
7. Final report to the owner: what was built, the test count, any decision taken, and the manual emulator checklist below.

---

## Manual emulator checklist (for the owner, later)

1. Library → create BCS → open it → add `English`.
2. Open English → edit, archive, unarchive, set and clear a color override.
3. Create `IELTS > English`, then try moving BCS > English there (expect the conflict message).
4. Open General (no Archive or Delete). Try deleting a subject that has a logged session once Phase 2 exists.
5. Check dark and light themes, and a Bangla subject name.

---

## Decisions this plan makes (owner can change any)

1. **Delete lives in the overflow menu of both detail screens.** The ticket does not list it, but FR-PLN-5 and FR-SUB-4 allow delete for empty items. Without it, an item created by mistake can never be removed. To drop it, remove the delete items in Steps 6 (items 3 and 4) and 8 (item 3).
2. **No FAB for archived plans.** The spec does not say whether subjects can be added to an archived plan. Archived plans are hidden from pickers anyway.
3. **"Use plan color" is added to the subject sheet if missing.** The schema allows a null override, but the ticket never says how a user clears it.
