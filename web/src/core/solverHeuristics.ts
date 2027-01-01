// SPDX-License-Identifier: AGPL-3.0-only
// solverHeuristics.ts - Expectimax 2-ply board evaluator, corner trap detection, and historical benchmark loader

import {
  GamePosition,
  plyIsNotEmpty,
  plyPoints,
} from './board';
import {
  BoardSizeEnum,
  PieceValue,
  PlyEnum,
  USER_PLIES,
  boardWidth,
  pieceNext,
  pieceText,
} from './pieces';
import {
  SequenceLineReader,
} from './storageAndJson';
import { analyzeBoard, type BoardMetrics } from './game2048Analytics';

export interface EvaluatedMove {
  plyEnum: PlyEnum;
  immediatePoints: number;
  heuristicScore: number;
  freeCells: number;
  maxTileAfter: number;
}

/** Scores a board state using standard 2048 positional corner + snake + smoothness heuristics. */
export function evaluateExpectimax(position: GamePosition): number {
  const m = analyzeBoard(position);
  const w = position.board.width;
  const h = position.board.height;
  const snake = computeSnakeWeight(position);

  // Corner preservation strongly rewards keeping max tile in a corner
  const maxVal = m.maxTileValue;
  const cornerRatio = maxVal > 0 ? m.cornerBonus / maxVal : 0;

  const emptyWeight = m.freeCells * 2.7;
  const smoothWeight = -m.smoothnessScore * 0.1;
  const monoWeight = -m.monotonicityScore * 1.0;
  const mergeWeight = m.mergeablePairs * 1.5;
  const snakeWeight = snake * 0.25;
  const cornerWeight = cornerRatio * 4.0;
  const maxWeight = maxVal > 0 ? Math.log2(maxVal) * 1.5 : 0;

  return (
    emptyWeight +
    smoothWeight +
    monoWeight +
    mergeWeight +
    snakeWeight +
    cornerWeight +
    maxWeight +
    w * 0.0 +
    h * 0.0
  );
}

/** Computes the classic snake path sum from top-left alternating corners. */
export function computeSnakeWeight(position: GamePosition): number {
  const w = position.board.width;
  const h = position.board.height;
  const pieces = position.pieces;
  const ordered: number[] = [];
  for (let y = 0; y < h; y++) {
    if (y % 2 === 0) {
      for (let x = 0; x < w; x++) {
        ordered.push(Math.log2(pieces[x + y * w] || 1));
      }
    } else {
      for (let x = w - 1; x >= 0; x--) {
        ordered.push(Math.log2(pieces[x + y * w] || 1));
      }
    }
  }
  let sum = 0;
  let weight = 1;
  for (let i = 0; i < ordered.length; i++) {
    sum += ordered[i] * Math.pow(0.85, i) * weight;
    weight = 1;
  }
  return sum;
}

/** Evaluates all legal user moves with 1-ply expectation over 2/4 spawns in every free cell. */
export function evaluateAllMoves(position: GamePosition): EvaluatedMove[] {
  const results: EvaluatedMove[] = [];
  for (const dir of USER_PLIES) {
    const move = position.userPly(dir);
    if (!plyIsNotEmpty(move.ply)) continue;
    const afterMove = move.position;
    const freeIndices: number[] = [];
    for (let i = 0; i < afterMove.pieces.length; i++) {
      if (afterMove.pieces[i] === null) freeIndices.push(i);
    }
    let expectedScore = 0;
    if (freeIndices.length === 0) {
      expectedScore = evaluateExpectimax(afterMove);
    } else {
      const w = afterMove.board.width;
      for (const ind of freeIndices) {
        for (const [spawn, prob] of [
          [PieceValue.N2, 0.9],
          [PieceValue.N4, 0.1],
        ] as [PieceValue, number][]) {
          const nextBoard = afterMove.copy();
          const sq = { x: ind % w, y: Math.floor(ind / w), ind };
          nextBoard.setPieceAt(sq, spawn);
          expectedScore += prob * evaluateExpectimax(nextBoard);
        }
      }
      expectedScore /= freeIndices.length;
    }
    const stats = analyzeBoard(afterMove);
    results.push({
      plyEnum: dir,
      immediatePoints: plyPoints(move.ply),
      heuristicScore: Math.round(expectedScore * 100) / 100,
      freeCells: stats.freeCells,
      maxTileAfter: stats.maxTileValue,
    });
  }
  results.sort((a, b) => b.heuristicScore - a.heuristicScore);
  return results;
}

export function selectBestExpectimaxMove(position: GamePosition): PlyEnum | null {
  const scored = evaluateAllMoves(position);
  return scored[0]?.plyEnum ?? null;
}

export interface CornerTrapReport {
  maxTile: PieceValue | null;
  inCorner: boolean;
  cornerValue: number;
  recommendation: string;
}

export function inspectCornerTrap(position: GamePosition): CornerTrapReport {
  const m: BoardMetrics = analyzeBoard(position);
  const inCorner = m.maxTileValue > 0 && m.cornerBonus === m.maxTileValue;
  return {
    maxTile: m.maxTile,
    inCorner,
    cornerValue: m.cornerBonus,
    recommendation: inCorner
      ? 'Max tile is well anchored in a corner.'
      : 'Consider sliding toward a corner to keep the largest tile anchored.',
  };
}

export interface FixtureParseSummary {
  header: Record<string, unknown>;
  plyCount: number;
  finalScore: number;
  finalPlyNumber: number;
}

/** Parses an upstream concatenated `.game2048.json` file and returns structural summary. */
export function summarizeJsonGameFile(rawText: string): FixtureParseSummary | null {
  const reader = new SequenceLineReader(rawText);
  const header = reader.readNextJsonObject();
  if (!header || typeof header !== 'object') return null;
  const h = header as Record<string, unknown>;
  const finalBoard = (h.finalBoard ?? h.finalPosition) as Record<string, unknown> | undefined;
  const finalScore = Number(finalBoard?.score ?? 0);
  const finalPlyNumber = Number(finalBoard?.plyNumber ?? finalBoard?.moveNumber ?? 0);
  let plyCount = 0;
  while (reader.hasMore) {
    const obj = reader.readNextJsonObject();
    if (!obj) break;
    plyCount++;
  }
  return {
    header: h,
    plyCount,
    finalScore,
    finalPlyNumber,
  };
}

export function describeTileProgression(position: GamePosition): string[] {
  const values = Array.from(new Set(position.pieces.filter((p): p is PieceValue => p !== null)));
  values.sort((a, b) => a - b);
  return values.map((v) => {
    const next = pieceNext(v);
    return `${pieceText(v)} -> ${pieceText(next)}`;
  });
}

export function tileColorAccessibilityLabel(piece: PieceValue | null, boardSize: BoardSizeEnum): string {
  const w = boardWidth(boardSize);
  return piece === null ? `Empty tile on ${w}x${w} board` : `Tile ${pieceText(piece)} on ${w}x${w} board`;
}
