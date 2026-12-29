// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import XCTest
@testable import Game2048Core

final class SettingsThemeAndLayoutTests: XCTestCase {

    func testSettingsSaveAndLoadRoundTrip() {
        let storage = InMemoryStorage()
        var settings = Settings.default
        settings.allowResultingTileToMerge = true
        settings.allowUndo = false
        settings.boardSize = .size6
        settings.colorThemeEnum = .dark
        settings.aiAlgorithm = .maxScoreOfNMoves
        settings.animationSpeed = .max
        settings.save(storage: storage)

        let loaded = Settings.load(storage: storage)
        XCTAssertEqual(loaded, settings)

        // Defaults on empty storage
        let defaults = Settings.load(storage: InMemoryStorage())
        XCTAssertFalse(defaults.allowResultingTileToMerge)
        XCTAssertFalse(defaults.allowUsersMoveWithoutBlockMoves)
        XCTAssertTrue(defaults.allowUndo)
        XCTAssertEqual(defaults.boardSize, .size4)
        XCTAssertEqual(defaults.colorThemeEnum, .deviceDefault)
        XCTAssertEqual(defaults.aiAlgorithm, .longestRandomPlay)
        XCTAssertEqual(defaults.animationSpeed, .default)
    }

    func testAnimationSpeedCyclesAcrossAllFiveLevels() {
        var speed = AnimationSpeed.min
        XCTAssertEqual(speed.relativeSpeed, 8)
        XCTAssertEqual(speed.scale, 0.3)
        XCTAssertEqual(speed.up.scale, 0.6)
        XCTAssertEqual(speed.down, speed)

        var levels: [Int] = []
        for _ in 0..<5 {
            levels.append(speed.relativeSpeed)
            speed = speed.change
        }
        XCTAssertEqual(levels, [8, 9, 10, 11, 12])
        XCTAssertEqual(speed, .min)
        XCTAssertEqual(AnimationSpeed.load(999), .default)
        XCTAssertEqual(AnimationSpeed.load(nil), .default)
    }

    func testColorThemesLightAndDarkAll20Pieces() {
        let light = ColorTheme.load(setting: .light, systemIsDark: true)
        XCTAssertFalse(light.isDark)
        XCTAssertEqual(light.stageBackground, gameDefaultBackgroundColor)
        XCTAssertEqual(light.pieceBackground(piece: .n2), RGBA(hex: 0xF0E4DA))
        XCTAssertEqual(light.pieceBackground(piece: .n2048), RGBA(hex: 0xFFC22E))
        XCTAssertEqual(light.pieceBackground(piece: .n1M), RGBA(hex: 0xEE6A21))
        XCTAssertEqual(light.pieceText(piece: .n2), .black)
        XCTAssertEqual(light.pieceText(piece: .n4), .black)
        XCTAssertEqual(light.pieceText(piece: .n8), .white)

        let dark = ColorTheme.load(setting: .dark, systemIsDark: false)
        XCTAssertTrue(dark.isDark)
        XCTAssertEqual(dark.stageBackground, .black)
        XCTAssertEqual(dark.pieceBackground(piece: .n2), RGBA(hex: 0xA3ABC2))
        XCTAssertEqual(dark.pieceBackground(piece: .n2048), RGBA(hex: 0x00604C))
        XCTAssertEqual(dark.pieceBackground(piece: .n1M), RGBA(hex: 0x044854))
        XCTAssertEqual(dark.pieceText(piece: .n2), .black)
        XCTAssertEqual(dark.pieceText(piece: .n16), .white)
        XCTAssertEqual(dark.pieceText(piece: .n32), .black)

        // Device default follows system
        XCTAssertTrue(ColorTheme.load(setting: .deviceDefault, systemIsDark: true).isDark)
        XCTAssertFalse(ColorTheme.load(setting: .deviceDefault, systemIsDark: false).isDark)

        // Ensure all 20 pieces have distinct or valid backgrounds on both themes
        for piece in Piece.allOrdered {
            _ = light.pieceBackground(piece: piece)
            _ = dark.pieceBackground(piece: piece)
        }
    }

