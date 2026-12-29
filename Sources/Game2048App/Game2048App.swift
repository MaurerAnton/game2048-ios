// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import SwiftUI
import UIKit
import Game2048Core

@main
struct Game2048App: App {
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var viewModel: Game2048ViewModel

    init() {
        let processInfo = ProcessInfo.processInfo
        let args = processInfo.arguments
        let isUITestReset = args.contains("--uitest-reset") || processInfo.environment["UITEST_RESET"] == "1"

        let storage: KeyValueStorage
        if isUITestReset {
            let defaults = UserDefaults.standard
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("game2048.") {
                defaults.removeObject(forKey: key)
            }
            storage = UserDefaultsStorage()
        } else {
            storage = UserDefaultsStorage()
        }

        let context = GameContext(storage: storage)
        let history = History.load(context: context)
        let vm = Game2048ViewModel(context: context, history: history)
        vm.onAppEntry()
        _ = vm
        self._viewModel = StateObject(wrappedValue: vm)

        // Keep screen on during play (mirrors Android FLAG_KEEP_SCREEN_ON).
        UIApplication.shared.isIdleTimerDisabled = true
    }

    private var currentPalette: ColorTheme {
        ColorTheme.load(setting: viewModel.settings.colorThemeEnum, systemIsDark: colorScheme == .dark)
    }

    var body: some View {
        let theme = GameTheme(palette: currentPalette)
        MainGameScreen(viewModel: viewModel, theme: theme)
            .preferredColorScheme(preferredScheme)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                viewModel.onPauseEvent()
            }
    }

    private var preferredScheme: ColorScheme? {
        switch viewModel.settings.colorThemeEnum {
        case .deviceDefault: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}
