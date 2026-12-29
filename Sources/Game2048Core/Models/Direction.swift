// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum Direction: Int, CaseIterable, Equatable, Hashable, Sendable {
    case left = 0
    case right = 1
    case up = 2
    case down = 3

    public func reverse() -> Direction {
        switch self {
        case .left: return .right
        case .right: return .left
        case .up: return .down
        case .down: return .up
        }
    }
}
