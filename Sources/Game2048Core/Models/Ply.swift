// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// A single move (ply) in the game log, stored in shared JSON format.
public struct Ply: Equatable {
    public let player: PlayerEnum
    public let plyEnum: PlyEnum
    public let seconds: Int
    public let retries: Int
    public let pieceMoves: [PieceMove]

    public init(
        player: PlayerEnum,
        plyEnum: PlyEnum,
        seconds: Int,
        retries: Int,
        pieceMoves: [PieceMove]
    ) {
        self.player = player
        self.plyEnum = plyEnum
        self.seconds = seconds
        self.retries = retries
        self.pieceMoves = pieceMoves
    }

    public func toMap() -> [String: Any] {
        var map: [String: Any] = [
            "seconds": seconds,
            "moves": pieceMoves.map { $0.toMap() }
        ]
        if player != .computer {
            map["player"] = player.id
        }
        if plyEnum != .place {
            map["ply"] = plyEnum.id
        }
        if retries != 0 {
            map["retries"] = retries
        }
        return map
    }

    public var isEmpty: Bool { plyEnum.isEmpty }
    public var isNotEmpty: Bool { !isEmpty }

    public func points() -> Int {
        pieceMoves.reduce(0) { $0 + $1.points() }
    }

    public func isValid(board: Board) -> Bool {
        guard isNotEmpty else { return false }
        return !pieceMoves.isEmpty || (player == .user && board.allowUsersMoveWithoutBlockMoves)
    }

    public static let emptyPly = Ply(
        player: .composer,
        plyEnum: .empty,
        seconds: 0,
        retries: 0,
        pieceMoves: []
    )

    public static func composerPly(position: GamePosition) -> Ply {
        Ply(
            player: .composer,
            plyEnum: .load,
            seconds: position.gameClock.playedSeconds,
            retries: 0,
            pieceMoves: [.load(position)]
        )
    }

    public static func computerPly(placedPiece: PlacedPiece, seconds: Int) -> Ply {
        Ply(
            player: .computer,
            plyEnum: .place,
            seconds: seconds,
            retries: 0,
            pieceMoves: [.place(placedPiece)]
        )
    }

    public static func userPly(
        plyEnum: PlyEnum,
        seconds: Int,
        retries: Int,
        pieceMoves: [PieceMove]
    ) -> Ply {
        Ply(
            player: .user,
            plyEnum: plyEnum,
            seconds: seconds,
            retries: retries,
            pieceMoves: pieceMoves
        )
    }

    public static func delay(delayMs: Int = 500) -> Ply {
        Ply(
            player: .composer,
            plyEnum: .delay,
            seconds: 0,
            retries: 0,
            pieceMoves: [.delay(delayMs: delayMs)]
        )
    }

    public static func fromJson(board: Board, json: Any) -> Ply? {
        guard let map = json as? [String: Any] else { return nil }
        let rawPlayer = (map["player"] as? String) ?? (map["playerEnum"] as? String)
        let player = rawPlayer.flatMap(PlayerEnum.fromId) ?? .computer
        let rawPly = (map["ply"] as? String) ?? (map["moveEnum"] as? String)
        let plyEnum = rawPly.flatMap(PlyEnum.fromId) ?? .place
        let seconds = intValue(map["seconds"]) ?? 0
        let retries = intValue(map["retries"]) ?? 0
        guard let movesArray = map["moves"] as? [Any] else {
            return nil
        }
        let pieceMoves = movesArray.compactMap { PieceMove.fromJson(board: board, json: $0) }
        return Ply(player: player, plyEnum: plyEnum, seconds: seconds, retries: retries, pieceMoves: pieceMoves)
    }
}

/// Result of applying or reversing a move.
public struct PlyAndPosition {
    public let ply: Ply
    public let position: GamePosition

    public init(ply: Ply, position: GamePosition) {
        self.ply = ply
        self.position = position
    }

    public func copy(plyNew: Ply? = nil) -> PlyAndPosition {
        PlyAndPosition(ply: plyNew ?? ply, position: position.copy())
    }

    /// Picks a random valid user move from available directions.
    public static func allowedRandomPly(position: GamePosition) -> PlyAndPosition {
        for dir in PlyEnum.userPlies.shuffled() {
            let result = position.userPly(plyEnum: dir)
            if result.ply.isNotEmpty {
                return result
            }
        }
        return position.board.emptyPosition
    }
}

extension PlyAndPosition: Equatable {
    public static func == (lhs: PlyAndPosition, rhs: PlyAndPosition) -> Bool {
        lhs.ply.plyEnum == rhs.ply.plyEnum && lhs.position.plyNumber == rhs.position.plyNumber
    }
}
