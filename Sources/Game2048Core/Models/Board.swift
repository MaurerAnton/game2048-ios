// SPDX-License-Identifier: AGPL-3.0-only
// Ported from andstatus/game2048 (commit 572e317, Apache-2.0)
// Swift/SwiftUI port Copyright (c) 2026 Anton Maurer (AGPL-3.0-only)

import Foundation

/// Board geometry, traversal order, and rule flags ported from upstream `Board.kt`.
public final class Board {
    public let settings: Settings
    public let boardSize: BoardSizeEnum
    public let allowUsersMoveWithoutBlockMoves: Bool
    public let allowResultingTileToMerge: Bool

    public var width: Int { boardSize.width }
    public var height: Int { boardSize.height }
    public var size: Int { boardSize.size }
    public let array: [Square]
    public let emptyPosition: PlyAndPosition

    public init(settings: Settings, boardSize: BoardSizeEnum) {
        self.settings = settings
        self.boardSize = boardSize
        self.allowUsersMoveWithoutBlockMoves = settings.allowUsersMoveWithoutBlockMoves
        self.allowResultingTileToMerge = settings.allowResultingTileToMerge

        var squares: [Square] = []
        squares.reserveCapacity(boardSize.size)
        for ind in 0..<boardSize.size {
            let sq = Square(x: ind % boardSize.width, y: ind / boardSize.width, ind: ind)
            squares.append(sq)
        }
        self.array = squares
        self.emptyPosition = PlyAndPosition(ply: Ply.emptyPly, position: GamePosition(board: self))

        // Precompute nextToIterate and nextInDirections links exactly as upstream Board.kt.
        for square in self.array {
            square.nextToIterate[Direction.left.rawValue] = Self.nextSquareToIterate(
                from: square, direction: .left, width: width, height: height, board: self
            )
            square.nextToIterate[Direction.right.rawValue] = Self.nextSquareToIterate(
                from: square, direction: .right, width: width, height: height, board: self
            )
            square.nextToIterate[Direction.up.rawValue] = Self.nextSquareToIterate(
                from: square, direction: .up, width: width, height: height, board: self
            )
            square.nextToIterate[Direction.down.rawValue] = Self.nextSquareToIterate(
                from: square, direction: .down, width: width, height: height, board: self
            )
            square.nextInDirections[Direction.left.rawValue] = Self.nextSquareInDirection(
                from: square, direction: .left, width: width, height: height, board: self
            )
            square.nextInDirections[Direction.right.rawValue] = Self.nextSquareInDirection(
                from: square, direction: .right, width: width, height: height, board: self
            )
            square.nextInDirections[Direction.up.rawValue] = Self.nextSquareInDirection(
                from: square, direction: .up, width: width, height: height, board: self
            )
            square.nextInDirections[Direction.down.rawValue] = Self.nextSquareInDirection(
                from: square, direction: .down, width: width, height: height, board: self
            )
        }
    }

    public convenience init(settings: Settings) {
        self.init(settings: settings, boardSize: settings.boardSize)
    }

    public func firstSquareToIterate(direction: Direction) -> Square {
        switch direction {
        case .left, .up:
            return toSquare(x: width - 1, y: height - 1)
        case .right, .down:
            return toSquare(x: 0, y: 0)
        }
    }

    private static func nextSquareToIterate(
        from square: Square, direction: Direction, width: Int, height: Int, board: Board
    ) -> Square? {
        let x = square.x
        let y = square.y
        switch direction {
        case .left:
            if x > 0 { return board.toSquare(x: x - 1, y: y) }
            if y > 0 { return board.toSquare(x: width - 1, y: y - 1) }
            return nil
        case .right:
            if x < width - 1 { return board.toSquare(x: x + 1, y: y) }
            if y < height - 1 { return board.toSquare(x: 0, y: y + 1) }
            return nil
        case .up:
            if y > 0 { return board.toSquare(x: x, y: y - 1) }
            if x > 0 { return board.toSquare(x: x - 1, y: height - 1) }
            return nil
        case .down:
            if y < height - 1 { return board.toSquare(x: x, y: y + 1) }
            if x < width - 1 { return board.toSquare(x: x + 1, y: 0) }
            return nil
        }
    }

    private static func nextSquareInDirection(
        from square: Square, direction: Direction, width: Int, height: Int, board: Board
    ) -> Square? {
        let x = square.x
        let y = square.y
        switch direction {
        case .left:
            return x > 0 ? board.toSquare(x: x - 1, y: y) : nil
        case .right:
            return x < width - 1 ? board.toSquare(x: x + 1, y: y) : nil
        case .up:
            return y > 0 ? board.toSquare(x: x, y: y - 1) : nil
        case .down:
            return y < height - 1 ? board.toSquare(x: x, y: y + 1) : nil
        }
    }

    public func toSquare(x: Int, y: Int) -> Square {
        array[x + y * width]
    }
}
