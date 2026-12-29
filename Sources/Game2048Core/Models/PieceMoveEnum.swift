// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum PieceMoveEnum: String, CaseIterable, Equatable, Hashable, Codable, Sendable {
    case one = "one"
    case merge = "merge"
    case place = "place"
    case load = "load"
    case delay = "delay"

    public var id: String { rawValue }

    public static func fromId(_ value: String) -> PieceMoveEnum? {
        PieceMoveEnum(rawValue: value)
    }
}
