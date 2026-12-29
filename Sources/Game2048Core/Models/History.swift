// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public let keyGameMode = "gameMode"

/// Manages recent games, current game lifecycle, bookmarks, undo/redo pointers, retries, and per-board best scores.
public final class History {
    public let context: GameContext
    private let stubGame: GameRecord
    public private(set) var recentGames: [ShortRecord] = []
    public private(set) var currentGame: GameRecord
    private var bestScoreStored: Int = 0

    /// 0 means the redo pointer is turned off (at current head).
    public var redoPlyPointer: Int = 0

    public let gameMode: GameMode

    public var bestScore: Int {
        max(currentGame.score, bestScoreStored)
    }

    public init(context: GameContext) {
        self.context = context
        self.stubGame = GameRecord.newEmpty(context: context, id: Settings.stubGameId).load()
        self.currentGame = stubGame
        self.gameMode = GameMode()
        let storedMode = GameModeEnum.fromId(context.storage.getOrNull(keyGameMode) ?? "")
        switch storedMode {
        case .aiPlay, .play:
            self.gameMode.modeEnum = .play
        default:
            self.gameMode.modeEnum = .watch
        }
    }

    public static func load(context: GameContext) -> History {
        let history = History(context: context)
        if let gameId = context.currentGameId {
            _ = history.openGame(id: gameId)
        }
        history.loadRecentGames()
        return history
    }

    @discardableResult
    private func ensureRecentGames() -> History {
        if recentGames.isEmpty {
            loadRecentGames()
        }
        return self
    }

    @discardableResult
    public func loadRecentGames() -> History {
        var list: [ShortRecord] = []
        for id in context.settings.gameIdsRange {
            if let record = ShortRecord.fromId(context: context, id: id) {
                list.append(record)
            }
        }
        recentGames = list
        return self
    }

    public func openNewGame() -> GameRecord {
        let id = idForNewGame()
        let game = GameRecord.newEmpty(context: context, id: id).load()
        guard let opened = openGameRecord(gameIn: game, id: id) else {
            fatalError("Failed to open new game")
        }
        return opened
    }

    public func openGame(id: Int) -> GameRecord? {
        if currentGame.id == id {
            return currentGame
        }
        guard let game = GameRecord.fromId(context: context, id: id) else {
            return nil
        }
        return openGameRecord(gameIn: game, id: id)
    }

    public func openGameRecord(gameIn: GameRecord?, id: Int) -> GameRecord? {
        guard let game = gameIn else { return nil }
        if game.id != id {
            game.id = id
        }
        currentGame = game
        context.storage.set(Settings.keyCurrentGameId, value: String(game.id))
        bestScoreStored = context.storage.getInt(game.boardSize.keyBest, defaultValue: 0)
        saveBestScore(game: game)
        gameMode.modeEnum = game.shortRecord.finalPosition.noMoreMoves() ? .watch : .play
        return game
    }

    public func saveCurrent() {
        context.storage.set(keyGameMode, value: gameMode.modeEnum.id)
        let game = currentGame
        guard game.canBeSaved else { return }
        saveBestScore(game: game)
        game.save()
        context.storage.set(Settings.keyCurrentGameId, value: String(game.id))
        loadRecentGames()
    }

    private func saveBestScore(game: GameRecord) {
        let score = game.score
        if bestScoreStored < score {
            context.storage.set(game.boardSize.keyBest, value: String(score))
            bestScoreStored = score
        }
    }

    public func idForNewGame() -> Int {
        ensureRecentGames()
        let id = idToDelete() ?? unusedGameId()
        deleteGame(id: id)
        return id
    }

    private func idToDelete() -> Int? {
        guard recentGames.count > context.settings.maxOlderGames else { return nil }
        let keepAfter = Date().addingTimeInterval(-7 * 24 * 3600)
        let olderGames = recentGames.filter { rec in
            !(rec.finalPosition.startingDateTime >= keepAfter || rec.id == currentGame.id)
        }
        if olderGames.count > 20 {
            return olderGames.min { $0.finalPosition.score < $1.finalPosition.score }?.id
        }
        if recentGames.count >= context.settings.gameIdsRange.upperBound - 1 {
            return recentGames.min { $0.finalPosition.score < $1.finalPosition.score }?.id
        }
        return nil
    }

    private func unusedGameId() -> Int {
        let candidates = context.settings.gameIdsRange.filter { $0 != currentGame.id }
        if let unused = candidates.first(where: { id in !recentGames.contains { $0.id == id } }) {
            return unused
        }
        return recentGames
            .filter { $0.id != currentGame.id }
            .min { $0.finalPosition.startingDateTime < $1.finalPosition.startingDateTime }?
            .id ?? 1
    }

    public func deleteCurrent() {
        deleteGame(id: currentGame.id)
    }

