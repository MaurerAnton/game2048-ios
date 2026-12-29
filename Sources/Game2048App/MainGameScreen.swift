// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import Game2048Core

/// Primary game screen supporting both portrait and landscape layouts (matching `ViewDataBase.kt`),
/// SwiftUI sheets, native document picker for JSON game import, and native share sheet.
struct MainGameScreen: View {
    @ObservedObject var viewModel: Game2048ViewModel
    let theme: GameTheme

    @State private var showingDocumentPicker = false
    @State private var pendingDocumentPicker = false
    @State private var presentedSharePayload: SharePayload?
    @State private var isAppSheetPresented = false
    @State private var showingPasteLoadAlert = false
    @State private var pasteLoadText = ""

    var body: some View {
        GeometryReader { geo in
            let isPortrait = geo.size.width < geo.size.height
            let size = viewModel.boardSize

            if isPortrait {
                portraitLayout(width: geo.size.width, height: geo.size.height, size: size)
            } else {
                landscapeLayout(width: geo.size.width, height: geo.size.height, size: size)
            }
        }
        .background(theme.stageBackground.ignoresSafeArea())
        .sheet(item: sheetBinding, onDismiss: {
            isAppSheetPresented = false
            presentPendingModalIfNeeded()
        }) { sheet in
            sheetContent(sheet)
                .onAppear {
                    isAppSheetPresented = true
                }
        }
        .background(
            Color.clear
                .sheet(item: $presentedSharePayload, onDismiss: {
                    viewModel.shareDocumentPayload = nil
                }) { payload in
                    ActivityShareSheet(items: [payload.content])
                }
        )
        .background(
            Color.clear
                .sheet(isPresented: $showingDocumentPicker) {
                    GameDocumentPicker(
                        onLoadText: { text in
                            showingDocumentPicker = false
                            viewModel.onLoadClick(payload: text)
                        },
                        onCancel: {
                            showingDocumentPicker = false
                        }
                    )
                }
        )
        .onChange(of: viewModel.shareDocumentPayload) { payload in
            if payload != nil && !isAppSheetPresented {
                presentPendingModalIfNeeded()
            }
        }
        .alert("Load Game JSON", isPresented: $showingPasteLoadAlert) {
            TextField("Paste game JSON", text: $pasteLoadText)
            Button("Load") {
                let text = pasteLoadText
                pasteLoadText = ""
                viewModel.onLoadClick(payload: text)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Choose a .game2048.json file or paste JSON content.")
        }
    }

    private func presentPendingModalIfNeeded() {
        guard !isAppSheetPresented, viewModel.activeSheet == .none else { return }
        if pendingDocumentPicker {
            pendingDocumentPicker = false
            showingDocumentPicker = true
        } else if let payload = viewModel.shareDocumentPayload {
            presentedSharePayload = payload
        }
    }

    private var sheetBinding: Binding<ActiveGameSheet?> {
        Binding(
            get: {
                viewModel.activeSheet == .none ? nil : viewModel.activeSheet
            },
            set: { newValue in
                if newValue == nil {
                    viewModel.dismissSheetAndShowMain()
                }
            }
        )
    }

    @ViewBuilder
    private func sheetContent(_ sheet: ActiveGameSheet) -> some View {
        switch sheet {
        case .gameMenu:
            GameMenuSheet(viewModel: viewModel, theme: theme) {
                pendingDocumentPicker = true
                viewModel.dismissSheetAndShowMain()
            }
        case .bookmarks:
            BookmarksSheet(viewModel: viewModel, theme: theme)
        case .recentGames:
            RecentGamesSheet(viewModel: viewModel, theme: theme)
        case .help:
            HelpSheet(viewModel: viewModel, theme: theme)
        case .selectTheme:
            SelectThemeSheet(viewModel: viewModel, theme: theme)
        case .selectAiAlgorithm:
            SelectAiAlgorithmSheet(viewModel: viewModel, theme: theme)
        case .selectBoardSize:
            SelectBoardSizeSheet(viewModel: viewModel, theme: theme)
        case .none:
            EmptyView()
        }
    }

    private func portraitLayout(width: CGFloat, height: CGFloat, size: BoardSizeEnum) -> some View {
        let sidePad: CGFloat = 12
        let layout = ViewDataLayout(viewWidth: Double(width), viewHeight: Double(height), boardSize: size)
        let btnSize = CGFloat(max(36, min(54, layout.buttonSize * 0.72)))
        let gap = CGFloat(max(6, min(12, layout.buttonMargin * 0.45)))
        let boardSide = max(200, min(width - sidePad * 2, height * 0.52))
        let dirBtn = CGFloat(max(34, min(46, boardSide * 0.14)))

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 10) {
                AppBarView(viewModel: viewModel, theme: theme, buttonSize: btnSize, spacing: gap)

                ScoreBarView(viewModel: viewModel, theme: theme, isCompact: true)

                if let status = viewModel.statusBar {
                    StatusBarView(status: status, theme: theme)
                        .transition(.opacity)
                }

                GameBoardView(viewModel: viewModel, theme: theme, boardSide: boardSide)

                DirectionPadView(viewModel: viewModel, theme: theme, buttonSize: dirBtn)
            }
            .padding(.horizontal, sidePad)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
    }

    private func landscapeLayout(width: CGFloat, height: CGFloat, size: BoardSizeEnum) -> some View {
        let layout = ViewDataLayout(viewWidth: Double(width), viewHeight: Double(height), boardSize: size)
        let sidePad: CGFloat = 12
        let btnSize = CGFloat(max(32, min(46, height * 0.092)))
        let gap = CGFloat(max(5, min(8, layout.buttonMargin * 0.3)))
        let halfWidth = (width - sidePad * 3) / 2
        let boardSide = max(180, min(halfWidth, height - sidePad * 2))
        let dirBtn = CGFloat(max(32, min(42, boardSide * 0.14)))

        return HStack(alignment: .center, spacing: sidePad) {
            VStack(spacing: 8) {
                AppBarView(viewModel: viewModel, theme: theme, buttonSize: btnSize, spacing: gap)
                ScoreBarView(viewModel: viewModel, theme: theme, isCompact: true)
                if let status = viewModel.statusBar {
                    StatusBarView(status: status, theme: theme)
                        .transition(.opacity)
                }
                Spacer(minLength: 2)
                DirectionPadView(viewModel: viewModel, theme: theme, buttonSize: dirBtn)
            }
            .frame(width: max(180, halfWidth))
            .padding(.vertical, 8)

            Spacer(minLength: 0)

            GameBoardView(viewModel: viewModel, theme: theme, boardSide: boardSide)
                .padding(.trailing, sidePad)
        }
        .padding(.leading, sidePad)
    }
}
