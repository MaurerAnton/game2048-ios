// SPDX-License-Identifier: AGPL-3.0-only
// board.ts - Square, Board, PieceMove, Ply, GamePosition, GameClock & full upstream move engine

import {
  BoardSizeEnum,
  Direction,
  PieceValue,
  PlayerEnum,
  PlyEnum,
  Settings,
  USER_PLIES,
  boardSizeCount,
  boardWidth,
  pieceNext,
  plyEnumIsEmpty,
} from './pieces';

export interface Square {
  x: number;
  y: number;
  ind: number;
}

export interface PlacedPiece {
  piece: PieceValue;
  square: Square;
}

export type PieceMove =
  | { move: 'one'; first: PlacedPiece; destination: Square }
  | { move: 'merge'; first: PlacedPiece; second: PlacedPiece; merged: PlacedPiece }
  | { move: 'place'; first: PlacedPiece }
  | { move: 'load'; position: GamePosition }
  | { move: 'delay'; delayMs: number };

export function pieceMovePoints(move: PieceMove): number {
  if (move.move === 'merge') {
    return move.first.piece + move.second.piece;
  }
  if (move.move === 'load') {
    return move.position.score;
  }
  return 0;
}

export class Board {
  readonly settings: Settings;
  readonly boardSize: BoardSizeEnum;
  readonly width: number;
  readonly height: number;
  readonly size: number;
  readonly allowUsersMoveWithoutBlockMoves: boolean;
  readonly allowResultingTileToMerge: boolean;

  // Precomputed direct tables for fast O(1) traversal
  readonly nextToIterateTable: Record<Direction, Int32Array>;
  readonly nextInDirectionTable: Record<Direction, Int32Array>;

  constructor(settings: Settings, boardSize: BoardSizeEnum = settings.boardSize) {
    this.settings = settings;
    this.boardSize = boardSize;
    this.width = boardWidth(boardSize);
    this.height = this.width;
    this.size = boardSizeCount(boardSize);
    this.allowUsersMoveWithoutBlockMoves = settings.allowUsersMoveWithoutBlockMoves;
    this.allowResultingTileToMerge = settings.allowResultingTileToMerge;

    const dirs = [Direction.Left, Direction.Right, Direction.Up, Direction.Down];
    this.nextToIterateTable = {} as Record<Direction, Int32Array>;
    this.nextInDirectionTable = {} as Record<Direction, Int32Array>;

    for (const dir of dirs) {
      const iterArr = new Int32Array(this.size).fill(-1);
      const nextArr = new Int32Array(this.size).fill(-1);
      for (let ind = 0; ind < this.size; ind++) {
        const x = ind % this.width;
        const y = Math.floor(ind / this.width);
        nextArr[ind] = this.calcNextInDirection(x, y, dir);
        iterArr[ind] = this.calcNextToIterate(x, y, dir);
      }
      this.nextToIterateTable[dir] = iterArr;
      this.nextInDirectionTable[dir] = nextArr;
    }
  }

  private calcNextInDirection(x: number, y: number, dir: Direction): number {
    switch (dir) {
      case Direction.Left:
        return x > 0 ? x - 1 + y * this.width : -1;
      case Direction.Right:
        return x < this.width - 1 ? x + 1 + y * this.width : -1;
      case Direction.Up:
        return y > 0 ? x + (y - 1) * this.width : -1;
      case Direction.Down:
        return y < this.height - 1 ? x + (y + 1) * this.width : -1;
    }
  }

  private calcNextToIterate(x: number, y: number, dir: Direction): number {
    switch (dir) {
      case Direction.Left:
        if (x > 0) return x - 1 + y * this.width;
        if (y > 0) return this.width - 1 + (y - 1) * this.width;
        return -1;
      case Direction.Right:
        if (x < this.width - 1) return x + 1 + y * this.width;
        if (y < this.height - 1) return (y + 1) * this.width;
        return -1;
      case Direction.Up:
        if (y > 0) return x + (y - 1) * this.width;
        if (x > 0) return x - 1 + (this.height - 1) * this.width;
        return -1;
      case Direction.Down:
        if (y < this.height - 1) return x + (y + 1) * this.width;
        if (x < this.width - 1) return x + 1;
        return -1;
    }
  }

