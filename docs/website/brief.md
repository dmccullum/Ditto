# Ditto website — design brief

Kept outside `Website/` because `scripts/deploy-site.sh` uploads every file in that folder.

## Goal and audience
- Goal: a visitor learns what Ditto does in the first screen and downloads the Mac app (iPhone: build from source).
- Audience: Mac and iPhone users who paste the same text often (social media managers, freelancers, developers); comfortable enough to clone a repo or double-click a `.command` file.

## Deliverables and destination
- `Website/index.html`, `Website/style.css`, images in `Website/`. Static, no build step.
- Live at https://apps.danielm.cc/ditto/ (Cloudflare Worker + R2, `scripts/deploy-site.sh`).
- Fixed: `og:url`, `canonical`, `og:image` URLs; relative asset paths (served under `/ditto/`).

## Facts (from README.md)
- Snippets are color-coded cards; click to copy. Categories with color + icon, group by category or date, collapse.
- Menu bar search on the Mac; paste copied text into Ditto to start a snippet.
- Frequent and pinned. `ditto://` share links for a snippet or category; merge by name, skip duplicates.
- JSON import/export. App Intents (Shortcuts) + Spotlight. SwiftUI + SwiftData; zoomable cards on Mac, category rail on iPhone.
- macOS 26 / iOS 26; Xcode 26 to build. Mac: DMG download at `latest.dmg`. iPhone: source only. `Build Ditto.command` builds an ad-hoc signed Release, installs to /Applications, launches. GPL-3.0.

## What to match
- Ditto's own look: dark slate window (#161a24), category-tinted cards (16px radius, accent gradient 16%→4%, accent border 18%), the app's system colors.
- The real Mac and iPhone screenshots with the 3D slab treatment.
- Not the danielm.cc portfolio look.

## Good means (draft — awaiting Daniel's corrections)
1. The first screen at 1440x900 shows the headline, the download action and the real app.
2. Every sentence names a feature, input, format, shortcut or requirement; no taglines, no adjectives about the app.
3. Cards on the page that look like snippets behave like snippets (click copies); feature text does not wear the clickable snippet style.
4. At 390px the screenshots are readable and nothing is a long run of identical boxes.
5. The page ends on how to get it: Mac download, iPhone build route, requirements.

## Decisions
- 2026-12-04: brief lives at `docs/website/brief.md` (Website/ is deployed whole).
- 2026-12-04: screenshot first — headline, actions, then the Mac + iPhone shots; the click-to-copy demo cards get their own section after.
- 2026-12-04: features as a plain two-column list (icon, name, one line, key chips), no card boxes.
- 2026-12-04: page ends on getting it. Mac: direct download, `latest.dmg` (relative; the Worker serves apps.danielm.cc/ditto/latest.dmg, 1.1.1, 6.8 MB on this date). iPhone: build from source in Xcode. Credit moves to the footer.
- 2026-12-04 (review pass, Daniel's picks): hero shortened so the window starts at y=490 at 1440x900 (was 600); lede 41em, 2 lines.
- 2026-12-04: at <=600px the shots stack: iPhone first at 62% width, Mac window below cropped to its first two card columns at 1.98x.
- 2026-12-04: all six demo cards at every width; under 536px they are one sideways scroll-snap row (78% per card). Text: "These work just like the cards in the app".
- 2026-12-04: features heading loses the chevron and the count; no keyboard-shortcut chips on the page.
- 2026-12-04: a blocked clipboard write shows "The browser blocked the copy" instead of "Copied". README gains a Download section (was "ships as source").
- 2026-12-04: Daniel rolled back the review pass's page changes (bca687a): back to b0620f0, keeping only no chevron, no count and no shortcut chips in the features heading/list. README Download section stays.
- 2026-12-04: Daniel wants the glow back: gradient on "one click away" (#0a84ff → #4ac4c4), blue button glow (0 8px 24px blue 35%), colored card-hover glow (accent 25%), the blue + pink background glows. Filled buttons stay #0b6bd6 for contrast.
- 2026-12-04: Daniel will review "good means" himself; drafts below stand until he edits them.

## Status
- 2026-12-04: built and committed; before/after screenshots at 1440 and 390 in the app-sites notes folder (ditto-site/). Reviewer subagent skipped at Daniel's word (he reviews). Not deployed; waiting on approval.
- 2026-12-04: independent review (notes: ditto-site/review.md in the app-sites notes folder); items 1, 2, 3, 5 and the fact fixes applied and committed. Headline (item 4) unchanged. Not deployed.
