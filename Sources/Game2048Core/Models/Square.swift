// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Square coordinate and precomputed iteration links within a `Board`.
public final class Square: Equatable, Hashable, @unchecked Sendable {
    public let x: Int
    public let y: Int
    public var ind: Int
    public internal(set) var nextToIterate: [Square?]
    public internal(set) var nextInDirections: [Square?]

    public init(x: Int, y: Int, ind: Int = 0) {
        self.x = x
        self.y = y
        self.ind = ind
        self.nextToIterate = [nil, nil, nil, nil]
        self.nextInDirections = [nil, nil, nil, nil]
    }

    public func nextToIterate(direction: Direction) -> Square? {
        nextToIterate[direction.rawValue]
    }

    public func nextInThe(direction: Direction) -> Square? {
        nextInDirections[direction.rawValue]
    }

    public func toMap() -> [String: Any] {
        ["x": x, "y": y]
    }

    public static func fromJson(board: Board, json: Any) -> Square? {
        guard let map = json as? [String: Any] else { return nil }
        guard let x = intValue(map["x"]), let y = intValue(map["y"]), x >= 0, y >= 0 else {
            return nil
        }
        guard x < board.width, y < board.height else { return nil }
        return board.toSquare(x: x, y: y)
    }

    public static func == (lhs: Square, rhs: Square) -> Bool {
        lhs.x == rhs.x && lhs.y == rhs.y
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(x)
        hasher.combine(y)
    }
}

public struct PlacedPiece: Equatable, Hashable, Sendable {
    public let piece: Piece
    public let square: Square

    public init(piece: Piece, square: Square) {
        self.piece = piece
        self.square = square
    }

    public func toMap() -> [String: Any] {
        [
            "piece": piece.id,
            "square": square.toMap()
        ]
    }

    public static func fromJson(board: Board, json: Any) -> PlacedPiece? {
        guard let map = json as? [String: Any] else { return nil }
        guard let pieceId = intValue(map["piece"]),
              let piece = Piece.fromId(pieceId),
              let squareJson = map["square"],
              let square = Square.fromJson(board: board, json: squareJson) else {
            return nil
        }
        return PlacedPiece(piece: piece, square: square)
    }
}

/// Helper to extract Int from JSON dictionaries produced by JSONSerialization or NSNumber/Bool.
internal func intValue(_ raw: Any?) -> Int? {
    if let i = raw as? Int { return i }
    if let n = raw as? NSNumber {
        // Avoid converting JSON boolean true/false into 1/0 when not expected.
        if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
        return n.intValue
    }
    if let d = raw as? Double { return Int(d) }
    if let s = raw as? String { return Int(s) }
    return nil
}

internal func stringValue(_ raw: Any?) -> String? {
    if let s = raw as? String { return s }
    return nil
}
