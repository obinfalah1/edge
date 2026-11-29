# Sukun look for Edge — progress

Branch `sukun-theme` (worktree /Users/omran/claude/edge-fajr-013), based on `fajr-v0.13`: official v0.13.0 plus the Fajr alarm.

## Owner's request (2026-11-29)
1. The main screen should match Sukun's Today screen: live sky, real sun and moon on the arc, next-prayer countdown, prayer strip and the Fajr alarm card. Edge's 3 metrics (Recovery, Strain, Sleep) take the place of Sukun's "last night" line.
2. Every other screen gets Sukun's style: colours, type, glass and everything else.
3. Show mockups before building anything, and build only when the owner says so.

## Plan / status
- [x] P1: Add prayer-day cache. The same AlAdhan fetch as the Fajr alarm also stores fajr, sunrise, dhuhr, asr, maghrib, isha and the Hijri date (display only; nothing arms).
- [x] P2: Port the sky model from Sukun's SkyModel.swift: palette, keyframes, ink/accent guard and glow. Add moon phase from Ephemeris.
- [x] P3: Add assets: assets/sky/sun-disc.png and moon-00..29.png. These are baked from Sukun's MoonRenderer with the NASA albedo, all public-domain sources.
- [x] P4: Change the tokens in lib/ui2/theme.dart to Sukun night/day, with champagne as the accent. Serif numerals and titles need an OFL serif, which needs the owner's OK to download. Mockups use the Mac's New York font (Apple's, so it must never be bundled).
- [x] P5: Build the Sukun home: sky, countdown, arc, strip, Fajr card and 3 metrics.
- [x] P6: Make the shell match: glass tab bar and glass cards in grammar.
- [x] P7: Render mockups with test/_shots/real_test.dart (before set in scratchpad edge-before/) and show the owner.
- [x] P8: After the owner approves, run the ui2 token, contrast and sweep tests, and fix what they find.
- [ ] P9: Build only when the owner says so: push sukun-theme to the fork and dispatch fajr-ipa.yml.

## Notes
- The ui2 tests ban raw colours and sizes outside theme.dart. New Sukun widgets must spend tokens, or live in theme.dart.
- Apple's Liquid Glass can only be imitated in Flutter (blur plus a light rim).

## Status 2026-11-29 (mockups sent)
- Commit 60f25700 on sukun-theme, local only.
- Mockups: scratchpad home-sheet.png, all-sheet.png and before-sheet.png, rendered with SHOTS_AT=20:49 and 10:55.
- Contrast test passes. The tokens test needs gallery cases for the 7 new Sukun widgets (do this in P8).
- Waiting on the owner for two things: approval of the mockups, and OK to download an OFL serif (bundled as 'Sukun Serif').

## Status 2026-11-29 late
- The owner changed the request: Home = exactly Sukun's Today. The 3 metrics sit in Sukun's bottom line, and Edge's old Home content moved to a "Your day" screen (HomeScreen(details: true)).
- Font: Newsreader (OFL), the owner's pick, is bundled as 'Sukun Serif' and uses wght/opsz variations.
- Checks passed:
  - analyzer clean;
  - tokens, contrast and component sweep up to 3.1x;
  - screen sweep;
  - Fajr, alarm, backup audit and sky tests;
  - home_* and shell tests.
- Next: P9 build, only on the owner's word.
