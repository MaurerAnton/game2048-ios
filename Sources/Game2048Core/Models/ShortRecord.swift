// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Summary metadata for a saved game, stored in `game<id>` in storage and shareable JSON.
public final class ShortRecord {
    private static let keyGame = "game"
    private static let keyNote = "note"
    private static let keyId = "id"
    private static let keyStart = "start"
    private static let keyFinalPosition = "finalBoard"
    private static let keyBookmarks = "bookmarks"

    public let context: GameContext
    public let board: Board
    public let note: String
    public var id: Int
    public let start: Date
    public let finalPosition: GamePosition
    public let bookmarks: [GamePosition]

    public init(
        context: GameContext,
        board: Board,
        note: String,
        id: Int,
        start: Date,
        finalPosition: GamePosition,
        bookmarks: [GamePosition]
    ) {
        self.context = context
        self.board = board
        self.note = note
        self.id = id
        self.start = start
        self.finalPosition = finalPosition
        self.bookmarks = bookmarks
    }

    public var isStub: Bool {
        id == Settings.stubGameId
    }

    public var jsonFileName: String {
        "\(GamePosition.filenameFormatter.string(from: start))_\(finalPosition.score).game2048.json"
    }

    public var keyGameRecord: String {
        Self.keyGameRecord(id: id)
    }

    public static func keyGameRecord(id: Int) -> String {
        "\(keyGame)\(id)"
    }

    public func save() {
        if isStub { return }
        context.storage.set(keyGameRecord, value: toSharedJson())
    }

    public func toSharedJson() -> String {
        PliesPageData.jsonString(from: toMap()) ?? "{}"
    }

    public func toMap() -> [String: Any] {
        [
            Self.keyNote: note,
            Self.keyStart: GamePosition.iso8601Formatter.string(from: start),
            Self.keyFinalPosition: finalPosition.toMap(),
            Self.keyBookmarks: bookmarks.map { $0.toMap() },
            Self.keyId: id,
            "type": "org.andstatus.game2048:GameRecord:2"
        ]
    }

    public func replayedAtPosition(position: GamePosition) -> ShortRecord {
        ShortRecord(
            context: context,
            board: board,
            note: note,
            id: id,
            start: start,
            finalPosition: position,
            bookmarks: bookmarks.filter { $0.plyNumber < position.plyNumber }
        )
    }

    public static func fromId(context: GameContext, id: Int) -> ShortRecord? {
        guard let json = context.storage.getOrNull(keyGameRecord(id: id)) else {
            return nil
        }
        return fromSharedJson(
            context: context,
            reader: SequenceLineReader(text: json),
            newId: id
        )
    }

    public static func sharedJsonToId(json: String, defaultId: Int) -> Int {
        guard let map = (try? JSONSerialization.jsonObject(with: Data(json.utf8), options: [])) as? [String: Any],
              let id = intValue(map[keyId]) else {
            return defaultId
        }
        return id
    }

    public static func fromSharedJson(
        context: GameContext,
        reader: SequenceLineReader,
        newId: Int
    ) -> ShortRecord? {
        guard let map = reader.readNextJsonObject() as? [String: Any] else { return nil }
        let note = stringValue(map[keyNote]) ?? ""
        guard let startStr = stringValue(map[keyStart]),
              let start = GamePosition.parseISO8601(startStr) ?? GamePosition.parseLegacyDateFormat(startStr) else {
            return nil
        }
        guard let finalBoardJson = map[keyFinalPosition],
              let finalPosition = GamePosition.fromJson(json: finalBoardJson, context: context) else {
            return nil
        }
        let board = Board(settings: context.settings, boardSize: finalPosition.board.boardSize)
        let bookmarks: [GamePosition]
        if let rawBookmarks = map[keyBookmarks] as? [Any] {
            bookmarks = rawBookmarks.compactMap {
                GamePosition.fromJson(json: $0, context: context)
            }
        } else {
            bookmarks = []
        }
        return ShortRecord(
            context: context,
            board: board,
            note: note,
            id: newId,
            start: start,
            finalPosition: finalPosition,
            bookmarks: bookmarks
        )
    }

    @discardableResult
    public static func delete(context: GameContext, id: Int) -> Bool {
        context.storage.remove(keyGameRecord(id: id))
    }
}
