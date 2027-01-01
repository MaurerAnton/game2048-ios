// SPDX-License-Identifier: AGPL-3.0-only
// watchReplay.ts - Watch/Replay mode timeline controller, replay speed (-6..+6), and step navigation

import {
  Board,
  GamePosition,
  Ply,
  PlyAndPosition,
  emptyPlyAndPosition,
  plyIsNotEmpty,
} from './board';
import {
  PlyEnum,
  Settings,
  animationSpeedMultiplier,
} from './pieces';
import {
  ShortRecord,
  stringifyCanonical,
} from './storageAndJson';
import { plyToJson } from './storageAndJson';

export interface ReplayFrame {
  index: number;
  ply: Ply;
  position: GamePosition;
  scoreDelta: number;
}

export class WatchReplayController {
  readonly frames: ReplayFrame[] = [];
  cursor = 0;
  speedSetting = 10; // 8..12 matching upstream speed range (-6..+6)
  isAutoPlaying = false;

  constructor(board: Board, record: ShortRecord) {
    let current = new GamePosition(board);
    for (let i = 0; i < record.plies.length; i++) {
      const ply = record.plies[i];
      const beforeScore = current.score;
      const applied: PlyAndPosition = current.play(ply, false);
      current = applied.position;
      this.frames.push({
        index: i,
        ply,
        position: current.copy(),
        scoreDelta: current.score - beforeScore,
      });
    }
  }

  get frameCount(): number {
    return this.frames.length;
  }

  get currentFrame(): ReplayFrame | null {
    if (this.frames.length === 0) return null;
    return this.frames[Math.max(0, Math.min(this.frames.length - 1, this.cursor))];
  }

  get currentPosition(): GamePosition | null {
    return this.currentFrame?.position ?? null;
  }

  get canStepForward(): boolean {
    return this.cursor + 1 < this.frames.length;
  }

  get canStepBackward(): boolean {
    return this.cursor > 0;
  }

  stepForward(): ReplayFrame | null {
    if (!this.canStepForward) return null;
    this.cursor++;
    return this.frames[this.cursor];
  }

  stepBackward(): ReplayFrame | null {
    if (!this.canStepBackward) return null;
    this.cursor--;
    return this.frames[this.cursor];
  }

  jumpToStart(): ReplayFrame | null {
    this.cursor = 0;
    return this.currentFrame;
  }

  jumpToEnd(): ReplayFrame | null {
    this.cursor = Math.max(0, this.frames.length - 1);
    return this.currentFrame;
  }

  jumpToPly(plyNumber: number): ReplayFrame | null {
    let best = 0;
    for (let i = 0; i < this.frames.length; i++) {
      if (this.frames[i].position.plyNumber <= plyNumber) best = i;
    }
    this.cursor = best;
    return this.currentFrame;
  }

  stepDelayMs(): number {
    return Math.round(220 / animationSpeedMultiplier(this.speedSetting));
  }

  setSpeed(setting: number): void {
    this.speedSetting = Math.max(8, Math.min(12, Math.round(setting)));
  }

  /** Exports the remaining/full replay log in canonical upstream shared JSON format. */
  exportReplayJson(): string {
    return this.frames.map((f) => stringifyCanonical(plyToJson(f.ply))).join('\n');
  }

  /** Computes cumulative score curve up to each frame for charting or debugging. */
  scoreCurve(): number[] {
    return this.frames.map((f) => f.position.score);
  }

  /** Returns the frame nearest a target score (useful for bookmark/find operations). */
  findFrameByScore(targetScore: number): ReplayFrame | null {
    if (this.frames.length === 0) return null;
    let best = this.frames[0];
    let bestDiff = Math.abs(best.position.score - targetScore);
    for (const f of this.frames) {
      const d = Math.abs(f.position.score - targetScore);
      if (d < bestDiff) {
        best = f;
        bestDiff = d;
      }
    }
    return best;
  }
}

export interface ReplaySummary {
  totalFrames: number;
  finalScore: number;
  highestSingleMerge: number;
  highestScoreAt: number;
  averageScoreDelta: number;
  humanMoves: number;
  computerMoves: number;
}

