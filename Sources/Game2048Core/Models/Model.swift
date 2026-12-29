// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Core game state coordinator between `History`, `GamePosition`, `GameMode`, and move generation.
public final class Model {
    public let history: History
    public let context: GameContext
    public private(set) var gamePosition: GamePosition

    /// Optional pre-selected piece for the next computer move (used by MovesTest and UI stepping).
    public var nextComputerPlacedPiece: PlacedPiece?

    public init(history: History) {
        self.history = history
        self.context = history.context
        self.gamePosition = GamePosition(board: context.settings.defaultBoard)
        if !history.currentGame.isEmpty {
            self.gamePosition = history.currentGame.shortRecord.finalPosition.copy()
        }
    }

    public var moveNumber: Int { gamePosition.moveNumber }

    public var isBookmarked: Bool {
        history.currentGame.shortRecord.bookmarks.contains {
            $0.plyNumber == gamePosition.plyNumber
        }
    }

    public var gameClock: GameClock { gamePosition.gameClock }
    public var bestScore: Int { history.bestScore }
    public var score: Int { gamePosition.score }
    public var retries: Int { gamePosition.retries }
    public var gameMode: GameMode { history.gameMode }

    @discardableResult
    public func gotoBookmark(position: GamePosition) -> [Ply] {
        gameMode.modeEnum = .watch
        history.gotoBookmark(position: position)
        return composerPly(position: position, isRedo: true)
    }

    @discardableResult
    public func composerPly(position: GamePosition, isRedo: Bool = false) -> [Ply] {
        update(gamePosition.composerPly(position: position, isRedo: isRedo), isRedo: isRedo)
    }

    public func createBookmark() {
        history.createBookmark(gamePosition: gamePosition)
        history.saveCurrent()
    }

    public func deleteBookmark() {
        history.deleteBookmark(gamePosition: gamePosition)
        history.saveCurrent()
    }

    @discardableResult
    public func tryAgain() -> [Ply] {
        let newGame = history.openNewGame()
        let startPos = newGame.shortRecord.finalPosition
        return composerPly(position: startPos, isRedo: false) + [Ply.delay()] + randomComputerMove()
    }

    @discardableResult
    public func openGame(id: Int) -> [Ply] {
        guard history.openGame(id: id) != nil else { return [] }
        return redoToCurrent()
    }

    public func pauseGame() {
        if !gameClock.started { return }
        gameClock.stop()
        switch gameMode.modeEnum {
        case .play, .aiPlay:
            gameMode.modeEnum = .play
        default:
            gameMode.modeEnum = .watch
        }
        history.saveCurrent()
    }

    public func canUndo() -> Bool {
        history.canUndo()
    }

    @discardableResult
    public func undo() -> [Ply] {
        guard let ply = history.undo() else { return [] }
        return update(gamePosition.playReversed(ply: ply), isRedo: true)
    }

    @discardableResult
    public func undoToStart() -> [Ply] {
        history.redoPlyPointer = 1
        return composerPly(position: gamePosition.newEmpty(), isRedo: true)
    }

    public func canRedo() -> Bool {
        history.canRedo()
    }

    @discardableResult
    public func redo() -> [Ply] {
        guard let ply = history.redo() else { return [] }
        return update(gamePosition.play(ply: ply, isRedo: true), isRedo: true)
    }

    @discardableResult
    public func redoToCurrent() -> [Ply] {
        let game = history.currentGame
        history.redoPlyPointer = 0
        return composerPly(position: game.shortRecord.finalPosition, isRedo: true)
    }

    @discardableResult
    public func randomComputerMove() -> [Ply] {
        let result: PlyAndPosition
        if let prePlaced = nextComputerPlacedPiece {
            nextComputerPlacedPiece = nil
            result = gamePosition.computerPly(placedPiece: prePlaced)
        } else {
            result = gamePosition.randomComputerPly()
        }
        return update(result, isRedo: false)
    }

    @discardableResult
    public func computerMove(placedPiece: PlacedPiece) -> [Ply] {
        update(gamePosition.computerPly(placedPiece: placedPiece), isRedo: false)
    }

    @discardableResult
    public func userMove(plyEnum: PlyEnum) -> [Ply] {
        update(gamePosition.userPly(plyEnum: plyEnum, prevAttempt: history.plyToRedo), isRedo: false)
    }

    private func update(_ result: PlyAndPosition, isRedo: Bool = false) -> [Ply] {
        if result.ply.isEmpty { return [] }
        if !isRedo {
            history.add(position: result)
        }
        if gameMode.isPlaying {
            gameClock.start()
        }
        gamePosition = result.position
        return [result.ply]
    }

    public func noMoreMoves() -> Bool {
        gamePosition.noMoreMoves()
    }
}
