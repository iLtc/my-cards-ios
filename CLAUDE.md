# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Native SwiftUI iOS app (iOS 26 deployment target) that manages a card queue against a REST API, with a local JSON cache, hourly background refresh, and configurable server settings. Full design spec: `docs/superpowers/specs/2026-04-11-ios-app-design.md`; implementation plan: `docs/superpowers/plans/2026-04-11-ios-app.md`.

## Commands

The scheme is `My Cards` (note the space — always quote it). The Swift module name is `My_Cards` (tests use `@testable import My_Cards`).

```bash
# Build
xcodebuild build -project "My Cards.xcodeproj" -scheme "My Cards" \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Run all tests
xcodebuild test -project "My Cards.xcodeproj" -scheme "My Cards" \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Run a single test class or method
xcodebuild test -project "My Cards.xcodeproj" -scheme "My Cards" \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:"My CardsTests/CardStoreTests" \
  # or -only-testing:"My CardsTests/CardStoreTests/testUpdatePersistsToDisk"
```

The project uses Xcode 16 synchronized folders (`PBXFileSystemSynchronizedRootGroup`), so new `.swift` files created under `My Cards/` or `My CardsTests/` are picked up automatically — no manual pbxproj edits needed. (The plan doc's "Add Files to Xcode" steps predate this and are obsolete.)

Tests are XCTest (`APIClientTests`, `CardStoreTests`, `CardTests`); `My_CardsTests.swift` is a leftover Swift Testing stub.

## Architecture

MVVM with three infrastructure pieces. Data flow:

```
Views → ViewModels → APIClient  → HTTP API (GET/POST/DELETE /api/cards[/{id}])
               ↘ CardStore      → cards.json in Documents (cache)
                 KeychainHelper → Basic Auth credentials
```

- **`APIClient`** (`Networking/`) — owns base URL + credentials, injects `Authorization: Basic` header when credentials exist. Built via `APIClient.fromSettings()`, which reads the base URL from `UserDefaults` key `"baseURL"` and credentials from Keychain; returns `nil` if no URL is configured (drives the first-launch redirect to Settings). Abstracted behind `URLSessionProtocol` so tests inject `MockURLSession`.
- **`CardStore`** (`Storage/`) — `@Observable`, single source of truth for the UI. Created once in `My_CardsApp` and passed down. `update(from:)` is `@MainActor` and persists to disk on a detached background task. Server data always overwrites the cache — there are no offline writes.
- **ViewModels** — `@MainActor @Observable`, one per screen. They don't own an `APIClient`; each method takes `using client: APIClient` as a parameter so the client can be rebuilt after settings change. Mutations (use/delete/add) are followed by a full `fetchCards` refresh rather than patching local state.
- **`BackgroundRefreshHandler`** (`Background/`) — `BGAppRefreshTask` with identifier `io.iltc.mycards.refresh` (registered in `My-Cards-Info.plist`). Registered at launch in `My_CardsApp`; each run schedules the next (~1 hour) before fetching. Opening the app (cold launch or foreground return) refreshes only if the last successful sync (`CardStore.lastSyncDate`, persisted in `UserDefaults` key `"lastSyncDate"`) is >2 hours old; changing the base URL in Settings forces a fetch.
- **`RefreshLogStore`** (`Storage/`) — `@Observable`, persists refresh events (timestamp, trigger, success) to `refresh_log.json` in Documents, capped at 200 entries. Fed by `CardListViewModel.fetchCards(using:trigger:)` (trigger `nil` = don't log, used for mutation follow-up fetches) and `BackgroundRefreshHandler`; shown in Settings → Refresh Log.
- **`Card`** (`Models/`) — server uses snake_case (`updated_at`) and ISO8601 dates with fractional seconds; always encode/decode via `Card.makeEncoder()` / `Card.makeDecoder()`, not a plain `JSONDecoder`.

Cards are displayed in server order: sorted by `updated_at` ascending, i.e. least-recently-used first. "Using" a card sends it to the back of the queue.
