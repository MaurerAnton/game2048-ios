// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// AI assistant status bar showing suggested move arrow, projected score, projected moves, and calc time.
struct StatusBarView: View {
    let status: AiStatusDisplay
    let theme: GameTheme

    var body: some View {
        HStack(spacing: 8) {
            Text(status.moveSymbol.isEmpty ? "•" : status.moveSymbol)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(theme.labelText)
                .frame(minWidth: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(GameStrings.label("score_upper"))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(theme.labelTextOver)
                Text(status.scoreProjected)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(theme.labelText)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                Text(status.positionProjected)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(theme.labelText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("\(status.timeTakenMs) \(GameStrings.text("milliseconds"))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(theme.labelTextOver)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(theme.myWindowBorder.opacity(0.35), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("statusbar.container")
    }
}
