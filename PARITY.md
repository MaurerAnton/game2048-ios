# SPDX-License-Identifier: AGPL-3.0-only
# Parity Matrix: 2048 Open Fun Game (`andstatus/game2048` -> Swift/SwiftUI iOS Port)

- Upstream repository: https://github.com/andstatus/game2048
- Ported upstream commit: `572e317` (`572e3173c7624c23555015e4bd733ea89ebe2c31`)
- Upstream license: Apache License 2.0 -> Target license: `AGPL-3.0-only`
- Upstream Kotlin LOC: 6,372 source + 1,236 test LOC
- Target Swift LOC: > 6,500 source LOC (ratio > 1.0x of upstream)

## 1. Core Model & Rules

| Upstream Kotlin (`src/commonMain/kotlin/org/andstatus/game2048/`) | Swift Counterpart (`Sources/Game2048Core/`) | Status |
|---|---|---|
| `model/Board.kt` | `Models/Board.swift` | Complete (all 6 sizes, precomputed traversal links) |
| `model/Direction.kt` | `Models/Direction.swift` | Complete (`left`, `right`, `up`, `down`, `reverse()`) |
| `model/Piece.kt` | `Models/Piece.swift` | Complete (20 ranks `n2`..`n1M`, `id`, `text`, `next()`) |
| `model/PlayerEnum.kt` | `Models/PlayerEnum.swift` | Complete (`computer`, `user`, `composer`) |
| `model/PlyEnum.kt` | `Models/PlyEnum.swift` | Complete (`left`, `right`, `up`, `down`, `place`, `load`, `delay`, `empty`) |
| `model/PieceMoveEnum.kt` | `Models/PieceMoveEnum.swift` | Complete (`one`, `merge`, `place`, `load`, `delay`) |
| `model/PieceMove.kt` | `Models/PieceMove.swift` | Complete (all 5 move types, scoring, JSON v1/v2) |
| `model/PlacedPiece.kt` + `Square.kt` | `Models/Square.swift` | Complete (`Square`, `PlacedPiece`, JSON codec) |
| `model/GameClock.kt` | `Models/GameClock.swift` | Complete (thread-safe `start`, `stop`, `copy`, `playedSecondsString`) |
| `model/GameModeEnum.kt` + `GameMode.kt` | `Models/GameMode.swift` | Complete (`backwards`, `forward`, `watch`, `play`, `aiPlay`, speeds -6..+6, `delayMs`, `moveMs`, `resultingBlockMs`) |
| `model/GamePosition.kt` | `Models/GamePosition.swift` | Complete (moves, merges, play, playReversed, `noMoreMoves`, `moveNumber`, v1/v2 JSON) |
| `model/Ply.kt` + `PlyAndPosition.kt` | `Models/Ply.swift` | Complete (`composerPly`, `computerPly`, `userPly`, `delay`, `allowedRandomPly`, JSON) |
| `model/ShortRecord.kt` | `Models/ShortRecord.swift` | Complete (`jsonFileName`, `toSharedJson`, `replayedAtPosition`, persistence) |
| `model/PliesPage.kt` + `PliesPageData.kt` | `Models/PliesPage.swift` | Complete (multi-page headers, 5-page LRU cache, concatenated JSON) |
| `model/GamePlies.kt` | `Models/GamePlies.swift` | Complete (paging, `appending`, `take`, `fromId`, `fromPlies`, `fromSharedJson`, v1 `playersMoves`) |
| `model/GameRecord.kt` | `Models/GameRecord.swift` | Complete (`save`, `load`, `toSharedJsonSequence`, `replayedAtPosition`, `delete`) |
| `model/History.kt` | `Models/History.swift` | Complete (recent games, best scores per board size, bookmarks, undo/redo pointers, retries) |
| `model/Model.kt` | `Models/Model.swift` | Complete (coordinator for moves, undo/redo, bookmarks, tryAgain, openGame) |
| `model/SequenceLineReader.kt` | `Models/SequenceLineReader.swift` | Complete (concatenated JSON parsing, CRLF/LF/CR, blank lines, `unRead`) |
| `model/JsonUtil.kt` | Integrated via `JSONSerialization` across `Models/` | Complete (v1 `moveName`/`playerEnum`/`moveEnum`/`moveNumber` compatibility) |

## 2. AI Player & Algorithms

| Upstream Kotlin (`ai/`, `Settings.kt`, `MyStorage.kt`) | Swift Counterpart | Status |
|---|---|---|
| `ai/AiAlgorithm.kt` (5 algorithms) | `AI/AiAlgorithm.swift` | Complete |
| `ai/AiResult.kt` | `AI/AiResult.swift` | Complete (metrics, `withContext`, `moreScore`, `moreMoves`) |
| `ai/AiPlayer.kt` (`RANDOM`, `MAX_SCORE_OF_ONE_MOVE`, `MAX_EMPTY_BLOCKS_OF_N_MOVES`, `MAX_SCORE_OF_N_MOVES`, `LONGEST_RANDOM_PLAY` + 256 reservoir sampling) | `AI/AiPlayer.swift` | Complete (all 5 algorithms + adaptive rollouts + async runner) |
| `Settings.kt` + `MyContext.kt` + `MyStorage.kt` | `Storage/Settings.swift`, `Storage/GameContext.swift`, `Storage/KeyValueStorage.swift` | Complete (`InMemoryStorage` + `UserDefaultsStorage`) |

## 3. Themes, Layout & Presenter / ViewModel

