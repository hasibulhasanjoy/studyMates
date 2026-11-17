# StudyMates

Flutter (Android) study-time tracker. Local-first, offline, personal-tracking MVP only.

## Read first
- docs/01-functional-spec.md (data, rules, behavior, validation)
- docs/02-theme-and-ui.md (layout, navigation, copy, visual design)
- docs/03-implementation-tickets.md (the order of work)
- docs/progress.md (where we are)

## Rules
- Work on ONE ticket at a time, in order. Do not start the next until I confirm.
- Before coding a ticket, read its section and the spec sections it lists. Do not read the whole docs each time.
- Precedence: functional spec wins for data and rules, UI spec wins for layout and visuals. If they conflict or are unclear, stop and ask me. Do not guess.
- After each ticket: run `flutter analyze` and the tests, tick the ticket in docs/progress.md, commit with the ticket ID.
- Run tests with: `flutter test --fail-fast --reporter expanded` (or `.\run_tests.ps1` on Windows for external timeout protection).
- No hard-coded colors, sizes or fonts; use the tokens from T-03.
- Domain code (`domain/` folders) has no Flutter imports. No business logic in widgets.
- All timestamps are UTC epoch milliseconds. Never keep a running counter as the source of truth for the timer.
- Do not add the INTERNET permission, network calls, accounts, analytics or runtime font downloads.
- Out of scope: social/follow layer, backend, goals, streaks, leaderboards.
