// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Complete board state, score, clock, retries, and ply number at a point in a game.
public final class GamePosition {
    private static let keyPlyNumber = "plyNumber"
    private static let keyPlyNumberV1 = "moveNumber"
    private static let keyPieces = "pieces"
    private static let keyScore = "score"
    private static let keyDateTime = "time"
    private static let keyPlayedSeconds = "playedSeconds"
    private static let keyRetries = "retries"

    public let board: Board
    public var pieces: [Piece?]
    public var score: Int
    public let startingDateTime: Date
    public let gameClock: GameClock
    public var retries: Int
    public var plyNumber: Int

    public init(
        board: Board,
        pieces: [Piece?]? = nil,
        score: Int = 0,
        startingDateTime: Date = Date(),
        gameClock: GameClock = GameClock(),
        retries: Int = 0,
        plyNumber: Int = 0
    ) {
        self.board = board
        self.pieces = pieces ?? Array(repeating: nil, count: board.size)
        self.score = score
        self.startingDateTime = startingDateTime
        self.gameClock = gameClock
        self.retries = retries
        self.plyNumber = plyNumber
    }

    public var startingDateTimeString: String {
        Self.summaryFormatter.string(from: startingDateTime)
    }

    public var moveNumber: Int {
        if plyNumber < 2 { return 1 }
        return (plyNumber % 2 == 1) ? (plyNumber + 1) / 2 : (plyNumber + 2) / 2
    }

    public func copy() -> GamePosition {
        GamePosition(
            board: board,
            pieces: pieces,
            score: score,
            startingDateTime: startingDateTime,
            gameClock: gameClock.copy(),
            retries: retries,
            plyNumber: plyNumber
        )
    }

    public func newEmpty() -> GamePosition {
        GamePosition(board: board)
    }

    private func forAutoPlaying(seconds: Int, isForward: Bool) -> GamePosition {
        GamePosition(
            board: board,
            pieces: pieces,
            score: score,
            startingDateTime: startingDateTime,
            gameClock: seconds == 0 ? gameClock.copy() : GameClock(initialSeconds: seconds),
            retries: retries,
            plyNumber: plyNumber + (isForward ? 1 : -1)
        )
    }

    private func forNextPly() -> GamePosition {
        GamePosition(
            board: board,
            pieces: pieces,
            score: score,
            startingDateTime: Date(),
            gameClock: gameClock,
            retries: retries,
            plyNumber: plyNumber + 1
        )
    }

    public func composerPly(position: GamePosition, isRedo: Bool = false) -> PlyAndPosition {
        let ply = Ply.composerPly(position: position)
        return play(ply: ply, isRedo: isRedo)
    }

    public func randomComputerPly(piece: Piece? = nil) -> PlyAndPosition {
        guard let square = getRandomFreeSquare() else {
            return board.emptyPosition
        }
        let chosen = piece ?? randomComputerPiece()
        return computerPly(placedPiece: PlacedPiece(piece: chosen, square: square))
    }

    private func randomComputerPiece() -> Piece {
        Double.random(in: 0..<1) < 0.9 ? .n2 : .n4
    }

    public func computerPly(placedPiece: PlacedPiece) -> PlyAndPosition {
        let ply = Ply.computerPly(placedPiece: placedPiece, seconds: gameClock.playedSeconds)
        return play(ply: ply, isRedo: false)
    }

