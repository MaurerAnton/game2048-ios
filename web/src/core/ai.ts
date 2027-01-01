// SPDX-License-Identifier: AGPL-3.0-only
// ai.ts - All 5 upstream AI algorithms ported faithfully from AiPlayer.swift (Random, MaxScore1, MaxEmptyN, MaxScoreN, LongestRandomPlay)

import {
  Board,
  GamePosition,
  PieceMove,
  PlacedPiece,
  Ply,
  PlyAndPosition,
  allowedRandomPly,
  emptyPlyAndPosition,
  makeEmptyPly,
  plyIsNotEmpty,
  plyPoints,
} from './board';
import {
  AiAlgorithm,
  PieceMoveEnum,
  PlyEnum,
  PlayerEnum,
  USER_PLIES,
  pieceFromId,
} from './pieces';

export interface AiResult {
  plyEnum: PlyEnum;
  referencePosition: GamePosition;
  maxPosition: GamePosition;
  note?: string;
  initialPosition: GamePosition;
  takenMillis: number;
}

function makeEmptyAiResult(position: GamePosition): AiResult {
  return {
    plyEnum: PlyEnum.Empty,
    referencePosition: position.copy(),
    maxPosition: position.copy(),
    initialPosition: position,
    takenMillis: 0,
  };
}

export function aiResultFromPlyAndPosition(res: PlyAndPosition): AiResult {
  return {
    plyEnum: res.ply.plyEnum,
    referencePosition: res.position.copy(),
    maxPosition: res.position.copy(),
    initialPosition: res.position,
    takenMillis: 0,
  };
}

class SearchResults {
  readonly plyEnum: PlyEnum;
  positions: GamePosition[] = [];
  private count = 0;
  private totalScore = 0;
  private bestPosition: GamePosition | null = null;

  constructor(plyEnum: PlyEnum) {
    this.plyEnum = plyEnum;
  }

  get meanScore(): number {
    return this.count > 0 ? Math.trunc(this.totalScore / this.count) : 0;
  }

  get medianPosition(): GamePosition {
    const sorted = this.positions.slice().sort((a, b) => a.score - b.score);
    return sorted[Math.floor(sorted.length / 2)];
  }

  add(position: GamePosition): void {
    this.count++;
    this.totalScore += position.score;
    if (!this.bestPosition || position.score > this.bestPosition.score) {
      this.bestPosition = position;
    }
    if (this.positions.length < 256) {
      this.positions.push(position);
    } else {
      const idx = Math.floor(Math.random() * this.count);
      if (idx < 256) this.positions[idx] = position;
    }
  }

  toResult(position: GamePosition, note: string): AiResult | null {
    if (!this.bestPosition || this.positions.length === 0) return null;
    return {
      plyEnum: this.plyEnum,
      referencePosition: this.medianPosition,
      maxPosition: this.bestPosition,
      note,
      initialPosition: position,
      takenMillis: 0,
    };
  }
}

function meanInt(values: number[]): number {
  if (values.length === 0) return 0;
  return Math.trunc(values.reduce((a, b) => a + b, 0) / values.length);
}

export class AiPlayer {
  private readonly algorithmProvider: () => AiAlgorithm;
  private readonly maxSecondsOverride?: number;

  constructor(algorithmProvider: () => AiAlgorithm, maxSecondsOverride?: number) {
    this.algorithmProvider = algorithmProvider;
    this.maxSecondsOverride = maxSecondsOverride;
  }

