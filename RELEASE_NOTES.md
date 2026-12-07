# Ditto release notes

Each `## <version>` section becomes that release's notes in the update window (DMKit's `tools/release-app.sh`).

## 1.2.1

- Fixes a crash when undoing an edit after undoing a delete.
- Undo New Category keeps snippets added to it afterward from Shortcuts or another device; they become uncategorized.
- Duplicates get their own names ("Copy", "Copy 2", "Name copy 2"), so iCloud no longer merges them away.
- Shows an alert when a change can't be saved, instead of losing it.
- Editors save only the fields you changed, so they don't overwrite a newer edit from another device.
- Keeps "Projects" and "projects" as separate categories; the category editor won't create a second category whose name differs only by capitals.
- Copy in a snippet's preview copies only that snippet, not the whole selection.
- Keeps leading spaces and trailing newlines in `ditto://add` links and when copying several snippets.
- Opening the same `ditto://add` link twice adds the snippet once.
- A Copy Snippet widget whose snippet was deleted shows Choose Snippet instead of copying a different one.
- Widgets and Spotlight update after changes arrive from iCloud.
- Menu bar: Return copies the highlighted or top result even after the pointer moves off it.
- Snippet editor: Tab moves from Content to Category when Keyboard Navigation is on.
- Dragging a selection moves only the cards on screen, and a card can't be dragged across the pinned ones.
- JSON backups keep each snippet's identity, pin and copy history.
- If moving the library to its new location fails, Ditto keeps using the old one instead of opening an empty library.
- Starter snippets are added only after the first iCloud download, so they don't reappear in an existing library.

## 1.2.0

- Syncs snippets and categories through iCloud with Ditto on your other Macs and your iPhone signed in to the same Apple Account.
- Adds Settings › iCloud: a Sync with iCloud switch (on by default, applies after Relaunch Now) and the last sync time or error.
- Backs up your library once, next to it in a Backups folder, before the first upload.
- Merges exact duplicates that arrive from another device: categories with the same name, and snippets with the same title, text and category, adding their copy counts.

## 1.1.1

- Adds Ditto › Check for Updates…, below About Ditto.
- Checks for updates once a day and shows what's new with an Install button. Turn on automatic installs in the update window.
