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
