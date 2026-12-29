// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

private let keyPliesHead = "pliesHead"
private let keyPlayersMoves = "playersMoves"

/// Multi-page move log (`Ply` history) for a single `GameRecord`.
public final class GamePlies {
    private let shortRecord: ShortRecord
    private let reader: SequenceLineReader?
    private var pages: [PliesPage]
    private let emptyFirstPage: PliesPage
    private var sharedPliesLoadedFlag: Bool = false

    private init(shortRecord: ShortRecord, reader: SequenceLineReader?) {
        self.shortRecord = shortRecord
        self.reader = reader
        let firstPage = PliesPage(
            shortRecord: shortRecord,
            pageNumber: 1,
            firstPlyNumber: 1,
            count: 0,
            unsavedPlies: [],
            isFirstEmpty: true
        )
        self.emptyFirstPage = firstPage
        self.pages = [firstPage]
    }

    private init(shortRecord: ShortRecord, pages: [PliesPage]) {
        self.shortRecord = shortRecord
        self.reader = nil
        let firstPage = PliesPage(
            shortRecord: shortRecord,
            pageNumber: 1,
            firstPlyNumber: 1,
            count: 0,
            unsavedPlies: [],
            isFirstEmpty: true
        )
        self.emptyFirstPage = firstPage
        self.pages = pages.isEmpty ? [firstPage] : pages
    }

    public var lastPage: PliesPage { pages[pages.count - 1] }

    public var isReady: Bool {
        if let reader = reader {
            if reader.isEmpty { return lastPage.loaded }
            return sharedPliesLoadedFlag
        }
        return lastPage.loaded
    }

    private func loadSharedPliesIfNeeded() {
        guard !sharedPliesLoadedFlag, let reader = reader, reader.hasMore else {
            sharedPliesLoadedFlag = true
            return
        }
        var pageNumber = 1
        var plyNumber = 1
        var loadedPages: [PliesPage] = []
        while reader.hasMore {
            let page = PliesPage.fromSharedJson(
                shortRecord: shortRecord,
                pageNumber: pageNumber,
                plyNumber: plyNumber,
                reader: reader
            )
            if page.size == 0 { break }
            page.save()
            loadedPages.append(page)
            pageNumber += 1
            plyNumber += page.size
        }
        if !loadedPages.isEmpty {
            pages = loadedPages
        }
        sharedPliesLoadedFlag = true
    }

    @discardableResult
    public func load() -> GamePlies {
        if let reader = reader {
            if reader.isEmpty {
                _ = lastPage.load()
            } else {
                loadSharedPliesIfNeeded()
            }
        }
        return self
    }

    public var size: Int {
        lastPage.nextPageFirstPlyNumber - 1
    }

    public subscript(num: Int) -> Ply {
        guard let ply = getOrNull(num) else {
            fatalError("No ply with index:\(num) found in \(toShortString())")
        }
        return ply
    }

    public func getOrNull(_ num: Int) -> Ply? {
        guard num >= 1 else { return nil }
        for page in pages {
            if num >= page.firstPlyNumber && num < page.nextPageFirstPlyNumber {
                let loaded = page.load()
                let offset = num - page.firstPlyNumber
                guard offset >= 0 && offset < loaded.count else { return nil }
                return loaded[offset]
            }
        }
        return nil
    }

    public func appending(_ ply: Ply) -> GamePlies {
        let page = lastPage
        let plies = page.load()
        let newPages: [PliesPage]
        if plies.count == page.count && page.count < shortRecord.context.settings.pliesPageSize {
            let expanded = PliesPage(
                shortRecord: shortRecord,
                pageNumber: page.pageNumber,
                firstPlyNumber: page.firstPlyNumber,
                count: page.count + 1,
                unsavedPlies: plies + [ply]
            )
            newPages = Array(pages.dropLast()) + [expanded]
        } else {
            let newPage = PliesPage(
                shortRecord: shortRecord,
                pageNumber: page.pageNumber + 1,
                firstPlyNumber: page.nextPageFirstPlyNumber,
                count: 1,
                unsavedPlies: [ply]
            )
            newPages = pages + [newPage]
        }
        return GamePlies(shortRecord: shortRecord, pages: newPages)
    }

    public func take(_ n: Int) -> GamePlies {
        let result: GamePlies
        if n < 1 {
            result = GamePlies(shortRecord: shortRecord, pages: [emptyFirstPage])
        } else {
            var truncatedPages: [PliesPage] = []
            for page in pages {
                if n >= page.firstPlyNumber && n < page.nextPageFirstPlyNumber {
                    let keepCount = n - page.firstPlyNumber
                    if keepCount > 0 {
                        truncatedPages.append(page.take(n: keepCount))
                    }
                    result = GamePlies(shortRecord: shortRecord, pages: truncatedPages)
                    result.deletePagesStartingWith(pageNumber: result.pages.count + 1)
                    return result
                } else if page.nextPageFirstPlyNumber <= n {
                    truncatedPages.append(page)
                }
            }
            result = GamePlies(shortRecord: shortRecord, pages: truncatedPages)
        }
        result.deletePagesStartingWith(pageNumber: result.pages.count + 1)
        return result
    }

