// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import UniformTypeIdentifiers
import Game2048Core

/// Sheet wrapper with upstream-style header ("close" button + title).
private struct ModalWindowContainer<Content: View>: View {
    let title: String
    let theme: GameTheme
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.buttonText)
                        .frame(width: 44, height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(theme.buttonBackground)
                        )
                }
                .accessibilityLabel("Close")
                .accessibilityIdentifier("sheet.closeButton")

                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(theme.labelText)
                    .accessibilityIdentifier("sheet.title")

                Spacer()
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.myWindowBackground.ignoresSafeArea())
    }
}

private struct WideMenuButton: View {
    let icon: String
    let title: String
    let subtitle: String?
    let theme: GameTheme
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(theme.buttonText)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(theme.buttonBackground)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(theme.labelText)
                    if let subtitle = subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(theme.labelTextOver)
                            .lineLimit(1)
                    }
                }
                Spacer()
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(theme.myWindowBorder.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

/// Ported from upstream `GameMenu.kt`.
struct GameMenuSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme
    let onPickFile: () -> Void

    private var showAiAlgorithmItem: Bool {
        let mode = viewModel.gameModeSnapshot.modeEnum
        let isPlaying = (mode == .play || mode == .aiPlay)
        return isPlaying && viewModel.gameModeSnapshot.aiEnabled
    }

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("game_actions"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                    if showAiAlgorithmItem {
                        WideMenuButton(
                            icon: "wand.and.stars",
                            title: GameStrings.text("select_ai_algorithm"),
                            subtitle: GameStrings.aiAlgorithmLabel(viewModel.settings.aiAlgorithm),
                            theme: theme,
                            identifier: "menu.selectAiAlgorithm"
                        ) {
                            viewModel.openSelectAiAlgorithm()
                        }
                    }

                    WideMenuButton(
                        icon: "bookmark",
                        title: GameStrings.text("goto_bookmark"),
                        subtitle: "\(viewModel.bookmarks.count + 1) positions",
                        theme: theme,
                        identifier: "menu.bookmarks"
                    ) {
                        viewModel.onBookmarksClick()
                    }

                    WideMenuButton(
                        icon: "clock.arrow.circlepath",
                        title: GameStrings.text("recent_games"),
                        subtitle: "\(viewModel.recentGames.count) saved",
                        theme: theme,
                        identifier: "menu.recent"
                    ) {
                        viewModel.onRecentClick()
                    }

                    WideMenuButton(
                        icon: "arrow.counterclockwise",
                        title: GameStrings.text("try_again"),
                        subtitle: nil,
                        theme: theme,
                        identifier: "menu.tryAgain"
                    ) {
                        viewModel.onTryAgainClick()
                    }

                    WideMenuButton(
                        icon: "square.and.arrow.up",
                        title: GameStrings.text("share"),
                        subtitle: viewModel.model.history.currentGame.shortRecord.jsonFileName,
                        theme: theme,
                        identifier: "menu.share"
                    ) {
                        viewModel.onShareClick()
                    }

                    WideMenuButton(
                        icon: "folder",
                        title: GameStrings.text("load_game"),
                        subtitle: nil,
                        theme: theme,
                        identifier: "menu.load"
                    ) {
                        onPickFile()
                    }

                    WideMenuButton(
                        icon: "paintpalette",
                        title: GameStrings.text("select_theme"),
                        subtitle: GameStrings.colorThemeLabel(viewModel.settings.colorThemeEnum),
                        theme: theme,
                        identifier: "menu.selectTheme"
                    ) {
                        viewModel.openSelectTheme()
                    }

                    WideMenuButton(
                        icon: "square.grid.3x3",
                        title: GameStrings.text("select_board_size"),
                        subtitle: viewModel.boardSize.labelKey,
                        theme: theme,
                        identifier: "menu.selectBoardSize"
                    ) {
                        viewModel.openSelectBoardSize()
                    }

                    if viewModel.recentGames.count > 5 {
                        WideMenuButton(
                            icon: "trash",
                            title: GameStrings.text("delete_game"),
                            subtitle: "Current game",
                            theme: theme,
                            identifier: "menu.delete"
                        ) {
                            viewModel.onDeleteGameClick()
                        }
                    }

                    WideMenuButton(
                        icon: "questionmark.circle",
                        title: GameStrings.text("help_title"),
                        subtitle: nil,
                        theme: theme,
                        identifier: "menu.help"
                    ) {
                        viewModel.onHelpClick()
                    }
                }
            }
        }
    }
}

