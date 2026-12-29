// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// Two-row application bar ported from upstream `AppBar.kt` with rotating 2048 logo,
/// AI switch, bookmarks, undo/redo, watch/replay controls, and game menu.
struct AppBarView: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme
    let buttonSize: CGFloat
    let spacing: CGFloat
    @State private var logoPiece: Piece = .n2048

    private func leftButtons(row: Int) -> [AppBarButtonsEnum] {
        viewModel.appBarButtons
            .filter { $0.row == row && $0.sortOrder < 0 }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private func rightButtons(row: Int) -> [AppBarButtonsEnum] {
        viewModel.appBarButtons
            .filter { $0.row == row && $0.sortOrder >= 0 }
            .sorted { $0.sortOrder > $1.sortOrder }
    }

    private func hasButton(row: Int, matching candidates: [AppBarButtonsEnum]) -> Bool {
        viewModel.appBarButtons.contains { btn in
            btn.row == row && candidates.contains(btn)
        }
    }

    var body: some View {
        VStack(spacing: spacing) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: spacing) {
                    ForEach(Array(leftButtons(row: row).enumerated()), id: \.offset) { _, button in
                        barButton(for: button)
                    }
                    if row == 1 && !hasButton(row: 1, matching: [.undo]) {
                        Color.clear.frame(width: buttonSize, height: buttonSize)
                    }
                    Spacer(minLength: 2)
                    ForEach(Array(rightButtons(row: row).enumerated()), id: \.offset) { _, button in
                        barButton(for: button)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("appbar.container")
    }

    @ViewBuilder
    private func barButton(for button: AppBarButtonsEnum) -> some View {
        switch button {
        case .bookmarkPlaceholder, .redoPlaceholder, .stopPlaceholder, .forwardPlaceholder:
            Color.clear.frame(width: buttonSize, height: buttonSize)

        default:
            Button {
                handleTap(button)
            } label: {
                if button == .appLogo {
                    ZStack {
                        TileView(piece: logoPiece, sideLength: buttonSize, theme: theme)
                    }
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: max(6, buttonSize * 0.18), style: .continuous)
                            .fill(theme.buttonBackground)
                        Image(systemName: sfSymbol(for: button))
                            .font(.system(size: max(13, buttonSize * 0.44), weight: .medium))
                            .foregroundColor(theme.buttonText)
                    }
                }
            }
            .buttonStyle(.plain)
            .frame(width: buttonSize, height: buttonSize)
            .accessibilityLabel(accessibilityLabel(for: button))
            .accessibilityIdentifier("appbar.\(buttonKey(button))")
        }
    }

    private func handleTap(_ button: AppBarButtonsEnum) {
        switch button {
        case .appLogo:
            logoPiece = logoPiece.next()
            viewModel.syncUI()
        case .aiOff:
            viewModel.onNoMagicClick()
        case .aiOn:
            viewModel.onMagicClick()
        case .tryAgain:
            viewModel.onTryAgainClick()
        case .gameMenu:
            viewModel.onGameMenuClick()
        case .play:
            viewModel.onPlayClick()
        case .bookmark:
            viewModel.onBookmarkClick()
        case .bookmarked:
            viewModel.onBookmarkedClick()
        case .pause:
            viewModel.onPauseClick()
        case .aiStop:
            viewModel.onAiStopClick()
        case .aiStart:
            viewModel.onAiStartClick()
        case .aiForward:
            viewModel.onAiForwardClick()
        case .undo:
            viewModel.onUndoClick()
        case .redo:
            viewModel.onRedoClick()
        case .watch:
            viewModel.onWatchClick()
        case .toStart:
            viewModel.onToStartClick()
        case .backwards:
            viewModel.onBackwardsClick()
        case .stop:
            viewModel.onStopClick()
        case .forward:
            viewModel.onForwardClick()
        case .toCurrent:
            viewModel.onToCurrentClick()
        case .bookmarkPlaceholder, .redoPlaceholder, .stopPlaceholder, .forwardPlaceholder:
            break
        }
    }

    private func buttonKey(_ button: AppBarButtonsEnum) -> String {
        switch button {
        case .appLogo: return "appLogo"
        case .aiOff: return "aiOff"
        case .aiOn: return "aiOn"
        case .tryAgain: return "tryAgain"
        case .gameMenu: return "gameMenu"
        case .play: return "play"
        case .bookmark: return "bookmark"
        case .bookmarked: return "bookmarked"
        case .bookmarkPlaceholder: return "bookmarkPlaceholder"
        case .pause: return "pause"
        case .aiStop: return "aiStop"
        case .aiStart: return "aiStart"
        case .aiForward: return "aiForward"
        case .undo: return "undo"
        case .redo: return "redo"
        case .redoPlaceholder: return "redoPlaceholder"
        case .watch: return "watch"
        case .toStart: return "toStart"
        case .backwards: return "backwards"
        case .stop: return "stop"
        case .stopPlaceholder: return "stopPlaceholder"
        case .forward: return "forward"
        case .forwardPlaceholder: return "forwardPlaceholder"
        case .toCurrent: return "toCurrent"
        }
    }

    private func accessibilityLabel(for button: AppBarButtonsEnum) -> String {
        switch button {
        case .appLogo: return "Rotating 2048 logo"
        case .aiOff: return "Enable AI"
        case .aiOn: return "Disable AI"
        case .tryAgain: return "Try again"
        case .gameMenu: return "Game actions"
        case .play: return "Play"
        case .bookmark: return "Add bookmark"
        case .bookmarked: return "Remove bookmark"
        case .pause: return "Pause"
        case .aiStop: return "Stop AI"
        case .aiStart: return "Start AI"
        case .aiForward: return "AI faster"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .watch: return "Watch mode"
        case .toStart: return "To start"
        case .backwards: return "Backwards"
        case .stop: return "Stop"
        case .forward: return "Forward"
        case .toCurrent: return "To current"
        default: return ""
        }
    }

    private func sfSymbol(for button: AppBarButtonsEnum) -> String {
        switch button {
        case .aiOff: return "wand.and.stars.inverse"
        case .aiOn: return "wand.and.stars"
        case .aiStart: return "sparkles"
        case .aiStop: return "stop.circle"
        case .aiForward: return "forward"
        case .tryAgain: return "arrow.counterclockwise"
        case .gameMenu: return "line.3.horizontal"
        case .play: return "gamecontroller"
        case .bookmark: return "bookmark"
        case .bookmarked: return "bookmark.fill"
        case .pause: return "pause"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .watch: return "film"
        case .toStart: return "backward.end"
        case .backwards: return "backward"
        case .stop: return "stop"
        case .forward: return "forward"
        case .toCurrent: return "forward.end"
        default: return "circle"
        }
    }
}
