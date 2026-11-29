# StudyMates: UI/UX Specification

Personal Study Tracking MVP · Flutter · Android · UI/UX section of the master specification

Revision 1.4 (28 Nov 2026): aligned with `01-functional-spec.md`. See the revision log at the end. For layout, navigation, copy and visuals this document wins; for data and rules the functional spec wins.

## 1. Scope and Principles

**In scope:** the personal study tracking feature only: timer, sessions, Plans and Subjects, log, dashboard, settings. **Out of scope (later):** the social layer (following friends), goals, streaks, leaderboards.

| Principle | Meaning for the UI |
| --- | --- |
| Calm focus | Generous spacing, soft surfaces, no harsh reds, no flashy gradients. |
| Supportive, not competitive | No ranking, no “behind” language. Warm copy such as “3h 20m today. Nice work.” |
| Timer is the hero | One very large, readable number is the most important element in the app. |
| Dark-first, light supported | Many sessions happen at night, so dark mode must look as polished as light. |
| Material 3 base | Use Flutter Material 3 (`useMaterial3: true`) with a custom `ColorScheme`. |

## 2. Theme Configuration

### 2.1 Color palette

Primary is a soft indigo (calm, focused). Accent is a warm amber used sparingly for highlights such as today’s total.

| Role | Light | Dark |
| --- | --- | --- |
| Primary | `#5B5BD6` | `#9A9AF5` |
| On Primary | `#FFFFFF` | `#1B1B4B` |
| Primary Container | `#E4E4FF` | `#3A3A9E` |
| Accent / Tertiary (amber) | `#F2A93B` | `#FFC766` |
| Background | `#F7F7FB` | `#0F1020` |
| Surface (cards) | `#FFFFFF` | `#181A2E` |
| Surface Variant (chips, inputs) | `#ECECF5` | `#232640` |
| Outline / Divider | `#D6D6E4` | `#34375A` |
| Text Primary | `#1A1B2E` | `#ECECF8` |
| Text Secondary | `#6B6C85` | `#A3A5C4` |
| Success | `#2FA37A` | `#5FD3A8` |
| Warning (running or missing-end session) | `#E08A1E` | `#FFB04D` |
| Error / Delete | `#D64550` | `#FF8A92` |

Chips (light theme): the chip fill is surface white, so a visible border carries the shape. Selected chips use the primary fill; value-bearing filters and Recent chips use a quieter tonal treatment.

| Chip state | Background | Border (1 px) | Label and icon |
| --- | --- | --- | --- |
| Unselected | `#FFFFFF` | `#8A8BA8` | `#1A1B2E` |
| Selected | `#5B5BD6` | `#5B5BD6` | `#FFFFFF` |
| Disabled | `#F7F7FB` | `#D6D6E4` | `#9A9BB0` |
| Active with value (Plan, Subject, Date) | `#E4E4FF` | `#5B5BD6` | `#3A3A9E` |
| Recent | `#E4E4FF` | `#3A3A9E` at 25% | `#3A3A9E` |

### 2.2 Subject color palette

Ten fixed colors for chart segments, dots and chips, chosen to stay distinguishable in both themes and for color-blind users:

Indigo `#5B5BD6` · Teal `#2BB5A0` · Coral `#F2705E` · Amber `#F2A93B` · Sky `#4DA3F0` · Rose `#E5619A` · Lime `#8BC34A` · Violet `#9B6BE0` · Slate `#6B7A99` · Orange `#F28A3B`

Rule: a Plan owns a color. A Subject inherits its Plan’s color by default (a lighter or darker shade) and may override it.

### 2.3 Typography

| Use | Font | Notes |
| --- | --- | --- |
| Display, headings, big numbers | Plus Jakarta Sans (600–700) | Friendly, rounded, modern. |
| Body, labels, lists | Inter (400–500) | Highly readable at small sizes. |
| Timer digits | Inter with tabular figures | Enable tabular figures so digits do not jitter as seconds tick. |
| Bengali fallback | Noto Sans Bengali | Subject names and notes may be in Bangla. |

