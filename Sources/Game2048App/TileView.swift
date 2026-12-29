// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// Renders a single 2048 tile with responsive typography matching upstream `Block.kt`.
struct TileView: View {
    let piece: Piece
    let sideLength: CGFloat
    let theme: GameTheme
    var isHighlighted: Bool = false

    private var fontSize: CGFloat {
        let base = sideLength * 0.44
        let len = piece.text.count
        switch len {
        case 1, 2:
            return base
        case 3:
            return base * 0.80
        case 4:
            return base * 0.66
        default:
            return base * 0.54
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: max(6, sideLength * 0.12), style: .continuous)
                .fill(theme.pieceBackground(piece))
                .shadow(
                    color: Color.black.opacity(isHighlighted ? 0.20 : 0.08),
                    radius: isHighlighted ? 6 : 3,
                    x: 0,
                    y: isHighlighted ? 3 : 1
                )
            Text(piece.text)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .foregroundColor(theme.pieceText(piece))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .padding(.horizontal, 2)
        }
        .frame(width: sideLength, height: sideLength)
    }
}