/// Ported from upstream `Bookmarks.kt`.
struct BookmarksSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    private struct BookmarkRow: Identifiable {
        let id: Int
        let position: GamePosition
    }

    private var rows: [BookmarkRow] {
        let final = viewModel.model.history.currentGame.shortRecord.finalPosition
        let marks = viewModel.bookmarks
        var combined: [GamePosition] = []
        if !marks.contains(where: { $0.plyNumber == final.plyNumber }) {
            combined.append(final)
        }
        combined.append(contentsOf: marks.sorted { $0.plyNumber > $1.plyNumber })
        return combined.map { BookmarkRow(id: $0.plyNumber, position: $0) }
    }

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("goto_bookmark"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            VStack(spacing: 8) {
                HStack {
                    Text(GameStrings.label("score")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(GameStrings.label("move")).frame(width: 70, alignment: .leading)
                    Text(GameStrings.label("last_changed")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(GameStrings.label("duration")).frame(width: 85, alignment: .trailing)
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(theme.buttonLabelText)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(theme.buttonBackground)
                )

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(rows) { row in
                            Button {
                                viewModel.onGoToBookmarkClick(position: row.position)
                            } label: {
                                HStack {
                                    Text("\(row.position.score)")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(row.position.moveNumber)")
                                        .frame(width: 70, alignment: .leading)
                                    Text(row.position.startingDateTimeString)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                    Text(row.position.gameClock.playedSecondsString)
                                        .frame(width: 85, alignment: .trailing)
                                }
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundColor(theme.buttonText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(theme.buttonBackground)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("bookmarks.row.\(row.position.plyNumber)")
                        }
                    }
                }
            }
        }
    }
}

