# Ditto for iPhone — App Store screenshots

## Goal and audience
People browsing the App Store for a snippet or clipboard app see what Ditto does from the screenshots alone, before reading the description.

## Deliverables and destination
- 6 PNGs at 1320 × 2868 (6.9-inch iPhone slot, portrait), uploaded in App Store Connect › Ditto › iOS App 1.0 › Previews and Screenshots.
- Files: `docs/app-store/screenshots/iphone-6.9/01-…png` to `06-…png`, plus the script that builds them.
- Same 6 at 1206 × 2622 in `screenshots/iphone-6.3/` for the "Dynamic Island (medium display)" slot, which takes only 1206 × 2622 or 1179 × 2556.
- Product page header, 3840 × 1646: `docs/app-store/banners/header-3840x1646.png`.
- Search results image, 3840 × 2560: `docs/app-store/banners/search-3840x2560.png`. Both built by `scripts/app-store-banners.py`.

## Facts
- Each image: a simulator screenshot (iPhone 18 Pro, 1206 × 2622, iOS 27, demo library) inside Apple's iPhone 18 Pro bezel from Apple Design Resources (`Bezel-iPhone-18.dmg`), a one-line caption, and an Undertone background.
- Background: Undertone Organic gradient with grain, rendered with `~/.claude/skills/undertone-backgrounds/scripts/render.js` from a recipe made by `DMKit/tools/dmg/palette.py 2F6FE0` (Ditto's accent, as in its DMG).
- Captions name one concrete behavior; no taglines or adjectives (Daniel's writing rules).
- Apple's bezel guidelines apply to marketing use of product bezels.
- iPhone only for 1.0 (decided 2026-12-04).

## Header and search results images (added 2026-12-04)
- Content (Daniel): the iPhone in its bezel in front of a Mac window, both on the same demo library, so the sync is visible. Text: "Your snippets on iPhone and Mac". Same background recipe as the screenshots.
- Apple: no prices, URLs, awards or Apple badges; no alpha; 4+ content; key art inside the art safe area. Safe areas used (from App Store Connect's creative asset specifications, read through a summary, not verified against Apple's templates): header 1646 × 661 at (1097, 493); search results 2168 × 1030 at (836, 765).
- Good means (draft, for Daniel to confirm):
  a. Ditto's purpose is obvious at search-result size.
  b. Same background as the screenshots, so the set reads as one.
  c. One short phrase that adds to the picture.
  d. Nothing important outside the safe area in any crop.

## Match
- Ditto's DMG background (same recipe from `palette.py 2F6FE0`).
- The family's other DMG art: one accent hue, Organic gradient, grain.

## Good means (draft, 2026-12-04 — for Daniel to correct)
1. Each caption is readable at App Store search-result size and names one thing Ditto does.
2. The phone screen shows real-looking snippets, sharp: captured at the simulator's native pixels and only scaled down, never up.
3. All 6 images read as one set: same background recipe, same phone size and position, same caption style.
4. The blue background is recognizably the same as Ditto's DMG.
5. Nothing on the screen is cut off by the bezel's rounded corners or Dynamic Island.

## Decisions
- 2026-12-04: Screenshots go in an iPhone 18 Pro frame with a caption on an Undertone background (Daniel, via App distribution session).
- 2026-12-04: iPhone only; paid; categories Productivity + Utilities.
- 2026-12-04: Header (3840 × 1646) and search results (3840 × 2560) images added; I build them (Daniel, via the App Store Connect session). Mac demo library's Links now match the iPhone's (fernwood.studio).
- 2026-12-04: Separate apps, no universal purchase: iPhone keeps com.danielmccullum.ditto.ios; a Mac App Store version, if any, gets its own record later (Daniel).

- 2026-12-04: Price $2.99 (US). Download Bezel-iPhone-18.dmg approved.
- 2026-12-04: 6 screens: 1 Library "Tap a snippet to copy it" · 2 Rail open "Slide the rail to switch categories" · 3 Search "Search every snippet's title and text" · 4 Edit snippet "Give each category a color and icon" · 5 Settings iCloud "Syncs with Ditto on your Mac" · 6 Home Screen widgets "Copy from Home Screen widgets".

- 2026-12-04: Simulator iPhone 18 Pro (1206 × 2622), same screen as the iPhone 18 Pro bezel; phone + caption scaled into 1320 × 2868.
- 2026-12-04: Bezel PNGs stay outside the repo at ~/Documents/Design Resources/Apple Bezels/ (Apple's license forbids redistributing them standalone).
- 2026-12-04: Rail shot shows a held drag (magnified tile overhanging the rail) (Daniel).
- 2026-12-04: The touch circle became a photoreal finger (`finger.png`, generated with ElevenLabs gpt-image-2.5-sunburst, background cut out), laid over the bezel. Daniel placed it: nail at canvas (1088, 1999), size 1.25, angle −7°, no fade.
- 2026-12-04: Screen 6 shows Ditto's icon in the Dock (Daniel).
- 2026-12-04: The library's top bar shows the selected category as a bold title left of the … menu, replacing the Ditto wordmark; long names shrink to 70% before truncating (Daniel chose option 2). Screens 1, 2 and 4 retaken with it; screen 4 scrolled so the category icon and the first Icon row show in full.

## Status
- 2026-12-04: TestFlight build 1.0.0 (2) uploaded; processing in App Store Connect.
- 2026-12-04: Header and search results images ON HOLD (Daniel). Drafts built, not reviewed, not uploaded. 1206 × 2622 screenshot set added.
- 2026-12-04: Daniel approved the set as is ("looks good to go"). Reviewer notes on 01 (row blurred under the search pill), 03 (no title match), 05 (no Mac on screen) and 04 (parent sheet edge) were left unfixed.
- 2026-12-04: Finger on 02 and Ditto in the Dock on 06 done; second reviewer pass next.
- 2026-12-04: 6 images built with scripts/app-store-screenshots.py; reviewer pass done, fixes applied (touch circle on the tile, search term with visible matches, copy checkmark). Good-means lines still draft.
