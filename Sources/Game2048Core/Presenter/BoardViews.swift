// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// A visual tile trackable across animations (ported from `Block.kt` / `PlacedBlock.kt`).
public struct PresentedBlock: Equatable, Hashable, Sendable {
    public let id: UUID
    public var piece: Piece
    public var square: Square

    public init(id: UUID = UUID(), piece: Piece, square: Square) {
        self.id = id
        self.piece = piece
        self.square = square
    }
}

/// Tracks presented blocks on the board synchronously with `Model.gamePosition` during moves,
/// undo, redo, bookmarks, and game loads. Ported from `BoardViews.kt`.
public final class BoardViews {
    public private(set) var blocks: [PresentedBlock] = []

    public init(blocks: [PresentedBlock] = []) {
        self.blocks = blocks
    }

    public func getAll(square: Square) -> [Piece] {
        blocks.filter { $0.square == square }.map { $0.piece }
    }

    public func findBlock(placedPiece: PlacedPiece) -> PresentedBlock? {
        blocks.first { $0.piece == placedPiece.piece && $0.square == placedPiece.square }
    }

    /// Returns the piece array matching `board.array` order for parity with upstream `presentedPieces()`.
    public func presentedPieces(board: Board) -> [Piece?] {
        board.array.map { sq in
            blocks.first { $0.square == sq }?.piece
        }
    }

    public func blocksOnBoard(board: Board) -> [[PresentedBlock]] {
        board.array.map { sq in
            blocks.filter { $0.square == sq }
        }
    }

    public func addBlock(placedPiece: PlacedPiece) -> PresentedBlock {
        // Avoid duplicate identical blocks on the same square.
        if let existingIdx = blocks.firstIndex(where: { $0.square == placedPiece.square && $0.piece == placedPiece.piece }) {
            return blocks[existingIdx]
        }
        let block = PresentedBlock(piece: placedPiece.piece, square: placedPiece.square)
        blocks.append(block)
        return block
    }

    public func moveBlock(from placedPiece: PlacedPiece, to destination: Square) {
        if let idx = blocks.firstIndex(where: { $0.piece == placedPiece.piece && $0.square == placedPiece.square }) {
            blocks[idx].square = destination
        }
    }

    public func removeBlock(_ block: PresentedBlock) {
        blocks.removeAll { $0.id == block.id }
    }

    public func removeAll() {
        blocks.removeAll()
    }

    public func load(position: GamePosition) {
        blocks = position.placedPieces().map { PresentedBlock(piece: $0.piece, square: $0.square) }
    }

    public func copy() -> BoardViews {
        BoardViews(blocks: blocks)
    }

    /// Applies a forward `Ply` animation sequence to `blocks`, matching `Presenter.presentPly`.
    public func applyForward(ply: Ply) {
        for move in ply.pieceMoves {
            switch move {
            case .place(let first):
                _ = addBlock(placedPiece: first)

            case .load(let position):
                load(position: position)

            case .one(let first, let destination):
                if let block = findBlock(placedPiece: first) {
                    moveBlock(from: PlacedPiece(piece: block.piece, square: block.square), to: destination)
                } else {
                    _ = addBlock(placedPiece: PlacedPiece(piece: first.piece, square: destination))
                }

            case .merge(let first, let second, let merged):
                let firstBlock = findBlock(placedPiece: first)
                let secondBlock = findBlock(placedPiece: second)
                if let fb = firstBlock { removeBlock(fb) }
                if let sb = secondBlock { removeBlock(sb) }
                _ = addBlock(placedPiece: merged)

            case .delay:
                break
            }
        }
    }

    /// Applies a reversed `Ply` (undo) to `blocks`, matching `Presenter.presentPlyReversed`.
    public func applyReversed(ply: Ply) {
        for move in ply.pieceMoves.reversed() {
            switch move {
            case .place(let first):
                if let block = findBlock(placedPiece: first) {
                    removeBlock(block)
                }

            case .load(let position):
                load(position: position)

            case .one(let first, let destination):
                let destPiece = PlacedPiece(piece: first.piece, square: destination)
                if let block = findBlock(placedPiece: destPiece) {
                    moveBlock(from: destPiece, to: first.square)
                } else if let fallback = blocks.first(where: { $0.piece == first.piece }) {
                    removeBlock(fallback)
                    _ = addBlock(placedPiece: first)
                }

            case .merge(let first, let second, let merged):
                if let mergedBlock = findBlock(placedPiece: merged) {
                    removeBlock(mergedBlock)
                } else {
                    blocks.removeAll { $0.square == merged.square }
                }
                _ = addBlock(placedPiece: PlacedPiece(piece: second.piece, square: merged.square))
                _ = addBlock(placedPiece: PlacedPiece(piece: first.piece, square: merged.square))
                if let secondBlock = findBlock(placedPiece: PlacedPiece(piece: second.piece, square: merged.square)) {
                    moveBlock(
                        from: PlacedPiece(piece: secondBlock.piece, square: secondBlock.square),
                        to: second.square
                    )
                }
                if let firstBlock = findBlock(placedPiece: PlacedPiece(piece: first.piece, square: merged.square)) {
                    moveBlock(
                        from: PlacedPiece(piece: firstBlock.piece, square: firstBlock.square),
                        to: first.square
                    )
                }

            case .delay:
                break
            }
        }
    }
}

