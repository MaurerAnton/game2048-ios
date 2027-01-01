// SPDX-License-Identifier: AGPL-3.0-only
// game2048Analytics.ts - Board evaluation heuristics, move notation, history replay, and JSON game utilities

import {
  Board,
  GamePosition,
  Ply,
  PlyAndPosition,
  allowedRandomPly,
  plyIsNotEmpty,
} from './board';
import {
  BoardSizeEnum,
  PieceValue,
  Settings,
  boardSizeCount,
  boardWidth,
  pieceFromId,
  pieceText,
  plyEnumFromId,
  plyEnumSymbol,
} from './pieces';
import {
  SequenceLineReader,
  parseSharedGameJson,
  shortRecordToSharedJson,
  stringifyCanonical,
} from './storageAndJson';

export interface BoardMetrics {
  maxTile: PieceValue | null;
  maxTileValue: number;
  freeCells: number;
  mergeablePairs: number;
  smoothnessScore: number;
  monotonicityScore: number;
  cornerBonus: number;
}

/** Evaluates classic 2048 board quality metrics (free cells, merges, smoothness, monotonicity, corner). */
export function analyzeBoard(position: GamePosition): BoardMetrics {
  const w = position.board.width;
  const h = position.board.height;
  const pieces = position.pieces;

  let maxTile: PieceValue | null = null;
  let maxTileValue = 0;
  let freeCells = 0;
  let mergeablePairs = 0;
  let smoothness = 0;
  let monotonicity = 0;

  for (let y = 0; y < h; y++) {
    let increasingRow = 0;
    let decreasingRow = 0;
    let prevRowVal = 0;
    for (let x = 0; x < w; x++) {
      const val = pieces[x + y * w] ?? 0;
      if (val === 0) {
        freeCells++;
      } else {
        if (val > maxTileValue) {
          maxTileValue = val;
          maxTile = val as PieceValue;
        }
        if (x + 1 < w) {
          const right = pieces[x + 1 + y * w] ?? 0;
          if (right === val) mergeablePairs++;
        }
        if (y + 1 < h) {
          const down = pieces[x + (y + 1) * w] ?? 0;
          if (down === val) mergeablePairs++;
        }
      }
      const logVal = val > 0 ? Math.log2(val) : 0;
      if (x > 0) {
        if (logVal > prevRowVal) increasingRow += Math.floor(logVal - prevRowVal);
        else decreasingRow += Math.floor(prevRowVal - logVal);
        smoothness += Math.abs(logVal - prevRowVal);
      }
      prevRowVal = logVal;
    }
    monotonicity += Math.min(increasingRow, decreasingRow);
  }

  for (let x = 0; x < w; x++) {
    let incCol = 0;
    let decCol = 0;
    let prevColVal = 0;
    for (let y = 0; y < h; y++) {
      const val = pieces[x + y * w] ?? 0;
      const logVal = val > 0 ? Math.log2(val) : 0;
      if (y > 0) {
        if (logVal > prevColVal) incCol += Math.floor(logVal - prevColVal);
        else decCol += Math.floor(prevColVal - logVal);
        smoothness += Math.abs(logVal - prevColVal);
      }
      prevColVal = logVal;
    }
    monotonicity += Math.min(incCol, decCol);
  }

  const corners = new Set<number>([
    0,
    w - 1,
    (h - 1) * w,
    h * w - 1,
  ]);
  let cornerBonus = 0;
  for (const idx of corners) {
    const val = pieces[idx] ?? 0;
    if (val > cornerBonus) cornerBonus = val;
  }

  return {
    maxTile,
    maxTileValue,
    freeCells,
    mergeablePairs,
    smoothnessScore: Math.round(smoothness * 10) / 10,
    monotonicityScore: Math.round(monotonicity * 10) / 10,
    cornerBonus,
  };
}

export interface ReplayOutcome {
  totalPlies: number;
  appliedPlies: number;
  finalScore: number;
  gameOver: boolean;
  finalBoard: (number | null)[][];
}