  calcNextPly(position: GamePosition): AiResult {
    const algorithm = this.algorithmProvider();
    const startTime = performance.now();
    const maxSeconds = this.maxSecondsOverride ?? (algorithm === AiAlgorithm.LongestRandomPlay ? 10.0 : 5.0);
    const timeIsUp = (): boolean => (performance.now() - startTime) / 1000 >= maxSeconds;

    let result: AiResult;
    switch (algorithm) {
      case AiAlgorithm.Random: {
        const allowed = allowedRandomPly(position);
        result = {
          plyEnum: allowed.ply.plyEnum,
          referencePosition: allowed.position,
          maxPosition: allowed.position,
          initialPosition: position,
          takenMillis: 0,
        };
        break;
      }
      case AiAlgorithm.MaxScoreOfOneMove:
        result = this.moveWithMaxScore(position);
        break;
      case AiAlgorithm.MaxEmptyBlocksOfNMoves:
        result = this.searchNMoves(position, 12, timeIsUp, (results) =>
          meanInt(results.positions.map((p) => p.freeCount())),
        );
        break;
      case AiAlgorithm.MaxScoreOfNMoves:
        result = this.searchNMoves(position, 12, timeIsUp, (results) => results.medianPosition.score);
        break;
      case AiAlgorithm.LongestRandomPlay:
        result = this.longestRandomPlayAdaptive(position, 3, timeIsUp);
        break;
    }
    result.takenMillis = Math.round(performance.now() - startTime);
    return result;
  }

  private moveWithMaxScore(position: GamePosition): AiResult {
    let best: PlyAndPosition | null = null;
    for (const dir of USER_PLIES) {
      const candidate = position.userPly(dir);
      if (plyIsNotEmpty(candidate.ply)) {
        if (!best || plyPoints(candidate.ply) > plyPoints(best.ply)) {
          best = candidate;
        }
      }
    }
    return best ? aiResultFromPlyAndPosition(best) : makeEmptyAiResult(position);
  }

  private searchNMoves(
    position: GamePosition,
    maxDepth: number,
    timeIsUp: () => boolean,
    evaluate: (results: SearchResults) => number,
  ): AiResult {
    let frontier: SearchResults[] = [];
    for (const dir of USER_PLIES) {
      const move = position.userPly(dir);
      if (plyIsNotEmpty(move.ply)) {
        const results = new SearchResults(dir);
        results.add(move.position.randomComputerPly().position);
        frontier.push(results);
      }
    }
    if (frontier.length === 0) return makeEmptyAiResult(position);

    let bestResults: SearchResults | null = null;
    let bestScore = -Infinity;

    for (let depth = 0; depth < maxDepth && frontier.length > 0 && !timeIsUp(); depth++) {
      frontier.sort((a, b) => evaluate(b) - evaluate(a));
      const top = evaluate(frontier[0]);
      if (top > bestScore) {
        bestScore = top;
        bestResults = frontier[0];
      }
      const nextFrontier: SearchResults[] = [];
      const expandCount = Math.min(frontier.length, 4);
      for (let i = 0; i < expandCount && !timeIsUp(); i++) {
        const current = frontier[i];
        for (const samplePos of current.positions.slice(0, 6)) {
          for (const dir of USER_PLIES) {
            const move = samplePos.userPly(dir);
            if (!plyIsNotEmpty(move.ply)) continue;
            const extended = new SearchResults(current.plyEnum);
            extended.positions = current.positions.slice();
            extended.add(move.position.randomComputerPly().position);
            nextFrontier.push(extended);
          }
        }
      }
      frontier = nextFrontier;
    }

    if (!bestResults) return makeEmptyAiResult(position);
    return bestResults.toResult(position, `${maxDepth}`) ?? makeEmptyAiResult(position);
  }