/// Debounces rapid duplicate key presses (300ms threshold), ported from `DuplicateKeyPressFilter.kt`.
public final class DuplicateKeyPressFilter {
    private let minMillisBetweenPresses: Int64
    private var pressed: [String: Int64] = [:]
    private let nowMillis: () -> Int64

    public init(minMillisBetweenPresses: Int64 = 300, nowMillis: @escaping () -> Int64 = {
        Int64(Date().timeIntervalSince1970 * 1000.0)
    }) {
        self.minMillisBetweenPresses = minMillisBetweenPresses
        self.nowMillis = nowMillis
    }

    public func onPress(key: String, action: () -> Void) {
        let now = nowMillis()
        if let last = pressed[key], abs(now - last) < minMillisBetweenPresses {
            return
        }
        pressed[key] = now
        action()
    }
}

/// Board and screen geometry calculations ported from `ViewDataBase.kt` and `ViewData.kt`.
public struct ViewDataLayout: Equatable, Sendable {
    public static let defaultPortraitWidth: Double = 720
    public static let defaultPortraitHeight: Double = 1440
    public static let defaultPortraitRatio: Double = 0.5

    public let isPortrait: Bool
    public let viewWidth: Double
    public let viewHeight: Double
    public let gameViewWidth: Double
    public let gameViewHeight: Double
    public let gameScale: Double
    public let buttonMargin: Double
    public let cellMargin: Double
    public let buttonRadius: Double
    public let buttonSize: Double
    public let boardSize: BoardSizeEnum
    public let cellSize: Double
    public let boardWidth: Double

    public init(viewWidth: Double, viewHeight: Double, boardSize: BoardSizeEnum) {
        let safeW = max(1, viewWidth)
        let safeH = max(1, viewHeight)
        let portrait = safeW < safeH
        self.isPortrait = portrait
        self.viewWidth = safeW
        self.viewHeight = safeH
        self.boardSize = boardSize

        let ratio = Self.defaultPortraitRatio
        let gw: Double
        let gh: Double
        let scale: Double
        if portrait {
            let windowRatio = safeW / safeH
            if windowRatio >= ratio {
                gh = safeH
                gw = gh * ratio
                scale = gh / Self.defaultPortraitHeight
            } else {
                gw = safeW
                gh = gw / ratio
                scale = gw / Self.defaultPortraitWidth
            }
        } else {
            let windowRatio = safeH / safeW
            if windowRatio >= ratio {
                gw = safeW
                gh = gw * ratio
                scale = gh / Self.defaultPortraitWidth
            } else {
                gh = safeH
                gw = gh / ratio
                scale = gw / Self.defaultPortraitHeight
            }
        }
        self.gameViewWidth = gw
        self.gameViewHeight = gh
        self.gameScale = scale
        self.buttonMargin = 27.0 * scale
        self.cellMargin = 15.0 * scale
        self.buttonRadius = 8.0 * scale
        self.buttonSize = portrait
            ? (gw - 27.0 * scale * 6.0) / 5.0
            : (gw / 2.0 - 27.0 * scale * 6.0) / 5.0

        let availWidth = (portrait ? gw : gw / 2.0) - 27.0 * scale * 2.0 - 15.0 * scale * 2.0
        let cs = max(1.0, (availWidth - (15.0 * scale) * Double(boardSize.width)) / Double(boardSize.width))
        self.cellSize = cs
        self.boardWidth = cs * Double(boardSize.width) + (15.0 * scale) * Double(boardSize.width + 1)
    }

    /// Ported from `ViewData.moveTo`: constant tile velocity across moves regardless of distance.
    public func moveDurationMs(
        from: Square,
        to: Square,
        rawTimeMs: Double,
        animationScale: Double
    ) -> Double {
        let distancePerMove = max(1.0, (cellSize - 1.0) * Double(boardSize.width))
        let dx = abs(Double(to.x - from.x)) * (cellSize + cellMargin)
        let dy = abs(Double(to.y - from.y)) * (cellSize + cellMargin)
        let dist = max(hypot(dx, dy), 1.0)
        let scaled = max(1.0, animationScale)
        let millis = rawTimeMs * dist / scaled / distancePerMove
        return max(millis, 1.0)
    }
}
