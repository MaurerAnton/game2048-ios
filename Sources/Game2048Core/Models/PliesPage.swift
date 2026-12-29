// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Page-oriented storage and LRU cache for concatenated JSON `Ply` streams.
public final class PliesPageData {
    private unowned let context: GameContext
    private let lock = NSLock()
    private var pages: [PageKey: [Ply]] = [:]
    private var keyOrder: [PageKey] = []

    private struct PageKey: Hashable {
        let gameId: Int
        let pageNumber: Int
    }

    private static let maxPagesStored = 5

    public init(context: GameContext) {
        self.context = context
    }

    public func isLoaded(gameId: Int, pageNumber: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return pages[PageKey(gameId: gameId, pageNumber: pageNumber)] != nil
    }

    public func load(shortRecord: ShortRecord, pageNumber: Int) -> [Ply] {
        let key = PageKey(gameId: shortRecord.id, pageNumber: pageNumber)
        lock.lock()
        if let cached = pages[key] {
            touchLocked(key)
            lock.unlock()
            return cached
        }
        lock.unlock()

        let storageKey = Self.storageKey(gameId: shortRecord.id, pageNumber: pageNumber)
        guard let data = context.storage.getOrNull(storageKey) else {
            return []
        }
        let reader = SequenceLineReader(text: data)
        let loaded = readPlies(shortRecord: shortRecord, pageNumber: pageNumber, reader: reader, readAll: true)
        lock.lock()
        cacheLocked(key, plies: loaded)
        lock.unlock()
        return loaded
    }

    public func readSharedPlies(
        shortRecord: ShortRecord,
        pageNumber: Int,
        reader: SequenceLineReader
    ) -> [Ply] {
        readPlies(shortRecord: shortRecord, pageNumber: pageNumber, reader: reader, readAll: false)
    }

    private func readPlies(
        shortRecord: ShortRecord,
        pageNumber: Int,
        reader: SequenceLineReader,
        readAll: Bool
    ) -> [Ply] {
        if shortRecord.isStub { return [] }
        let pageLimit = context.settings.pliesPageSize
        var list: [Ply] = []
        while reader.hasMore && (readAll || list.count < pageLimit) {
            guard let obj = reader.readNextJsonObject() else { break }
            if let ply = Ply.fromJson(board: shortRecord.board, json: obj) {
                list.append(ply)
            } else {
                break
            }
        }
        return list
    }

    public func save(shortRecord: ShortRecord, pageNumber: Int, plies: [Ply]) {
        if shortRecord.isStub { return }
        let key = PageKey(gameId: shortRecord.id, pageNumber: pageNumber)
        let storageKey = Self.storageKey(gameId: shortRecord.id, pageNumber: pageNumber)
        lock.lock()
        if plies.isEmpty {
            context.storage.remove(storageKey)
        } else {
            context.storage.set(storageKey, value: Self.toJson(plies: plies))
        }
        cacheLocked(key, plies: plies)
        lock.unlock()
    }

    @discardableResult
    public func remove(gameId: Int, pageNumber: Int) -> Bool {
        let key = PageKey(gameId: gameId, pageNumber: pageNumber)
        lock.lock()
        pages.removeValue(forKey: key)
        keyOrder.removeAll { $0 == key }
        lock.unlock()
        return context.storage.remove(Self.storageKey(gameId: gameId, pageNumber: pageNumber))
    }

    private func touchLocked(_ key: PageKey) {
        keyOrder.removeAll { $0 == key }
        keyOrder.append(key)
    }

    private func cacheLocked(_ key: PageKey, plies: [Ply]) {
        pages[key] = plies
        touchLocked(key)
        while pages.count > Self.maxPagesStored {
            let oldest = keyOrder.removeFirst()
            pages.removeValue(forKey: oldest)
        }
    }

    public static func storageKey(gameId: Int, pageNumber: Int) -> String {
        "plies\(gameId).\(pageNumber)"
    }