  firstSquareToIterate(direction: Direction): Square {
    const x = direction === Direction.Left || direction === Direction.Up ? this.width - 1 : 0;
    const y = direction === Direction.Left || direction === Direction.Up ? this.height - 1 : 0;
    return this.toSquare(x, y);
  }

  toSquare(x: number, y: number): Square {
    const ind = x + y * this.width;
    return { x, y, ind };
  }

  nextToIterate(square: Square, direction: Direction): Square | null {
    const idx = this.nextToIterateTable[direction][square.ind];
    return idx >= 0 ? { x: idx % this.width, y: Math.floor(idx / this.width), ind: idx } : null;
  }

  nextInDirection(square: Square, direction: Direction): Square | null {
    const idx = this.nextInDirectionTable[direction][square.ind];
    return idx >= 0 ? { x: idx % this.width, y: Math.floor(idx / this.width), ind: idx } : null;
  }
}

export interface Ply {
  player: PlayerEnum;
  plyEnum: PlyEnum;
  seconds: number;
  retries: number;
  pieceMoves: PieceMove[];
}

export function plyIsEmpty(ply: Ply): boolean {
  return plyEnumIsEmpty(ply.plyEnum);
}

export function plyIsNotEmpty(ply: Ply): boolean {
  return !plyIsEmpty(ply);
}

export function plyPoints(ply: Ply): number {
  return ply.pieceMoves.reduce((acc, m) => acc + pieceMovePoints(m), 0);
}

export function plyIsValid(ply: Ply, board: Board): boolean {
  if (plyIsEmpty(ply)) return false;
  return ply.pieceMoves.length > 0 || (ply.player === PlayerEnum.User && board.allowUsersMoveWithoutBlockMoves);
}

export function makeEmptyPly(): Ply {
  return { player: PlayerEnum.Composer, plyEnum: PlyEnum.Empty, seconds: 0, retries: 0, pieceMoves: [] };
}

export function makeComposerPly(position: GamePosition): Ply {
  return {
    player: PlayerEnum.Composer,
    plyEnum: PlyEnum.Load,
    seconds: position.playedSeconds,
    retries: 0,
    pieceMoves: [{ move: 'load', position }],
  };
}

export function makeComputerPly(placed: PlacedPiece, seconds: number): Ply {
  return {
    player: PlayerEnum.Computer,
    plyEnum: PlyEnum.Place,
    seconds,
    retries: 0,
    pieceMoves: [{ move: 'place', first: placed }],
  };
}

export function makeUserPly(
  plyEnum: PlyEnum,
  seconds: number,
  retries: number,
  pieceMoves: PieceMove[],
): Ply {
  return { player: PlayerEnum.User, plyEnum, seconds, retries, pieceMoves };
}

export function makeDelayPly(delayMs = 500): Ply {
  return {
    player: PlayerEnum.Composer,
    plyEnum: PlyEnum.Delay,
    seconds: 0,
    retries: 0,
    pieceMoves: [{ move: 'delay', delayMs }],
  };
}

export interface PlyAndPosition {
  ply: Ply;
  position: GamePosition;
}

export class GamePosition {
  readonly board: Board;
  pieces: (PieceValue | null)[];
  score: number;
  startingDateTime: Date;
  playedSeconds: number;
  retries: number;
  plyNumber: number;

  constructor(
    board: Board,
    pieces?: (PieceValue | null)[],
    score = 0,
    startingDateTime: Date = new Date(),
    playedSeconds = 0,
    retries = 0,
    plyNumber = 0,
  ) {
    this.board = board;
    this.pieces = pieces ? pieces.slice() : new Array<PieceValue | null>(board.size).fill(null);
    this.score = score;
    this.startingDateTime = startingDateTime;
    this.playedSeconds = playedSeconds;
    this.retries = retries;
    this.plyNumber = plyNumber;
  }

  get moveNumber(): number {
    if (this.plyNumber < 2) return 1;
    return this.plyNumber % 2 === 1 ? (this.plyNumber + 1) / 2 : (this.plyNumber + 2) / 2;
  }

  copy(): GamePosition {
    return new GamePosition(
      this.board,
      this.pieces,
      this.score,
      this.startingDateTime,
      this.playedSeconds,
      this.retries,
      this.plyNumber,
    );
  }

