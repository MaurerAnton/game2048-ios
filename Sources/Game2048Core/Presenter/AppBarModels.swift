// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// App bar action buttons ported from `AppBarButtonsEnum.kt`.
public enum AppBarButtonsEnum: Int, CaseIterable, Equatable, Hashable, Sendable {
    case appLogo
    case aiOff
    case aiOn
    case tryAgain
    case gameMenu
    case play
    case bookmark
    case bookmarked
    case bookmarkPlaceholder
    case pause
    case aiStop
    case aiStart
    case aiForward
    case undo
    case redo
    case redoPlaceholder
    case watch
    case toStart
    case backwards
    case stop
    case stopPlaceholder
    case forward
    case forwardPlaceholder
    case toCurrent

    public var icon: String {
        switch self {
        case .appLogo: return ""
        case .aiOff: return "no_magic"
        case .aiOn: return "magic"
        case .tryAgain: return "try_again"
        case .gameMenu: return "menu"
        case .play: return "play"
        case .bookmark: return "bookmark_border"
        case .bookmarked: return "bookmark"
        case .bookmarkPlaceholder: return ""
        case .pause: return "pause"
        case .aiStop: return "stop_magic"
        case .aiStart: return "magic_play"
        case .aiForward: return "forward"
        case .undo: return "undo"
        case .redo: return "redo"
        case .redoPlaceholder: return ""
        case .watch: return "watch"
        case .toStart: return "skip_previous"
        case .backwards: return "backwards"
        case .stop: return "stop"
        case .stopPlaceholder: return ""
        case .forward: return "forward"
        case .forwardPlaceholder: return ""
        case .toCurrent: return "skip_next"
        }
    }
    public var row: Int {
        switch self {
        case .appLogo, .aiOff, .aiOn, .tryAgain, .gameMenu, .play, .watch:
            return 0
        default:
            return 1
        }
    }
    public var sortOrder: Int {
        switch self {
        case .appLogo: return -5
        case .aiOff, .aiOn: return -4
        case .tryAgain: return 9
        case .gameMenu: return 10
        case .play, .watch: return -5
        case .bookmark, .bookmarked, .bookmarkPlaceholder: return -4
        case .pause, .aiStop: return -3
        case .aiStart: return -2
        case .aiForward: return -1
        case .undo: return 3
        case .redo, .redoPlaceholder: return 5
        case .toStart: return 2
        case .backwards: return 3
        case .stop, .stopPlaceholder: return 4
        case .forward, .forwardPlaceholder: return 5
        case .toCurrent: return 6
        }
    }
}

/// Action menu items ported from `GameMenuButtonsEnum.kt`.
public enum GameMenuButtonsEnum: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case bookmarks
    case recent
    case tryAgain
    case share
    case load
    case help
    case delete
    case selectTheme
    case selectAiAlgorithm
    case selectBoardSize
    case exit

    public var id: String { rawValue }

    public var labelKey: String {
        switch self {
        case .bookmarks: return "goto_bookmark"
        case .recent: return "recent_games"
        case .tryAgain: return "try_again"
        case .share: return "share"
        case .load: return "load_game"
        case .help: return "help_title"
        case .delete: return "delete_game"
        case .selectTheme: return "select_theme"
        case .selectAiAlgorithm: return "select_ai_algorithm"
        case .selectBoardSize: return "select_board_size"
        case .exit: return "exit"
        }
    }

    public var systemImage: String {
        switch self {
        case .bookmarks: return "bookmark"
        case .recent: return "clock.arrow.circlepath"
        case .tryAgain: return "arrow.counterclockwise"
        case .share: return "square.and.arrow.up"
        case .load: return "folder"
        case .help: return "questionmark.circle"
        case .delete: return "trash"
        case .selectTheme: return "paintpalette"
        case .selectAiAlgorithm: return "wand.and.stars"
        case .selectBoardSize: return "square.grid.3x3"
        case .exit: return "rectangle.portrait.and.arrow.right"
        }
    }
}

/// English resource strings matching upstream `src/commonMain/resources/res/values/strings.xml`.
public enum GameStrings {
    public static let table: [String: String] = [
        "ai_random": "Random move",
        "ai_max_score_one": "Max score one move",
        "ai_max_empty_n": "Max empty blocks",
        "ai_max_score_n": "Max score N moves",
        "ai_longest_random": "Longest random play",
        "app_name": "2048 Open Fun",
        "best": "BEST",
        "board_size": "Size",
        "dark": "Dark",
        "delete_game": "Delete game",
        "device_default": "Device default",
        "duration": "Duration",
        "exit": "Exit app",
        "game_actions": "Game actions",
        "game_initializing": "Initializing",
        "game_over": "Game Over",
        "goto_bookmark": "Go to bookmark",
        "help_title": "How to play",
        "help": "Swipe the game board to move all tiles left, right, up, or down.\nWhen two tiles with the same number touch, they merge into one with a double number, i.e. 2+2 merge into 4, 4+4 merge into 8 and so on.\nThe goal is to create a tile with the highest number.\nNumber 2048 is a good first win…",
        "id": "ID",
        "last_changed": "Last changed",
        "light": "Light",
        "load_game": "Load game",
        "move": "Move",
        "move_upper": "MOVE",
        "milliseconds": "ms",
        "note": "Note",
        "recent_games": "Recent games",
        "retries": "RETRIES",
        "score": "Score",
        "score_upper": "SCORE",
        "select_ai_algorithm": "Select AI algorithm",
        "select_board_size": "Select board size",
        "select_theme": "Select theme",
        "share": "Share game",
        "time": "TIME",
        "try_again": "Try again"
    ]

    public static func text(_ key: String) -> String {
        table[key] ?? key
    }

    public static func label(_ key: String) -> String {
        text(key).uppercased()
    }

    public static func aiAlgorithmLabel(_ algorithm: AiAlgorithm) -> String {
        text(algorithm.labelKey)
    }

    public static func colorThemeLabel(_ theme: ColorThemeEnum) -> String {
        text(theme.labelKey)
    }

    public static func boardSizeLabel(_ size: BoardSizeEnum) -> String {
        size.labelKey
    }
}
