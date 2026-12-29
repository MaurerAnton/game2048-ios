// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum BoardSizeEnum: String, CaseIterable, Codable, Equatable, Hashable, Sendable, Identifiable {
    case size3 = "3x3"
    case size4 = "4x4"
    case size5 = "5x5"
    case size6 = "6x6"
    case size7 = "7x7"
    case size8 = "8x8"

    public var id: String { labelKey }
    public var labelKey: String { rawValue }
    public var width: Int {
        switch self {
        case .size3: return 3
        case .size4: return 4
        case .size5: return 5
        case .size6: return 6
        case .size7: return 7
        case .size8: return 8
        }
    }

    public var height: Int { width }
    public var size: Int { width * height }

    public var keyBest: String {
        switch width {
        case 4: return "best"
        default: return "best\(width)"
        }
    }

    public static let boardSizeDefault: BoardSizeEnum = .size4

    public static func fromIntWidth(_ value: Int?) -> BoardSizeEnum {
        guard let value = value else { return boardSizeDefault }
        return allCases.first { $0.width == value } ?? boardSizeDefault
    }

    public static func fromIntSizeOrNull(_ sq: Int) -> BoardSizeEnum? {
        allCases.first { $0.size == sq }
    }
}