  pieceAt(square: Square): PieceValue | null {
    return this.pieces[square.ind] ?? null;
  }

  setPieceAt(square: Square, piece: PieceValue | null): void {
    this.pieces[square.ind] = piece;
  }

  freeCount(): number {
    let n = 0;
    for (const p of this.pieces) if (p === null) n++;
    return n;
  }

  findFreeSquare(freeIndToFind: number): Square | null {
    let seen = 0;
    for (let ind = 0; ind < this.pieces.length; ind++) {
      if (this.pieces[ind] === null) {
        if (seen === freeIndToFind) {
          return {
            x: ind % this.board.width,
            y: Math.floor(ind / this.board.width),
            ind,
          };
        }
        seen++;
      }
    }
    return null;
  }

  getRandomFreeSquare(): Square | null {
    const free = this.freeCount();
    if (free === 0) return null;
    return this.findFreeSquare(Math.floor(Math.random() * free));
  }

  nextPlacedPieceInThe(square: Square, direction: Direction): PlacedPiece | null {
    let current: Square | null = square;
    while (current) {
      const piece = this.pieces[current.ind] ?? null;
      if (piece !== null) {
        return { piece, square: current };
      }
      current = this.board.nextInDirection(current, direction);
    }
    return null;
  }

  userPly(plyEnum: PlyEnum, prevAttempt?: Ply): PlyAndPosition {
    if (!USER_PLIES.includes(plyEnum)) {
      return emptyPlyAndPosition(this.board);
    }
    const working = new GamePosition(
      this.board,
      this.pieces,
      this.score,
      new Date(),
      this.playedSeconds,
      this.retries,
      this.plyNumber + 1,
    );
    const pieceMoves: PieceMove[] = [];
    const swipeDir = plyEnum === PlyEnum.Left
      ? Direction.Left
      : plyEnum === PlyEnum.Right
        ? Direction.Right
        : plyEnum === PlyEnum.Up
          ? Direction.Up
          : Direction.Down;
    // Matching upstream GamePosition.swift: reverseDirection() is the grid-scan & pull direction
    // (e.g. PlyEnum.Left scans left-to-right starting at (0,0) while pulling tiles leftward).
    const direction = plyEnumReverseDirection(swipeDir);
    let square: Square | null = this.board.firstSquareToIterate(direction);

    while (square) {
      const found = working.nextPlacedPieceInThe(square, direction);
      if (found) {
        working.setPieceAt(found.square, null);
        const next = working.nextPlacedPieceInThe(found.square, direction);
        if (next && next.piece === found.piece) {
          const mergedVal = pieceNext(found.piece);
          working.setPieceAt(square, mergedVal);
          working.setPieceAt(next.square, null);
          const mergeMove: PieceMove = {
            move: 'merge',
            first: found,
            second: next,
            merged: { piece: mergedVal, square },
          };
          pieceMoves.push(mergeMove);
          working.score += pieceMovePoints(mergeMove);
          if (!this.board.allowResultingTileToMerge) {
            square = this.board.nextToIterate(square, direction);
          }
        } else {
          if (found.square.ind !== square.ind) {
            const oneMove: PieceMove = { move: 'one', first: found, destination: square };
            pieceMoves.push(oneMove);
            working.score += pieceMovePoints(oneMove);
          }
          working.setPieceAt(square, found.piece);
          square = this.board.nextToIterate(square, direction);
        }
      } else {
        square = this.board.nextToIterate(square, direction);
      }
    }

    const plyRetries = prevAttempt ? prevAttempt.retries + 1 : 0;
    const ply = makeUserPly(plyEnum, this.playedSeconds, plyRetries, pieceMoves);
    working.retries += ply.retries;
    if (plyIsValid(ply, this.board)) {
      return { ply, position: working };
    }
    return emptyPlyAndPosition(this.board);
  }

  composerPly(position: GamePosition, isRedo = false): PlyAndPosition {
    return this.play(makeComposerPly(position), isRedo);
  }

  randomComputerPly(fixedPiece?: PieceValue): PlyAndPosition {
    const square = this.getRandomFreeSquare();
    if (!square) return emptyPlyAndPosition(this.board);
    const piece = fixedPiece ?? (Math.random() < 0.9 ? PieceValue.N2 : PieceValue.N4);
    return this.computerPly({ piece, square });
  }

