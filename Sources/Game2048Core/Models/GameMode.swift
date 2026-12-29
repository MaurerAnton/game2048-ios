// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public enum GameModeEnum: String, CaseIterable, Equatable, Hashable, Codable, Sendable {
    case backwards = "backwards"
    case forward = "forward"
    case watch = "watch"
    case play = "play"
    case aiPlay = "ai_play"

    public var id: String { rawValue }

    public static func fromId(_ value: String) -> GameModeEnum {
        GameModeEnum(rawValue: value) ?? .play
    }
}

/// Controls playback rate, direction, and AI mode transitions.
public final class GameMode {
    public struct Data: Equatable {
        public var modeEnum: GameModeEnum
        public var speed: Int
        public var aiEnabled: Bool
    }

    public let maxSpeed: Int = 6
    private var data: Data

    public init(modeEnum: GameModeEnum = .watch, speed: Int = 0, aiEnabled: Bool = false) {
        self.data = Data(modeEnum: modeEnum, speed: speed, aiEnabled: aiEnabled)
    }

    public var snapshot: Data {
        get { data }
        set { data = newValue }
    }

    public func stop() {
        let old = data
        data = Data(modeEnum: .watch, speed: 0, aiEnabled: old.aiEnabled)
    }

    public var speed: Int { data.speed }
    public var absSpeed: Int { abs(data.speed) }

    public var autoPlaying: Bool {
        data.modeEnum == .backwards || data.modeEnum == .forward || data.modeEnum == .aiPlay
    }

    public var isPlaying: Bool {
        data.modeEnum == .play || data.modeEnum == .aiPlay
    }

    public var modeEnum: GameModeEnum {
        get { data.modeEnum }
        set {
            let old = data
            let newSpeed: Int
            switch newValue {
            case .backwards: newSpeed = -1
            case .forward, .aiPlay: newSpeed = 1
            case .watch, .play: newSpeed = 0
            }
            data = Data(modeEnum: newValue, speed: newSpeed, aiEnabled: old.aiEnabled)
        }
    }

    public var aiEnabled: Bool {
        get { data.aiEnabled }
        set {
            var old = data
            old.aiEnabled = newValue
            data = old
        }
    }

    public func incrementSpeed() {
        let old = data
        if old.speed < maxSpeed {
            let newSpeed = old.speed + 1
            let newMode = newGameMode(for: newSpeed)
            data = Data(modeEnum: newMode, speed: newSpeed, aiEnabled: old.aiEnabled)
        }
    }

    public func decrementSpeed() {
        let old = data
        if old.speed > -maxSpeed {
            let newSpeed = old.speed - 1
            let newMode = newGameMode(for: newSpeed)
            data = Data(modeEnum: newMode, speed: newSpeed, aiEnabled: old.aiEnabled)
        }
    }

    private func newGameMode(for newSpeed: Int) -> GameModeEnum {
        if data.modeEnum == .aiPlay {
            return newSpeed <= 0 ? .play : .aiPlay
        }
        if newSpeed <= -1 { return .backwards }
        if newSpeed == 0 { return .watch }
        return .forward
    }

    public var delayMs: Int {
        switch absSpeed {
        case ...1: return 500
        case 2: return 125
        case 3: return 64
        case 4: return 32
        case 5: return 16
        default: return 1
        }
    }

    public var moveMs: Int {
        switch absSpeed {
        case ...1: return 150
        case 2: return 75
        case 3: return 37
        case 4: return 18
        case 5: return 9
        default: return 1
        }
    }

    public var resultingBlockMs: Int {
        switch absSpeed {
        case ...1: return 100
        case 2: return 50
        case 3: return 28
        case 4: return 15
        case 5: return 8
        default: return 1
        }
    }
}
