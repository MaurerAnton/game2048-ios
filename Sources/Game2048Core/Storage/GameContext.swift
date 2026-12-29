// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Runtime game context holding storage, reactive settings, and paged ply storage.
public final class GameContext {
    public let storage: KeyValueStorage
    private var currentSettings: Settings
    public lazy var pliesPageData: PliesPageData = PliesPageData(context: self)

    public init(storage: KeyValueStorage, settings: Settings? = nil) {
        self.storage = storage
        self.currentSettings = settings ?? Settings.load(storage: storage)
    }

    public var settings: Settings {
        currentSettings
    }

    @discardableResult
    public func update(_ updater: (Settings) -> Settings) -> Settings {
        let updated = updater(currentSettings)
        currentSettings = updated
        updated.save(storage: storage)
        return updated
    }

    public func save() {
        currentSettings.save(storage: storage)
    }

    public var currentGameId: Int? {
        storage.getIntOrNull(Settings.keyCurrentGameId)
    }
}
