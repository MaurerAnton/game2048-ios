// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// Full animated SwiftUI game board supporting swipe gestures, directional button controls,
/// tile slide/merge animations, animation-speed demo blocks, and Game Over overlay.
struct GameBoardView: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme
    let boardSide: CGFloat

    @State private var highlightSquare: Square?

    private var boardSize: BoardSizeEnum { viewModel.boardSize }
    private var boardWidth: Int { boardSize.width }
    private var cellMargin: CGFloat { max(4, boardSide * 0.018) }
    private var cellSize: CGFloat {
        let n = CGFloat(boardWidth)
        let totalMargins = cellMargin * (n + 1)
        return max(12, (boardSide - totalMargins) / n)
    }
    private var outerRadius: CGFloat {
        max(8, cellSize * 0.12)
    }

    private func center(for square: Square) -> CGPoint {
        let x = cellMargin + (cellSize + cellMargin) * CGFloat(square.x) + cellSize / 2
        let y = cellMargin + (cellSize + cellMargin) * CGFloat(square.y) + cellSize / 2
        return CGPoint(x: x, y: y)
    }

    private var moveDuration: Double {
        let layout = ViewDataLayout(viewWidth: boardSide * 2, viewHeight: boardSide * 2, boardSize: boardSize)
        let absSpeed = abs(viewModel.gameModeSnapshot.speed)
        let rawMoveMs: Int
        switch absSpeed {
        case ...1: rawMoveMs = 150
        case 2: rawMoveMs = 75
        case 3: rawMoveMs = 37
        case 4: rawMoveMs = 18
        case 5: rawMoveMs = 9
        default: rawMoveMs = 1
        }
        let rawMs = Double(rawMoveMs)
        let ms = layout.moveDurationMs(
            from: Square(x: 0, y: 0),
            to: Square(x: 1, y: 0),
            rawTimeMs: rawMs,
            animationScale: viewModel.settings.animationSpeed.scale
        )
        return max(0.01, min(0.25, ms / 1000.0))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Board frame
            RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                .fill(theme.buttonBackground)

            // Background cell grid
            ForEach(0..<(boardWidth * boardWidth), id: \.self) { ind in
                let x = ind % boardWidth
                let y = ind / boardWidth
                let pos = center(for: Square(x: x, y: y))
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .fill(theme.cellBackground)
                    .frame(width: cellSize, height: cellSize)
                    .position(pos)
            }

            // Active tile blocks
            ForEach(viewModel.boardViews.blocks, id: \.id) { block in
                TileView(
                    piece: block.piece,
                    sideLength: cellSize,
                    theme: theme,
                    isHighlighted: block.piece == .n2048 || block.piece == .n4096
                )
                .position(center(for: block.square))
                .animation(.easeOut(duration: moveDuration), value: block.square)
                .animation(.easeOut(duration: 0.12), value: block.piece)
            }

            // Animation-speed demo blocks (when tapping MOVE in PLAY mode)
            ForEach(viewModel.demoBlocks, id: \.id) { block in
                TileView(
                    piece: block.piece,
                    sideLength: cellSize,
                    theme: theme,
                    isHighlighted: true
                )
                .position(center(for: block.square))
                .animation(.linear(duration: 0.15), value: block.square)
            }

            // Game Over overlay
            if viewModel.isGameOver {
                ZStack {
                    RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                        .fill(theme.gameOverBackground)
                        .frame(width: boardSide, height: boardSide)
                    VStack(spacing: 16) {
                        Text(GameStrings.text("game_over"))
                            .font(.system(size: max(22, boardSide * 0.11), weight: .bold, design: .rounded))
                            .foregroundColor(theme.labelText)
                            .accessibilityIdentifier("board.gameOverLabel")

                        Button {
                            viewModel.onTryAgainClick()
                        } label: {
                            Text(GameStrings.text("try_again"))
                                .font(.system(size: max(16, boardSide * 0.065), weight: .semibold, design: .rounded))
                                .foregroundColor(theme.buttonText)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(theme.buttonBackground)
                                )
                        }
                        .accessibilityIdentifier("board.gameOverTryAgainButton")
                    }
                }
                .frame(width: boardSide, height: boardSide)
                .accessibilityIdentifier("board.gameOverOverlay")
            }
        }
        .frame(width: boardSide, height: boardSide)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard max(abs(dx), abs(dy)) >= 24 else { return }
                    if abs(dx) > abs(dy) {
                        viewModel.onSwipe(direction: dx < 0 ? .left : .right)
                    } else {
                        viewModel.onSwipe(direction: dy < 0 ? .up : .down)
                    }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("board.container")
    }
}

/// Compact directional control pad supporting both tap and long-walk play, plus accessibility identifiers.
struct DirectionPadView: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme
    let buttonSize: CGFloat

    var body: some View {
        VStack(spacing: 6) {
            dirButton(direction: .up, symbol: "arrow.up", label: "Up", id: "board.dir.up")
            HStack(spacing: 6) {
                dirButton(direction: .left, symbol: "arrow.left", label: "Left", id: "board.dir.left")
                dirButton(direction: .down, symbol: "arrow.down", label: "Down", id: "board.dir.down")
                dirButton(direction: .right, symbol: "arrow.right", label: "Right", id: "board.dir.right")
            }
        }
    }

    private func dirButton(direction: Direction, symbol: String, label: String, id: String) -> some View {
        Button {
            viewModel.onSwipe(direction: direction)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: max(14, buttonSize * 0.42), weight: .semibold))
                .foregroundColor(theme.buttonText)
                .frame(width: buttonSize, height: buttonSize)
                .background(
                    RoundedRectangle(cornerRadius: max(6, buttonSize * 0.2), style: .continuous)
                        .fill(theme.buttonBackground)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