| Style | Size / Weight | Where |
| --- | --- | --- |
| Timer | 64sp / 600 | Focus screen |
| Display | 40sp / 700 | Today’s total |
| Headline | 24sp / 600 | Screen titles |
| Title | 18sp / 600 | Card titles, day headers |
| Body | 15sp / 400 | Lists, notes |
| Label | 13sp / 500 | Chips, captions, chart axes |

### 2.4 Shape, spacing, elevation

| Token | Value |
| --- | --- |
| Card radius | 20 |
| Button and chip radius | 14 (chips fully rounded) |
| Bottom sheet radius | 28 (top corners only) |
| Spacing scale | 4 · 8 · 12 · 16 · 24 · 32 |
| Screen horizontal padding | 20 |
| Elevation | Mostly flat; use tonal difference between background and surface. Soft shadow only on the primary button and the mini timer bar. |
| Minimum touch target | 48 × 48 |

### 2.5 Icons, motion, feedback

| Area | Decision |
| --- | --- |
| Icons | Material Symbols Rounded (outline). Filled variant only for the selected nav tab. |
| Primary button | Large pill, at least 64 high, for Start / Pause / Resume / Stop. |
| Motion | 200–300 ms ease-out transitions; soft pulsing ring while the timer runs; count-up animation on dashboard totals. No bouncy motion. |
| Haptics | Light on Start, Pause, Resume; medium on Stop. |
| Empty states | Simple illustration, one friendly line, one action button. |
| Charts | Rounded bar tops, soft grid lines, tooltip on tap, segment colors from the subject palette. |
| Chips | Outlined when unselected, filled when selected, tonal for active-with-value and Recent. Border contrast at least 3:1 in light theme. |

### 2.6 Theme modes

System / Light / Dark, default System. An optional AMOLED-black variant of dark mode is a later enhancement, not MVP.

## 3. Navigation Structure

Three bottom tabs: **Today**, **Log**, **Stats**. The fourth slot is reserved for **Friends** when the social layer is built, so the nav will not need redesigning.

```
App launch
 ├─ First run?  → Onboarding (3 steps) ──┐
 └─ Returning ───────────────────────────┤
                                         ▼
                              ┌─── Bottom Nav ───┐
                              │ Today │ Log │ Stats │  (Friends later)
                              └──────────────────┘

Today ──► Subject Picker (sheet) ──► Add Plan/Subject (sheet)
  │
  ├──► Focus Screen (full-screen) ──► Stop Summary (sheet) ──► Today
  └──► [Settings icon] ──► Settings ──► Library ──► Plan Detail ──► Subject Detail

Log   ──► Session Detail / Edit  ◄── “Add session” (FAB)
Stats ──► Day Detail ──► Session Detail / Edit
```

**Global element:** a mini timer bar sits above the bottom nav on Log and Stats whenever a session is running or paused. Tapping it opens the Focus Screen.

**Settings:** a settings (gear) icon sits in the app bar of Today, Log and Stats.

## 4. Screen Inventory

| # | Screen | Type | Purpose |
| --- | --- | --- | --- |
| 1 | Onboarding | Full-screen flow | First Plan and Subject, “day starts at” |
| 2 | Today | Tab | Start studying, see today’s progress |
| 3 | Subject Picker | Bottom sheet | Choose what is being studied |
| 4 | Focus Screen | Full-screen | Running timer with Pause, Resume, Stop |
| 5 | Stop Summary | Bottom sheet | Confirm, add note, save |
| 6 | Log | Tab | Sessions grouped by day |
| 7 | Session Detail / Edit | Full-screen | View and edit a session and its segments |
| 8 | Stats | Tab | Dashboard with Day, Week, Month views |
| 9 | Day Detail | Full-screen | One day’s sessions and breakdown |
| 10 | Library | Pushed from Settings | Manage Plans and Subjects |
| 11 | Plan / Subject Detail | Pushed | Totals and recent sessions |
| 12 | Add / Edit Plan or Subject | Bottom sheet | Name, color, parent Plan |
| 13 | Settings | Pushed | Day start, theme, data, about |

## 5. Screen Specifications

