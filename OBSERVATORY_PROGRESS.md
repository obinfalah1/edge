# Observatory UI — progress

Branch `observatory` (from `sukun-theme`), worktree /Users/omran/claude/edge-fajr-013.
Spec: the FigCraft design in ~/claude/edge-sukun-figcraft (owner approved 2026-11-30, with a true half-circle arc).
Owner rule: build locally only; no push, no IPA until the owner says so.

## Done
- Tokens: palette retuned (mint recovery, amber strain/activity, periwinkle sleep, rose heart, ember), ink surfaces, `O` glass + gradients, `FO` serif type (theme.dart).
- observatory.dart: ObsBackdrop (aurora + stars), ObsPage/ObsScaffold, Glass, GlowRing, Eyebrow, GoldButton, ObsSwitch.
- Shared: Surface = glass, serif Section/ScreenTitle, glass back button NavBar, pill BigButton, lit SubTabs, floating glass tab bar, per-tab aurora.
- Today: editorial countdown + note, vitals stones, half-circle arc with pearl dots and prayer marks, gold lit prayer rail, ember Fajr card.
- Your day: glowing rings + coloured eyebrows; community cards at the end.
- Sleep: page hero (giant total, asleep ring, window, chips), glowing stage blocks in the Observatory colours, Fajr marker on the hypnogram.
- Activity: sunset start card with watermark count and dark play button.
- Health: HRV hero card with trend, vitals as tiles (plain rows at big text).
- Recovery: ring of night beads while the baseline fills.
- Alarm: dawn hero with Fajr → buzz line, ember test button, switches on toggle rows.
- Settings: hero card (icon, version, band battery), switches on toggle rows.

## Not done / differs from the mockup
- Battery "days left" on Today: Edge only computes a battery forecast in the evening for a warning; not exposed to the UI. Shown as % only.
- Alarm weekly schedule stays as rows (per-day wake times and smart windows need them); no M–S chip strip.
- Buzzes stay a 1–7 picker row (a 3/5/7 selector would drop counts).
- The live sky keeps the real sky model colours (no painted dawn glow before Fajr).

## 2026-11-30 later — "perfect, 1:1, no weird shadows" pass
- Weird shadows were the glass drop shadows showing THROUGH the see-through panels (a dark slab under every card and the tab bar). Removed; glass keeps its rim. Light glass now has a faint ink edge.
- Today matched to FigCraft rhythm (fixed top gap, 164 pt numerals, arc height); compact on short phones (<840 pt).
- Big text (3.1x): prayer rail becomes rows, sleep ring under the number, stones side by side, alarm dawn line hidden, start card stacked.
- Codex (GPT-6.2 Sol) review 1130-014943-3428: 3 medium findings, all confirmed and fixed (Fajr marker offset, bare dash in stones, start card clipping at 3.1x).
- ios-review + impeccable critique fixes: HR broadcast switch, 2-line nav subtitle, glass date bar, frosted chart readout, gold doctor-report button, Settings group capitals, periwinkle avatar, inset start card.
- Tests: 1153/1154 ui2 + start card pass; the one failure (ui2_wellness_meds_not_due_test) passes alone 3/3 = flaky under the parallel run, not UI.
- Test edits (each reflects a UI move, none weakens a check): Home tests open HomeScreen(details: true) since Home = Sukun Today; gallery test scrolls to Version and reads DEVELOPER caps; Your day no longer carries the profile avatar.
- Still differs from FigCraft: no painted dawn glow before Fajr (live sky model), no battery days-left (Edge exposes no forecast to the UI), weekly alarm stays as rows, buzzes stay a 1-7 picker.

## 2026-11-30 — spec check pass and build
- FigCraft spec checker: ~/claude/edge-sukun-figcraft/check.sh (SHOTS_DUMP=1 geometry dumps → check.py → check/report.md + overlays).
- Final check: Today 34/34 and 29/36 type-exact, 20/21 in-card; other screens: type 14–30 per screen exact, in-card mostly within 6 pt; page-level drift remains where real copy is longer than the mockup's.
- Battery pill as FigCraft with honest days-left (AppState.batteryDaysLeft from BatteryForecaster, null when it abstains).
- Text buttons app-wide: champagne chips (theme). Help link stays plain.
- Known pre-existing failures: app_state_regressions_test "a fire while connected arms the schedule's next occurrence" fails on sukun-theme too (date-dependent); ui2_wellness_meds_not_due_test is flaky only in the full parallel run.
- Owner said "build": branch observatory pushed to fork, fajr-ipa run 46318501998.
