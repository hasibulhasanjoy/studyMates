# StudyMates

Flutter (Android) study-time tracker. Local-first, offline, personal-tracking MVP only.

## Read first
- docs/PROJECT_STATUS_REPORT.md (what is already built, how it is structured, known gaps and caveats; read this at the start of every session to get familiar with the current state)
- docs/01-functional-spec.md (data, rules, behavior, validation)
- docs/02-theme-and-ui.md (layout, navigation, copy, visual design)
- docs/03-implementation-tickets.md (the order of work)
- docs/progress.md (where we are, live status and per-ticket notes)

## Using the status report
- It is a snapshot of the code at the commit named at the top of the file. It is for orientation: architecture, existing seams (Clock, ZoneRules, gateways), conventions, placeholders and accepted deviations.
- It is not a roadmap and not a source of requirements. The specs and the ticket list define what to build.
- `docs/progress.md` is the live record. If the report and `docs/progress.md` or the code disagree, trust the code first, then `docs/progress.md`, and tell me about the mismatch.
- Reuse what the report lists (existing providers, repositories, test seams, tokens) instead of creating parallel versions. Check that a file or class exists before assuming it from the report.
- Do not rewrite the report after every ticket. Update it only when I ask.

## Rules
- Work on ONE ticket at a time, in order. Do not start the next until I confirm.
- Before coding a ticket, read its section and the spec sections it lists. Do not read the whole docs each time (the status report is the one exception: read it at the start of a session).
- Precedence: functional spec wins for data and rules, UI spec wins for layout and visuals. If they conflict or are unclear, stop and ask me. Do not guess.
- After each ticket: run `flutter analyze` and the tests, tick the ticket in docs/progress.md, commit with the ticket ID.
- Run tests with: `flutter test --fail-fast --reporter expanded` (or `.\run_tests.ps1` on Windows for external timeout protection).
- No hard-coded colors, sizes or fonts; use the tokens from T-03.
- Domain code (`domain/` folders) has no Flutter imports. No business logic in widgets.
- All timestamps are UTC epoch milliseconds. Never keep a running counter as the source of truth for the timer.
- Inject `Clock` and `ZoneRules` instead of calling `DateTime.now()` or reading the device zone in feature code.
- Do not add the INTERNET permission, network calls, accounts, analytics or runtime font downloads.
- Out of scope: social/follow layer, backend, goals, streaks, leaderboards.
