// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public let minAnimationSpeed: Int = 8
public let defaultAnimationSpeed: Int = 10
public let maxAnimationSpeed: Int = 12

/// Relative tile animation speed scale (0.3x .. 2.0x) ported from `AnimationSpeed.kt`.
public struct AnimationSpeed: Equatable, Hashable, Sendable {
    public let relativeSpeed: Int

    public var scale: Double {
        switch relativeSpeed {
        case minAnimationSpeed: return 0.3
        case 9: return 0.6
        case defaultAnimationSpeed: return 1.0
        case 11: return 1.5
        case maxAnimationSpeed: return 2.0
        default: return 1.0
        }
    }

    public static let `default` = AnimationSpeed(relativeSpeed: defaultAnimationSpeed)
    public static let min = AnimationSpeed(relativeSpeed: minAnimationSpeed)
    public static let max = AnimationSpeed(relativeSpeed: maxAnimationSpeed)

    private init(relativeSpeed: Int) {
        self.relativeSpeed = relativeSpeed
    }

    public func save() -> Int {
        relativeSpeed
    }

    public var up: AnimationSpeed {
        relativeSpeed < maxAnimationSpeed ? AnimationSpeed(relativeSpeed: relativeSpeed + 1) : self
    }

    public var down: AnimationSpeed {
        relativeSpeed > minAnimationSpeed ? AnimationSpeed(relativeSpeed: relativeSpeed - 1) : self
    }

    /// Cycles across all speeds 8 -> 9 -> 10 -> 11 -> 12 -> 8.
    public var change: AnimationSpeed {
        let next = up
        if next == self {
            return AnimationSpeed(relativeSpeed: minAnimationSpeed)
        }
        return next
    }

    public var label: String {
        "\(relativeSpeed)"
    }

    public static func load(_ relativeSpeedIn: Int?) -> AnimationSpeed {
        if let raw = relativeSpeedIn, raw >= minAnimationSpeed, raw <= maxAnimationSpeed {
            return AnimationSpeed(relativeSpeed: raw)
        }
        return .default
    }
}

extension AnimationSpeed: CustomStringConvertible {
    public var description: String { relativeSpeed.description }
}
