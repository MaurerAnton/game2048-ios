// SPDX-License-Identifier: AGPL-3.0-only
// layoutAndAnimation.ts - Responsive ViewDataLayout (ViewDataBase.kt), board animations, and UI strings catalog

import {
  BoardSizeEnum,
  PlyEnum,
  boardWidth,
} from './pieces';

export interface ViewDataLayout {
  viewWidth: number;
  viewHeight: number;
  boardSize: BoardSizeEnum;
  boardSizePx: number;
  cellSizePx: number;
  cellMarginPx: number;
  buttonSizePx: number;
  buttonMarginPx: number;
  fontSizePx: number;
  compactFontSizePx: number;
  isPortrait: boolean;
  isCompact: boolean;
}

/** Computes responsive layout metrics matching upstream `ViewDataBase.kt` / `ViewDataLayout`. */
export function computeViewDataLayout(
  viewWidth: number,
  viewHeight: number,
  boardSize: BoardSizeEnum,
): ViewDataLayout {
  const w = Math.max(1, viewWidth);
  const h = Math.max(1, viewHeight);
  const isPortrait = w <= h;
  const shortSide = Math.min(w, h);
  const cells = boardWidth(boardSize);
  const boardSideFraction = isPortrait ? 0.94 : 0.62;
  const boardSizePx = Math.max(120, Math.min(w, h) * boardSideFraction);
  const gap = Math.max(2, boardSizePx * 0.014);
  const padding = Math.max(4, boardSizePx * 0.025);
  const boardInner = boardSizePx - padding * 2;
  const cellSizePx = Math.max(8, (boardInner - gap * (cells - 1)) / cells);
  const buttonSizePx = Math.max(32, Math.min(64, shortSide * 0.115));
  const buttonMarginPx = Math.max(4, shortSide * 0.015);
  const fontSizePx = Math.max(11, Math.min(22, shortSide * 0.04));
  const compactFontSizePx = Math.max(8, fontSizePx * 0.72);

  return {
    viewWidth: w,
    viewHeight: h,
    boardSize,
    boardSizePx,
    cellSizePx,
    cellMarginPx: gap,
    buttonSizePx,
    buttonMarginPx,
    fontSizePx,
    compactFontSizePx,
    isPortrait,
    isCompact: shortSide < 380,
  };
}

export interface TileRenderFrame {
  pieceClass: string;
  xFraction: number;
  yFraction: number;
  scale: number;
  opacity: number;
  delayMs: number;
}

export interface BoardVisualBlock {
  x: number;
  y: number;
  piece: number | null;
  isNew: boolean;
  isMerged: boolean;
  scale: number;
  opacity: number;
}

/** Builds visual blocks for board presentation with merge/new pop animations matching `BoardViews.kt`. */
export function buildPresentedBlocks(
  pieces: (number | null)[],
  width: number,
  mergeCoords: Set<number>,
  newCoords: Set<number>,
  animationProgress: number,
): BoardVisualBlock[] {
  const blocks: BoardVisualBlock[] = [];
  const clamped = Math.max(0, Math.min(1, animationProgress));
  const popScale =
    clamped >= 0.5
      ? 1.0 + 0.18 * Math.sin((clamped - 0.5) * Math.PI)
      : 1.0;
  for (let ind = 0; ind < pieces.length; ind++) {
    const piece = pieces[ind] ?? null;
    const x = ind % width;
    const y = Math.floor(ind / width);
    const isMerged = mergeCoords.has(ind);
    const isNew = newCoords.has(ind);
    let scale = 1.0;
    let opacity = 1.0;
    if (isMerged) {
      scale = 0.85 + 0.35 * clamped + (popScale - 1.0);
    } else if (isNew) {
      scale = 0.6 + 0.4 * clamped;
      opacity = 0.4 + 0.6 * clamped;
    }
    blocks.push({
      x,
      y,
      piece,
      isNew,
      isMerged,
      scale: Math.max(0.5, Math.min(1.4, scale)),
      opacity,
    });
  }
  return blocks;
}

/** Computes piece animation duration in milliseconds based on GameMode speed (-6..+6). */
export function computePieceDurationMs(modeSpeed: number): number {
  const s = Math.max(-6, Math.min(6, Math.round(modeSpeed)));
  if (s === 0) return 0;
  const magnitude = Math.abs(s);
  if (s > 0) {
    return Math.max(20, Math.round(300 / magnitude));
  }
  return Math.max(20, Math.round(140 * magnitude));
}

