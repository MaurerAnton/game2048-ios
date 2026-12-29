// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Persistent key-value storage abstraction matching upstream `MyStorage`.
public protocol KeyValueStorage: AnyObject {
    func getOrNull(_ key: String) -> String?
    func set(_ key: String, value: String)
    @discardableResult
    func remove(_ key: String) -> Bool
    func allKeys() -> [String]
    func flush()
    func finishWrites()
}

public extension KeyValueStorage {
    func getBoolean(_ key: String, defaultValue: Bool) -> Bool {
        guard let raw = getOrNull(key) else { return defaultValue }
        return raw.lowercased() == "true"
    }

    func setBoolean(_ key: String, value: Bool) {
        set(key, value: value ? "true" : "false")
    }

    func getInt(_ key: String, defaultValue: Int) -> Int {
        getIntOrNull(key) ?? defaultValue
    }

    func getIntOrNull(_ key: String) -> Int? {
        guard let raw = getOrNull(key) else { return nil }
        return Int(raw.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func setInt(_ key: String, value: Int) {
        set(key, value: String(value))
    }

    func flush() {}
    func finishWrites() {}
}

/// Deterministic in-memory storage for fast unit tests and previews.
public final class InMemoryStorage: KeyValueStorage {
    private let lock = NSLock()
    private var values: [String: String]

    public init(initial: [String: String] = [:]) {
        self.values = initial
    }

    public func getOrNull(_ key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return values[key]
    }

    public func set(_ key: String, value: String) {
        lock.lock()
        defer { lock.unlock() }
        values[key] = value
    }

    @discardableResult
    public func remove(_ key: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return values.removeValue(forKey: key) != nil
    }

    public func allKeys() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(values.keys).sorted()
    }

    public func snapshot() -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

/// `UserDefaults`-backed storage for iOS app persistence, maintaining an in-memory cache.
public final class UserDefaultsStorage: KeyValueStorage {
    private let defaults: UserDefaults
    private let namespacePrefix: String
    private let lock = NSLock()
    private var cache: [String: String] = [:]
    private var loaded = false

    public init(defaults: UserDefaults = .standard, namespacePrefix: String = "game2048.") {
        self.defaults = defaults
        self.namespacePrefix = namespacePrefix
    }

    private func ensureLoadedLocked() {
        guard !loaded else { return }
        loaded = true
        for (key, value) in defaults.dictionaryRepresentation() {
            if key.hasPrefix(namespacePrefix) {
                let shortKey = String(key.dropFirst(namespacePrefix.count))
                if let str = value as? String {
                    cache[shortKey] = str
                }
            }
        }
    }

    private func prefixed(_ key: String) -> String {
        namespacePrefix + key
    }

    public func getOrNull(_ key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        return cache[key]
    }

    public func set(_ key: String, value: String) {
        lock.lock()
        ensureLoadedLocked()
        cache[key] = value
        lock.unlock()
        defaults.set(value, forKey: prefixed(key))
    }

    @discardableResult
    public func remove(_ key: String) -> Bool {
        lock.lock()
        ensureLoadedLocked()
        let existed = cache.removeValue(forKey: key) != nil
        lock.unlock()
        defaults.removeObject(forKey: prefixed(key))
        return existed
    }

    public func allKeys() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        ensureLoadedLocked()
        return Array(cache.keys).sorted()
    }

    public func flush() {
        defaults.synchronize()
    }

    public func finishWrites() {
        defaults.synchronize()
    }
}
