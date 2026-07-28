# Home Screen & Lock Screen Widgets — Design

**Date:** 2026-07-28
**Status:** Approved

## Overview

Add two WidgetKit widgets that surface the first card in the queue (the
least-recently-used card, i.e. the one the user should use next):

1. **Home screen widget** (small, 2×2 only): card name plus the time of the
   last successful data refresh.
2. **Lock screen widget** (inline only): today's date and the card name on one
   line, e.g. `Mon, Jul 28 | Costco Anywhere`.

Tapping either widget opens the app (WidgetKit's default tap behavior — no
custom deep linking).

## Requirements

- Both widgets show the **name of the first card** in server order. The app
  stores cards exactly as the server returns them (sorted by `updated_at`
  ascending), so "first card" is the first element of the cached array.
- The home screen widget shows the **last refresh time** as auto-updating
  relative text ("5 min ago"), counting from the last *successful* sync from
  any source: app-open refresh, pull-to-refresh, background refresh, or the
  follow-up fetch after a mutation (use/add/delete).
- The lock screen inline widget replaces the user's current date line, so it
  must render **today's date** itself and keep it correct across midnight
  without the app running.
- Widgets never fetch from the network and never touch credentials.

## Approach

**Purpose-built snapshot in an App Group container** (chosen over moving the
whole cache into the App Group, and over the widget fetching from the server
itself). The widget extension runs in a separate sandbox and cannot read the
app's Documents directory or `UserDefaults.standard`, so the app publishes a
tiny snapshot to a shared container. Existing storage (`cards.json`,
`lastSyncDate` in `UserDefaults`) stays exactly where it is.

## Architecture

```
CardStore.update(from:)            (single choke point for all successful syncs)
    ├─ cards.json persist          (existing, unchanged)
    ├─ WidgetSnapshotStore.write   (NEW: snapshot → App Group container)
    │      └─ WidgetCenter.shared.reloadAllTimelines()
    └─ lastSyncDate → UserDefaults (existing, unchanged)

My Cards Widgets (extension)
    └─ TimelineProvider reads snapshot → renders the two widget families
```

### App Group

`group.io.iltc.mycards`, added to the entitlements of both the app target and
the new widget extension target.

### Snapshot contract

`widget_snapshot.json` in the App Group container:

```json
{
  "firstCardName": "Costco Anywhere",
  "lastSyncDate": "2026-07-28T14:32:05.123Z"
}
```

- `firstCardName` is `null` when the card list is empty.
- The file is absent until the first successful sync after this feature ships.
- Encoded/decoded with the same ISO8601-with-fractional-seconds strategy as
  `Card` (via its own small encoder/decoder — the extension does not import
  the `Card` model).

### Components

- **`WidgetSnapshot`** (model): Codable struct matching the contract above.
  Compiled into both targets; it is the only shared code.
- **`WidgetSnapshotStore`** (`Storage/`): `write(firstCardName:lastSyncDate:)`
  serializes the snapshot to the container and requests a WidgetKit timeline
  reload; `read()` (used by the extension) returns the snapshot or `nil`.
  Takes an injectable directory URL so tests use a temp directory. If the App
  Group container is unavailable, it becomes a no-op.
- **`CardStore`**: gains an injected `WidgetSnapshotStore` and calls it from
  `update(from:)`. No other app code changes — mutations, pull-to-refresh,
  app-open refresh, and background refresh all already funnel through
  `update(from:)`, so every one of them refreshes the widgets.
- **`My Cards Widgets`** (new WidgetKit extension target): one widget bundle
  containing both widgets.

### Widgets

**Home screen — `.systemSmall` only.**
Layout: "MY CARDS" caption, card name prominent, `↻ 5 min ago` footer using
SwiftUI's relative date text (`Text(date, style: .relative)`), which ticks up
live without timeline re-renders. Timeline: a single entry with a `.never`
reload policy — the app pushes reloads via `reloadAllTimelines()`.

**Lock screen — `.accessoryInline` only.**
One line: `<abbreviated date> | <card name>` (e.g. `Mon, Jul 28 | Costco
Anywhere`; long names truncate). Because the date must roll over at midnight
with no app involvement, this provider pre-generates one entry per upcoming
midnight (7 days ahead) with an `.atEnd` policy; app-pushed reloads regenerate
the window whenever data changes.

**Empty states (both widgets):**
- No snapshot file (or undecodable): "Open My Cards".
- Snapshot present but `firstCardName` is null: "No cards".

## Error handling

- Widgets always render the last good snapshot; there is no error state.
  Failed refreshes never reach `CardStore.update(from:)`, so they never touch
  the snapshot.
- Snapshot write failures are silent (`try?`, same policy as the existing
  `cards.json` persist); widgets keep their previous content.
- A corrupt snapshot file renders the "Open My Cards" placeholder — never a
  crash.
- Missing App Group entitlement degrades to a no-op writer; the app is
  unaffected.

## Testing

- **`WidgetSnapshotStoreTests`** (existing XCTest target): write → read
  round-trip; empty-list snapshot (`firstCardName` null); overwrite behavior;
  corrupt file decodes to `nil`. Uses an injected temp directory.
- **`CardStoreTests`**: new case asserting `update(from:)` writes the snapshot
  (injected store pointing at a temp directory).
- Widget views are verified manually in the simulator (widget gallery + lock
  screen preview); no snapshot-image testing infrastructure.

## One-time manual Xcode steps

Signing and capabilities cannot be automated; the user performs once:

1. File → New → Target → **Widget Extension**, named `My Cards Widgets`
   (uncheck configuration-intent / Live Activity extras).
2. Signing & Capabilities → add **App Groups** with `group.io.iltc.mycards`
   to **both** the app target and the widget target.

All Swift files, shared-file target membership, and widget code are handled in
the implementation plan.

## Out of scope

- Medium/large home screen widgets, rectangular/circular lock screen families.
- Widget-initiated network refresh.
- Deep links to a specific card or action.
- Showing more than the first card.
