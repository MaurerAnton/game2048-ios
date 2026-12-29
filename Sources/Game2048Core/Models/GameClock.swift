// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Thread-safe game clock measuring active play duration.
public final class GameClock {
    private struct Counter {
        let started: Bool
        let startedAt: Date?
        let initialSeconds: Int

        func current(now: Date) -> Int {
            if started, let startedAt = startedAt {
                let elapsed = Int(now.timeIntervalSince(startedAt))
                return initialSeconds + max(0, elapsed)
            }
            return initialSeconds
        }
    }

    private let lock = NSLock()
    private let nowProvider: () -> Date
    private var counter: Counter

    public init(initialSeconds: Int = 0, nowProvider: @escaping () -> Date = { Date() }) {
        self.nowProvider = nowProvider
        self.counter = Counter(started: false, startedAt: nil, initialSeconds: max(0, initialSeconds))
    }

    public func start() {
        lock.lock()
        defer { lock.unlock() }
        if !counter.started {
            counter = Counter(started: true, startedAt: nowProvider(), initialSeconds: counter.initialSeconds)
        }
    }

    @discardableResult
    public func stop() -> Int {
        lock.lock()
        defer { lock.unlock() }
        if counter.started {
            let current = counter.current(now: nowProvider())
            counter = Counter(started: false, startedAt: nil, initialSeconds: current)
        }
        return counter.initialSeconds
    }

    public func copy() -> GameClock {
        lock.lock()
        defer { lock.unlock() }
        return GameClock(initialSeconds: counter.current(now: nowProvider()), nowProvider: nowProvider)
    }

    public var started: Bool {
        lock.lock()
        defer { lock.unlock() }
        return counter.started
    }

    public var playedSeconds: Int {
        lock.lock()
        defer { lock.unlock() }
        return counter.current(now: nowProvider())
    }

    public var playedSecondsString: String {
        Self.format(seconds: playedSeconds)
    }

    public static func format(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let secOnly = clamped % 60
        let minutes = (clamped - secOnly) / 60
        let minOnly = minutes % 60
        let hours = (minutes - minOnly) / 60
        return String(format: "%02d:%02d:%02d", hours, minOnly, secOnly)
    }
}
