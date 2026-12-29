// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum PlyEnum: String, CaseIterable, Equatable, Hashable, Codable, Sendable {
    case left = "left"
    case right = "right"
    case up = "up"
    case down = "down"
    case place = "place"
    case load = "load"
    case delay = "delay"
    case empty = "empty"

    public static let userPlies: [PlyEnum] = [.left, .right, .up, .down]

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        case .place, .load, .delay, .empty: return ""
        }
    }

    public var swipeDirection: Direction? {
        switch self {
        case .left: return .left
        case .right: return .right
        case .up: return .up
        case .down: return .down
        case .place, .load, .delay, .empty: return nil
        }
    }

    public var isEmpty: Bool { self == .empty }

    public func reverseDirection() -> Direction {
        switch self {
        case .left: return .right
        case .right: return .left
        case .up: return .down
        case .down: return .up
        case .place, .load, .delay, .empty: return .left
        }
    }

    public static func fromId(_ value: String) -> PlyEnum? {
        PlyEnum(rawValue: value)
    }
}