### 5.1 Onboarding

1. **Welcome:** logo, one-line promise, “Get started”.
2. **What are you studying?** Create a Plan (e.g. Final exam) and its first Subject (e.g. Math). Skip is allowed.
3. **When does your day start?** Time picker, default 12:00 AM, with a hint that late-night study can count toward the previous day.

### 5.2 Today (home tab)

```
┌──────────────────────────────┐
│ Good evening                (⚙)│  greeting + settings icon → Settings
│ Wed, 11 Nov                  │
│  ┌────────────────────────┐  │
│  │ Today                  │  │
│  │ 3h 20m                 │  │  Display font, amber accent
│  │ ▓▓▓▓▓▓▓░░░ stacked bar │  │  thin bar split by subject color
│  └────────────────────────┘  │
│  ┌────────────────────────┐  │
│  │ ● BCS › English     ▾  │  │  tap → Subject Picker
│  │      ( ▶  Start )      │  │  big primary pill button
│  └────────────────────────┘  │
│  Today’s sessions            │
│  ● English  8:00–9:10  1h10m │
│  ● Math    10:00–11:30 1h30m │
├──────────────────────────────┤
│  Today    Log    Stats       │
└──────────────────────────────┘
```

- The subject chip remembers the last-used Plan › Subject.
- Start pushes the Focus Screen.
- If a session is already running or paused, the Start card becomes “Session running · 00:42:10 · Open”.
- Today’s total counts completed sessions that **started** in the current study day, including ones that ended after the day boundary. A running or paused session is not included until it is completed (the Focus Screen shows its live time).
- Empty state: “No sessions yet today. Ready when you are.”

### 5.3 Subject Picker (bottom sheet)

- Search field at the top.
- “Recent” row of 3–4 chips.
- Subjects grouped under collapsible Plan headers (plan color and total time).
- “+ New subject” at the bottom, opening the Add sheet.

### 5.4 Focus Screen (full-screen)

```
┌──────────────────────────────┐
│ ✕ (minimize)  BCS › English  │
│         ◯ pulsing ring       │
│        01 : 24 : 05          │  64sp tabular, active time only
│   Started 8:00 AM · Paused 25m│
│   [ ⏸ Pause ]   [ ⏹ Stop ]   │
│   + Add a note (optional)    │
└──────────────────────────────┘
```

| State | Visual | Primary button |
| --- | --- | --- |
| Running | Ring pulses | Pause |
| Paused | Ring static and dimmed, label “Paused” | Resume |

- Minimize (✕ or back) returns to the app; the mini timer bar then appears.
- Screen stays awake while open (setting, default on).
- The paused total in the secondary line is derived for display and is not stored.

### 5.5 Stop Summary (bottom sheet)

- **Studied:** active duration (large), plus a smaller “Started 8:00 · Ended 10:15 · Paused 35m”.
- Subject, tap to change. Note field.
- Actions: **Save** (primary), **Keep going** (text), **Discard** (destructive, with confirmation).
- The end time is the moment Stop was pressed, not the moment Save is tapped. Keep going dismisses the sheet and the timer continues as if nothing happened.
- If the active time is below the minimum session length (default 60 s), show a short-session notice with Save and Discard.

### 5.6 Log

- Top: filter chips (All / Plan / Subject) and a date-range chip.
- List grouped by study day. Day header shows the date and day total.
- Row: color dot, `Plan › Subject`, `first start – last end · active duration` (e.g. `8:00 – 10:15 · 1h 40m`).
- A session with an open last segment shows a warning badge: “Still running or missing end”.
- FAB (+) opens “Add session” (manual).
- Tap a row to open Session Detail.

### 5.7 Session Detail / Edit

| Section | Content |
| --- | --- |
| Header | Subject (tap for picker), study date (derived), total duration (read-only, auto-summed) |
| Segments list | One row per active segment: `8:00 → 8:40 (40m)`. Tap to edit start and end. |
| Add segment | “+ Add segment” for time that was not tracked. |
| Delete segment | Swipe or icon per row. |
| Note | Multiline text. |

