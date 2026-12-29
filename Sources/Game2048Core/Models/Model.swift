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
        gamePosition.composerPly(position: position, isRedo: isRedo).update(isRedo: isRedo)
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
        return composerPly(position: startPos, isRedo: false) + Ply.delay() + randomComputerMove()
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
        return gamePosition.playReversed(ply: ply).update(isRedo: true)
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
        return gamePosition.play(ply: ply, isRedo: true).update(isRedo: true)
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
        return result.update(isRedo: false)
    }

    @discardableResult
    public func computerMove(placedPiece: PlacedPiece) -> [Ply] {
        gamePosition.computerPly(placedPiece: placedPiece).update(isRedo: false)
    }

    @discardableResult
    public func userMove(plyEnum: PlyEnum) -> [Ply] {
        gamePosition.userPly(plyEnum: plyEnum, prevAttempt: history.plyToRedo).update(isRedo: false)
    }

    private func PlyAndPosition.update(isRedo: Bool = false) -> [Ply] {
        if ply.isEmpty { return [] }
        if !isRedo {
            history.add(position: self)
        }
        if gameMode.isPlaying {
            gameClock.start()
        }
        gamePosition = self.position
        return [ply]
    }

    public func noMoreMoves() -> Bool {
        gamePosition.noMoreMoves()
    }
}