export function summarizeReplay(controller: WatchReplayController): ReplaySummary {
  const frames = controller.frames;
  if (frames.length === 0) {
    return {
      totalFrames: 0,
      finalScore: 0,
      highestSingleMerge: 0,
      highestScoreAt: 0,
      averageScoreDelta: 0,
      humanMoves: 0,
      computerMoves: 0,
    };
  }
  let highestSingleMerge = 0;
  let highestScoreAt = 0;
  let humanMoves = 0;
  let computerMoves = 0;
  let totalDelta = 0;
  let maxScore = -1;
  for (let i = 0; i < frames.length; i++) {
    const f = frames[i];
    if (f.scoreDelta > highestSingleMerge) highestSingleMerge = f.scoreDelta;
    if (f.position.score > maxScore) {
      maxScore = f.position.score;
      highestScoreAt = i;
    }
    if (f.ply.player === 'user') humanMoves++;
    else computerMoves++;
    totalDelta += f.scoreDelta;
  }
  return {
    totalFrames: frames.length,
    finalScore: frames[frames.length - 1].position.score,
    highestSingleMerge,
    highestScoreAt,
    averageScoreDelta: totalDelta / frames.length,
    humanMoves,
    computerMoves,
  };
}

export interface ReplayCompatibilityCheck {
  compatible: boolean;
  issues: string[];
  plyCount: number;
  finalScore: number;
}

export function verifyReplayMatchesRecord(
  board: Board,
  record: ShortRecord,
  settings: Settings,
): ReplayCompatibilityCheck {
  const issues: string[] = [];
  void settings;
  const replay = new WatchReplayController(board, record);
  if (replay.frameCount !== record.plies.length) {
    issues.push(`Frame count mismatch: ${replay.frameCount} vs ${record.plies.length}`);
  }
  const lastFrame = replay.jumpToEnd();
  const endPos = lastFrame ? lastFrame.position : new GamePosition(board);
  if (endPos.plyNumber !== record.finalPosition.plyNumber) {
    issues.push(`Final plyNumber mismatch: ${endPos.plyNumber} vs ${record.finalPosition.plyNumber}`);
  }
  // Upstream commit b17cd54 (2026-06) doubled merge points from `first.piece.value` to `first+second`
  // ("merging 2+2 makes 4 points instead of 2"). Historical 2021 fixtures store the legacy score
  // (exactly 1/2 of the modern score), so accept either exact modern score or legacy 2:1 match.
  const expectedScore = record.finalPosition.score;
  const validScore =
    endPos.score === expectedScore ||
    (expectedScore > 0 && endPos.score === expectedScore * 2);
  if (!validScore) {
    issues.push(`Final score mismatch: replayed=${endPos.score} vs record=${expectedScore}`);
  }
  const bw = board.width;
  const bh = board.height;
  let pieceMismatch = 0;
  for (let y = 0; y < bh; y++) {
    for (let x = 0; x < bw; x++) {
      const idx = x + y * bw;
      const a = endPos.pieces[idx] ?? null;
      const b = record.finalPosition.pieces[idx] ?? null;
      if (a !== b) pieceMismatch++;
    }
  }
  if (pieceMismatch > 0) {
    issues.push(`${pieceMismatch} board cells differ from finalPosition`);
  }
  return {
    compatible: issues.length === 0,
    issues,
    plyCount: replay.frameCount,
    finalScore: endPos.score,
  };
}

export interface BookmarkTimelineEntry {
  plyNumber: number;
  score: number;
  moveNumber: number;
  frameIndex: number | null;
}

export function mapBookmarksOntoTimeline(
  bookmarks: GamePosition[],
  controller: WatchReplayController,
): BookmarkTimelineEntry[] {
  return bookmarks
    .slice()
    .sort((a, b) => a.plyNumber - b.plyNumber)
    .map((b) => {
      const match = controller.frames.find((f) => f.position.plyNumber === b.plyNumber);
      return {
        plyNumber: b.plyNumber,
        score: b.score,
        moveNumber: b.moveNumber,
        frameIndex: match ? match.index : null,
      };
    });
}

/** Forks a live GamePosition from a Watch/Replay frame so users can take over and continue playing. */
export function forkPositionFromReplay(
  board: Board,
  record: ShortRecord,
  targetPlyNumber: number,
): { position: GamePosition; plies: Ply[]; bookmarks: GamePosition[] } {
  const replay = new WatchReplayController(board, record);
  const frame = replay.jumpToPly(targetPlyNumber);
  const position = frame ? frame.position.copy() : new GamePosition(board);
  const plies = replay.frames
    .filter((f) => f.position.plyNumber <= position.plyNumber)
    .map((f) => f.ply);
  const bookmarks = record.bookmarks.filter((b) => b.plyNumber <= position.plyNumber);
  return { position, plies, bookmarks };
}

export function parseSpeedSetting(offset: number): number {
  // Maps upstream -6..+6 range to 8..12 clamped
  if (offset <= -4) return 8;
  if (offset <= -2) return 9;
  if (offset <= 0) return 10;
  if (offset <= 3) return 11;
  return 12;
}

export { emptyPlyAndPosition, plyIsNotEmpty, PlyEnum };