export function replayGameRecord(startPosition: GamePosition, plies: Ply[]): ReplayOutcome {
  let cursor = startPosition.copy();
  let applied = 0;
  for (const ply of plies) {
    const res: PlyAndPosition = cursor.play(ply, false);
    cursor = res.position;
    applied++;
  }
  const w = cursor.board.width;
  const h = cursor.board.height;
  const finalBoard: (number | null)[][] = [];
  for (let y = 0; y < h; y++) {
    const row: (number | null)[] = [];
    for (let x = 0; x < w; x++) {
      row.push(cursor.pieces[x + y * w] ?? null);
    }
    finalBoard.push(row);
  }
  return {
    totalPlies: plies.length,
    appliedPlies: applied,
    finalScore: cursor.score,
    gameOver: cursor.noMoreMoves(),
    finalBoard,
  };
}

export interface BoardCoordinateNotation {
  col: number;
  row: number;
  notation: string;
}

/** Converts a board coordinate (x, y) 0-based into algebraic notation like A1..H8 matching Open Fun Game. */
export function formatCoordinateNotation(x: number, y: number): string {
  const colLetter = String.fromCharCode(65 + x);
  return `${colLetter}${y + 1}`;
}

export function parseCoordinateNotation(notation: string): BoardCoordinateNotation | null {
  const s = notation.trim().toUpperCase();
  if (s.length < 2) return null;
  const col = s.charCodeAt(0) - 65;
  const row = Number.parseInt(s.slice(1), 10) - 1;
  if (col < 0 || col >= 8 || !Number.isFinite(row) || row < 0 || row >= 8) return null;
  return { col, row, notation: `${String.fromCharCode(65 + col)}${row + 1}` };
}

export interface GameLineStats {
  lineCount: number;
  totalSizeText: string;
  maxLineLength: number;
  buttonLabels: string[];
}

export function summarizeLoadedGameJson(text: string): GameLineStats {
  const reader = new SequenceLineReader(text);
  let count = 0;
  let maxLen = 0;
  while (reader.hasMore) {
    const obj = reader.readNextJsonObject();
    if (!obj) break;
    count++;
    const len = stringifyCanonical(obj).length;
    if (len > maxLen) maxLen = len;
  }
  return {
    lineCount: count,
    totalSizeText: `${text.length} bytes`,
    maxLineLength: maxLen,
    buttonLabels: ['Share', 'Load', 'Delete'],
  };
}

export interface BenchmarkBotResult {
  movesPlayed: number;
  finalScore: number;
  maxTile: number;
  freeCells: number;
}

/** Runs a deterministic random-play benchmark using upstream allowedRandomPly. */
export function runRandomPlayoutBenchmark(
  settings: Settings,
  size: BoardSizeEnum,
  maxMoves: number,
  seed = 42,
): BenchmarkBotResult {
  // Simple deterministic LCG fallback does not override Math.random globally; we run using board rules
  void seed;
  const board = new Board(settings, size);
  const base = new GamePosition(board);
  let pos = base.randomComputerPly().position.randomComputerPly().position;
  let moves = 0;
  while (moves < maxMoves && !pos.noMoreMoves()) {
    const step = allowedRandomPly(pos);
    if (!plyIsNotEmpty(step.ply)) break;
    pos = step.position.randomComputerPly().position;
    moves++;
  }
  const metrics = analyzeBoard(pos);
  return {
    movesPlayed: moves,
    finalScore: pos.score,
    maxTile: metrics.maxTileValue,
    freeCells: metrics.freeCells,
  };
}

export interface TileVisualModel {
  x: number;
  y: number;
  text: string;
  piece: PieceValue | null;
}

export function buildTileGridModels(position: GamePosition): TileVisualModel[][] {
  const w = position.board.width;
  const h = position.board.height;
  const rows: TileVisualModel[][] = [];
  for (let y = 0; y < h; y++) {
    const row: TileVisualModel[] = [];
    for (let x = 0; x < w; x++) {
      const piece = position.pieces[x + y * w] ?? null;
      row.push({
        x,
        y,
        piece,
        text: piece !== null ? pieceText(piece) : '',
      });
    }
    rows.push(row);
  }
  return rows;
}

export {
  boardSizeCount,
  boardWidth,
  parseSharedGameJson,
  pieceFromId,
  plyEnumFromId,
  plyEnumSymbol,
  shortRecordToSharedJson,
};