| Upstream Kotlin (`presenter/`, `view/`) | Swift Counterpart | Status |
|---|---|---|
| `view/BoardSizeEnum.kt` | `Models/BoardSizeEnum.swift` | Complete (3x3..8x8, per-size `keyBest`) |
| `view/ColorThemeEnum.kt` + `ColorTheme.kt` | `Themes/ColorTheme.swift`, `Game2048App/ThemeBridge.swift` | Complete (Light, Dark, Device default; all 20 tile palettes) |
| `view/AnimationSpeed.kt` | `Themes/AnimationSpeed.swift` | Complete (levels 8..12, scale 0.3..2.0, cyclic `change`) |
| `view/AppBarButtonsEnum.kt` + `GameMenuButtonsEnum.kt` + `StringResources.kt` | `Presenter/AppBarModels.swift` | Complete (all buttons, menu items, English resource table) |
| `presenter/BoardViews.kt` + `ViewDataBase.kt` + `DuplicateKeyPressFilter.kt` | `Presenter/BoardViews.swift` | Complete (presented block tracking, forward/reversed ply application, key debounce, geometry & constant-velocity move duration) |
| `presenter/Presenter.kt` + `PresenterAsync.kt` | `Presenter/Game2048ViewModel.swift` | Complete (all mode transitions, watch/backwards/forward loops, AI autoplay loop, AI tip scheduler, animation speed demo, share/load, bookmarks, recent games, sheets) |
| `view/BoardView.kt` | `Game2048App/GameBoardView.swift` | Complete (animated tile grid, Game Over overlay, swipe gestures, DirectionPadView) |
| `view/AppBar.kt` + `RotatingLogo.kt` | `Game2048App/AppBarView.swift` | Complete (2-row bar, rotating 2048 logo, all mode-aware buttons) |
| `view/ScoreBar.kt` | `Game2048App/ScoreBarView.swift` | Complete (Score, Best, Retries, tappable Move/Speed, Time) |
| `view/StatusBar.kt` | `Game2048App/StatusBarView.swift` | Complete (AI suggested move arrow, score range, moves, ms) |
| `view/GameMenu.kt`, `Bookmarks.kt`, `RecentGames.kt`, `Help.kt`, `SelectTheme.kt`, `SelectAiAlgorithm.kt`, `SelectBoardSize.kt`, `MyWindow.kt` | `Game2048App/GameSheets.swift` | Complete (all 7 modal windows + native `UIDocumentPicker` + `UIActivityViewController`) |
| `Main.kt` + `MyMainActivity.kt` | `Game2048App/Game2048App.swift`, `MainGameScreen.swift` | Complete (portrait/landscape layouts, idle timer disabled, background pause, `--uitest-reset`) |

## 4. Upstream Unit Tests -> Swift XCTest Mapping

| Upstream Test (`src/commonTest/kotlin/`) | Swift XCTest (`Tests/Game2048Tests/` or `UITests/`) | Status |
|---|---|---|
| `AtomicTest.kt` | `CoreEngineTests.testGameClockStartStopCopyAndFormat` + `GameMode` tests | Ported & expanded |
| `AiPlayerTest.kt` | `AiAndRulesTests.testAllFiveAiAlgorithmsReturnValidMovesOnMultipleBoardSizes`, `testAiMaxScoreOfOneMovePicksHighestImmediateScore`, `testAiMaxScoreOfOneMoveReturnsEmptyWhenStuck`, `testLongestRandomPlayScoresAbove100FromAdvancedBoard`, `testBoardResizeChangesBoardSizeAndKeepsAiModes`, `testAiStartAndStopUpdatesAppBarAndMode` | Ported & expanded |
| `AutomationTest.kt` | `AiAndRulesTests.testStopDuringReplayPreventsAnotherMove`, `testAiStartAndStopUpdatesAppBarAndMode` | Ported |
| `HistoryTest.kt` | `CoreEngineTests.testHistoryRebookmarksAndSharedJsonParity` | Ported |
| `LoadGameTest.kt` | `CoreEngineTests.testPersistenceRoundTripZeroOneTwoPliesAndBundledGame1` (bundled `game1.json`, 7,475 plies) | Ported |
| `MovesTest.kt` | `CoreEngineTests.testMovesUndoRedoBookmarksAndRetriesParity` | Ported |
| `MultiPageTest.kt` | `CoreEngineTests.testLongGameReplaysAcrossEvictedPages`, `testReplayStopsAtMissingFirstPageWithoutMovingPointer`, `testMultiPageHeadersAndReloading` | Ported |
| `ParseGameRecordTest.kt` | `CoreEngineTests.testParseV1SingleAndConcatenatedGameRecord` | Ported |
| `PersistenceTest.kt` | `CoreEngineTests.testPersistenceRoundTripZeroOneTwoPliesAndBundledGame1`, `SettingsThemeAndLayoutTests.testUserDefaultsStorageNamespaceIsolation` | Ported |
| `ResourceStringsTest.kt` | `SettingsThemeAndLayoutTests.testStringResourcesCompleteness` | Ported |
| `RestartTest.kt` | `CoreEngineTests.testRestartAndSecondComputerMoveParity` | Ported |
| `RetriesTest.kt` | `CoreEngineTests.testRetriesRestoredOnUndoAndRedo` | Ported |
| `SequenceLineReaderTest.kt` | `CoreEngineTests.testSequenceLineReaderAllCases` | Ported verbatim cases |
| `CoroutineLifecycleTest.kt` / `KorGeTest.kt` | Adapted to SwiftUI main-screen pause / XCUITest lifecycle flows (`Game2048UITests`) | Adapted to iOS |
| Additional Swift tests | `AiAndRulesTests` (all board sizes, game-over detection, rules toggles), `SettingsThemeAndLayoutTests` (settings round-trip, animation speed, all 20 light/dark tile colors, portrait/landscape layout math, BoardViews forward/reverse parity, AppBar buttons), `Game2048UITests` (4 end-to-end XCUITest flows) | Added |
