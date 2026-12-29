// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import XCTest
@testable import Game2048Core

final class AiAndRulesTests: XCTestCase {

    private func makeContext(
        boardSize: BoardSizeEnum = .size4,
        aiAlgorithm: AiAlgorithm = .random
    ) -> GameContext {
        var settings = Settings.default
        settings.boardSize = boardSize
        settings.aiAlgorithm = aiAlgorithm
        return GameContext(storage: InMemoryStorage(), settings: settings)
    }

    // MARK: - Board Rules & Merges (including resulting-tile-merge and no-block-move options)

    func testMergeCannotMergeTwiceInOneMoveByDefault() {
        let ctx = makeContext(boardSize: .size4)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board)
        pos[board.toSquare(x: 3, y: 0)] = .n2
        pos[board.toSquare(x: 2, y: 0)] = .n2
        pos[board.toSquare(x: 1, y: 0)] = .n2
        pos[board.toSquare(x: 0, y: 0)] = .n2

        let moved = pos.userPly(plyEnum: .left)
        XCTAssertTrue(moved.ply.isNotEmpty)
        // Resulting row: 4, 4, nil, nil; score +8
        XCTAssertEqual(moved.position[board.toSquare(x: 0, y: 0)], .n4)
        XCTAssertEqual(moved.position[board.toSquare(x: 1, y: 0)], .n4)
        XCTAssertNil(moved.position[board.toSquare(x: 2, y: 0)])
        XCTAssertNil(moved.position[board.toSquare(x: 3, y: 0)])
        XCTAssertEqual(moved.position.score, 8)
    }

    func testAllowResultingTileToMergeRule() {
        var settings = Settings.default
        settings.allowResultingTileToMerge = true
        settings.boardSize = .size4
        let ctx = GameContext(storage: InMemoryStorage(), settings: settings)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board)
        // Row [2, 2, 4, nil] moving left: 2+2 -> 4, then resulting 4 immediately merges with 4 -> 8
        pos[board.toSquare(x: 0, y: 0)] = .n2
        pos[board.toSquare(x: 1, y: 0)] = .n2
        pos[board.toSquare(x: 2, y: 0)] = .n4

        let moved = pos.userPly(plyEnum: .left)
        XCTAssertEqual(moved.position[board.toSquare(x: 0, y: 0)], .n8)
        XCTAssertNil(moved.position[board.toSquare(x: 1, y: 0)])
        XCTAssertEqual(moved.position.score, 12)
    }

    func testAllowUsersMoveWithoutBlockMoves() {
        var settings = Settings.default
        settings.allowUsersMoveWithoutBlockMoves = false
        let ctx1 = GameContext(storage: InMemoryStorage(), settings: settings)
        let board1 = ctx1.settings.defaultBoard
        let pos1 = GamePosition(board: board1)
        pos1[board1.toSquare(x: 0, y: 0)] = .n2
        XCTAssertTrue(pos1.userPly(plyEnum: .left).ply.isEmpty)

        settings.allowUsersMoveWithoutBlockMoves = true
        let ctx2 = GameContext(storage: InMemoryStorage(), settings: settings)
        let board2 = ctx2.settings.defaultBoard
        let pos2 = GamePosition(board: board2)
        pos2[board2.toSquare(x: 0, y: 0)] = .n2
        XCTAssertFalse(pos2.userPly(plyEnum: .left).ply.isEmpty)
    }

    func testNoMoreMovesDetection() {
        let ctx = makeContext(boardSize: .size3)
        let board = ctx.settings.defaultBoard
        let pieces3x3: [Piece?] = [
            .n2, .n4, .n2,
            .n4, .n2, .n4,
            .n2, .n4, .n2
        ]
        let stuck = GamePosition(board: board, pieces: pieces3x3)
        XCTAssertTrue(stuck.noMoreMoves())

        var almostStuck = pieces3x3
        almostStuck[8] = .n4
        let playable = GamePosition(board: board, pieces: almostStuck)
        XCTAssertFalse(playable.noMoreMoves())
    }

    func testAllBoardSizesPlayable() {
        for size in BoardSizeEnum.allCases {
            let ctx = makeContext(boardSize: size)
            let board = ctx.settings.defaultBoard
            XCTAssertEqual(board.size, size.width * size.height)
            let pos = GamePosition(board: board)
            let moved1 = pos.computerPly(placedPiece: PlacedPiece(piece: .n2, square: board.toSquare(x: size.width - 1, y: size.height - 1)))
            XCTAssertEqual(moved1.position.freeCount(), size.size - 1)
            let moved2 = moved1.position.userPly(plyEnum: .left)
            XCTAssertTrue(moved2.ply.isNotEmpty)
            XCTAssertEqual(moved2.position[board.toSquare(x: 0, y: size.height - 1)], .n2)
        }
    }

    func testGameOverAfterFullBoardWithoutMerges() {
        let ctx = makeContext(boardSize: .size3)
        let board = ctx.settings.defaultBoard
        let pieces3x3: [Piece?] = [
            .n2, .n4, .n2,
            .n4, .n2, .n4,
            .n2, .n4, .n2
        ]
        let pos = GamePosition(board: board, pieces: pieces3x3)
        for dir in PlyEnum.userPlies {
            XCTAssertTrue(pos.userPly(plyEnum: dir).ply.isEmpty)
        }
        let moved = pos.computerPly(placedPiece: PlacedPiece(piece: .n8, square: board.toSquare(x: 0, y: 0)))
        XCTAssertTrue(moved.ply.isNotEmpty)
        XCTAssertTrue(moved.position.noMoreMoves())
    }

    // MARK: - AI Player Tests (ported from AiPlayerTest.kt)

    func testAiMaxScoreOfOneMovePicksHighestImmediateScore() {
        let ctx = makeContext(boardSize: .size4, aiAlgorithm: .maxScoreOfOneMove)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board)
        pos[board.toSquare(x: 0, y: 0)] = .n2
        pos[board.toSquare(x: 1, y: 0)] = .n2
        pos[board.toSquare(x: 0, y: 1)] = .n8
        pos[board.toSquare(x: 1, y: 1)] = .n8

        let ai = AiPlayer(context: ctx)
        let result = ai.calcNextPly(position: pos)
        XCTAssertFalse(result.isEmpty)
        // Left merges both rows: 2+2=4 and 8+8=16 -> 20 points (vertical moves only merge 1 row)
        XCTAssertEqual(result.plyEnum, .left)
        XCTAssertEqual(result.moreScore, 20)
        XCTAssertTrue(result.initialPosition === pos)
    }

    func testAiMaxScoreOfOneMoveReturnsEmptyWhenStuck() {
        let ctx = makeContext(boardSize: .size3, aiAlgorithm: .maxScoreOfOneMove)
        let board = ctx.settings.defaultBoard
        let stuck = GamePosition(board: board, pieces: [
            .n2, .n4, .n2,
            .n4, .n2, .n4,
            .n2, .n4, .n2
        ])
        let ai = AiPlayer(context: ctx)
        let result = ai.calcNextPly(position: stuck)
        XCTAssertTrue(result.isEmpty)
    }

    func testAllFiveAiAlgorithmsReturnValidMovesOnMultipleBoardSizes() async {
        let sizes: [BoardSizeEnum] = [.size4, .size5, .size8]
        for size in sizes {
            for algorithm in AiAlgorithm.allCases {
                let ctx = makeContext(boardSize: size, aiAlgorithm: algorithm)
                let board = ctx.settings.defaultBoard
                let pos = GamePosition(board: board)
                pos[board.toSquare(x: 1, y: 1)] = .n2
                pos[board.toSquare(x: 2, y: 2)] = .n4
                pos[board.toSquare(x: 0, y: size.height - 1)] = .n2

                // Cap long searches with short override for test speed while still exercising search loops
                let shortOverride: Double? = (algorithm == .longestRandomPlay || algorithm == .maxEmptyBlocksOfNMoves || algorithm == .maxScoreOfNMoves) ? 0.25 : nil
                let ai = AiPlayer(context: ctx, maxSecondsOverride: shortOverride)
                let result = await ai.calcNextPlyAsync(position: pos)
                XCTAssertFalse(result.isEmpty, "No move from \(algorithm) on \(size)")
                XCTAssertFalse(pos.userPly(plyEnum: result.plyEnum).ply.isEmpty, "Invalid move from \(algorithm) on \(size)")
                XCTAssertTrue(result.initialPosition === pos)
            }
        }
    }

    func testLongestRandomPlayScoresAbove100FromAdvancedBoard() async {
        let ctx = makeContext(boardSize: .size4, aiAlgorithm: .longestRandomPlay)
        let board = ctx.settings.defaultBoard
        let pos = GamePosition(board: board)
        // Mid-game board with 256/512 tiles that allows deep rollouts
        pos[board.toSquare(x: 0, y: 0)] = .n128
        pos[board.toSquare(x: 1, y: 0)] = .n128
        pos[board.toSquare(x: 2, y: 0)] = .n64
        pos[board.toSquare(x: 3, y: 0)] = .n32
        pos[board.toSquare(x: 0, y: 1)] = .n64
        pos[board.toSquare(x: 1, y: 1)] = .n32
        pos[board.toSquare(x: 2, y: 1)] = .n16
        pos[board.toSquare(x: 3, y: 1)] = .n8
        pos[board.toSquare(x: 0, y: 2)] = .n32
        pos[board.toSquare(x: 1, y: 2)] = .n16
        pos[board.toSquare(x: 2, y: 2)] = .n8
        pos[board.toSquare(x: 3, y: 2)] = .n4
        pos[board.toSquare(x: 0, y: 3)] = .n16
        pos[board.toSquare(x: 1, y: 3)] = .n8
        pos[board.toSquare(x: 2, y: 3)] = .n4
        pos[board.toSquare(x: 3, y: 3)] = .n2

        let ai = AiPlayer(context: ctx, maxSecondsOverride: 1.0)
        let result = ai.calcNextPly(position: pos)
        XCTAssertFalse(result.isEmpty)
        XCTAssertGreaterThan(result.maxPosition.score, 100, "\(result)")
    }

    // MARK: - Watch / Auto-Replay Stop Tests (AutomationTest.kt)

    @MainActor
    func testStopDuringReplayPreventsAnotherMove() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)
        vm.model.gameMode.modeEnum = .play
        await vm.performPresent { vm.model.tryAgain() }

        for _ in 0..<7 {
            let allowed = PlyAndPosition.allowedRandomPly(position: vm.model.gamePosition)
            if let dir = allowed.ply.plyEnum.swipeDirection {
                vm.onSwipe(direction: dir)
                try? await Task.sleep(nanoseconds: 15_000_000)
            }
        }
        vm.onPauseClick()
        try? await Task.sleep(nanoseconds: 20_000_000)

        XCTAssertTrue(vm.canUndo)
        vm.onBackwardsClick()
        try? await Task.sleep(nanoseconds: 20_000_000)
        vm.onStopClick()
        try? await Task.sleep(nanoseconds: 80_000_000)

        XCTAssertEqual(vm.gameModeSnapshot.modeEnum, .watch)
        XCTAssertFalse(vm.isPresenting)
    }

    @MainActor
    func testAiStartAndStopUpdatesAppBarAndMode() async {
        let ctx = makeContext(aiAlgorithm: .random)
        let vm = Game2048ViewModel(context: ctx)
        vm.onTryAgainClick()
        try? await Task.sleep(nanoseconds: 50_000_000)

        vm.onNoMagicClick()
        XCTAssertTrue(vm.model.gameMode.aiEnabled)
        XCTAssertTrue(vm.appBarButtons.contains(.aiOn))
        XCTAssertTrue(vm.appBarButtons.contains(.aiStart))

        vm.onAiStartClick()
        try? await Task.sleep(nanoseconds: 120_000_000)
        XCTAssertTrue(vm.appBarButtons.contains(.aiStop) || vm.gameModeSnapshot.modeEnum == .aiPlay || vm.moveNumber >= 2)

        vm.onAiStopClick()
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(vm.gameModeSnapshot.modeEnum, .play)

        vm.onMagicClick()
        XCTAssertFalse(vm.model.gameMode.aiEnabled)
        XCTAssertTrue(vm.appBarButtons.contains(.aiOff))
    }

    @MainActor
    func testBoardResizeChangesBoardSizeAndKeepsAiModes() async {
        let ctx = makeContext(boardSize: .size4)
        let vm = Game2048ViewModel(context: ctx)
        vm.onTryAgainClick()
        try? await Task.sleep(nanoseconds: 50_000_000)

        vm.onSelectBoardSize(.size5)
        XCTAssertEqual(vm.boardSize, .size5)
        XCTAssertEqual(vm.model.gamePosition.board.boardSize, .size5)
        XCTAssertEqual(vm.model.gamePosition.board.size, 25)

        vm.openSelectAiAlgorithm()
        vm.onAiAlgorithmSelect(.maxEmptyBlocksOfNMoves)
        XCTAssertEqual(ctx.settings.aiAlgorithm, .maxEmptyBlocksOfNMoves)
        XCTAssertEqual(vm.activeSheet, .none)
    }

    // MARK: - Bookmarks Navigation & Deletion

    @MainActor
    func testBookmarkJumpAndDeletion() async {
        let ctx = makeContext()
        let vm = Game2048ViewModel(context: ctx)
        vm.onTryAgainClick()
        try? await Task.sleep(nanoseconds: 50_000_000)

        // Make 3 moves
        for _ in 0..<3 {
            let allowed = PlyAndPosition.allowedRandomPly(position: vm.model.gamePosition)
            if let dir = allowed.ply.plyEnum.swipeDirection {
                vm.onSwipe(direction: dir)
                try? await Task.sleep(nanoseconds: 25_000_000)
            }
        }
        vm.onPauseClick()
        try? await Task.sleep(nanoseconds: 20_000_000)
        vm.onBookmarkClick()
        try? await Task.sleep(nanoseconds: 20_000_000)
        XCTAssertTrue(vm.isBookmarked)
        let bookmarkPly = vm.gamePosition.plyNumber

        // Move again to advance beyond bookmark
        let allowed2 = PlyAndPosition.allowedRandomPly(position: vm.model.gamePosition)
        if let dir = allowed2.ply.plyEnum.swipeDirection {
            vm.onSwipe(direction: dir)
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
        XCTAssertGreaterThan(vm.gamePosition.plyNumber, bookmarkPly)

        // Jump back to bookmark
        if let mark = vm.bookmarks.first {
            vm.onGoToBookmarkClick(position: mark)
            try? await Task.sleep(nanoseconds: 80_000_000)
            XCTAssertEqual(vm.gamePosition.plyNumber, bookmarkPly)
            XCTAssertTrue(vm.isBookmarked)
        }

        // Delete bookmark
        vm.onBookmarkedClick()
        try? await Task.sleep(nanoseconds: 30_000_000)
        XCTAssertFalse(vm.isBookmarked)
        XCTAssertTrue(vm.bookmarks.isEmpty)
    }
}
