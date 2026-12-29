// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

public let keyFullscreen = "fullscreen"

private let keyAllowResultingTileToMerge = "allowResultingTileToMerge"
private let keyAllowUsersMoveWithoutBlockMoves = "allowUsersMoveWithoutBlockMoves"
private let keyAllowUndo = "allowUndo"
private let keyBoardSize = "boardSize"
private let keyColorTheme = "colorTheme"
private let keyAiAlgorithm = "aiAlgorithm"
private let keyAnimationSpeed = "animationSpeed"

/// User settings and game rule options ported from upstream `Settings.kt`.
public struct Settings: Equatable, Sendable {
    public static let keyCurrentGameId = "current"
    public static let stubGameId = 61

    public var allowResultingTileToMerge: Bool
    public var allowUsersMoveWithoutBlockMoves: Bool
    public var allowUndo: Bool
    public var boardSize: BoardSizeEnum
    public var colorThemeEnum: ColorThemeEnum
    public var aiAlgorithm: AiAlgorithm
    public var pliesPageSize: Int
    public var animationSpeed: AnimationSpeed

    public static let `default` = Settings(
        allowResultingTileToMerge: false,
        allowUsersMoveWithoutBlockMoves: false,
        allowUndo: true,
        boardSize: .boardSizeDefault,
        colorThemeEnum: .deviceDefault,
        aiAlgorithm: .longestRandomPlay,
        pliesPageSize: 1000,
        animationSpeed: .default
    )

    public init(
        allowResultingTileToMerge: Bool = false,
        allowUsersMoveWithoutBlockMoves: Bool = false,
        allowUndo: Bool = true,
        boardSize: BoardSizeEnum = .boardSizeDefault,
        colorThemeEnum: ColorThemeEnum = .deviceDefault,
        aiAlgorithm: AiAlgorithm = .longestRandomPlay,
        pliesPageSize: Int = 1000,
        animationSpeed: AnimationSpeed = .default
    ) {
        self.allowResultingTileToMerge = allowResultingTileToMerge
        self.allowUsersMoveWithoutBlockMoves = allowUsersMoveWithoutBlockMoves
        self.allowUndo = allowUndo
        self.boardSize = boardSize
        self.colorThemeEnum = colorThemeEnum
        self.aiAlgorithm = aiAlgorithm
        self.pliesPageSize = pliesPageSize
        self.animationSpeed = animationSpeed
    }

    public var defaultBoard: Board {
        Board(settings: self, boardSize: boardSize)
    }

    public var gameIdsRange: Range<Int> {
        1..<Settings.stubGameId
    }

    public var maxOlderGames: Int { 30 }

    public func save(storage: KeyValueStorage) {
        storage.setBoolean(keyAllowResultingTileToMerge, value: allowResultingTileToMerge)
        storage.setBoolean(keyAllowUsersMoveWithoutBlockMoves, value: allowUsersMoveWithoutBlockMoves)
        storage.setBoolean(keyAllowUndo, value: allowUndo)
        storage.setInt(keyBoardSize, value: boardSize.width)
        storage.setInt(keyAnimationSpeed, value: animationSpeed.save())
        storage.set(keyColorTheme, value: colorThemeEnum.labelKey)
        storage.set(keyAiAlgorithm, value: aiAlgorithm.id)
    }

    public static func load(storage: KeyValueStorage) -> Settings {
        Settings(
            allowResultingTileToMerge: storage.getBoolean(keyAllowResultingTileToMerge, defaultValue: false),
            allowUsersMoveWithoutBlockMoves: storage.getBoolean(keyAllowUsersMoveWithoutBlockMoves, defaultValue: false),
            allowUndo: storage.getBoolean(keyAllowUndo, defaultValue: true),
            boardSize: BoardSizeEnum.fromIntWidth(storage.getInt(keyBoardSize, defaultValue: BoardSizeEnum.boardSizeDefault.width)),
            colorThemeEnum: ColorThemeEnum.load(storage.getOrNull(keyColorTheme)),
            aiAlgorithm: AiAlgorithm.load(storage.getOrNull(keyAiAlgorithm)),
            pliesPageSize: 1000,
            animationSpeed: AnimationSpeed.load(storage.getIntOrNull(keyAnimationSpeed))
        )
    }
}