    public func toLongString() -> String {
        toShortString() + " " + lastPage.toLongString()
    }

    public func save() {
        if shortRecord.isStub { return }
        let pagesToSave = pages
        for page in pagesToSave {
            page.save()
        }
        let headers = pagesToSave.map { $0.toHeaderMap() }
        if let json = PliesPageData.jsonString(from: headers) {
            shortRecord.context.storage.set(Self.keyHead(shortRecord.id), value: json)
        }
    }

    public func toSharedJsonSequence() -> [String] {
        var lines: [String] = []
        lines.reserveCapacity(pages.count)
        for page in pages where !page.isFirstEmpty {
            lines.append(page.toJson())
        }
        if lines.isEmpty, !readerIncludesEmptyPagePlaceholder {
            return []
        }
        return lines
    }

    private var readerIncludesEmptyPagePlaceholder: Bool { false }

    public func toShortString() -> String {
        if lastPage === emptyFirstPage {
            return "emptyLastPage" + (pages.count > 1 ? " of \(pages.count)" : "")
        } else {
            return "\(size) plies in \(pages.count) pages" + (isReady ? "" : ", loading...")
        }
    }

    private func deletePagesStartingWith(pageNumber: Int) {
        var p = pageNumber
        while shortRecord.context.pliesPageData.remove(gameId: shortRecord.id, pageNumber: p) {
            p += 1
        }
    }

    private static func keyHead(_ id: Int) -> String {
        "\(keyPliesHead)\(id)"
    }

    // MARK: - Factories

    public static func fromId(shortRecord: ShortRecord) -> GamePlies {
        let ctx = shortRecord.context
        if let headJson = ctx.storage.getOrNull(keyHead(shortRecord.id)),
           let array = (try? JSONSerialization.jsonObject(with: Data(headJson.utf8), options: [])) as? [Any] {
            let loadedPages = array.enumerated().map { index, header in
                PliesPage.fromId(shortRecord: shortRecord, pageNumberIn: index + 1, jsonHeader: header)
            }
            if !loadedPages.isEmpty && loadedPages[0].count > 0 {
                return GamePlies(shortRecord: shortRecord, pages: loadedPages).load()
            }
        }

        if let recordJson = ctx.storage.getOrNull(shortRecord.keyGameRecord) {
            return fromSharedJson(shortRecord: shortRecord, reader: SequenceLineReader(text: recordJson))
        }

        return GamePlies(shortRecord: shortRecord, pages: []).load()
    }

    public static func fromPlies(shortRecord: ShortRecord, plies: [Ply]) -> GamePlies {
        let pageSize = shortRecord.context.settings.pliesPageSize
        var pages: [PliesPage] = []
        var index = 0
        var firstPlyNumber = 1
        while index < plies.count {
            let remaining = plies.count - index
            let chunkCount = min(remaining, pageSize)
            let chunk = Array(plies[index..<(index + chunkCount)])
            let page = PliesPage(
                shortRecord: shortRecord,
                pageNumber: pages.count + 1,
                firstPlyNumber: firstPlyNumber,
                count: chunkCount,
                unsavedPlies: chunk
            )
            page.save()
            pages.append(page)
            firstPlyNumber += chunkCount
            index += chunkCount
        }
        let result = GamePlies(shortRecord: shortRecord, pages: pages)
        result.save()
        if result.pages.count > 1 {
            return fromId(shortRecord: shortRecord)
        }
        return result
    }

    public static func fromSharedJson(shortRecord: ShortRecord, reader: SequenceLineReader) -> GamePlies {
        guard let map = reader.readNextJsonObject() as? [String: Any] else {
            return GamePlies(shortRecord: shortRecord, reader: reader)
        }
        if let playersMoves = map[keyPlayersMoves] as? [Any] {
            let plies = playersMoves.compactMap { Ply.fromJson(board: shortRecord.board, json: $0) }
            return fromPlies(shortRecord: shortRecord, plies: plies)
        }
        // Header consumed; now read plies from the remaining stream.
        let result = GamePlies(shortRecord: shortRecord, reader: reader).load()
        if result.size > shortRecord.finalPosition.plyNumber {
            shortRecord.finalPosition.plyNumber = result.size
        }
        return result
    }

    public static func delete(context: GameContext, id: Int) {
        context.storage.remove(keyHead(id))
        var p = 1
        while context.pliesPageData.remove(gameId: id, pageNumber: p) {
            p += 1
        }
    }
}