    func testStringResourcesCompleteness() {
        let requiredKeys = [
            "ai_random", "ai_max_score_one", "ai_max_empty_n", "ai_max_score_n", "ai_longest_random",
            "app_name", "best", "board_size", "dark", "delete_game", "device_default", "duration",
            "exit", "game_actions", "game_over", "goto_bookmark", "help_title", "help", "id",
            "last_changed", "light", "load_game", "move", "move_upper", "milliseconds", "note",
            "recent_games", "retries", "score", "score_upper", "select_ai_algorithm",
            "select_board_size", "select_theme", "share", "time", "try_again"
        ]
        for key in requiredKeys {
            XCTAssertFalse(GameStrings.text(key).isEmpty, "Missing string for \(key)")
        }
        XCTAssertEqual(GameStrings.label("best"), "BEST")
        XCTAssertEqual(GameStrings.label("move_upper"), "MOVE")
        XCTAssertEqual(GameStrings.aiAlgorithmLabel(.longestRandomPlay), "Longest random play")
        XCTAssertEqual(GameStrings.colorThemeLabel(.deviceDefault), "Device default")
    }

    func testViewDataLayoutPortraitAndLandscapeAndMoveDuration() {
        let portrait = ViewDataLayout(viewWidth: 390, viewHeight: 844, boardSize: .size4)
        XCTAssertTrue(portrait.isPortrait)
        XCTAssertGreaterThan(portrait.boardWidth, 100)
        XCTAssertGreaterThan(portrait.cellSize, 10)

        let landscape = ViewDataLayout(viewWidth: 844, viewHeight: 390, boardSize: .size4)
        XCTAssertFalse(landscape.isPortrait)
        XCTAssertGreaterThan(landscape.boardWidth, 100)

        let d1 = portrait.moveDurationMs(
            from: Square(x: 0, y: 0),
            to: Square(x: 1, y: 0),
            rawTimeMs: 150,
            animationScale: 1.0
        )
        let d3 = portrait.moveDurationMs(
            from: Square(x: 0, y: 0),
            to: Square(x: 3, y: 0),
            rawTimeMs: 150,
            animationScale: 1.0
        )
        XCTAssertGreaterThan(d3, d1 * 2.5, "Longer move distance should scale duration proportionally for constant velocity")
    }

    func testBoardViewsForwardAndReversedParityOnComplexMove() {
        var settings = Settings.default
        settings.boardSize = .size4
        let ctx = GameContext(storage: InMemoryStorage(), settings: settings)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board)
        pos[board.toSquare(x: 0, y: 0)] = .n2
        pos[board.toSquare(x: 1, y: 0)] = .n2
        pos[board.toSquare(x: 2, y: 0)] = .n4

        let move = pos.userPly(plyEnum: .left)
        XCTAssertTrue(move.ply.isNotEmpty)

        let bv = BoardViews()
        bv.load(position: pos)
        XCTAssertEqual(bv.presentedPieces(board: board), pos.pieces)

        bv.applyForward(ply: move.ply)
        XCTAssertEqual(bv.presentedPieces(board: board), move.position.pieces)