  computerPly(placed: PlacedPiece): PlyAndPosition {
    const ply = makeComputerPly(placed, this.playedSeconds);
    return this.play(ply, false);
  }

  play(ply: Ply, isRedo = false): PlyAndPosition {
    const working = isRedo
      ? new GamePosition(
          this.board,
          this.pieces,
          this.score,
          this.startingDateTime,
          ply.seconds === 0 ? this.playedSeconds : ply.seconds,
          this.retries,
          this.plyNumber + 1,
        )
      : new GamePosition(
          this.board,
          this.pieces,
          this.score,
          new Date(),
          this.playedSeconds,
          this.retries,
          this.plyNumber + 1,
        );
    for (const move of ply.pieceMoves) {
      working.score += pieceMovePoints(move);
      switch (move.move) {
        case 'place':
          working.setPieceAt(move.first.square, move.first.piece);
          break;
        case 'load':
          return { ply, position: move.position.copy() };
        case 'one':
          working.setPieceAt(move.first.square, null);
          working.setPieceAt(move.destination, move.first.piece);
          break;
        case 'merge':
          working.setPieceAt(move.first.square, null);
          working.setPieceAt(move.second.square, null);
          working.setPieceAt(move.merged.square, move.merged.piece);
          break;
        case 'delay':
          break;
      }
    }
    working.retries += ply.retries;
    return { ply, position: working };
  }

  playReversed(ply: Ply): PlyAndPosition {
    const working = new GamePosition(
      this.board,
      this.pieces,
      this.score,
      this.startingDateTime,
      ply.seconds === 0 ? this.playedSeconds : ply.seconds,
      this.retries,
      this.plyNumber - 1,
    );
    working.retries -= ply.retries;
    for (let i = ply.pieceMoves.length - 1; i >= 0; i--) {
      const move = ply.pieceMoves[i];
      working.score -= pieceMovePoints(move);
      switch (move.move) {
        case 'place':
          working.setPieceAt(move.first.square, null);
          break;
        case 'load':
          return { ply, position: move.position.copy() };
        case 'one':
          working.setPieceAt(move.destination, null);
          working.setPieceAt(move.first.square, move.first.piece);
          break;
        case 'merge':
          working.setPieceAt(move.merged.square, null);
          working.setPieceAt(move.second.square, move.second.piece);
          working.setPieceAt(move.first.square, move.first.piece);
          break;
        case 'delay':
          break;
      }
    }
    return { ply, position: working };
  }

  noMoreMoves(): boolean {
    if (this.freeCount() > 0) return false;
    return !this.anyMergeableTile();
  }

  anyMergeableTile(): boolean {
    const w = this.board.width;
    const h = this.board.height;
    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const p = this.pieces[x + y * w];
        if (p === null) return true;
        if (x + 1 < w && this.pieces[x + 1 + y * w] === p) return true;
        if (y + 1 < h && this.pieces[x + (y + 1) * w] === p) return true;
      }
    }
    return false;
  }

  toJsonMap(): Record<string, unknown> {
    const piecesStr = this.pieces.map((p) => (p === null ? 0 : p)).join(',');
    return {
      plyNumber: this.plyNumber,
      pieces: piecesStr,
      score: this.score,
      time: this.startingDateTime.toISOString().replace(/\.\d{3}Z$/, 'Z'),
      playedSeconds: this.playedSeconds,
      retries: this.retries,
    };
  }
}

function plyEnumReverseDirection(dir: Direction): Direction {
  switch (dir) {
    case Direction.Left:
      return Direction.Right;
    case Direction.Right:
      return Direction.Left;
    case Direction.Up:
      return Direction.Down;
    case Direction.Down:
      return Direction.Up;
  }
}

export function emptyPlyAndPosition(board: Board): PlyAndPosition {
  return { ply: makeEmptyPly(), position: new GamePosition(board) };
}

export function allowedRandomPly(position: GamePosition): PlyAndPosition {
  const shuffled = USER_PLIES.slice().sort(() => Math.random() - 0.5);
  for (const dir of shuffled) {
    const res = position.userPly(dir);
    if (plyIsNotEmpty(res.ply)) return res;
  }
  return emptyPlyAndPosition(position.board);
}
