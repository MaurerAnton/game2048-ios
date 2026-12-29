// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

extension RGBA {
    var color: Color {
        Color(.sRGB, red: Double(red) / 255.0, green: Double(green) / 255.0, blue: Double(blue) / 255.0, opacity: alpha)
    }
}

struct GameTheme {
    let palette: ColorTheme

    var stageBackground: Color { palette.stageBackground.color }
    var buttonBackground: Color { palette.buttonBackground.color }
    var buttonLabelText: Color { palette.buttonLabelText.color }
    var buttonText: Color { palette.buttonText.color }
    var cellBackground: Color { palette.cellBackground.color }
    var labelText: Color { palette.labelText.color }
    var labelTextOver: Color { palette.labelTextOver.color }
    var labelTextDown: Color { palette.labelTextDown.color }
    var gameOverBackground: Color { palette.gameOverBackground.color }
    var myWindowBackground: Color { palette.myWindowBackground.color }
    var myWindowBorder: Color { palette.myWindowBorder.color }

    func pieceBackground(_ piece: Piece) -> Color {
        palette.pieceBackground(piece: piece).color
    }

    func pieceText(_ piece: Piece) -> Color {
        palette.pieceText(piece: piece).color
    }
}
