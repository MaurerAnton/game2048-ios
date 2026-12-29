// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import XCTest
@testable import Game2048Core

final class CoreEngineTests: XCTestCase {

    private func makeContext(
        boardSize: BoardSizeEnum = .size4,
        aiAlgorithm: AiAlgorithm = .random,
        pliesPageSize: Int = 1000
    ) -> GameContext {
        var settings = Settings.default
        settings.boardSize = boardSize
        settings.aiAlgorithm = aiAlgorithm
        settings.pliesPageSize = pliesPageSize
        return GameContext(storage: InMemoryStorage(), settings: settings)
    }

    @MainActor
    private func generateGame(
        viewModel: Game2048ViewModel,
        expectedPliesCount: Int,
        bookmarkOnPly: Int? = nil
    ) async -> GameRecord {
        await viewModel.performPresent {
            viewModel.model.tryAgain()
        }
        var iteration = 0
        while iteration < max(expectedPliesCount * 8, 40) {
            if viewModel.model.gamePosition.plyNumber >= expectedPliesCount && viewModel.model.gamePosition.score > 0 {
                break
            }
            if let bk = bookmarkOnPly, bk == viewModel.model.gamePosition.plyNumber {
                viewModel.onBookmarkClick()
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            let allowed = PlyAndPosition.allowedRandomPly(position: viewModel.model.gamePosition)
            if let dir = allowed.ply.plyEnum.swipeDirection {
                viewModel.onSwipe(direction: dir)
                try? await Task.sleep(nanoseconds: 15_000_000)
            } else {
                break
            }
            iteration += 1
        }
        viewModel.onPauseClick()
        try? await Task.sleep(nanoseconds: 20_000_000)
        return viewModel.model.history.currentGame
    }

    // MARK: - Atomic & Clock Tests (equivalent to AtomicTest.kt)

    func testGameClockStartStopCopyAndFormat() {
        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)
        let clock = GameClock(initialSeconds: 5, nowProvider: { fakeNow })
        XCTAssertEqual(clock.playedSeconds, 5)
        XCTAssertFalse(clock.started)

        clock.start()
        XCTAssertTrue(clock.started)

        fakeNow = fakeNow.addingTimeInterval(65)
        XCTAssertEqual(clock.playedSeconds, 70)
        XCTAssertEqual(clock.playedSecondsString, "00:01:10")

        let stoppedAt = clock.stop()
        XCTAssertEqual(stoppedAt, 70)
        XCTAssertFalse(clock.started)

        fakeNow = fakeNow.addingTimeInterval(30)
        XCTAssertEqual(clock.playedSeconds, 70)

        let copied = clock.copy()
        XCTAssertEqual(copied.playedSeconds, 70)
        XCTAssertFalse(copied.started)
        XCTAssertEqual(GameClock.format(seconds: 3661), "01:01:01")
    }

    func testGameModeSpeedTransitions() {
        let mode = GameMode()
        XCTAssertEqual(mode.modeEnum, .watch)
        XCTAssertEqual(mode.speed, 0)
        XCTAssertFalse(mode.autoPlaying)
        XCTAssertFalse(mode.isPlaying)

        mode.incrementSpeed()
        XCTAssertEqual(mode.modeEnum, .forward)
        XCTAssertEqual(mode.speed, 1)
        XCTAssertTrue(mode.autoPlaying)
        XCTAssertEqual(mode.delayMs, 500)
        XCTAssertEqual(mode.moveMs, 150)
        XCTAssertEqual(mode.resultingBlockMs, 100)

        for _ in 0..<10 { mode.incrementSpeed() }
        XCTAssertEqual(mode.speed, mode.maxSpeed)
        XCTAssertEqual(mode.delayMs, 1)
        XCTAssertEqual(mode.moveMs, 1)
        XCTAssertEqual(mode.resultingBlockMs, 1)

        for _ in 0..<20 { mode.decrementSpeed() }
        XCTAssertEqual(mode.speed, -mode.maxSpeed)
        XCTAssertEqual(mode.modeEnum, .backwards)

        mode.modeEnum = .aiPlay
        XCTAssertEqual(mode.speed, 1)
        XCTAssertTrue(mode.isPlaying)
        mode.decrementSpeed()
        XCTAssertEqual(mode.modeEnum, .play)
        XCTAssertEqual(mode.speed, 0)

        mode.modeEnum = .backwards
        mode.stop()
        XCTAssertEqual(mode.modeEnum, .watch)
        XCTAssertEqual(mode.speed, 0)
    }