- Default view may collapse to “3 segments · 8:00 – 10:15” with an expand arrow.
- A manual session is simply a session with one segment; it reuses this screen with empty fields.
- Saving **overwrites** previous values; there is no edit history.
- Delete lives in the overflow menu, with confirmation.
- If editing the first segment’s start moves the session across the “day starts at” boundary, show an inline note such as “Moves to Tue 10 Nov”.
- Missing-end banner at the top when the last segment is open: “This session has no end time. Set it to update your log.”

### 5.8 Stats (dashboard)

Segmented control: **Day / Week / Month**, with previous and next arrows beside the date label.

| View | Content |
| --- | --- |
| Day | Total time; horizontal timeline with one colored block per segment and real gaps for pauses (a session running past the day end extends beyond the right edge with a subtle “continues past day end” marker); breakdown list Plan → Subject with time and percentage bars. |
| Week | Summary cards (Total, Daily average, Best day); stacked bar chart with one bar per day split by plan color (tap a bar → Day Detail); breakdown list below. |
| Month | Calendar heatmap (darker indigo = more hours); month total; breakdown list. Tap a date → Day Detail. |

### 5.9 Day Detail

Date header and day total, stacked bar by subject, chronological session list (tap to edit).

### 5.10 Library, Plan and Subject Detail

- **Library:** Plan cards (color, name, total time, subject count) with a FAB to add a Plan.
- **Plan Detail:** total, list of Subjects with times, small 7-day sparkline.
- **Subject Detail:** total, recent sessions, Edit and Archive actions.
- **Add / Edit sheet:** name, color picker (the 10 swatches), parent Plan (for Subjects), Archive. Archive hides the item from pickers but preserves history. Deleting an item that has history is blocked; Archive is offered instead.

### 5.11 Settings

| Setting | Default |
| --- | --- |
| Day starts at | 12:00 AM (hint: “Sessions count toward the day they start.”; changing it warns “This will regroup your existing history.”) |
| Theme | System |
| Keep screen on during focus | On |
| Show timer notification | On. Subtitle: "Pause and stop from the notification bar." Disabled, with the hint "Allow notifications for StudyMates in system settings to use this.", when Android notification permission is denied. |
| Manage Plans and Subjects | Opens Library |
| Export all logs (CSV) | n/a |
| About / version | n/a |
| Restore default settings | n/a. Last item, below About in its own “Defaults” section; the row is a normal, non-destructive row with no red color and no Undo. Subtitle: “Reset preferences. Your study data is not affected.” When every resettable value is already default, tapping shows the snackbar “Settings are already at their defaults” and no dialog. Otherwise the dialog is titled “Restore default settings?” with the intro “This will reset these settings to their original values:”, the list “Day starts at 12:00 AM”, “Theme: System”, “Keep screen on: On”, “Show timer notification: On”, “Unfinished session limit: 8 hours”, “Auto-stop: Off”, “Minimum session length: 60 seconds”, the footer “Your plans, subjects and study logs will not change.”, and — only when the current day start is not 12:00 AM — the extra line “Your history will be regrouped to match the 12:00 AM day start.” Buttons: Cancel (text) and Restore (filled). Success snackbar “Settings restored to defaults”; failure snackbar “Couldn't restore settings. Try again.” |

## 6. Time and Data Rules That Drive the UI

### 6.1 Session model: active segments

A session is a list of **active segments**. Duration is the sum of segment lengths: `[start, pause] + [resume, pause] + [resume, end]`. Paused time is never counted and not stored.

| Time | Action | Segments | Duration shown |
| --- | --- | --- | --- |
| 8:00 | Start | `[8:00 → open]` | ticking |
| 8:40 | Pause | `[8:00 → 8:40]` | 40m (frozen) |
| 9:00 | Resume | `[8:00 → 8:40]`, `[9:00 → open]` | 40m + ticking |
| 9:30 | Pause | `[8:00 → 8:40]`, `[9:00 → 9:30]` | 70m (frozen) |
| 9:45 | Resume | `…`, `[9:45 → open]` | 70m + ticking |
| 10:15 | Stop | `…`, `[9:45 → 10:15]` | **100m** |

