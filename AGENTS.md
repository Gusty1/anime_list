# AGENTS.md — Anime List Flutter App

> Operational guide for AI agents. Describes the project architecture, conventions, forbidden operations, and correct workflows for common tasks.
> Written 2026-04-28, last updated 2026-12-25, based on version 1.3.5+20.

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Tech Stack & Key Dependencies](#2-tech-stack--key-dependencies)
3. [Directory Structure](#3-directory-structure)
4. [Architecture Conventions](#4-architecture-conventions)
5. [Critical Design Decisions (Do Not Change)](#5-critical-design-decisions-do-not-change)
6. [Common Task Workflows](#6-common-task-workflows)
7. [Known Technical Debt & Open Issues](#7-known-technical-debt--open-issues)
8. [Test Coverage Status](#8-test-coverage-status)

---

## 1. Project Overview

**Purpose:** Taiwan seasonal anime browser app. Data sourced from ACG Taiwan Anime List.
**Platforms:** Android.
**Language:** Dart 3.14 / Flutter 3.50, Material 3 design system (`material_ui`), portrait-only orientation enforced.
**Architecture:** MVVM + Riverpod 3 (`flutter_riverpod ^3.2.1`).

---

## 2. Tech Stack & Key Dependencies

| Package | Purpose |
|---------|---------|
| `flutter_riverpod ^3.2.1` | State management (AsyncNotifier / Provider) |
| `material_ui ^1.14.0` | Material widgets; replaces the deprecated `package:flutter/material.dart` (see 4.5) |
| `go_router ^18.2.1` | Declarative routing |
| `flex_color_scheme ^9.0.0` | Material 3 theming (aquaBlue scheme) |
| `dio ^5.9.1` | HTTP client |
| `sqflite ^2.4.2` | Local SQLite favorites database (v3 schema) |
| `youtube_player_flutter ^11.0.0` | PV playback (inline player, see 5.2) |
| `cached_network_image ^4.1.2` | Cover image caching |
| `feedback ^3.2.0` | Screenshot feedback (ZhTwFeedbackLocalizations) |
| `connectivity_plus ^7.0.0` | Network status (returns `List<ConnectivityResult>`) |
| `share_plus ^13.0.0` | Share anime info (ShareParams API) |
| `easy_image_viewer ^1.5.1` | Fullscreen cover image viewer |
| `url_launcher ^6.3.2` | Open official site / MAL links |
| `permission_handler ^13.1.1` | Android storage permissions (needs compileSdk 37) |
| `flutter_email_sender ^11.2.1` | Send feedback email (keeps its own copy of attachments) |
| `fluttertoast ^10.0.3` | Toast messages |
| `image_gallery_saver_plus ^5.0.0` | Save cover image to gallery |
| `in_app_update_flutter ^4.1.3` | Google Play in-app updates (Android only) |
| `sqflite_common_ffi ^2.4.8` (dev) | Real SQLite in unit tests |

---

## 3. Directory Structure

```
lib/
├── constants.dart          Global constants (API URL, route names, string constants)
├── main.dart               App entry point, ProviderScope, navigatorKey, lightTheme / darkTheme / feedbackDarkTheme
├── generated/assets.dart   Auto-generated asset paths (do not edit manually)
├── l10n/                   Feedback localization (ZhTwFeedbackLocalizations)
├── models/
│   ├── anime_item.dart     Anime data model (fromJson / toJson / copyWith / == / hashCode)
│   └── hitokoto.dart       Hitokoto quote data model
├── providers/              Riverpod state management layer
│   ├── anime_database_provider.dart   SQLite service provider (keepAlive: true)
│   ├── anime_list_provider.dart       Anime list per "year.month" (family, autoDispose)
│   ├── api_provider.dart              DioClient / ApiService providers
│   ├── app_update_provider.dart       AppUpdateService provider (shared by startup and settings)
│   ├── connectivity_provider.dart     Network status Stream provider
│   ├── favorite_provider.dart         All favorite rules (toggle / clear / search) + favoriteKeysProvider
│   ├── hitokoto_provider.dart         Hitokoto quote API
│   ├── router_provider.dart           GoRouter instance
│   ├── theme_provider.dart            ThemeMode chosen in settings; no saved `dark_mode` means follow the system
│   └── year_month_provider.dart       Selected "year.month" per year (family); defaults to the current season
├── services/
│   ├── anime_database_service.dart    SQLite CRUD (v3 schema) and migrations
│   ├── api_service.dart               Remote API fetch (Hitokoto / AnimeItem)
│   ├── app_update_service.dart        Google Play in-app update flow (flexible mode)
│   ├── dio_client.dart                Dio instance setup (timeout = 10s)
│   └── preferences_service.dart       SharedPreferences wrapper
├── screens/
│   ├── anime/
│   │   ├── anime_detail_screen.dart   Anime detail (full-page, with YT PV + cover + Chips)
│   │   ├── anime_list_screen.dart     Seasonal anime list (tabbed by weekday)
│   │   └── anime_main_screen.dart     Home screen (year selector + quote)
│   ├── favorite/
│   │   └── favorite_main_screen.dart  Favorites list (search + SQLite)
│   ├── setting/
│   │   └── setting_main_screen.dart   Settings (theme mode, clear favorites, app version)
│   ├── error_screen.dart              GoRouter errorBuilder page
│   └── no_network_screen.dart         No-network fallback page
├── utils/
│   ├── date_helper.dart               Date parsing/sorting/filtering utilities (core business logic)
│   ├── image_save_utils.dart          Cover image save/share utilities (handleImageLongPress)
│   └── logger.dart                    Global appLogger (Logger package)
└── widgets/
    ├── anime/
    │   ├── anime_bottom_bar.dart      Bottom seasonal month navigation (NavigationBar, 01/04/07/10 only)
    │   ├── anime_card.dart            Anime card (tap to open detail)
    │   ├── anime_list.dart            ListView wrapper
    │   ├── anime_sentence.dart        Hitokoto quote widget (Timer-based rotation)
    │   └── year_list_card.dart        Year selection card
    ├── favorite/
    │   └── toggle_favorite.dart       Heart button action + toast (card and detail page)
    ├── app_loading_indicator.dart     Loading animation (flutter_spinkit)
    ├── connectivity_watcher.dart      Network disconnect listener (navigates via routerProvider)
    ├── install_update_dialog.dart     "Update downloaded" prompt (global navigatorKey)
    ├── load_error_view.dart           Load failure message with a retry button
    ├── my_drawer.dart                 Side drawer menu
    ├── my_scaffold_wrapper.dart       Unified Scaffold (AppBar + Drawer + bottom bar + feedback)
    └── toast_utils.dart               Toast utility (fluttertoast)
```

---

## 4. Architecture Conventions

### 4.1 Dependency Direction (Strict)

```
Models (leaf — no internal app dependencies)
  ↑
Utils (depends on Models)
  ↑
Services (depends on Models)
  ↑
Providers (depends on Services + Models + Utils)
  ↑
Screens / Widgets (depends on Providers + Models)
```

**Forbidden:** Service depending on Provider; Widget calling Service directly; Model depending on Provider.

### 4.2 Riverpod Usage Rules

- **AsyncNotifier** — for async state with side effects (favorites list, anime list)
- **FutureProvider** — for read-only async data (hitokoto, anime list)
- **Provider** — for derived synchronous state (`favoriteKeysProvider`, `routerProvider`)
- Change favorites only through `FavoriteNotifier.toggle()` / `clear()`; do not write to the DB from widgets
- `favoriteProvider` always holds **all** favorites. Filter with `searchFavorites()`; never put search results into its state
- `animeDatabaseServiceProvider` is marked `keepAlive: true` to maintain the SQLite connection throughout the app lifecycle

### 4.3 SQLite Schema (v3)

Table: `anime_items`, primary key `(name, season)`, columns: `name, date, time, carrier, season, originalName, img, description, official, pv (nullable)`.
The same title can air in several seasons, so always compare `AnimeItem.key`, never `name` alone.
When adding a new column, always update both `_createTable` (fresh installs) and `_onUpgrade` (migration), and increment `_dbVersion`. The v3 upgrade also calls `_createTable`, so run the new `ALTER TABLE ... ADD COLUMN` only when `oldVersion >= 3`; otherwise upgrading straight from v1/v2 adds the column twice and fails.

### 4.4 Air Dates and Loading Errors

- `AnimeItem.date` always carries the year (`YYYY/M/D`). `ApiService` adds it once via `DateHelper.resolveAirDate`; January-season titles that premiered in Oct–Dec belong to the previous year. Never build dates from `yearMonthProvider`.
- A cover is decoded at the size it is shown (`memCacheHeight` / `memCacheWidth`); the originals take about 8 MB each in memory.
- `ApiService.fetchAnimeInfoByYearMonth` returns an empty list only for HTTP 404 (season not published yet). Every other failure throws so `LoadErrorView` and its retry button appear. An empty list shows the neutral "尚未公布" message.

### 4.5 Material 3 Theming Rules

- **Forbidden:** hardcoded colors such as `Colors.red`, `Colors.grey`
- Always use `colorScheme.*` (e.g., `colorScheme.error`, `colorScheme.primary`)
- Always use `textTheme.*` for font sizes (e.g., `textTheme.labelSmall`)
- Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`: the two libraries have separate `Theme`, `ThemeMode` and localization classes. `MaterialUiCompatibilityBridge` in `main.dart` passes the theme on to packages still on the old one (`easy_image_viewer`, `flutter_spinkit`); remove it once they have moved. `feedback` sits above the bridge and takes the old `ThemeMode`
- In light mode `primary` and `secondary` are too pale for text (contrast below 3). Use them for icons and decoration only; text uses `onSurface`, `onSurfaceVariant` or `onPrimaryContainer`. `test/accessibility_test.dart` checks this

### 4.6 System Navigation Bar

Pages draw behind the Android navigation bar. A scroll view with its own `padding` must add `MediaQuery.paddingOf(context).bottom` at the bottom, otherwise 3-button navigation covers the last lines. Above a `bottomNavigationBar` that value is already 0.

### 4.7 Network Status Handling

`connectivity_plus 7.x` `checkConnectivity()` returns **`List<ConnectivityResult>`** (not a single value).
To detect no network, use:

```dart
final hasNoNetwork = result.every((r) => r == ConnectivityResult.none);
```

---

## 5. Critical Design Decisions (Do Not Change)

### 5.1 Dual-Layer Network Check

The `redirect` in `router_provider.dart` (runs once at startup) and `connectivity_watcher.dart` (runtime Stream listener) **intentionally coexist**. Each serves a distinct role — do not remove either.

Decided 2026-12-25: while offline the app shows only the no-network page, favorites included, and after reconnecting returns to the last page opened from the drawer (home, favorites or settings); a season list or detail page on top of it is not kept.

### 5.2 Inline PV Player

`YoutubePlayer` sits at the top of the detail page body and opens its own full-screen route. Decided 2026-12-25 with the upgrade to version 11, which removed the `YoutubePlayerBuilder` widget:

- Keep `autoFullScreen: false`. With `true`, a tablet in landscape (Android 16 ignores the portrait lock there) goes full screen at once and shows no name or description
- Keep the height limit (`_maxPlayerHeightRatio`), otherwise the player is taller than a landscape tablet
- Before playback the player's controls overlap YouTube's own title and logo. Accepted 2026-12-25: avoiding it means drawing all the controls ourselves

### 5.3 navigatorKey Declared in main.dart

`navigatorKey` is declared in `main.dart` and shared by both `router_provider.dart` (GoRouter) and `install_update_dialog.dart` (shows the prompt on whichever page is open). Do not move it to another file unless both import sites are updated simultaneously.

### 5.4 favoriteKeysProvider Prevents N+1

`favoriteKeysProvider` caches the `(name, season)` keys of all favorites as a `Set<AnimeKey>`, shared across all `AnimeCard` instances to avoid per-card DB queries. Do not query the DB directly in Widget/Screen layer to check favorite status.

### 5.5 AnimeBottomBar Shows Seasonal Months Only

The bottom navigation bar is fixed to display months 01, 04, 07, and 10 only. This is a deliberate design decision, not a bug. Supporting non-seasonal months (e.g., specials in month 06) requires a separate design review.

---

## 6. Common Task Workflows

### Add a New Anime Data Field

1. `models/anime_item.dart` — add field, update `fromJson`, `toJson` (both also used for SQLite rows), `copyWith`, `==`, `hashCode`
2. `services/anime_database_service.dart` — add column constant, update `_createTable`, add `_onUpgrade` case (see 4.3 for the `oldVersion >= 3` rule), increment `_dbVersion`

### Add a New Route / Screen

1. `constants.dart` — add route path constant
2. `providers/router_provider.dart` — add `GoRoute`
3. Create the corresponding Screen widget

### Change Theme Color

Modify only `lightTheme` / `darkTheme` in `main.dart`. Never hardcode colors inside individual widgets.

### Update PV Playback Logic

All changes must be made inside `_AnimeDetailScreenState` in `anime_detail_screen.dart`. Key rules:
- `YoutubePlayerController` is created in `initState` and closed with `close()` in `dispose`
- `_restoreSystemUI()` must run after full screen, after the cover viewer, and in `dispose` (going offline removes the page, and neither the player nor the cover viewer reports that)
- It sets `SystemUiMode.manual`, then `edgeToEdge`, then `appOrientations`. Keep all three: Android 9 and older ignore `edgeToEdge`, and the player unlocks every orientation when it leaves full screen

### Add a New SQLite Operation

Add the method to `AnimeDatabaseService`, then inject it via `animeDatabaseServiceProvider` into the Provider layer. Never instantiate `AnimeDatabaseService()` directly in Widget or Screen code.

### Change the App Update Flow

All of it lives in `AppUpdateService`. Keep `in_app_update_flutter` at 3.0.1 or later: older versions map Play Core's failed (5) and canceled (6) codes wrongly, so the flow never ends. `FakePlayStore` in `test/helpers/` sends the real Play Core codes.

---

## 7. Known Technical Debt & Open Issues

| Priority | Description |
|----------|-------------|
| LOW | `AnimeBottomBar` cannot navigate to non-seasonal months (e.g., specials in month 06) |
| LOW | Multiple `CachedNetworkImage` usages are missing `semanticLabel` (accessibility) |
| LOW | Search bar in `FavoriteMainScreen` could be extracted into a standalone `FavoriteSearchBar` widget |
| LOW | The app and `image_gallery_saver_plus` still apply the Kotlin Gradle Plugin (`android.builtInKotlin=false`). Flutter warns that a future version will refuse to build this; migrate once the plugin supports built-in Kotlin |

---

## 8. Test Coverage Status

| File | Covers |
|------|--------|
| `test/widget_test.dart` | `DateHelper` |
| `test/favorite_test.dart` | Favorite rules and v1/v2 → v3 migration on a real SQLite (`sqflite_common_ffi`) |
| `test/anime_list_provider_test.dart` | Season loading: air dates, 404, failures |
| `test/app_update_service_test.dart` | In-app update flow |
| `test/screens_test.dart` | Card, detail, favorites, list and settings screens |
| `test/feedback_test.dart` | Feedback form through to the email app |
| `test/layout_test.dart` | Detail page layout with a fake PV player: only the description scrolls, landscape tablet, end of the PV, system bars and orientation after full screen, navigation bar spacing, large text |
| `test/theme_test.dart` | Theme mode: follows the system, saved choice |
| `test/accessibility_test.dart` | Text contrast in light and dark mode, tap targets, labels |

Not covered yet: routing and connectivity, PV playback, image saving, sharing.

The test font draws every character as a square, about twice as wide as on a phone. `layout_test.dart` therefore loads the real Roboto for the player's time label.

In widget tests use `InMemoryAnimeDatabase` from `test/helpers/`; a real SQLite call never completes under the fake clock.

Run tests:
```bash
flutter test
```