export interface UiStringEntry {
  key: string;
  en: string;
}

/** Complete English string catalog matching upstream `strings.xml` keys. */
export const GAME2048_STRINGS: Record<string, string> = {
  app_name: '2048 Open Fun',
  play: 'Play',
  watch: 'Watch',
  pause: 'Pause',
  undo: 'Undo',
  redo: 'Redo',
  bookmark: 'Bookmark',
  bookmarked: 'Bookmarked',
  game_menu: 'Game Menu',
  try_again: 'Try again',
  bookmarks: 'Bookmarks',
  recent_games: 'Recent games',
  share: 'Share game',
  load_game: 'Load game',
  select_theme: 'Select theme',
  select_board_size: 'Select board size',
  select_ai_algorithm: 'Select AI algorithm',
  delete_game: 'Delete game',
  help_title: 'Help',
  score: 'Score',
  best_score: 'Best score',
  moves: 'Moves',
  retries: 'Retries',
  time: 'Time',
  theme_light: 'Light',
  theme_dark: 'Dark',
  theme_device_default: 'Device default',
  ai_off: 'AI off',
  ai_on: 'AI on',
  ai_start: 'Start AI',
  ai_stop: 'Stop AI',
  ai_forward: 'AI step',
  ai_random: 'Random move',
  ai_max_score_one: 'Max score one move',
  ai_max_empty_n: 'Max empty blocks',
  ai_max_score_n: 'Max score N moves',
  ai_longest_random: 'Longest random play',
  game_over: 'Game over',
  no_more_moves: 'No more moves!',
  board_3x3: '3x3',
  board_4x4: '4x4',
  board_5x5: '5x5',
  board_6x6: '6x6',
  board_7x7: '7x7',
  board_8x8: '8x8',
};

export function getString(key: string): string {
  return GAME2048_STRINGS[key] ?? key;
}

export interface AiMoveArrowOverlay {
  plyEnum: PlyEnum;
  directionDegrees: number;
  label: string;
}

/** Returns rotation degrees for the suggested AI move arrow displayed in the status bar. */
export function aiMoveArrowOverlay(plyEnum: PlyEnum): AiMoveArrowOverlay | null {
  switch (plyEnum) {
    case PlyEnum.Left:
      return { plyEnum, directionDegrees: 180, label: '←' };
    case PlyEnum.Right:
      return { plyEnum, directionDegrees: 0, label: '→' };
    case PlyEnum.Up:
      return { plyEnum, directionDegrees: 270, label: '↑' };
    case PlyEnum.Down:
      return { plyEnum, directionDegrees: 90, label: '↓' };
    default:
      return null;
  }
}

export interface BoardGridMetrics {
  width: number;
  height: number;
  totalCells: number;
  contentWidthPx: number;
  contentHeightPx: number;
  cellRect(x: number, y: number): {
    left: number;
    top: number;
    size: number;
  };
}

export function computeBoardGridMetrics(
  width: number,
  height: number,
  cellSize: number,
  gap: number,
): BoardGridMetrics {
  return {
    width,
    height,
    totalCells: width * height,
    contentWidthPx: width * cellSize + Math.max(0, width - 1) * gap,
    contentHeightPx: height * cellSize + Math.max(0, height - 1) * gap,
    cellRect(x: number, y: number) {
      return {
        left: x * (cellSize + gap),
        top: y * (cellSize + gap),
        size: cellSize,
      };
    },
  };
}

export function formatElapsedClock(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  const hours = Math.floor(s / 3600);
  const mins = Math.floor((s % 3600) / 60);
  const secs = s % 60;
  const mm = String(mins).padStart(2, '0');
  const ss = String(secs).padStart(2, '0');
  return hours > 0 ? `${hours}:${mm}:${ss}` : `${mm}:${ss}`;
}

export function boardSizeLabel(size: BoardSizeEnum): string {
  return getString(`board_${size}`);
}

export function formatScoreDelta(currentScore: number, previousScore: number): string {
  const delta = currentScore - previousScore;
  if (delta <= 0) return '';
  return `+${delta}`;
}