    public func userPly(plyEnum: PlyEnum, prevAttempt: Ply? = nil) -> PlyAndPosition {
        guard PlyEnum.userPlies.contains(plyEnum) else {
            return board.emptyPosition
        }
        let working = forNextPly()
        var pieceMoves: [PieceMove] = []
        let direction = plyEnum.reverseDirection()
        var square: Square? = board.firstSquareToIterate(direction: direction)

        while let currentSquare = square {
            if let found = working.nextPlacedPieceInThe(square: currentSquare, direction: direction) {
                working[found.square] = nil
                let next = working.nextPlacedPieceInThe(square: found.square, direction: direction)
                if let next = next, found.piece == next.piece {
                    // Merge equal blocks
                    let merged = found.piece.next()
                    working[currentSquare] = merged
                    working[next.square] = nil
                    let mergeMove = PieceMove.merge(
                        found,
                        next,
                        PlacedPiece(piece: merged, square: currentSquare)
                    )
                    pieceMoves.append(mergeMove)
                    working.score += mergeMove.points()
                    if !board.allowResultingTileToMerge {
                        square = currentSquare.nextToIterate(direction: direction)
                    }
                } else {
                    if found.square != currentSquare {
                        let oneMove = PieceMove.one(found, currentSquare)
                        pieceMoves.append(oneMove)
                        working.score += oneMove.points()
                    }
                    working[currentSquare] = found.piece
                    square = currentSquare.nextToIterate(direction: direction)
                }
            } else {
                square = currentSquare.nextToIterate(direction: direction)
            }
        }

        let plyRetries: Int
        if let prev = prevAttempt {
            plyRetries = prev.retries + 1
        } else {
            plyRetries = 0
        }
        let ply = Ply.userPly(
            plyEnum: plyEnum,
            seconds: gameClock.playedSeconds,
            retries: plyRetries,
            pieceMoves: pieceMoves
        )
        working.retries += ply.retries
        if ply.isValid(board: board) {
            return PlyAndPosition(ply: ply, position: working)
        } else {
            return board.emptyPosition
        }
    }

    private func nextPlacedPieceInThe(square: Square, direction: Direction) -> PlacedPiece? {
        var current: Square? = square
        while let sq = current {
            if let piece = self[sq] {
                return PlacedPiece(piece: piece, square: sq)
            }
            current = sq.nextInThe(direction: direction)
        }
        return nil
    }

    public func play(ply: Ply, isRedo: Bool = false) -> PlyAndPosition {
        let working = isRedo ? forAutoPlaying(seconds: ply.seconds, isForward: true) : forNextPly()
        for move in ply.pieceMoves {
            working.score += move.points()
            switch move {
            case .place(let first):
                working[first.square] = first.piece
            case .load(let loadedPosition):
                return PlyAndPosition(ply: ply, position: loadedPosition.copy())
            case .one(let first, let destination):
                working[first.square] = nil
                working[destination] = first.piece
            case .merge(let first, let second, let merged):
                working[first.square] = nil
                working[second.square] = nil
                working[merged.square] = merged.piece
            case .delay:
                break
            }
        }
        working.retries += ply.retries
        return PlyAndPosition(ply: ply, position: working)
    }

    public func playReversed(ply: Ply) -> PlyAndPosition {
        let working = forAutoPlaying(seconds: ply.seconds, isForward: false)
        working.retries -= ply.retries
        for move in ply.pieceMoves.reversed() {
            working.score -= move.points()
            switch move {
            case .place(let first):
                working[first.square] = nil
            case .load(let loadedPosition):
                return PlyAndPosition(ply: ply, position: loadedPosition.copy())
            case .one(let first, let destination):
                working[destination] = nil
                working[first.square] = first.piece
            case .merge(let first, let second, let merged):
                working[merged.square] = nil
                working[second.square] = second.piece
                working[first.square] = first.piece
            case .delay:
                break
            }
        }
        let rebuilt = GamePosition(
            board: board,
            pieces: working.pieces,
            score: working.score,
            startingDateTime: startingDateTime,
            gameClock: working.gameClock,
            retries: working.retries,
            plyNumber: working.plyNumber
        )
        return PlyAndPosition(ply: ply, position: rebuilt)
    }

    private func getRandomFreeSquare() -> Square? {
        let free = freeCount()
        if free == 0 { return nil }
        return findFreeSquare(freeIndToFind: Int.random(in: 0..<free))
    }