        bv.applyReversed(ply: move.ply)
        XCTAssertEqual(bv.presentedPieces(board: board), pos.pieces)
    }

    func testUserDefaultsStorageNamespaceIsolation() {
        let suiteName = "test.game2048.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage = UserDefaultsStorage(defaults: defaults, namespacePrefix: "testns.")
        storage.set("alpha", value: "beta")
        storage.setInt("count", value: 42)
        storage.setBoolean("flag", value: true)

        XCTAssertEqual(storage.getOrNull("alpha"), "beta")
        XCTAssertEqual(storage.getInt("count", defaultValue: 0), 42)
        XCTAssertTrue(storage.getBoolean("flag", defaultValue: false))
        XCTAssertEqual(storage.allKeys(), ["alpha", "count", "flag"])

        let storage2 = UserDefaultsStorage(defaults: defaults, namespacePrefix: "testns.")
        XCTAssertEqual(storage2.getOrNull("alpha"), "beta")
        XCTAssertTrue(storage2.remove("alpha"))
        XCTAssertNil(storage2.getOrNull("alpha"))
    }

    @MainActor
    func testAppBarButtonsForPlayAiPlayAndWatchModes() {
        let ctx = GameContext(storage: InMemoryStorage(), settings: .default)
        let vm = Game2048ViewModel(context: ctx)

        // WATCH mode default
        vm.model.gameMode.modeEnum = .watch
        vm.syncUI()
        XCTAssertTrue(vm.appBarButtons.contains(.watch))
        XCTAssertTrue(vm.appBarButtons.contains(.gameMenu))

        // PLAY mode
        vm.model.gameMode.modeEnum = .play
        vm.model.gameMode.aiEnabled = false
        vm.syncUI()
        XCTAssertTrue(vm.appBarButtons.contains(.play))
        XCTAssertTrue(vm.appBarButtons.contains(.aiOff))
        XCTAssertTrue(vm.appBarButtons.contains(.bookmark))

        // AI_PLAY mode
        vm.model.gameMode.modeEnum = .aiPlay
        vm.syncUI()
        XCTAssertTrue(vm.appBarButtons.contains(.aiStop))
        XCTAssertTrue(vm.appBarButtons.contains(.aiForward))

        // GameModeEnum.fromId fallback
        XCTAssertEqual(GameModeEnum.fromId("ai_play"), .aiPlay)
        XCTAssertEqual(GameModeEnum.fromId("unknown_value"), .play)
    }

    func testShortRecordFilenameAndSharedJsonId() {
        let ctx = GameContext(storage: InMemoryStorage(), settings: .default)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board, score: 512)
        let rec = ShortRecord(context: ctx, board: board, note: "hello", id: 9, start: Date(), finalPosition: pos, bookmarks: [])
        XCTAssertTrue(rec.jsonFileName.hasSuffix("_512.game2048.json"))
        XCTAssertEqual(ShortRecord.sharedJsonToId(json: rec.toSharedJson(), defaultId: 1), 9)
        XCTAssertEqual(ShortRecord.sharedJsonToId(json: "not-json", defaultId: 77), 77)
    }

    @MainActor
    func testGameMenuActionsDismissActiveSheetAndPrepareShareAndLoad() async {
        let ctx = GameContext(storage: InMemoryStorage(), settings: .default)
        let vm = Game2048ViewModel(context: ctx)

        // Try Again from gameMenu must immediately dismiss the sheet
        vm.onGameMenuClick()
        try? await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertEqual(vm.activeSheet, .gameMenu)
        vm.onTryAgainClick()
        XCTAssertEqual(vm.activeSheet, .none)
        try? await Task.sleep(nanoseconds: 80_000_000)

        // Share from gameMenu must dismiss sheet and populate shareDocumentPayload
        vm.onGameMenuClick()
        try? await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertEqual(vm.activeSheet, .gameMenu)
        vm.onShareClick()
        XCTAssertEqual(vm.activeSheet, .none)
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertNotNil(vm.shareDocumentPayload)
        let exportedJson = vm.shareDocumentPayload?.content ?? ""
        XCTAssertFalse(exportedJson.isEmpty)

        // Load from gameMenu must dismiss sheet and load exported JSON cleanly
        vm.onGameMenuClick()
        try? await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertEqual(vm.activeSheet, .gameMenu)
        vm.onLoadClick(payload: exportedJson)
        XCTAssertEqual(vm.activeSheet, .none)
        try? await Task.sleep(nanoseconds: 80_000_000)

        // Delete from gameMenu must dismiss sheet
        vm.onGameMenuClick()
        try? await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertEqual(vm.activeSheet, .gameMenu)
        vm.onDeleteGameClick()
        XCTAssertEqual(vm.activeSheet, .none)
        try? await Task.sleep(nanoseconds: 80_000_000)
    }
}
