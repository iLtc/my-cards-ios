# My Cards iOS App — Design Spec

**Date:** 2026-04-11

## Overview

A native SwiftUI iOS app that mirrors the web app's card queue management functionality. Cards are displayed in queue order (least recently used first). The user can mark a card as used (sends it to the back of the queue), add new cards, and delete cards. The app connects to a configurable backend (local or production) with optional HTTP Basic Auth.

---

## Features

| Feature | Description |
|---|---|
| View card queue | List all cards sorted by `updated_at` ascending (oldest used = front) |
| Use card | Tap "Use Card" → confirmation alert → `POST /api/cards/{id}` → refresh |
| Add card | Tap "+" → sheet with name field → `POST /api/cards` → refresh |
| Delete card | Tap "Delete" → confirmation alert → `DELETE /api/cards/{id}` → refresh |
| Local cache | Cards saved as JSON to disk; shown instantly on launch |
| Background refresh | `BGAppRefreshTask` fires ~hourly; server data always wins conflicts |
| Settings | Configurable base URL (UserDefaults) + Basic Auth credentials (Keychain) |

---

## Architecture

**Pattern:** MVVM + dedicated APIClient + file-based cache

### Layers

```
Views ──→ ViewModels ──→ APIClient ──→ HTTP API
                    ──→ CardStore  ──→ cards.json (disk)
                                   ──→ KeychainHelper (credentials)
```

- **`APIClient`** — owns base URL and auth. All network calls go through here. Injects `Authorization: Basic <token>` header on every request when credentials are set. Uses `URLSession` with async/await.
- **`CardStore`** — reads/writes `cards.json` in the app's Documents directory. Exposes cards as `@Published` / `@Observable`. On conflict, server response always overwrites local cache.
- **`KeychainHelper`** — thin wrapper for reading/writing username and password to iOS Keychain.
- **ViewModels** — one per screen. Call APIClient, update CardStore, drive UI state.
- **`BackgroundRefreshHandler`** — registers and handles `BGAppRefreshTask`. Schedules next task after each run (~1 hour). Calls `APIClient.listCards()` and updates `CardStore`.

### Background refresh strategy

- Register `BGAppRefreshTask` on launch with identifier `io.iltc.mycards.refresh`.
- On each task execution: fetch cards from server → overwrite cache → schedule next task.
- iOS controls exact timing; ~1 hour is requested but not guaranteed.
- On foreground return: if >2 hours since last fetch, trigger an immediate refresh.

---

## Screens

### 0. First Launch

On app launch, if no Base URL is saved in UserDefaults, immediately present SettingsView (pushed, not modal) so the user must configure the server before anything else. The card list is not fetched until a URL is saved.

### 1. CardListView (root)

- Navigation bar title: "My Cards"
- Nav bar trailing: ⚙ (pushes SettingsView) and + (presents AddCardSheet as modal)
- Content: vertical list of `CardRowView` items, pull-to-refresh
- Empty state: "No cards yet. Tap + to add one."
- Error state: banner if fetch fails (cached data still shown)

### 2. CardRowView

- Rounded card background
- Card name (bold, large)
- "Last used: \<formatted date\>" in secondary text
- Two full-width buttons side by side:
  - **Use Card** (blue) → confirmation alert → POST → refresh list
  - **Delete** (red) → confirmation alert → DELETE → refresh list

### 3. AddCardSheet (modal sheet)

- Title: "Add Card"
- Text field: "Card Name"
- "Add Card" button (disabled when field is empty)
- On success: dismiss sheet, refresh list
- On 409 conflict: show alert "A card with this name already exists"
- On other error: show alert "Failed to add card. Please try again."

### 4. SettingsView (pushed)

- Section **Server**: Base URL text field (e.g. `https://my-cards.example.com`)
- Section **Authentication**: Username field, Password field (secure entry)
- "Save" button: writes URL to UserDefaults, username+password to Keychain; re-initializes APIClient
- Authentication fields are optional — if empty, no `Authorization` header is sent

---

## Data Model

```swift
struct Card: Codable, Identifiable {
    let id: Int
    let name: String
    let updatedAt: Date   // decoded from ISO8601 string
}
```

Cache file: `<Documents>/cards.json` — a JSON array of `Card`.

---

## API Endpoints Used

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/cards` | List all cards (sorted server-side by updated_at asc) |
| POST | `/api/cards` | Create card — body: `{"name": "..."}` |
| POST | `/api/cards/{id}` | Mark card as used |
| DELETE | `/api/cards/{id}` | Delete card |

---

## Storage

| Data | Storage |
|---|---|
| Base URL | `UserDefaults` |
| Username | iOS Keychain |
| Password | iOS Keychain |
| Card cache | `cards.json` in Documents directory |

---

## File Structure

Xcode source root: `My Cards/` (alongside existing `My_CardsApp.swift` and `ContentView.swift`).

```
My Cards/
  My_CardsApp.swift              # App entry point, BGTask registration (existing)
  ContentView.swift              # Replace with CardListView (existing)
  Models/
    Card.swift                   # Codable struct
  Networking/
    APIClient.swift              # URLSession wrapper, auth headers, all endpoints
  Storage/
    CardStore.swift              # JSON file cache, @Observable
    KeychainHelper.swift         # Keychain read/write wrapper
  ViewModels/
    CardListViewModel.swift
    SettingsViewModel.swift
  Views/
    CardListView.swift
    CardRowView.swift
    AddCardSheet.swift
    SettingsView.swift
  Background/
    BackgroundRefreshHandler.swift
```

---

## Out of Scope

- Offline write (adding/using cards without network) — server is source of truth
- Push notifications
- Card ordering beyond the server's `updated_at` sort
- iPad-specific layout
