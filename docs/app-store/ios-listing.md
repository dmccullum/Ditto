# Ditto for iPhone — App Store Connect fields

Paste each field into App Store Connect. Character limits are Apple's; counts are given where a limit applies.

## App Information

| Field | Value |
|---|---|
| Name (30) | **Ditto** — if App Store Connect says the name is taken, use `Ditto: Text Snippets` (20) or `Ditto Snippets` (14) |
| Subtitle (30) | `Copy saved text with one tap` (28) |
| Bundle ID | `com.danielmccullum.ditto.ios` |
| SKU | `ditto-ios` |
| Primary language | English (U.S.) |
| Primary category | Productivity |
| Secondary category | Utilities |
| Content rights | Does not contain, show or access third-party content |
| Copyright | `2026 Daniel McCullum` |

## Pricing and Availability

- Price: **$2.99** (US; App Store Connect picks the matching tier in other countries). Needs the Paid Apps agreement, tax forms and bank account in Business first.
- Availability: all countries and regions.

## Version 1.0.0 — Store listing

### Promotional text (170)

```
Tap a snippet to copy it. Keep hashtags, links, bios and canned replies in color-coded categories, and sync them with Ditto on your Mac through iCloud.
```

### Description (4000)

```
Ditto keeps the text you paste over and over (hashtags, links, bios, email replies, prompts, templates) as snippets. Tap one and it's on your clipboard.

LIBRARY
• Tap a snippet to copy it. A checkmark confirms the copy.
• Sort snippets into categories, each with its own color and icon.
• Slide along the category rail with your thumb to switch categories, or tap the category chips.
• Pinned and Frequent collect the snippets you keep close and the ones you copy most.
• Search looks through every snippet's title and text.
• Swipe right to pin. Swipe left to edit or delete. Touch and hold to preview the whole snippet, share it or duplicate it.
• Shake to undo a delete or edit.

SYNC
• With iCloud on, snippets and categories sync with Ditto on your other iPhones and Macs signed in to the same Apple Account.
• Sync can be turned off in Settings; the library then stays on the iPhone.

WIDGETS, SIRI AND SHORTCUTS
• Home Screen widgets: a single snippet button, or a list of pinned, frequent, recent or one category's snippets in small, medium and large sizes.
• Lock Screen widgets and a Control Center control copy a snippet you choose.
• Say "Copy a Ditto snippet" or "Add a snippet to Ditto", or put either on the Action button with Shortcuts.
• Spotlight finds snippets by title.

SHARING AND BACKUP
• Share a snippet or a whole category as a ditto:// link. Opening a link adds those snippets and skips ones you already have.
• Export the library as a JSON file and import it on another device.

PRIVACY
Ditto has no account, ads, analytics or tracking. Your snippets stay on your devices and in your own iCloud.
```

### Keywords (100)

```
snippet,clipboard,copy,paste,text,hashtag,canned,reply,template,bio,link,prompt,expander,shortcut
```
(97 characters. "Ditto" and the category name are already indexed, so they're left out.)

### URLs

| Field | Value |
|---|---|
| Support URL | `https://apps.danielm.cc/ditto/` |
| Marketing URL | `https://apps.danielm.cc/ditto/` |
| Privacy Policy URL | `https://apps.danielm.cc/ditto/privacy/` (goes live with the next `scripts/deploy-site.sh`) |

## App Privacy

- Data collection: **No, we do not collect data from this app.** (iCloud data in the user's private database is not collected by the developer.)
- Privacy manifest: `Ditto iOS/PrivacyInfo.xcprivacy` (no tracking, no collected data, UserDefaults reason CA92.1).

## Age Rating

Answer **None / No** to every question (no user-generated content shared with others, no web browser, no gambling, no contests). Result: 4+.

## Export Compliance

`ITSAppUsesNonExemptEncryption` is `NO` in the Info.plist, so App Store Connect won't ask per build.

## App Review Information

- Sign-in required: **No**.
- Contact: your name, phone and email.
- Notes:

```
Ditto opens with a few sample snippets. Tap one to copy it. Long-press the round category button at the bottom right and slide up to switch categories. Settings (… menu, top right) shows the iCloud Sync switch; sync uses the reviewer device's iCloud account and needs no sign-in to Ditto. Widgets: add "Snippets" or "Copy Snippet" from the Home Screen widget gallery.
```

## Screenshots

6.9-inch iPhone (1320 × 2868 portrait), 6 images. Files: `docs/app-store/screenshots/iphone-6.9/` once captured.
