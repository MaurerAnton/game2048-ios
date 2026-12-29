// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// Score, Best, Retries, Move (tappable for Animation Speed / Playback Speed), and Time panel.
struct ScoreBarView: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme
    let isCompact: Bool

    private var moveDisplayText: String {
        let speed = viewModel.gameModeSnapshot.speed
        let prefix = speed < 0 ? " «" : ""
        let suffix = speed > 0 ? " »" : ""
        let magnitude = speed != 0 ? "\(abs(speed))" : ""
        return "\(viewModel.moveNumber)\(prefix)\(suffix)\(magnitude)"
    }

    private var timeText: String {
        GameClock.format(seconds: viewModel.playedSeconds)
    }

    var body: some View {
        HStack(spacing: isCompact ? 6 : 8) {
            scoreCell(label: "score_upper", value: "\(viewModel.score)", id: "scorebar.score")
            scoreCell(label: "best", value: "\(viewModel.bestScore)", id: "scorebar.best")
            scoreCell(label: "retries", value: "\(viewModel.retries)", id: "scorebar.retries")

            Button {
                viewModel.onMoveButtonClick()
            } label: {
                VStack(spacing: 2) {
                    Text(GameStrings.label("move_upper"))
                        .font(.system(size: isCompact ? 11 : 12, weight: .semibold, design: .rounded))
                        .foregroundColor(theme.buttonLabelText)
                    Text(moveDisplayText)
                        .font(.system(size: isCompact ? 14 : 16, weight: .bold, design: .rounded))
                        .foregroundColor(theme.buttonText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, isCompact ? 6 : 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(theme.buttonBackground)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("MOVE")
            .accessibilityValue(moveDisplayText)
            .accessibilityIdentifier("scorebar.move")

            scoreCell(label: "time", value: timeText, id: "scorebar.time")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scorebar.container")
    }

    private func scoreCell(label: String, value: String, id: String) -> some View {
        VStack(spacing: 2) {
            Text(GameStrings.label(label))
                .font(.system(size: isCompact ? 11 : 12, weight: .semibold, design: .rounded))
                .foregroundColor(theme.buttonLabelText)
            Text(value)
                .font(.system(size: isCompact ? 14 : 16, weight: .bold, design: .rounded))
                .foregroundColor(theme.buttonText)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, isCompact ? 6 : 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(theme.buttonBackground)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}