    private func findFreeSquare(freeIndToFind: Int) -> Square? {
        var freeInd = -1
        for square in board.array {
            if pieces[square.ind] == nil {
                freeInd += 1
                if freeInd == freeIndToFind { return square }
            }
        }
        return nil
    }

    public func placedPieces() -> [PlacedPiece] {
        board.array.compactMap { square in
            guard let piece = pieces[square.ind] else { return nil }
            return PlacedPiece(piece: piece, square: square)
        }
    }

    public func freeCount() -> Int {
        pieces.reduce(0) { $0 + ($1 == nil ? 1 : 0) }
    }

    public func noMoreMoves() -> Bool {
        for square in board.array {
            guard let piece = pieces[square.ind] else {
                return false
            }
            if squareHasMove(piece: piece, at: square) {
                return false
            }
        }
        return true
    }

    private func squareHasMove(piece: Piece, at square: Square) -> Bool {
        Direction.allCases.contains { dir in
            guard let neighbor = square.nextInThe(direction: dir) else { return false }
            if let neighborPiece = self[neighbor] {
                return neighborPiece == piece
            }
            return true
        }
    }

    public subscript(square: Square) -> Piece? {
        get { pieces[square.ind] }
        set { pieces[square.ind] = newValue }
    }

    public func toMap() -> [String: Any] {
        var map: [String: Any] = [
            Self.keyPlyNumber: plyNumber,
            Self.keyPieces: pieces.map { $0?.id ?? 0 },
            Self.keyScore: score,
            Self.keyDateTime: Self.iso8601Formatter.string(from: startingDateTime),
            Self.keyPlayedSeconds: gameClock.playedSeconds
        ]
        if retries != 0 {
            map[Self.keyRetries] = retries
        }
        return map
    }

    public static func fromJson(
        boardIn: Board? = nil,
        json: Any,
        context: GameContext? = nil
    ) -> GamePosition? {
        guard let map = json as? [String: Any] else { return nil }
        guard let rawPieces = map[keyPieces] as? [Any] else { return nil }
        var parsedPieces: [Piece?] = []
        parsedPieces.reserveCapacity(rawPieces.count)
        for raw in rawPieces {
            let id = intValue(raw) ?? 0
            if id == 0 {
                parsedPieces.append(nil)
            } else {
                guard let piece = Piece.fromId(id) else { return nil }
                parsedPieces.append(piece)
            }
        }
        guard let boardSize = BoardSizeEnum.fromIntSizeOrNull(parsedPieces.count) else {
            return nil
        }
        let board: Board
        if let provided = boardIn {
            if provided.boardSize != boardSize { return nil }
            board = provided
        } else if let ctx = context {
            board = Board(settings: ctx.settings, boardSize: boardSize)
        } else {
            return nil
        }
        guard let score = intValue(map[keyScore]) else { return nil }
        guard let timeString = stringValue(map[keyDateTime]),
              let dateTime = parseISO8601(timeString) ?? parseLegacyDateFormat(timeString) else {
            return nil
        }
        let playedSeconds = intValue(map[keyPlayedSeconds]) ?? 0
        let retries = intValue(map[keyRetries]) ?? 0
        let plyNumber = intValue(map[keyPlyNumber]) ?? intValue(map[keyPlyNumberV1]) ?? 0
        return GamePosition(
            board: board,
            pieces: parsedPieces,
            score: score,
            startingDateTime: dateTime,
            gameClock: GameClock(initialSeconds: playedSeconds),
            retries: retries,
            plyNumber: plyNumber
        )
    }

    internal static let iso8601Formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    internal static let iso8601FractionalFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    internal static let summaryFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    internal static let filenameFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd-HH-mm"
        return f
    }()

    internal static func parseISO8601(_ string: String) -> Date? {
        if let d = iso8601Formatter.date(from: string) { return d }
        if let d = iso8601FractionalFormatter.date(from: string) { return d }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXX"
        return df.date(from: string)
    }

    internal static func parseLegacyDateFormat(_ string: String) -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.date(from: string)
    }
}