    private func deleteGame(id: Int) {
        recentGames.removeAll { $0.id == id }
        if currentGame.id == id {
            currentGame = latestOtherGame(notTheId: id) ?? stubGame
        }
        GameRecord.delete(context: context, id: id)
    }

    private func latestOtherGame(notTheId: Int) -> GameRecord? {
        recentGames
            .filter { $0.id != notTheId }
            .max { $0.finalPosition.startingDateTime < $1.finalPosition.startingDateTime }
            .map { GameRecord.makeGameRecord(short: $0) }
    }

    public var plyToRedo: Ply? {
        currentGame.gamePlies.getOrNull(redoPlyPointer)
    }

    public func add(position: PlyAndPosition) {
        let game = currentGame
        if position.ply.plyEnum == .load {
            currentGame = game.replayedAtPosition(position: position.position)
        } else {
            let bookmarksNew: [GamePosition]
            if redoPlyPointer < 1 {
                bookmarksNew = game.shortRecord.bookmarks
            } else if redoPlyPointer == 1 {
                bookmarksNew = []
            } else {
                bookmarksNew = game.shortRecord.bookmarks.filter { $0.plyNumber < redoPlyPointer }
            }

            let gamePliesNew: GamePlies
            if redoPlyPointer < 1 {
                gamePliesNew = game.gamePlies.appending(position.ply)
            } else if redoPlyPointer == 1 {
                gamePliesNew = GamePlies.fromPlies(shortRecord: game.shortRecord, plies: []).appending(position.ply)
            } else {
                gamePliesNew = game.gamePlies.take(redoPlyPointer - 1).appending(position.ply)
            }

            let shortNew = ShortRecord(
                context: context,
                board: game.shortRecord.board,
                note: game.shortRecord.note,
                id: game.shortRecord.id,
                start: game.shortRecord.start,
                finalPosition: position.position,
                bookmarks: bookmarksNew
            )
            currentGame = GameRecord(shortRecord: shortNew, gamePlies: gamePliesNew)
        }
        redoPlyPointer = 0
    }

    public func createBookmark(gamePosition: GamePosition) {
        let game = currentGame
        let updatedBookmarks = game.shortRecord.bookmarks.filter { $0.plyNumber != gamePosition.plyNumber } + [gamePosition.copy()]
        let shortNew = ShortRecord(
            context: context,
            board: game.shortRecord.board,
            note: game.shortRecord.note,
            id: game.shortRecord.id,
            start: game.shortRecord.start,
            finalPosition: game.shortRecord.finalPosition,
            bookmarks: updatedBookmarks
        )
        currentGame = GameRecord(shortRecord: shortNew, gamePlies: game.gamePlies)
    }

    public func deleteBookmark(gamePosition: GamePosition) {
        let game = currentGame
        let updatedBookmarks = game.shortRecord.bookmarks.filter { $0.plyNumber != gamePosition.plyNumber }
        let shortNew = ShortRecord(
            context: context,
            board: game.shortRecord.board,
            note: game.shortRecord.note,
            id: game.shortRecord.id,
            start: game.shortRecord.start,
            finalPosition: game.shortRecord.finalPosition,
            bookmarks: updatedBookmarks
        )
        currentGame = GameRecord(shortRecord: shortNew, gamePlies: game.gamePlies)
    }

    public func canUndo() -> Bool {
        return previousPly(plies: currentGame.gamePlies) != nil
    }

    public func undo() -> Ply? {
        let plies = currentGame.gamePlies
        guard let ply = previousPly(plies: plies) else { return nil }
        redoPlyPointer = previousPlyNumber(plies: plies)
        return ply
    }

    private func previousPlyNumber(plies: GamePlies) -> Int {
        redoPlyPointer < 1 ? plies.size : redoPlyPointer - 1
    }

    private func previousPly(plies: GamePlies) -> Ply? {
        if !context.settings.allowUndo || (redoPlyPointer >= 1 && redoPlyPointer <= 2) || plies.size <= 1 {
            return nil
        }
        let prevNum = previousPlyNumber(plies: plies)
        guard let ply = plies.getOrNull(prevNum) else { return nil }
        if redoPlyPointer > 2 || ply.player == .computer {
            return ply
        }
        return nil
    }

    public func canRedo() -> Bool {
        plyToRedo != nil
    }

    public func redo() -> Ply? {
        let plies = currentGame.gamePlies
        if redoPlyPointer < 0 || redoPlyPointer > plies.size {
            redoPlyPointer = 0
        }
        guard let ply = plies.getOrNull(redoPlyPointer) else { return nil }
        if redoPlyPointer < plies.size {
            redoPlyPointer += 1
        } else {
            redoPlyPointer = 0
        }
        return ply
    }

    public func gotoBookmark(position: GamePosition) {
        let game = currentGame
        if position.plyNumber >= game.shortRecord.finalPosition.plyNumber {
            redoPlyPointer = 0
        } else {
            redoPlyPointer = position.plyNumber + 1
        }
    }
}
