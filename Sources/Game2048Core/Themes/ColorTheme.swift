// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum ColorThemeEnum: String, CaseIterable, Equatable, Hashable, Codable, Sendable, Identifiable {
    case deviceDefault = "device_default"
    case dark = "dark"
    case light = "light"

    public var id: String { labelKey }
    public var labelKey: String { rawValue }

    public static func load(_ value: String?) -> ColorThemeEnum {
        guard let value = value else { return .deviceDefault }
        return ColorThemeEnum(rawValue: value) ?? .deviceDefault
    }
}

/// RGBA color tuple (0..255 channels and 0..1 alpha) independent of UIKit for testability.
public struct RGBA: Equatable, Hashable, Sendable {
    public let red: Int
    public let green: Int
    public let blue: Int
    public let alpha: Double

    public init(red: Int, green: Int, blue: Int, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    public init(hex: Int, alpha: Double = 1.0) {
        self.red = (hex >> 16) & 0xFF
        self.green = (hex >> 8) & 0xFF
        self.blue = hex & 0xFF
        self.alpha = alpha
    }

    public static let black = RGBA(hex: 0x000000)
    public static let white = RGBA(hex: 0xFFFFFF)
    public static let darkGray = RGBA(hex: 0xA9A9A9)
    public static let transparentWhite = RGBA(hex: 0xFFFFFF, alpha: 0.0)
}

public let gameDefaultBackgroundColor = RGBA(hex: 0xFDF7F0)

/// Complete visual palette ported from upstream `ColorTheme.kt` (including all 20 tile colors).
public class ColorTheme {
    public let isDark: Bool

    public init(isDark: Bool) {
        self.isDark = isDark
    }

    public var stageBackground: RGBA { gameDefaultBackgroundColor }
    public var buttonBackground: RGBA { RGBA(hex: 0xB9AEA0) }
    public var buttonLabelText: RGBA { RGBA(hex: 0xEFE2D2) }
    public var buttonText: RGBA { RGBA.white }
    public var cellBackground: RGBA { RGBA(hex: 0xCEC0B2) }

    public var labelText: RGBA { RGBA.black }
    public var labelTextOver: RGBA { RGBA(hex: 0x5A5A5A) }
    public var labelTextDown: RGBA { RGBA(hex: 0x787878) }
    public var gameOverBackground: RGBA { RGBA(hex: 0xFFFFFF, alpha: 0x33 / 255.0) }

    public var myWindowBackground: RGBA { RGBA.white }
    public var myWindowBorder: RGBA { RGBA.black }
    public var transparent: RGBA { RGBA.transparentWhite }

    public func pieceBackground(piece: Piece) -> RGBA {
        switch piece {
        case .n2: return RGBA(hex: 0xF0E4DA)
        case .n4: return RGBA(hex: 0xECE0C9)
        case .n8: return RGBA(hex: 0xFFB278)
        case .n16: return RGBA(hex: 0xFE965C)
        case .n32: return RGBA(hex: 0xF77B61)
        case .n64: return RGBA(hex: 0xEB5837)
        case .n128: return RGBA(hex: 0xECDC92)
        case .n256: return RGBA(hex: 0xF0D479)
        case .n512: return RGBA(hex: 0xF4CE60)
        case .n1024: return RGBA(hex: 0xF8C847)
        case .n2048: return RGBA(hex: 0xFFC22E)
        case .n4096: return RGBA(hex: 0x6882F9)
        case .n8192: return RGBA(hex: 0x3355F7)
        case .n16K: return RGBA(hex: 0x0A2F16)
        case .n32K: return RGBA(hex: 0x092BCA)
        case .n64K: return RGBA(hex: 0xB525BC)
        case .n128K: return RGBA(hex: 0xAA2A51)
        case .n256K: return RGBA(hex: 0xCC2A31)
        case .n512K: return RGBA(hex: 0xEE2A11)
        case .n1M: return RGBA(hex: 0xEE6A21)
        }
    }

    public func pieceText(piece: Piece) -> RGBA {
        switch piece {
        case .n2, .n4:
            return RGBA.black
        default:
            return RGBA.white
        }
    }

    public static func load(setting: ColorThemeEnum, systemIsDark: Bool) -> ColorTheme {
        switch setting {
        case .deviceDefault:
            return systemIsDark ? DarkTheme() : LightTheme()
        case .dark:
            return DarkTheme()
        case .light:
            return LightTheme()
        }
    }
}

public final class LightTheme: ColorTheme {
    public init() {
        super.init(isDark: false)
    }
}

public final class DarkTheme: ColorTheme {
    public init() {
        super.init(isDark: true)
    }

    public override var stageBackground: RGBA { RGBA.black }
    public override var buttonBackground: RGBA { RGBA(hex: 0x212121) }
    public override var buttonLabelText: RGBA { RGBA(hex: 0xEFE2D2) }
    public override var buttonText: RGBA { RGBA.white }
    public override var cellBackground: RGBA { RGBA(hex: 0x424242) }

    public override var labelText: RGBA { RGBA.white }
    public override var labelTextOver: RGBA { RGBA(hex: 0xCACACA) }
    public override var labelTextDown: RGBA { RGBA(hex: 0xDEDEDE) }
    public override var gameOverBackground: RGBA { RGBA(hex: 0x000000, alpha: 0x33 / 255.0) }

    public override var myWindowBackground: RGBA { RGBA.black }
    public override var myWindowBorder: RGBA { RGBA.darkGray }
    public override var transparent: RGBA { RGBA.transparentWhite }

    public override func pieceBackground(piece: Piece) -> RGBA {
        switch piece {
        case .n2: return RGBA(hex: 0xA3ABC2)
        case .n4: return RGBA(hex: 0x5F70A6)
        case .n8: return RGBA(hex: 0x395094)
        case .n16: return RGBA(hex: 0x273D7E)
        case .n32: return RGBA(hex: 0xA3BAC2)
        case .n64: return RGBA(hex: 0x678A95)
        case .n128: return RGBA(hex: 0x426772)
        case .n256: return RGBA(hex: 0x274149)
        case .n512: return RGBA(hex: 0x98C5BB)
        case .n1024: return RGBA(hex: 0x679C8F)
        case .n2048: return RGBA(hex: 0x00604C)
        case .n4096: return RGBA(hex: 0x003F2C)
        case .n8192: return RGBA(hex: 0xC2ABA3)
        case .n16K: return RGBA(hex: 0x937063)
        case .n32K: return RGBA(hex: 0x734E41)
        case .n64K: return RGBA(hex: 0x54352F)
        case .n128K: return RGBA(hex: 0x442824)
        case .n256K: return RGBA(hex: 0x242844)
        case .n512K: return RGBA(hex: 0x042864)
        case .n1M: return RGBA(hex: 0x044854)
        }
    }

    public override func pieceText(piece: Piece) -> RGBA {
        switch piece {
        case .n2, .n4, .n32, .n64, .n512, .n1024, .n8192, .n16K:
            return RGBA.black
        default:
            return RGBA.white
        }
    }
}
