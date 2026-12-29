// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

private let positionsPerMove = 256

/// Full port of upstream `AiPlayer.kt` implementing all 5 AI algorithms:
/// - `RANDOM`: picks a random valid move
/// - `MAX_SCORE_OF_ONE_MOVE`: picks the immediate move with highest points
/// - `MAX_EMPTY_BLOCKS_OF_N_MOVES`: breadth search up to 12 moves, maximizes mean free blocks
/// - `MAX_SCORE_OF_N_MOVES`: breadth search up to 12 moves, maximizes median score
/// - `LONGEST_RANDOM_PLAY`: adaptive Monte Carlo random rollouts with reservoir sampling
public final class AiPlayer {
    private let context: GameContext
    private let lock = NSLock()
    private let maxSecondsOverride: Double?

    public init(context: GameContext, maxSecondsOverride: Double? = nil) {
        self.context = context
        self.maxSecondsOverride = maxSecondsOverride
    }

    private final class SearchResults {
        let plyEnum: PlyEnum
        var positions: [GamePosition] = []
        private var count: Int = 0
        private var totalScore: Int64 = 0
        private var bestPosition: GamePosition?

        init(plyEnum: PlyEnum) {
            self.plyEnum = plyEnum
        }

        var meanScore: Int {
            guard count > 0 else { return 0 }
            return Int(totalScore / Int64(count))
        }

        var medianPosition: GamePosition {
            let sorted = positions.sorted { $0.score < $1.score }
            return sorted[sorted.count / 2]
        }

        func add(_ position: GamePosition) {
            count += 1
            totalScore += Int64(position.score)
            if bestPosition == nil || position.score > bestPosition!.score {
                bestPosition = position
            }
            // Reservoir sampling: give every candidate the same chance of remaining in the sample.
            if positions.count < positionsPerMove {
                positions.append(position)
            } else {
                let index = Int.random(in: 0..<count)
                if index < positionsPerMove {
                    positions[index] = position
                }
            }
        }

        func toResult(position: GamePosition, note: String) -> AiResult? {
            guard let best = bestPosition, !positions.isEmpty else { return nil }
            return AiResult(
                plyEnum: plyEnum,
                referencePosition: medianPosition,
                maxPosition: best,
                note: note,
                initialPosition: position
            )
        }
    }

    public func calcNextPly(position: GamePosition) -> AiResult {
        lock.lock()
        defer { lock.unlock() }
        return calcNextPlyUnlocked(position: position)
    }

    public func calcNextPlyAsync(position: GamePosition) async -> AiResult {
        let snapshot = position.copy()
        let computed = await Task.detached(priority: .userInitiated) { [self] in
            self.calcNextPly(position: snapshot)
        }.value
        return AiResult(
            plyEnum: computed.plyEnum,
            referencePosition: computed.referencePosition,
            maxPosition: computed.maxPosition,
            note: computed.note,
            initialPosition: position,
            takenMillis: computed.takenMillis
        )
    }