    public static func toJson(plies: [Ply]) -> String {
        var result = ""
        for ply in plies {
            if let json = jsonString(from: ply.toMap()) {
                result += json
            }
        }
        return result
    }

    internal static func jsonString(from object: Any) -> String? {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        // Normalize escaped forward slashes so output matches compact JSON conventions.
        return str
    }
}

/// Logical page view over `PliesPageData`.
public final class PliesPage {
    public let shortRecord: ShortRecord
    public let pageNumber: Int
    public let firstPlyNumber: Int
    public let count: Int
    public let isFirstEmpty: Bool

    private var pending: [Ply]?

    public init(
        shortRecord: ShortRecord,
        pageNumber: Int,
        firstPlyNumber: Int,
        count: Int,
        unsavedPlies: [Ply]?,
        isFirstEmpty: Bool = false
    ) {
        self.shortRecord = shortRecord
        self.pageNumber = pageNumber
        self.firstPlyNumber = firstPlyNumber
        self.count = count
        self.pending = unsavedPlies
        self.isFirstEmpty = isFirstEmpty
    }

    public var nextPageFirstPlyNumber: Int { firstPlyNumber + count }
    public var size: Int { count }

    public var loaded: Bool {
        if isFirstEmpty { return true }
        if pending != nil { return true }
        return shortRecord.context.pliesPageData.isLoaded(
            gameId: shortRecord.id,
            pageNumber: pageNumber
        )
    }

    public func load() -> [Ply] {
        if isFirstEmpty { return [] }
        if let pending = pending { return pending }
        return shortRecord.context.pliesPageData.load(shortRecord: shortRecord, pageNumber: pageNumber)
    }

    public func take(n: Int) -> PliesPage {
        let plies = Array(load().prefix(max(0, n)))
        return PliesPage(
            shortRecord: shortRecord,
            pageNumber: pageNumber,
            firstPlyNumber: firstPlyNumber,
            count: plies.count,
            unsavedPlies: plies
        )
    }

    public func toLongString() -> String {
        load().enumerated().map { ind, ply in
            "\n\(ind + 1):\(ply.plyEnum.id)"
        }.joined()
    }

    @discardableResult
    public func save() -> PliesPage {
        if !isFirstEmpty && !shortRecord.isStub, let plies = pending {
            shortRecord.context.pliesPageData.save(
                shortRecord: shortRecord,
                pageNumber: pageNumber,
                plies: plies
            )
            pending = nil
        }
        return self
    }

    public func toHeaderMap() -> [String: Any] {
        [
            "page": pageNumber,
            "first": firstPlyNumber,
            "count": count
        ]
    }

    public func toJson() -> String {
        PliesPageData.toJson(plies: load())
    }

    public static func fromSharedJson(
        shortRecord: ShortRecord,
        pageNumber: Int,
        plyNumber: Int,
        reader: SequenceLineReader
    ) -> PliesPage {
        let plies = shortRecord.context.pliesPageData.readSharedPlies(
            shortRecord: shortRecord,
            pageNumber: pageNumber,
            reader: reader
        )
        return PliesPage(
            shortRecord: shortRecord,
            pageNumber: pageNumber,
            firstPlyNumber: plyNumber,
            count: plies.count,
            unsavedPlies: plies
        )
    }

    public static func fromId(
        shortRecord: ShortRecord,
        pageNumberIn: Int,
        jsonHeader: Any
    ) -> PliesPage {
        let map = jsonHeader as? [String: Any] ?? [:]
        let pageNumber = intValue(map["page"]) ?? 0
        let plyNumber = intValue(map["first"]) ?? 0
        let count = intValue(map["count"]) ?? 0
        return PliesPage(
            shortRecord: shortRecord,
            pageNumber: pageNumber,
            firstPlyNumber: plyNumber,
            count: count,
            unsavedPlies: nil
        )
    }
}