/// Ported from upstream `RecentGames.kt`.
struct RecentGamesSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    private var sortedGames: [ShortRecord] {
        viewModel.recentGames.sorted { $0.finalPosition.startingDateTime > $1.finalPosition.startingDateTime }
    }

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("recent_games"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            VStack(spacing: 8) {
                HStack {
                    Text(GameStrings.label("score")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(GameStrings.label("board_size")).frame(width: 44, alignment: .leading)
                    Text(GameStrings.label("last_changed")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(GameStrings.label("duration")).frame(width: 82, alignment: .trailing)
                    Text(GameStrings.label("id")).frame(width: 34, alignment: .trailing)
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(theme.buttonLabelText)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(theme.buttonBackground)
                )

                if sortedGames.isEmpty {
                    Text("No saved games yet")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(theme.labelTextOver)
                        .padding(.top, 24)
                        .accessibilityIdentifier("recent.emptyLabel")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(sortedGames, id: \.id) { game in
                                Button {
                                    viewModel.onHistoryItemClick(id: game.id)
                                } label: {
                                    HStack {
                                        Text("\(game.finalPosition.score)")
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        Text(game.board.boardSize.labelKey)
                                            .frame(width: 44, alignment: .leading)
                                        Text(game.finalPosition.startingDateTimeString)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.7)
                                        Text(game.finalPosition.gameClock.playedSecondsString)
                                            .frame(width: 82, alignment: .trailing)
                                        Text("\(game.id)")
                                            .frame(width: 34, alignment: .trailing)
                                    }
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(theme.buttonText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(theme.buttonBackground)
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("recent.row.\(game.id)")
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Ported from upstream `Help.kt`.
struct HelpSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("help_title"),
            theme: theme,
            onClose: { viewModel.onCloseHelpClick() }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(GameStrings.text("help"))
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundColor(theme.labelText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("help.bodyText")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Extra Features:")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(theme.labelText)
                        Text("• Unlimited animated Undo and Redo with Retries counter.")
                            .foregroundColor(theme.labelTextOver)
                        Text("• Bookmarks at interesting positions to return and replay.")
                            .foregroundColor(theme.labelTextOver)
                        Text("• Watch mode: replay forward and backward at adjustable speed.")
                            .foregroundColor(theme.labelTextOver)
                        Text("• AI Player with 5 algorithms to suggest or play moves.")
                            .foregroundColor(theme.labelTextOver)
                        Text("• Board sizes from 3x3 to 8x8, recent games history, and JSON game share/load.")
                            .foregroundColor(theme.labelTextOver)
                    }
                    .font(.system(size: 14, weight: .regular, design: .rounded))

                    Button {
                        viewModel.onCloseHelpClick()
                    } label: {
                        Text(GameStrings.text("try_again"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(theme.buttonText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(theme.buttonBackground)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("help.startButton")
                }
            }
        }
    }
}

/// Ported from upstream `SelectTheme.kt`.
struct SelectThemeSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("select_theme"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            VStack(spacing: 10) {
                ForEach(ColorThemeEnum.allCases) { option in
                    let selected = viewModel.settings.colorThemeEnum == option
                    WideMenuButton(
                        icon: selected ? "largecircle.fill.circle" : "circle",
                        title: GameStrings.colorThemeLabel(option),
                        subtitle: nil,
                        theme: theme,
                        identifier: "theme.option.\(option.rawValue)"
                    ) {
                        viewModel.onSelectColorTheme(option)
                    }
                }
                Spacer()
            }
        }
    }
}

/// Ported from upstream `SelectAiAlgorithm.kt`.
struct SelectAiAlgorithmSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("select_ai_algorithm"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(AiAlgorithm.allCases) { option in
                        let selected = viewModel.settings.aiAlgorithm == option
                        WideMenuButton(
                            icon: selected ? "largecircle.fill.circle" : "circle",
                            title: GameStrings.aiAlgorithmLabel(option),
                            subtitle: option.rawValue,
                            theme: theme,
                            identifier: "ai.option.\(option.rawValue)"
                        ) {
                            viewModel.onAiAlgorithmSelect(option)
                        }
                    }
                }
            }
        }
    }
}

/// Ported from upstream `SelectBoardSize.kt`.
struct SelectBoardSizeSheet: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    var body: some View {
        ModalWindowContainer(
            title: GameStrings.text("select_board_size"),
            theme: theme,
            onClose: { viewModel.dismissSheetAndShowMain() }
        ) {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(BoardSizeEnum.allCases) { option in
                        let selected = viewModel.boardSize == option
                        WideMenuButton(
                            icon: selected ? "largecircle.fill.circle" : "circle",
                            title: option.labelKey,
                            subtitle: "Best: \(viewModel.context.storage.getInt(option.keyBest, defaultValue: 0))",
                            theme: theme,
                            identifier: "boardSize.option.\(option.rawValue)"
                        ) {
                            viewModel.onSelectBoardSize(option)
                        }
                    }
                }
            }
        }
    }
}

/// Native iOS document picker for loading shared `.game2048.json` files or pasting JSON.
struct GameDocumentPicker: UIViewControllerRepresentable {
    let onLoadText: (String) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onLoadText: onLoadText, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType] = [.json, .plainText, .data]
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onLoadText: (String) -> Void
        let onCancel: () -> Void

        init(onLoadText: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
            self.onLoadText = onLoadText
            self.onCancel = onCancel
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else {
                onCancel()
                return
            }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                onLoadText(text)
            } else {
                onCancel()
            }
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onCancel()
        }
    }
}

/// System share sheet wrapper using `UIActivityViewController`.
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
