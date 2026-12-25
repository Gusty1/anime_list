# Anime List

Android-only Flutter app on Google Play that lists Taiwan's seasonal anime. Users upgrade in place, so their saved favorites must survive every release.

Keep this file short. A rule about one file goes in that file's doc comment; a rule that can be checked goes in `test/architecture_test.dart`.

## Traps

- **New `AnimeItem` field**: `toJson` also writes the SQLite row. Add the column in both `_createTable` and `_onUpgrade`, and raise `_dbVersion`. Add a v3 upgrade test too: the current tests start from v1 and v2, so they pass even when favorites break for everyone already on v3.
- **Scroll view with its own `padding`**: add `MediaQuery.paddingOf(context).bottom`, otherwise 3-button navigation covers the last lines.
- **Text color**: use `onSurface`, `onSurfaceVariant` or `onPrimaryContainer`. In light mode `primary` and `secondary` are too pale to read.

## Decided by the owner

Settled; reopen only when the owner asks.

- Offline, the app shows only the no-network page, favorites included.
- The season bar has months 01, 04, 07 and 10 only.
- On the detail page only the description scrolls.
- Before playback, the PV player's controls overlap YouTube's title and logo.
- Favorites saved by 1.3.5 or older can show a year that is one too high. Saving the title again corrects it.
- The project stays on the old Kotlin Gradle Plugin until `image_gallery_saver_plus` supports built-in Kotlin. Check this before upgrading Flutter.

## Checking a change

- `flutter analyze` and `flutter test` pass; GitHub Actions runs both on pushes to `master` and `dev`.
- Widget tests use `InMemoryAnimeDatabase`; a real SQLite call never completes under the fake clock.
- The test font is about twice as wide as a real one. Before fixing an overflow, repeat it with a real font as `layout_test.dart` does.
- Tests fake PV playback, saving and sharing covers, and Play updates. Try those on an emulator or phone.
