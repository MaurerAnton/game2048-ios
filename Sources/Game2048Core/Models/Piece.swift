// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum Piece: Int, CaseIterable, Equatable, Hashable, Sendable {
    case n2 = 2
    case n4 = 4
    case n8 = 8
    case n16 = 16
    case n32 = 32
    case n64 = 64
    case n128 = 128
    case n256 = 256
    case n512 = 512
    case n1024 = 1024
    case n2048 = 2048
    case n4096 = 4096
    case n8192 = 8192
    case n16K = 16384
    case n32K = 32768
    case n64K = 65536
    case n128K = 131072
    case n256K = 263944
    case n512K = 527888
    case n1M = 1055776

    public static let allOrdered: [Piece] = [
        .n2, .n4, .n8, .n16, .n32, .n64, .n128, .n256, .n512, .n1024,
        .n2048, .n4096, .n8192, .n16K, .n32K, .n64K, .n128K, .n256K, .n512K, .n1M
    ]

    public var value: Int { rawValue }

    public var text: String {
        switch self {
        case .n2: return "2"
        case .n4: return "4"
        case .n8: return "8"
        case .n16: return "16"
        case .n32: return "32"
        case .n64: return "64"
        case .n128: return "128"
        case .n256: return "256"
        case .n512: return "512"
        case .n1024: return "1024"
        case .n2048: return "2048"
        case .n4096: return "4096"
        case .n8192: return "8192"
        case .n16K: return "16K"
        case .n32K: return "32K"
        case .n64K: return "64K"
        case .n128K: return "128K"
        case .n256K: return "256K"
        case .n512K: return "512K"
        case .n1M: return "1M"
        }
    }

    public var ordinal: Int {
        switch self {
        case .n2: return 0
        case .n4: return 1
        case .n8: return 2
        case .n16: return 3
        case .n32: return 4
        case .n64: return 5
        case .n128: return 6
        case .n256: return 7
        case .n512: return 8
        case .n1024: return 9
        case .n2048: return 10
        case .n4096: return 11
        case .n8192: return 12
        case .n16K: return 13
        case .n32K: return 14
        case .n64K: return 15
        case .n128K: return 16
        case .n256K: return 17
        case .n512K: return 18
        case .n1M: return 19
        }
    }

    public var id: Int { ordinal + 1 }

    public func next() -> Piece {
        Piece.allOrdered[(ordinal + 1) % Piece.allOrdered.count]
    }

    public static func fromId(_ value: Int) -> Piece? {
        allOrdered.first { $0.id == value }
    }
}