    func testDuplicateKeyPressFilter() {
        var now: Int64 = 1000
        let filter = DuplicateKeyPressFilter(minMillisBetweenPresses: 300, nowMillis: { now })
        var count = 0
        filter.onPress(key: "LEFT") { count += 1 }
        now += 150
        filter.onPress(key: "LEFT") { count += 1 }
        XCTAssertEqual(count, 1)
        now += 200
        filter.onPress(key: "LEFT") { count += 1 }
        XCTAssertEqual(count, 2)
    }

    // MARK: - Piece, Board Size, and Board Traversal Tests

    func testPieceOrderingAndLabels() {
        XCTAssertEqual(Piece.allOrdered.count, 20)
        XCTAssertEqual(Piece.n2.id, 1)
        XCTAssertEqual(Piece.n2.next(), .n4)
        XCTAssertEqual(Piece.n8192.next(), .n16K)
        XCTAssertEqual(Piece.n16K.text, "16K")
        XCTAssertEqual(Piece.n256K.value, 263944)
        XCTAssertEqual(Piece.n512K.value, 527888)
        XCTAssertEqual(Piece.n1M.text, "1M")
        XCTAssertEqual(Piece.n1M.next(), .n2)
        for piece in Piece.allOrdered {
            XCTAssertEqual(Piece.fromId(piece.id), piece)
        }
        XCTAssertNil(Piece.fromId(0))
        XCTAssertNil(Piece.fromId(999))
    }

    func testBoardSizesAndTraversalLinks() {
        XCTAssertEqual(BoardSizeEnum.allCases.map(\.labelKey), ["3x3", "4x4", "5x5", "6x6", "7x7", "8x8"])
        XCTAssertEqual(BoardSizeEnum.boardSizeDefault, .size4)
        XCTAssertEqual(BoardSizeEnum.fromIntWidth(4).keyBest, "best")
        XCTAssertEqual(BoardSizeEnum.fromIntWidth(5).keyBest, "best5")
        XCTAssertEqual(BoardSizeEnum.fromIntSizeOrNull(36), .size6)
        XCTAssertNil(BoardSizeEnum.fromIntSizeOrNull(10))

        let ctx = makeContext(boardSize: .size4)
        let board = ctx.settings.defaultBoard
        XCTAssertEqual(board.size, 16)
        let topLeft = board.toSquare(x: 0, y: 0)
        let bottomRight = board.toSquare(x: 3, y: 3)
        XCTAssertEqual(board.firstSquareToIterate(direction: .right), topLeft)
        XCTAssertEqual(board.firstSquareToIterate(direction: .down), topLeft)
        XCTAssertEqual(board.firstSquareToIterate(direction: .left), bottomRight)
        XCTAssertEqual(board.firstSquareToIterate(direction: .up), bottomRight)
        XCTAssertNil(topLeft.nextInThe(direction: .left))
        XCTAssertNil(topLeft.nextInThe(direction: .up))
        XCTAssertEqual(topLeft.nextInThe(direction: .right), board.toSquare(x: 1, y: 0))
        XCTAssertEqual(topLeft.nextInThe(direction: .down), board.toSquare(x: 0, y: 1))
    }

    // MARK: - Moves, Merges, Scoring, Undo/Redo, Bookmarks, Retries (MovesTest, RestartTest, RetriesTest, HistoryTest)