Running timer = sum of closed segments + (now − start of the open segment). Only timestamps are stored, so the timer survives app kills and restarts.

### 6.2 Day attribution

A session belongs to the study day in which its **first segment started**, using the “day starts at” setting. Sessions are never split across days. Grouping is computed on the fly from timestamps.

| Example (day starts 4:00 AM) | Session starts | Counts toward |
| --- | --- | --- |
| 11:00 PM → 1:30 AM | 11:00 PM Tue | Tuesday (full 2h 30m) |
| 3:00 AM → 5:00 AM | 3:00 AM Wed | Tuesday (started before cutoff) |
| 4:30 AM → 6:00 AM | 4:30 AM Wed | Wednesday |

### 6.3 Validation rules for editing

- A segment’s end must be after its start.
- Segments must not overlap and must stay in chronological order.
- At most one segment may be open, and only the last one.
- A session needs at least one segment; otherwise the only option is Delete.

## 7. Edge Cases

| Situation | UI behavior |
| --- | --- |
| App killed or phone restarted while running | On relaunch the active session is restored silently (Today shows the running card, the notification is restored). Only when it is older than the unfinished threshold (default 8 h) show the banner “Session running since 8:00 AM” with Continue, or Stop and set the end time. |
| Forgot to stop while running | Last segment is open. Log row shows a warning badge; Session Detail asks to set the end time for that segment. |
| Forgot to stop while paused | Last segment is already closed at the pause time, so duration is correct. Offer a one-tap “Finish session” that keeps the pause time as the end. |
| Running-session notification | Persistent Android notification showing elapsed active time with Pause and Stop actions. Tapping it opens the Focus Screen. It can be turned off in Settings (Show timer notification). |
| Deleting a Plan or Subject with history | Blocked; offer Archive. |
| Changing “Day starts at” later | Past daily totals regroup; show a warning on the setting. |

## 8. Implementation Notes for the Builder

- Map the palette in section 2.1 to Flutter `ColorScheme.light` and `ColorScheme.dark`; define text styles from section 2.3; apply the radius and spacing tokens through `ThemeData` (card, chip, bottom sheet, button themes) rather than per widget.
- Use a single design-token file (colors, spacing, radii, text styles) so every screen reads from one source.
- Timer digits must use tabular figures.
- Persist only timestamps and segments; derive all totals, day grouping and paused time at read time.
- Choose any suitable charting approach for the stacked bars, timeline and heatmap, as long as it follows the chart styling in section 2.5.
- Reserve the fourth bottom-nav slot for Friends; do not build it in the MVP.
- Bundle the fonts as asset files (Plus Jakarta Sans, Inter, Noto Sans Bengali). Do not download fonts at runtime: the app declares no INTERNET permission.
- Use fl_chart for the Week bar chart. The Month heatmap and the Day timeline are small custom widgets.

## 9. Explicit Non-Goals for the MVP

No social features, no daily or weekly goals, no streaks, no edit history for sessions, no AMOLED theme, no per-segment day splitting.

## 10. Revision log

**1.1 (11 Nov 2026)**

- Today shows no user name (the app has no accounts). The top-right icon is a settings gear on all three tabs.
- Today’s total counts completed sessions only, matching the functional spec.
- Relaunch restores a running session silently. The banner appears only past the unfinished threshold.
- Export is CSV only.
- Stop Summary: end time is the moment Stop was pressed; short-session notice added.
- Notification tap opens the Focus Screen.
- Fonts bundled; chart approach fixed.

**1.2 (12 Nov 2026)**

- Renamed the parent level from Project to Plan in all copy, screen names and notes. No layout or behavior changed.

**1.3 (23 Nov 2026)**

- Added the Show timer notification switch to Settings (5.11) and a note in the notification edge case (section 7).

**1.4 (28 Nov 2026)**

- Added the Restore default settings row to Settings (5.11), with the confirmation dialog copy, the already-default snackbar and the no-Undo, non-destructive treatment.
- Light theme chip colors adjusted for visibility. Dark theme unchanged.
