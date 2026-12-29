// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum PlayerEnum: String, CaseIterable, Equatable, Hashable, Codable, Sendable {
    case computer = "computer"
    case user = "user"
    case composer = "composer"

    public var id: String { rawValue }

    public static func fromId(_ value: String) -> PlayerEnum? {
        PlayerEnum(rawValue: value)
    }
}
