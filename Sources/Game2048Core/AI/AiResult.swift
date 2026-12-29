// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Output of an AI search from `AiPlayer`.
public final class AiResult {
    public let plyEnum: PlyEnum
    public let referencePosition: GamePosition
    public let maxPosition: GamePosition
    public let note: String?
    public let initialPosition: GamePosition
    public let takenMillis: Int

    public init(
        plyEnum: PlyEnum,
        referencePosition: GamePosition,
        maxPosition: GamePosition,
        note: String?,
        initialPosition: GamePosition,
        takenMillis: Int = 0
    ) {
        self.plyEnum = plyEnum
        self.referencePosition = referencePosition
        self.maxPosition = maxPosition
        self.note = note
        self.initialPosition = initialPosition
        self.takenMillis = takenMillis
    }

    public convenience init(plyAndPosition: PlyAndPosition) {
        self.init(
            plyEnum: plyAndPosition.ply.plyEnum,
            referencePosition: plyAndPosition.position,
            maxPosition: plyAndPosition.position,
            note: nil,
            initialPosition: plyAndPosition.position,
            takenMillis: 0
        )
    }

    public static func empty(_ position: GamePosition) -> AiResult {
        AiResult(
            plyEnum: .empty,
            referencePosition: position,
            maxPosition: position,
            note: nil,
            initialPosition: position,
            takenMillis: 0
        )
    }

    public var isEmpty: Bool {
        plyEnum == .empty
    }

    public func withContext(initialPosition: GamePosition, takenMillis: Int) -> AiResult {
        if isEmpty {
            return AiResult.empty(initialPosition)
        }
        return AiResult(
            plyEnum: plyEnum,
            referencePosition: referencePosition,
            maxPosition: maxPosition,
            note: note,
            initialPosition: initialPosition,
            takenMillis: takenMillis
        )
    }

    public var moreScore: Int {
        referencePosition.score - initialPosition.score
    }

    public var moreScoreMax: Int {
        maxPosition.score - initialPosition.score
    }

    public var moreMoves: Int {
        referencePosition.moveNumber - initialPosition.moveNumber
    }

    public var moreMovesMax: Int {
        maxPosition.moveNumber - initialPosition.moveNumber
    }
}

extension AiResult: CustomStringConvertible {
    public var description: String {
        "AiResult \(initialPosition.moveNumber), \(plyEnum.id), score +\(moreScore)-\(moreScoreMax), \(takenMillis) ms, moves +\(moreMoves)-\(moreMovesMax), \(note ?? "")"
    }
}
