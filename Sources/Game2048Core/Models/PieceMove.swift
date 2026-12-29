// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Piece movement actions recorded in every `Ply` for forward replay and animated undo/redo.
public enum PieceMove: Equatable {
    case one(PlacedPiece, Square)
    case merge(PlacedPiece, PlacedPiece, PlacedPiece)
    case place(PlacedPiece)
    case load(GamePosition)
    case delay(delayMs: Int)

    public var pieceMoveEnum: PieceMoveEnum {
        switch self {
        case .one: return .one
        case .merge: return .merge
        case .place: return .place
        case .load: return .load
        case .delay: return .delay
        }
    }

    public func points() -> Int {
        switch self {
        case .one, .place, .delay:
            return 0
        case .merge(let first, let second, _):
            return first.piece.value + second.piece.value
        case .load(let position):
            return position.score
        }
    }

    public func toMap() -> [String: Any] {
        switch self {
        case .one(let first, let destination):
            return [
                "move": pieceMoveEnum.id,
                "first": first.toMap(),
                "destination": destination.toMap()
            ]
        case .merge(let first, let second, let merged):
            return [
                "move": pieceMoveEnum.id,
                "first": first.toMap(),
                "second": second.toMap(),
                "merged": merged.toMap()
            ]
        case .place(let first):
            return [
                "move": pieceMoveEnum.id,
                "first": first.toMap()
            ]
        case .load(let position):
            return [
                "move": pieceMoveEnum.id,
                "board": position.toMap()
            ]
        case .delay:
            return [:]
        }
    }

    public static func fromJson(board: Board, json: Any) -> PieceMove? {
        guard let map = json as? [String: Any] else { return nil }
        let rawEnum = (map["move"] as? String) ?? (map["moveName"] as? String)
        guard let moveEnum = rawEnum.flatMap(PieceMoveEnum.fromId) else { return nil }

        switch moveEnum {
        case .one:
            guard let firstJson = map["first"],
                  let destJson = map["destination"],
                  let first = PlacedPiece.fromJson(board: board, json: firstJson),
                  let destination = Square.fromJson(board: board, json: destJson) else {
                return nil
            }
            return .one(first, destination)

        case .merge:
            guard let firstJson = map["first"],
                  let secondJson = map["second"],
                  let mergedJson = map["merged"],
                  let first = PlacedPiece.fromJson(board: board, json: firstJson),
                  let second = PlacedPiece.fromJson(board: board, json: secondJson),
                  let merged = PlacedPiece.fromJson(board: board, json: mergedJson) else {
                return nil
            }
            return .merge(first, second, merged)

        case .place:
            guard let firstJson = map["first"],
                  let first = PlacedPiece.fromJson(board: board, json: firstJson) else {
                return nil
            }
            return .place(first)

        case .load:
            guard let posJson = map["board"],
                  let position = GamePosition.fromJson(boardIn: board, json: posJson) else {
                return nil
            }
            return .load(position)

        case .delay:
            return nil
        }
    }

    public static func == (lhs: PieceMove, rhs: PieceMove) -> Bool {
        switch (lhs, rhs) {
        case (.one(let a1, let a2), .one(let b1, let b2)):
            return a1 == b1 && a2 == b2
        case (.merge(let a1, let a2, let a3), .merge(let b1, let b2, let b3)):
            return a1 == b1 && a2 == b2 && a3 == b3
        case (.place(let a1), .place(let b1)):
            return a1 == b1
        case (.load(let aPos), .load(let bPos)):
            return aPos === bPos || (
                aPos.plyNumber == bPos.plyNumber &&
                aPos.score == bPos.score &&
                aPos.pieces == bPos.pieces &&
                aPos.retries == bPos.retries
            )
        case (.delay(let a), .delay(let b)):
            return a == b
        default:
            return false
        }
    }
}