    @MainActor
    func testMovesUndoRedoBookmarksAndRetriesParity() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)
        vm.onTryAgainClick()
        try? await Task.sleep(nanoseconds: 50_000_000)

        // Reset to empty board in PLAY mode (ported from MovesTest.kt)
        vm.model.gameMode.modeEnum = .play
        await vm.performPresent {
            vm.model.composerPly(position: GamePosition(board: vm.model.gamePosition.board), isRedo: false)
        }

        let board = vm.model.gamePosition.board
        let square1 = board.toSquare(x: 1, y: 1)
        vm.computerMove(placedPiece: PlacedPiece(piece: .n2, square: square1))
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(vm.boardViews.getAll(square: square1), [.n2])
        XCTAssertEqual(vm.boardViews.presentedPieces(board: board), vm.model.gamePosition.pieces)

        // Pre-place second N2 at (3,2), swipe RIGHT -> moves to (3,2) staying there, (1,1) -> (3,1)
        let square2 = board.toSquare(x: 3, y: 2)
        vm.model.nextComputerPlacedPiece = PlacedPiece(piece: .n2, square: square2)
        vm.onSwipe(direction: .right)
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(vm.boardViews.getAll(square: board.toSquare(x: 3, y: 1)), [.n2])
        XCTAssertEqual(vm.boardViews.getAll(square: square2), [.n2])
        let position1 = vm.model.gamePosition.copy()
        XCTAssertEqual(vm.boardViews.presentedPieces(board: board), position1.pieces)
        XCTAssertEqual(position1.plyNumber, 3)

        // Bookmark position1
        vm.onBookmarkClick()
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(vm.model.history.currentGame.shortRecord.bookmarks.first?.plyNumber, position1.plyNumber)

        // Swipe DOWN -> merges two N2s at (3,1) and (3,2) into N4 at (3,3), score becomes 4
        vm.onSwipe(direction: .down)
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(vm.boardViews.getAll(square: board.toSquare(x: 3, y: 3)), [.n4])
        XCTAssertEqual(vm.boardViews.blocks.count, 2)
        let position2 = vm.model.gamePosition.copy()
        XCTAssertEqual(position2.score, 4)
        XCTAssertEqual(vm.boardViews.presentedPieces(board: board), position2.pieces)
        XCTAssertTrue(vm.canUndo)

        // Undo via ViewModel (undoes computer + user ply back to position1)
        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        let position3 = vm.model.gamePosition.copy()
        XCTAssertEqual(position3.plyNumber, position1.plyNumber)
        XCTAssertEqual(position3.pieces, position1.pieces)
        XCTAssertEqual(vm.boardViews.presentedPieces(board: board), position3.pieces)
        XCTAssertTrue(vm.canRedo)

        // Redo back to position2
        vm.onRedoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        let position4 = vm.model.gamePosition.copy()
        XCTAssertEqual(position4.plyNumber, position2.plyNumber)
        XCTAssertEqual(position4.pieces, position2.pieces)
        XCTAssertEqual(vm.boardViews.presentedPieces(board: board), position4.pieces)
        XCTAssertFalse(vm.canRedo)

        // Undo again, then play a new move -> bookmark preserved, retries incremented
        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(vm.canRedo)

        // Play UP after undo -> retries increases
        vm.model.nextComputerPlacedPiece = PlacedPiece(piece: .n2, square: board.toSquare(x: 2, y: 3))
        let beforeRetries = vm.model.gamePosition.retries
        vm.onSwipe(direction: .up)
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(vm.model.gamePosition.retries, beforeRetries + 1)
        XCTAssertEqual(vm.model.history.currentGame.shortRecord.bookmarks.count, 1)
        XCTAssertEqual(vm.model.history.currentGame.shortRecord.bookmarks.first?.plyNumber, position1.plyNumber)
    }

    @MainActor
    func testRestartAndSecondComputerMoveParity() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)

        vm.computerMove()
        try? await Task.sleep(nanoseconds: 30_000_000)
        vm.computerMove()
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertGreaterThan(vm.boardViews.blocks.count, 1)
        XCTAssertEqual(vm.model.history.currentGame.gamePlies[1].player, .computer)
        XCTAssertGreaterThan(vm.model.history.currentGame.gamePlies.size, 1)

        vm.onTryAgainClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(vm.boardViews.blocks.count, 1)
        XCTAssertEqual(vm.model.history.currentGame.gamePlies.lastPage.firstPlyNumber, 1)
        XCTAssertEqual(vm.model.gamePosition.pieces.compactMap { $0 }.count, 1)
        XCTAssertEqual(vm.model.history.currentGame.gamePlies.size, 1)

        vm.computerMove()
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertEqual(vm.model.gamePosition.pieces.compactMap { $0 }.count, 2)
        XCTAssertEqual(vm.model.history.currentGame.gamePlies.size, 2)
    }

    @MainActor
    func testHistoryRebookmarksAndSharedJsonParity() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)

        let game1 = await generateGame(viewModel: vm, expectedPliesCount: 7, bookmarkOnPly: 3)
        XCTAssertEqual(game1.shortRecord.bookmarks.count, 1)

        let game2 = await generateGame(viewModel: vm, expectedPliesCount: 5)
        XCTAssertNotEqual(game1.id, game2.id)

        guard let actualGame = vm.model.history.openGame(id: game1.id)?.load() else {
            XCTFail("Failed to reopen saved game \(game1.id)")
            return
        }
        XCTAssertEqual(game1.toLongString(), actualGame.toLongString())
        XCTAssertEqual(game1.score, actualGame.score)
        XCTAssertEqual(game1.shortRecord.bookmarks.count, actualGame.shortRecord.bookmarks.count)
        XCTAssertEqual(
            game1.toSharedJsonSequence().joined(separator: "\n"),
            actualGame.toSharedJsonSequence().joined(separator: "\n")
        )
        vm.model.composerPly(position: actualGame.shortRecord.finalPosition, isRedo: true)
        XCTAssertTrue(vm.canUndo)
        XCTAssertFalse(vm.canRedo)
    }

    @MainActor
    func testRetriesRestoredOnUndoAndRedo() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)
        _ = await generateGame(viewModel: vm, expectedPliesCount: 7, bookmarkOnPly: 3)

        // Undo 2 plies back to non-user-computer state, then make a new move -> retries == 1
        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)

        let allowed = PlyAndPosition.allowedRandomPly(position: vm.model.gamePosition)
        if let dir = allowed.ply.plyEnum.swipeDirection {
            vm.onSwipe(direction: dir)
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertEqual(vm.model.gamePosition.retries, 1)

        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        let redoPly = vm.model.history.currentGame.gamePlies[vm.model.history.redoPlyPointer]
        XCTAssertEqual(redoPly.retries, 1)
        XCTAssertEqual(vm.model.gamePosition.retries, 0)

        vm.onRedoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(vm.model.gamePosition.retries, 1)

        vm.onUndoClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(vm.model.gamePosition.retries, 0)
    }

    // MARK: - JSON Persistence, v1 Compatibility, and Bundled 7475-Ply game1.json (PersistenceTest, ParseGameRecordTest, LoadGameTest)

    func testParseV1SingleAndConcatenatedGameRecord() {
        let singleJson = """
        {"note":"","start":"2021-11-29T17:54:51+03:00","finalBoard":{"moveNumber":11,"pieces":[0,0,0,3,0,0,0,0,1,0,0,0,0,0,0,1],"score":8,"time":"2021-11-29T17:55:04+03:00","playedSeconds":17},"bookmarks":[{"moveNumber":9,"pieces":[0,0,2,2,0,0,0,0,0,0,0,0,1,0,0,0],"score":4,"time":"2021-11-29T17:55:04+03:00","playedSeconds":10}],"id":17,"type":"org.andstatus.game2048:GameRecord:1","playersMoves":[{"playerEnum":"computer","moveEnum":"place","seconds":0,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":3,"y":1}}}]},{"playerEnum":"user","moveEnum":"down","seconds":0,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":3,"y":1}},"destination":{"x":3,"y":3}}]},{"playerEnum":"computer","moveEnum":"place","seconds":0,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":1,"y":2}}}]},{"playerEnum":"user","moveEnum":"right","seconds":1,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":1,"y":2}},"destination":{"x":3,"y":2}}]},{"playerEnum":"computer","moveEnum":"place","seconds":1,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":2,"y":1}}}]},{"playerEnum":"user","moveEnum":"up","seconds":3,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":2,"y":1}},"destination":{"x":2,"y":0}},{"moveName":"merge","first":{"piece":1,"square":{"x":3,"y":2}},"second":{"piece":1,"square":{"x":3,"y":3}},"merged":{"piece":2,"square":{"x":3,"y":0}}}]},{"playerEnum":"computer","moveEnum":"place","seconds":3,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":1,"y":0}}}]},{"playerEnum":"user","moveEnum":"right","seconds":8,"moves":[{"moveName":"merge","first":{"piece":1,"square":{"x":2,"y":0}},"second":{"piece":1,"square":{"x":1,"y":0}},"merged":{"piece":2,"square":{"x":2,"y":0}}}]},{"playerEnum":"computer","moveEnum":"place","seconds":8,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":0,"y":3}}}]},{"playerEnum":"user","moveEnum":"right","seconds":10,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":0,"y":3}},"destination":{"x":3,"y":3}},{"moveName":"merge","first":{"piece":2,"square":{"x":3,"y":0}},"second":{"piece":2,"square":{"x":2,"y":0}},"merged":{"piece":3,"square":{"x":3,"y":0}}}]},{"playerEnum":"computer","moveEnum":"place","seconds":10,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":0,"y":2}}}]}]}
        """

        let concatenatedJson = """
        {"note":"","start":"2021-11-29T17:54:51+03:00","finalBoard":{"moveNumber":11,"pieces":[0,0,0,3,0,0,0,0,1,0,0,0,0,0,0,1],"score":8,"time":"2021-11-29T17:55:04+03:00","playedSeconds":17},"bookmarks":[{"moveNumber":9,"pieces":[0,0,2,2,0,0,0,0,0,0,0,0,1,0,0,0],"score":4,"time":"2021-11-29T17:55:04+03:00","playedSeconds":10}],"id":17,"type":"org.andstatus.game2048:GameRecord:1"}{"playerEnum":"computer","moveEnum":"place","seconds":0,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":3,"y":1}}}]}{"playerEnum":"user","moveEnum":"down","seconds":0,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":3,"y":1}},"destination":{"x":3,"y":3}}]}{"playerEnum":"computer","moveEnum":"place","seconds":0,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":1,"y":2}}}]}{"playerEnum":"user","moveEnum":"right","seconds":1,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":1,"y":2}},"destination":{"x":3,"y":2}}]}{"playerEnum":"computer","moveEnum":"place","seconds":1,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":2,"y":1}}}]}{"playerEnum":"user","moveEnum":"up","seconds":3,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":2,"y":1}},"destination":{"x":2,"y":0}},{"moveName":"merge","first":{"piece":1,"square":{"x":3,"y":2}},"second":{"piece":1,"square":{"x":3,"y":3}},"merged":{"piece":2,"square":{"x":3,"y":0}}}]}{"playerEnum":"computer","moveEnum":"place","seconds":3,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":1,"y":0}}}]}{"playerEnum":"user","moveEnum":"right","seconds":8,"moves":[{"moveName":"merge","first":{"piece":1,"square":{"x":2,"y":0}},"second":{"piece":1,"square":{"x":1,"y":0}},"merged":{"piece":2,"square":{"x":2,"y":0}}}]}{"playerEnum":"computer","moveEnum":"place","seconds":8,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":0,"y":3}}}]}{"playerEnum":"user","moveEnum":"right","seconds":10,"moves":[{"moveName":"one","first":{"piece":1,"square":{"x":0,"y":3}},"destination":{"x":3,"y":3}},{"moveName":"merge","first":{"piece":2,"square":{"x":3,"y":0}},"second":{"piece":2,"square":{"x":2,"y":0}},"merged":{"piece":3,"square":{"x":3,"y":0}}}]}{"playerEnum":"computer","moveEnum":"place","seconds":10,"moves":[{"moveName":"place","first":{"piece":1,"square":{"x":0,"y":2}}}]}
        """

        for (label, raw) in [("single", singleJson), ("concatenated", concatenatedJson)] {
            let ctx = makeContext()
            let history1 = History.load(context: ctx)
            let gameId = history1.idForNewGame()
            ctx.storage.set(ShortRecord.keyGameRecord(id: gameId), value: raw)

            let history2 = History.load(context: ctx)
            XCTAssertNotNil(history2.openGame(id: gameId), label)
            XCTAssertEqual(history2.currentGame.score, 8, label)
            XCTAssertEqual(history2.currentGame.shortRecord.bookmarks.count, 1, label)
            XCTAssertEqual(history2.currentGame.gamePlies.size, 11, label)
        }
    }

    func testPersistenceRoundTripZeroOneTwoPliesAndBundledGame1() throws {
        let ctx = makeContext()
        let history = History.load(context: ctx)
        let board = ctx.settings.defaultBoard

        for nPlies in [0, 1, 2] {
            var plies: [Ply] = []
            for idx in 0..<nPlies {
                let sq = idx == 1 ? board.toSquare(x: 2, y: 2) : board.toSquare(x: 1, y: 3)
                plies.append(Ply.computerPly(placedPiece: PlacedPiece(piece: .n2, square: sq), seconds: 0))
            }
            let shortRec = ShortRecord(
                context: ctx,
                board: board,
                note: "",
                id: history.idForNewGame(),
                start: Date(),
                finalPosition: GamePosition(board: board, plyNumber: nPlies),
                bookmarks: []
            )
            let record = GameRecord(shortRecord: shortRec, gamePlies: GamePlies.fromPlies(shortRecord: shortRec, plies: plies))
            let jsonText = record.toSharedJsonText()
            if nPlies > 0 {
                XCTAssertTrue(jsonText.contains("place"))
            } else {
                XCTAssertFalse(jsonText.contains("place"))
            }

            let importedId = history.idForNewGame()
            guard let imported = GameRecord.fromSharedJsonText(context: ctx, text: jsonText, newId: importedId) else {
                XCTFail("Failed to import nPlies=\(nPlies)")
                continue
            }
            imported.load().save()
            XCTAssertEqual(imported.gamePlies.size, nPlies)
            XCTAssertEqual(record.gamePlies.toLongString(), imported.gamePlies.toLongString())
        }

        // Load upstream bundled game1.json (7475 plies, ported from LoadGameTest.kt & PersistenceTest.kt)
        let bundle = Bundle(for: type(of: self))
        let url = try XCTUnwrap(bundle.url(forResource: "game1", withExtension: "json"), "Missing bundled game1.json")
        let game1Text = try String(contentsOf: url, encoding: .utf8)
        let gameId = history.idForNewGame()
        let loadedGame = try XCTUnwrap(GameRecord.fromSharedJsonText(context: ctx, text: game1Text, newId: gameId))
        loadedGame.load().save()
        let reopened = try XCTUnwrap(history.openGame(id: gameId)?.load())
        XCTAssertEqual(reopened.gamePlies.size, 7475)
        XCTAssertEqual(reopened.gamePlies[5001].seconds, 746)
        XCTAssertEqual(reopened.gamePlies[7475].seconds, 1700)
        XCTAssertEqual(reopened.score, 40276)
        XCTAssertEqual(reopened.shortRecord.bookmarks.count, 1)
        XCTAssertEqual(reopened.shortRecord.bookmarks.first?.plyNumber, 7085)
    }

    // MARK: - Multi-Page Eviction & Replay Tests (MultiPageTest.kt)

    func testLongGameReplaysAcrossEvictedPages() {
        let ctx = makeContext(pliesPageSize: 1000)
        let history = History.load(context: ctx)
        let lastPly = 7_001

        let game = history.openNewGame()
        let board = game.shortRecord.board
        let piece = PlacedPiece(piece: .n2, square: board.toSquare(x: 0, y: 0))
        for n in 1...lastPly {
            history.add(position: PlyAndPosition(
                ply: Ply.computerPly(placedPiece: piece, seconds: n),
                position: GamePosition(board: board, score: 4, plyNumber: n)
            ))
        }
        let gameId = game.id
        defer { history.deleteCurrent() }

        XCTAssertEqual(history.currentGame.gamePlies[1_000].seconds, 1_000)
        history.saveCurrent()

        let restored = History.load(context: ctx)
        XCTAssertNotNil(restored.openGame(id: gameId))

        for plyNumber in stride(from: lastPly, through: 2, by: -1) {
            XCTAssertEqual(restored.undo()?.seconds, plyNumber, "Undo at ply \(plyNumber)")
        }
        XCTAssertFalse(restored.canUndo())
        for plyNumber in 2...lastPly {
            XCTAssertEqual(restored.redo()?.seconds, plyNumber, "Redo at ply \(plyNumber)")
        }
        XCTAssertFalse(restored.canRedo())
    }

    func testReplayStopsAtMissingFirstPageWithoutMovingPointer() {
        let ctx = makeContext(pliesPageSize: 4)
        let history = History.load(context: ctx)
        let game = history.openNewGame()
        let board = game.shortRecord.board
        let piece = PlacedPiece(piece: .n2, square: board.toSquare(x: 0, y: 0))
        for n in 1...9 {
            history.add(position: PlyAndPosition(
                ply: Ply.computerPly(placedPiece: piece, seconds: n),
                position: GamePosition(board: board, score: 4, plyNumber: n)
            ))
        }
        let gameId = game.id
        defer { history.deleteCurrent() }

        history.saveCurrent()
        _ = ctx.pliesPageData.remove(gameId: gameId, pageNumber: 1)

        let restored = History(context: ctx)
        XCTAssertNotNil(restored.openGame(id: gameId))

        for plyNumber in stride(from: 9, through: 5, by: -1) {
            XCTAssertEqual(restored.undo()?.seconds, plyNumber)
        }
        XCTAssertFalse(restored.canUndo())
        XCTAssertNil(restored.undo())
        XCTAssertEqual(restored.redoPlyPointer, 5)
        XCTAssertEqual(restored.redo()?.seconds, 5)

        restored.redoPlyPointer = 1
        XCTAssertFalse(restored.canRedo())
        XCTAssertNil(restored.redo())
        XCTAssertEqual(restored.redoPlyPointer, 1)
    }

    func testMultiPageHeadersAndReloading() {
        let ctx = makeContext(pliesPageSize: 6)
        let history = History.load(context: ctx)
        let game = history.openNewGame()
        let board = game.shortRecord.board
        let piece = PlacedPiece(piece: .n2, square: board.toSquare(x: 0, y: 0))
        for n in 1...15 {
            history.add(position: PlyAndPosition(
                ply: Ply.computerPly(placedPiece: piece, seconds: n),
                position: GamePosition(board: board, score: 4, plyNumber: n)
            ))
        }
        let gameId = game.id
        defer { history.deleteCurrent() }
        history.saveCurrent()

        let headJson = ctx.storage.getOrNull("pliesHead\(gameId)")
        XCTAssertNotNil(headJson)
        let headers = (try? JSONSerialization.jsonObject(with: Data((headJson ?? "").utf8), options: [])) as? [Any]
        XCTAssertEqual(headers?.count, 3)

        let reopened = history.openGame(id: gameId)?.load()
        XCTAssertEqual(reopened?.gamePlies.lastPage.pageNumber, 3)
        XCTAssertEqual(reopened?.gamePlies.size, 15)
    }

    // MARK: - SequenceLineReader Exact Upstream Tests (SequenceLineReaderTest.kt)

    func testSequenceLineReaderAllCases() {
        let header1 = #"{"note":"","start":"2022-03-04T21:30:43+03:00","finalBoard":{"plyNumber":1,"pieces":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"score":0,"time":"2022-03-04T21:30:43+03:00","playedSeconds":0},"bookmarks":[],"id":33,"type":"org.andstatus.game2048:GameRecord:2"}"#
        let plies1 = #"{"seconds":0,"moves":[{"move":"place","first":{"piece":1,"square":{"x":1,"y":3}}}]}"#

        // oneLineOneSequenceElement
        do {
            let r = SequenceLineReader(sequence: [header1 + plies1])
            XCTAssertEqual(r.readLine(), header1 + plies1)
            XCTAssertFalse(r.hasMore)
            XCTAssertNil(r.readLine())
        }
        do {
            let r = SequenceLineReader(sequence: [header1 + plies1])
            XCTAssertNotNil(r.readNextJsonObject())
            XCTAssertNotNil(r.readNextJsonObject())
        }

        // oneLineTwoSequenceElements
        do {
            let r = SequenceLineReader(sequence: [header1, plies1])
            XCTAssertEqual(r.readLine(), header1 + plies1)
            XCTAssertFalse(r.hasMore)
            XCTAssertNil(r.readLine())
        }
        do {
            let r = SequenceLineReader(sequence: [header1, plies1])
            XCTAssertNotNil(r.readNextJsonObject())
            XCTAssertNotNil(r.readNextJsonObject())
        }

        // twoLinesOneSequenceElement
        let twoLineCases: [[String]] = [
            [header1 + "\n" + plies1],
            [header1 + "\r\n" + plies1],
            [header1 + "\r\n" + plies1 + "\n"]
        ]
        for seq in twoLineCases {
            let r = SequenceLineReader(sequence: seq)
            XCTAssertEqual(r.readLine(), header1)
            XCTAssertTrue(r.hasMore)
            r.unRead()
            XCTAssertEqual(r.readLine(), header1)
            XCTAssertTrue(r.hasMore)
            XCTAssertEqual(r.readLine(), plies1)
            XCTAssertNil(r.readLine())

            let r2 = SequenceLineReader(sequence: seq)
            XCTAssertNotNil(r2.readNextJsonObject())
            XCTAssertTrue(r2.hasMore)
            XCTAssertNotNil(r2.readNextJsonObject())
            r2.unRead()
            XCTAssertNotNil(r2.readNextJsonObject())
        }

        // twoLinesTwoSequenceElements
        let twoByTwo: [[String]] = [
            [header1 + "\n", plies1],
            [header1, "\n" + plies1],
            [header1 + "\r\n", plies1],
            [header1 + "\r", "\n" + plies1],
            [header1, "\r\n" + plies1]
        ]
        for seq in twoByTwo {
            let r = SequenceLineReader(sequence: seq)
            XCTAssertEqual(r.readLine(), header1)
            XCTAssertTrue(r.hasMore)
            r.unRead()
            XCTAssertEqual(r.readLine(), header1)
            XCTAssertTrue(r.hasMore)
            XCTAssertEqual(r.readLine(), plies1)
            XCTAssertNil(r.readLine())
        }

        // twoLinesThreeSequenceElements (with trailing whitespace)
        let threeElem: [[String]] = [
            [header1 + "\n", plies1, "\r"],
            [header1, "\n" + plies1, "  \n"],
            [header1 + "\r\n", plies1, "  \n  "],
            [header1 + "\r", "\n" + plies1, "  "],
            [header1, "\r\n" + plies1, " \n  \n "]
        ]
        for seq in threeElem {
            let r = SequenceLineReader(sequence: seq)
            XCTAssertEqual(r.readLine(), header1)
            XCTAssertEqual(r.readLine(), plies1)
            XCTAssertNil(r.readLine())
        }
    }
}
