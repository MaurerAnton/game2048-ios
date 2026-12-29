// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Complete game record consisting of summary metadata (`ShortRecord`) and move log (`GamePlies`).
public final class GameRecord {
    public let shortRecord: ShortRecord
    public let gamePlies: GamePlies

    public init(shortRecord: ShortRecord, gamePlies: GamePlies) {
        self.shortRecord = shortRecord
        self.gamePlies = gamePlies
    }

    public var boardSize: BoardSizeEnum { shortRecord.board.boardSize }
    public var id: Int {
        get { shortRecord.id }
        set { shortRecord.id = newValue }
    }
    public var score: Int { shortRecord.finalPosition.score }
    public var canBeSaved: Bool { score > 0 }
    public var isEmpty: Bool { shortRecord.finalPosition.placedPieces().isEmpty }
    public var isReady: Bool { gamePlies.isReady }

    public func save() {
        if shortRecord.isStub { return }
        shortRecord.save()
        gamePlies.save()
    }

    @discardableResult
    public func load() -> GameRecord {
        gamePlies.load()
        return self
    }

    public func toSharedJsonSequence() -> [String] {
        var lines = [shortRecord.toSharedJson()]
        lines.append(contentsOf: gamePlies.toSharedJsonSequence())
        return lines
    }

    public func toSharedJsonText() -> String {
        toSharedJsonSequence().joined(separator: "\n") + "\n"
    }

    public func toLongString() -> String {
        "\(shortRecord), \(gamePlies.toLongString())"
    }

    public func replayedAtPosition(position: GamePosition) -> GameRecord {
        if position.plyNumber >= shortRecord.finalPosition.plyNumber {
            return self
        }
        let newShort = shortRecord.replayedAtPosition(position: position)
        let newPlies = gamePlies.take(position.plyNumber - 1)
        return GameRecord(shortRecord: newShort, gamePlies: newPlies)
    }

    public static func newEmpty(context: GameContext, id: Int) -> GameRecord {
        let board = context.settings.defaultBoard
        let short = ShortRecord(
            context: context,
            board: board,
            note: "",
            id: id,
            start: Date(),
            finalPosition: GamePosition(board: board),
            bookmarks: []
        )
        return GameRecord(shortRecord: short, gamePlies: GamePlies.fromPlies(shortRecord: short, plies: []))
    }

    public static func fromId(context: GameContext, id: Int) -> GameRecord? {
        guard let short = ShortRecord.fromId(context: context, id: id) else { return nil }
        return makeGameRecord(short: short)
    }

    public static func makeGameRecord(short: ShortRecord) -> GameRecord {
        let plies = GamePlies.fromId(shortRecord: short)
        return GameRecord(shortRecord: short, gamePlies: plies)
    }

    public static func fromSharedJson(
        context: GameContext,
        reader: SequenceLineReader,
        newId: Int
    ) -> GameRecord? {
        guard let short = ShortRecord.fromSharedJson(context: context, reader: reader, newId: newId) else {
            return nil
        }
        reader.unRead()
        let plies = GamePlies.fromSharedJson(shortRecord: short, reader: reader)
        return GameRecord(shortRecord: short, gamePlies: plies)
    }

    public static func fromSharedJsonText(context: GameContext, text: String, newId: Int) -> GameRecord? {
        let reader = SequenceLineReader(text: text)
        return fromSharedJson(context: context, reader: reader, newId: newId)
    }

    @discardableResult
    public static func delete(context: GameContext, id: Int) -> Bool {
        GamePlies.delete(context: context, id: id)
        return ShortRecord.delete(context: context, id: id)
    }
}

extension GameRecord: CustomStringConvertible {
    public var description: String {
        "\(shortRecord), \(gamePlies.toShortString())"
    }
}

extension ShortRecord: CustomStringConvertible {
    public var description: String {
        if isStub {
            return "Stub"
        }
        return "id:\(id) score:\(finalPosition.score) \(finalPosition.startingDateTimeString)"
    }
}