    private func calcNextPlyUnlocked(position: GamePosition) -> AiResult {
        let algorithm = context.settings.aiAlgorithm
        let startTime = CFAbsoluteTimeGetCurrent()
        let maxSeconds = maxSecondsOverride ?? (algorithm == .longestRandomPlay ? 10.0 : 5.0)

        let timeIsUp: () -> Bool = {
            (CFAbsoluteTimeGetCurrent() - startTime) >= maxSeconds
        }

        let result: AiResult
        switch algorithm {
        case .random:
            let allowed = PlyAndPosition.allowedRandomPly(position: position)
            result = AiResult(
                plyEnum: allowed.ply.plyEnum,
                referencePosition: allowed.position,
                maxPosition: allowed.position,
                note: nil,
                initialPosition: position
            )
        case .maxScoreOfOneMove:
            result = moveWithMaxScore(position: position)
        case .maxEmptyBlocksOfNMoves:
            result = searchNMoves(
                position: position,
                maxDepth: 12,
                timeIsUp: timeIsUp,
                evaluate: { results in
                    results.positions.map { $0.freeCount() }.meanInt()
                }
            )
        case .maxScoreOfNMoves:
            result = searchNMoves(
                position: position,
                maxDepth: 12,
                timeIsUp: timeIsUp,
                evaluate: { results in
                    results.medianPosition.score
                }
            )
        case .longestRandomPlay:
            result = longestRandomPlayAdaptive(
                position: position,
                powerInitial: 3,
                timeIsUp: timeIsUp
            )
        }

        let elapsedMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000.0)
        return result.withContext(initialPosition: position, takenMillis: elapsedMs)
    }

    private func moveWithMaxScore(position: GamePosition) -> AiResult {
        var best: PlyAndPosition?
        for dir in PlyEnum.userPlies {
            let candidate = position.userPly(plyEnum: dir)
            if candidate.ply.isNotEmpty {
                if best == nil || candidate.ply.points() > best!.ply.points() {
                    best = candidate
                }
            }
        }
        if let best = best {
            return AiResult(plyAndPosition: best)
        }
        return AiResult.empty(position)
    }

    private func searchNMoves(
        position: GamePosition,
        maxDepth: Int,
        timeIsUp: () -> Bool,
        evaluate: (SearchResults) -> Int
    ) -> AiResult {
        var frontier: [SearchResults] = []
        for dir in PlyEnum.userPlies {
            let move = position.userPly(plyEnum: dir)
            if move.ply.isNotEmpty {
                let results = SearchResults(plyEnum: dir)
                results.add(move.position.randomComputerPly().position)
                frontier.append(results)
            }
        }
        if frontier.isEmpty {
            return AiResult.empty(position)
        }

        var depth = 1
        outer: while depth < maxDepth && !frontier.isEmpty {
            var nextFrontier: [SearchResults] = []
            nextFrontier.reserveCapacity(frontier.count)
            for move in frontier {
                let children = SearchResults(plyEnum: move.plyEnum)
                for parent in move.positions {
                    if timeIsUp() { break outer }
                    for dir in PlyEnum.userPlies {
                        let next = parent.userPly(plyEnum: dir)
                        if next.ply.isNotEmpty {
                            children.add(next.position.randomComputerPly().position)
                        }
                    }
                }
                if !children.positions.isEmpty {
                    nextFrontier.append(children)
                }
            }
            if nextFrontier.isEmpty { break }
            frontier = nextFrontier
            depth += 1
        }

        var bestResults: SearchResults?
        var bestValue = Int.min
        for candidate in frontier where !candidate.positions.isEmpty {
            let value = evaluate(candidate)
            if bestResults == nil || value > bestValue {
                bestValue = value
                bestResults = candidate
            }
        }
        return bestResults?.toResult(position: position, note: "N\(depth)") ?? AiResult.empty(position)
    }

    private func longestRandomPlayAdaptive(
        position: GamePosition,
        powerInitial: Int,
        timeIsUp: () -> Bool
    ) -> AiResult {
        let freeBoost: Int
        switch position.freeCount() {
        case 0...1: freeBoost = 4
        case 2...5: freeBoost = 3
        case 6...8: freeBoost = 2
        case 9...11: freeBoost = 1
        default: freeBoost = 0
        }
        var attemptsPowerOf2 = powerInitial + freeBoost

        let firstMoves = PlyEnum.userPlies
            .map { position.userPly(plyEnum: $0) }
            .filter { $0.ply.isNotEmpty }
        if firstMoves.isEmpty {
            return AiResult.empty(position)
        }

        let results = firstMoves.map { SearchResults(plyEnum: $0.ply.plyEnum) }
        var additionalAttempts = 0

        while true {
            let maxOuter = min(30, attemptsPowerOf2)
            let iterations = (1 << maxOuter) * 10
            attemptsLoop: for _ in 1...iterations {
                for index in firstMoves.indices {
                    if timeIsUp() { break attemptsLoop }
                    let start = firstMoves[index].position.randomComputerPly().position
                    results[index].add(playRandomTillEnd(start: start, timeIsUp: timeIsUp))
                }
            }

            var best: SearchResults?
            var bestScore = Int.min
            for res in results where !res.positions.isEmpty {
                let mean = res.meanScore
                if best == nil || mean > bestScore {
                    bestScore = mean
                    best = res
                }
            }
            let result = best?.toResult(position: position, note: "N\(attemptsPowerOf2)")
            if (result?.moreMovesMax ?? 0) > 50 || additionalAttempts > 13 || timeIsUp() {
                return result ?? moveWithMaxScore(position: position)
            }
            attemptsPowerOf2 += 1
            additionalAttempts += 1
        }
    }

    private func playRandomTillEnd(start: GamePosition, timeIsUp: () -> Bool) -> GamePosition {
        var position = start
        var iterations = 0
        while iterations < 500 && !timeIsUp() {
            iterations += 1
            let player = PlyAndPosition.allowedRandomPly(position: position)
            if player.ply.isEmpty { break }
            let computer = player.position.randomComputerPly()
            if computer.ply.isEmpty { break }
            position = computer.position
        }
        return position
    }
}

private extension Array where Element == Int {
    func meanInt() -> Int {
        if isEmpty { return 0 }
        let sum = reduce(Int64(0)) { $0 + Int64($1) }
        return Int(sum / Int64(count))
    }
}
