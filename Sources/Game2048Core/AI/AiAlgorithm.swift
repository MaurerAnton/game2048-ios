// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum AiAlgorithm: String, CaseIterable, Equatable, Hashable, Codable, Sendable, Identifiable {
    case random = "ai_random"
    case maxScoreOfOneMove = "ai_max_score_one"
    case maxEmptyBlocksOfNMoves = "ai_max_empty_n"
    case maxScoreOfNMoves = "ai_max_score_n"
    case longestRandomPlay = "ai_longest_random"

    public var id: String { rawValue }
    public var labelKey: String { rawValue }

    public static func load(_ id: String?) -> AiAlgorithm {
        guard let id = id else { return .longestRandomPlay }
        return AiAlgorithm(rawValue: id) ?? .longestRandomPlay
    }
}