  private longestRandomPlayAdaptive(
    position: GamePosition,
    powerInitial: number,
    timeIsUp: () => boolean,
  ): AiResult {
    let power = powerInitial;
    const allResults: SearchResults[] = [];
    for (const dir of USER_PLIES) {
      const move = position.userPly(dir);
      if (plyIsNotEmpty(move.ply)) {
        const results = new SearchResults(dir);
        results.add(move.position);
        allResults.push(results);
      }
    }
    if (allResults.length === 0) return makeEmptyAiResult(position);

    let round = 0;
    while (!timeIsUp()) {
      for (const res of allResults) {
        if (timeIsUp()) break;
        let sim = res.positions[0].randomComputerPly().position;
        let steps = 0;
        const maxSteps = 6 + power * 4;
        while (steps < maxSteps && !sim.noMoreMoves()) {
          const nextMove = allowedRandomPly(sim);
          if (!plyIsNotEmpty(nextMove.ply)) break;
          sim = nextMove.position.randomComputerPly().position;
          steps++;
        }
        res.add(sim);
      }
      round++;
      if (round % 4 === 0) power = Math.min(12, power + 1);
    }
    allResults.sort((a, b) => b.medianPosition.score - a.medianPosition.score);
    return allResults[0].toResult(position, `power=${power}`) ?? makeEmptyAiResult(position);
  }
}

export function pieceMoveToJson(move: PieceMove): Record<string, unknown> {
  switch (move.move) {
    case 'one':
      return {
        move: PieceMoveEnum.One,
        first: { piece: move.first.piece, square: move.first.square },
        destination: move.destination,
      };
    case 'merge':
      return {
        move: PieceMoveEnum.Merge,
        first: { piece: move.first.piece, square: move.first.square },
        second: { piece: move.second.piece, square: move.second.square },
        merged: { piece: move.merged.piece, square: move.merged.square },
      };
    case 'place':
      return {
        move: PieceMoveEnum.Place,
        first: { piece: move.first.piece, square: move.first.square },
      };
    case 'load':
      return { move: PieceMoveEnum.Load, board: move.position.toJsonMap() };
    case 'delay':
      return { move: PieceMoveEnum.Delay };
  }
}

export function parsePieceMoveFromJson(board: Board, raw: unknown): PieceMove | null {
  if (!raw || typeof raw !== 'object') return null;
  const map = raw as Record<string, unknown>;
  const moveName = String(map.move ?? map.moveName ?? '');
  const squareFrom = (s: unknown): { x: number; y: number; ind: number } | null => {
    if (!s || typeof s !== 'object') return null;
    const o = s as Record<string, unknown>;
    const x = Number(o.x);
    const y = Number(o.y);
    if (!Number.isFinite(x) || !Number.isFinite(y)) return null;
    const ind = Number.isFinite(Number(o.ind)) ? Number(o.ind) : x + y * board.width;
    if (ind < 0 || ind >= board.size) return null;
    return { x, y, ind };
  };
  const placedFrom = (p: unknown): PlacedPiece | null => {
    if (!p || typeof p !== 'object') return null;
    const o = p as Record<string, unknown>;
    const piece = pieceFromId(Number(o.piece));
    const sq = squareFrom(o.square);
    if (!piece || !sq) return null;
    return { piece, square: sq };
  };
  if (moveName === 'place') {
    const first = placedFrom(map.first);
    return first ? { move: 'place', first } : null;
  }
  if (moveName === 'one') {
    const first = placedFrom(map.first);
    const dest = squareFrom(map.destination);
    return first && dest ? { move: 'one', first, destination: dest } : null;
  }
  if (moveName === 'merge') {
    const first = placedFrom(map.first);
    const second = placedFrom(map.second);
    const merged = placedFrom(map.merged);
    return first && second && merged ? { move: 'merge', first, second, merged } : null;
  }
  return null;
}

export function parsePlyText(text: string): Ply | null {
  if (!text.trim()) return null;
  const lower = text.trim().toLowerCase();
  const dir =
    lower === 'left' || lower === 'a'
      ? PlyEnum.Left
      : lower === 'right' || lower === 'd'
        ? PlyEnum.Right
        : lower === 'up' || lower === 'w'
          ? PlyEnum.Up
          : lower === 'down' || lower === 's'
            ? PlyEnum.Down
            : null;
  if (dir) {
    return {
      player: PlayerEnum.User,
      plyEnum: dir,
      seconds: 0,
      retries: 0,
      pieceMoves: [],
    };
  }
  return makeEmptyPly();
}

export { emptyPlyAndPosition };
