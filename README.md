# SPDX-License-Identifier: AGPL-3.0-only
# 2048 Open Fun for iOS

Native Swift + SwiftUI port of **2048 Open Fun Game** (`andstatus/game2048`, commit `572e317`),
an open-source 2048 puzzle game with AI players, unlimited animated Undo/Redo, Retries counter,
Bookmarks, Watch/Replay mode, Recent Games history, and JSON game sharing/loading across board
sizes from 3x3 to 8x8.

## Features

- **Classic 2048 Rules & Multi-Size Boards**: Supports 3x3, 4x4, 5x5, 6x6, 7x7, and 8x8 grids with
  per-board-size high scores and all 20 tile ranks (2 through 16K, 32K, 64K, 128K, 256K, 512K, 1M).
- **Unlimited Animated Undo & Redo with Retries Counter**: Step back and forward through the complete
  ply-by-ply move history; making a move after Undo increments the Retries counter to compare score
  fairness across attempts.
- **Game Clock & Pause**: Elapsed play time starts on first move and stops when pausing, undoing, or
  interacting with overlays.
- **Bookmarks**: Save, jump back to, replay from, or remove bookmarks at any move in the game.
- **Watch / Auto-Replay Mode**: Replay current game forwards and backwards at adjustable speeds
  (-6..+6), step to start/current, or stop at any position and switch directly into Play mode to
  override history from that point.
- **Built-in AI Player**: All 5 algorithms ported from upstream:
  1. `Random move`
  2. `Max score one move`
  3. `Max empty blocks` (N-move breadth search)
  4. `Max score N moves` (N-move breadth search)
  5. `Longest random play` (adaptive Monte Carlo random rollouts)
  Includes single-move AI suggestions (status bar with suggested move arrow, projected score,
  projected moves, and calculation time) and continuous AI autoplay with speed control.
- **Recent Games History & Multi-Page Storage**: Persists every saved game with its full move log,
  bookmarks, retries, clock seconds, and board size. Supports huge histories (tested with the
  upstream 7,475-ply `game1.json`).
- **Upstream-Compatible JSON Share & Load**: Export and import `.game2048.json` files (both v1
  `playersMoves` and v2 concatenated JSON page format) via the iOS document picker and native Share
  sheet.
- **Light, Dark & Device-Default Themes**: Faithful palette for all 20 tile values in both light
  and dark themes, adapting automatically to iOS system appearance.
- **Responsive Portrait & Landscape Layouts**: Dedicated portrait and side-by-side landscape layouts
  with smooth SwiftUI tile slide/merge animations, swipe gestures, directional control pad, and full
  VoiceOver accessibility identifiers.
- **Adjustable Tile Animation Speed**: Tap the `MOVE` block while playing to cycle animation speed
  (8–12 relative speed with live preview animation).

## Building & Testing

This repository uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) and targets iOS 16.0+.

```bash
xcodegen generate
xcodebuild test \
  -project Game2048.xcodeproj \
  -scheme Game2048 \
  -destination "platform=iOS Simulator,name=iPhone 16" \
  CODE_SIGNING_ALLOWED=NO
```

Local hygiene, SPDX, English-only, and LOC parity verification:

```bash
python3 tools/tidy.py --spdx AGPL-3.0-only --upstream-loc 6372 --min-ratio 0.65
```

## Architecture

- `Sources/Game2048Core`: Pure Swift game engine, AI solver, ply log, multi-page storage, JSON
  codec, themes, bookmarks, history, and `@MainActor` `Game2048ViewModel` (zero UI dependencies,
  fully unit-testable without a host app).
- `Sources/Game2048App`: SwiftUI views (`Game2048App`, `MainGameScreen`, `GameBoardView`,
  `AppBarView`, `ScoreBarView`, `StatusBarView`, `GameSheets`, `TileView`).
- `Tests/Game2048Tests`: Unit and integration test suite covering game rules, merges, scoring,
  undo/redo, bookmarks, retries, multi-page eviction, JSON round-trips, all 5 AI algorithms,
  themes, settings, and the bundled 7,475-ply `game1.json`.
- `UITests/Game2048UITests`: Real XCUITest user flows covering Help launch, directional play,
  bookmarks, undo/redo, Watch/Play mode switching, Settings/Theme/BoardSize/AI algorithm selection,
  and AI autoplay.

## Attribution & License

Ported from [andstatus/game2048](https://github.com/andstatus/game2048) (commit `572e317`),
originally created by Yuri Volkov (`yvolk`) and contributors under the Apache License 2.0.
See [NOTICE](NOTICE) for full upstream attribution.

This iOS port is licensed under the GNU Affero General Public License v3.0 only
(`AGPL-3.0-only`). See [LICENSE](LICENSE) for details.
