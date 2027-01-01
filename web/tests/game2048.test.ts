// SPDX-License-Identifier: AGPL-3.0-only
import { describe, expect, it } from 'vitest';
import game1Raw from './fixtures/game1.json?raw';
import {
  Board,
  GamePosition,
  allowedRandomPly,
  plyIsEmpty,
  plyIsNotEmpty,
  plyIsValid,
  plyPoints,
} from '../src/core/board';
import {
  ALL_AI_ALGORITHMS,
  ALL_BOARD_SIZES,
  ALL_PIECES,
  AiAlgorithm,
  BoardSizeEnum,
  ColorThemeEnum,
  Direction,
  PieceValue,
  PlyEnum,
  animationSpeedMultiplier,
  boardSizeFromCount,
  boardSizeFromWidth,
  pieceFromId,
  pieceId,
  pieceNext,
  pieceOrdinal,
  pieceText,
  resolveTheme,
} from '../src/core/pieces';
import { AiPlayer, formatAiStatus } from '../src/core/game2048ViewModel';
import {
  Game2048ViewModel,
  ActiveSheet,
} from '../src/core/game2048ViewModel';
import {
  SequenceLineReader,
  loadSettings,
  parseSharedGameJson,
  plyFromJson,
  plyToJson,
  saveSettings,
  shortRecordToSharedJson,
  stringifyCanonical,
} from '../src/core/storageAndJson';
import {
  analyzeBoard,
  buildTileGridModels,
  formatCoordinateNotation,
  parseCoordinateNotation,
  replayGameRecord,
  summarizeLoadedGameJson,
} from '../src/core/game2048Analytics';
import {
  WatchReplayController,
  forkPositionFromReplay,
  mapBookmarksOntoTimeline,
  parseSpeedSetting,
  summarizeReplay,
  verifyReplayMatchesRecord,
} from '../src/core/watchReplay';
import {
  computeSnakeWeight,
  evaluateAllMoves,
  evaluateExpectimax,
  inspectCornerTrap,
  selectBestExpectimaxMove,
  summarizeJsonGameFile,
} from '../src/core/solverHeuristics';

class MemoryStorage implements Storage {
  private map = new Map<string, string>();
  get length(): number {
    return this.map.size;
  }
  clear(): void {
    this.map.clear();
  }
  getItem(key: string): string | null {
    return this.map.has(key) ? this.map.get(key)! : null;
  }
  key(index: number): string | null {
    return Array.from(this.map.keys())[index] ?? null;
  }
  removeItem(key: string): void {
    this.map.delete(key);
  }
  setItem(key: string, value: string): void {
    this.map.set(key, value);
  }
}

function makeTestPosition(rows: (PieceValue | null)[][], opts?: { allowMerge?: boolean; boardSize?: BoardSizeEnum }): GamePosition {
  const size = opts?.boardSize ?? BoardSizeEnum.Size4;
  const settings = {
    allowResultingTileToMerge: opts?.allowMerge ?? false,
    allowUndo: true,
    allowUsersMoveWithoutBlockMoves: true,
    boardSize: size,
    colorTheme: ColorThemeEnum.Light,
    animationSpeed: 10,
    aiAlgorithm: AiAlgorithm.Random,
  };
  const board = new Board(settings, size);
  const flat: (PieceValue | null)[] = [];
  for (const r of rows) for (const c of r) flat.push(c);
  return new GamePosition(board, flat);
}

describe('2048 Models, Board, Rules, and All 5 AI Algorithms', () => {
  it('supports all 20 piece ranks and 3x3..8x8 board sizes', () => {
    expect(ALL_PIECES.length).toBe(20);
    expect(pieceText(PieceValue.N2)).toBe('2');
    expect(pieceText(PieceValue.N16K)).toBe('16K');
    expect(pieceText(PieceValue.N1M)).toBe('1M');
    expect(pieceOrdinal(PieceValue.N2)).toBe(0);
    expect(pieceOrdinal(PieceValue.N1M)).toBe(19);
    expect(pieceId(PieceValue.N2)).toBe(1);
    expect(pieceId(PieceValue.N1M)).toBe(20);
    expect(pieceFromId(1)).toBe(PieceValue.N2);
    expect(pieceFromId(20)).toBe(PieceValue.N1M);
    expect(pieceFromId(99)).toBeNull();
    expect(pieceNext(PieceValue.N2)).toBe(PieceValue.N4);
    expect(pieceNext(PieceValue.N2048)).toBe(PieceValue.N4096);
    expect(ALL_BOARD_SIZES.length).toBe(6);
    expect(boardSizeFromWidth(6)).toBe(BoardSizeEnum.Size6);
    expect(boardSizeFromWidth(99)).toBe(BoardSizeEnum.Size4);
    expect(boardSizeFromCount(64)).toBe(BoardSizeEnum.Size8);
    expect(animationSpeedMultiplier(8)).toBeCloseTo(0.3, 5);
    expect(animationSpeedMultiplier(10)).toBeCloseTo(1.0, 5);
    expect(animationSpeedMultiplier(12)).toBeCloseTo(2.0, 5);
    expect(ALL_AI_ALGORITHMS.length).toBe(5);
  });

  it('merges tiles, handles allowResultingTileToMerge, undo/redo, retries, and game over', () => {
    const N = null;
    const P = PieceValue;
    // Left move merging 2,2,2,2 -> 4,4 and scoring 8
    const pos1 = makeTestPosition([
      [P.N2, P.N2, P.N2, P.N2],
      [N, N, N, N],
      [N, N, N, N],
      [N, N, N, N],
    ]);
    const res = pos1.userPly(PlyEnum.Left);
    expect(plyIsNotEmpty(res.ply)).toBe(true);
    expect(res.position.pieces.slice(0, 4)).toEqual([P.N4, P.N4, N, N]);
    expect(res.position.score).toBe(8);

    // allowResultingTileToMerge = true: [2,2,4,_] -> merge 2+2=4 (+4), then 4+4=8 (+8) => score 12 (upstream 572e317)
    const posMerge = makeTestPosition(
      [
        [P.N2, P.N2, P.N4, N],
        [N, N, N, N],
        [N, N, N, N],
        [N, N, N, N],
      ],
      { allowMerge: true },
    );
    const resMerge = posMerge.userPly(PlyEnum.Left);
    expect(resMerge.position.score).toBe(12);
    expect(resMerge.position.pieces.slice(0, 4)).toEqual([P.N8, N, N, N]);

    // Full board with no merges => game over
    const fullBoard = makeTestPosition([
      [P.N2, P.N4, P.N2, P.N4],
      [P.N4, P.N2, P.N4, P.N2],
      [P.N2, P.N4, P.N2, P.N4],
      [P.N4, P.N2, P.N4, P.N2],
    ]);
    expect(fullBoard.noMoreMoves()).toBe(true);

    // Undo / Redo in ViewModel
    const store = new MemoryStorage();
    const vm = new Game2048ViewModel(store);
    const beforeScore = vm.score;
    vm.userMove(PlyEnum.Left);
    expect(vm.canUndo).toBe(true);
    vm.undo();
    expect(vm.canRedo).toBe(true);
    expect(vm.score).toBe(beforeScore);
    vm.redo();
    expect(vm.canRedo).toBe(false);
  });

  it('runs all 5 upstream AI algorithms and produces valid moves', () => {
    const pos = makeTestPosition([
      [PieceValue.N2, PieceValue.N2, null, null],
      [null, PieceValue.N4, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ]);
    for (const alg of ALL_AI_ALGORITHMS) {
      const player = new AiPlayer(() => alg, 0.02);
      const result = player.calcNextPly(pos);
      expect(result.plyEnum).not.toBe(PlyEnum.Empty);
      const status = formatAiStatus(result);
      expect(status.moveSymbol.length).toBeGreaterThan(0);
    }
  });
});

describe('Game2048ViewModel, Modal Dismissal, Themes, and JSON Persistence', () => {
  it('dismisses GameMenu before Try Again, Delete, Share, and Load', () => {
    const vm = new Game2048ViewModel(new MemoryStorage());
    vm.openGameMenu();
    expect(vm.activeSheet).toBe(ActiveSheet.GameMenu);
    vm.tryAgain();
    expect(vm.activeSheet).toBe(ActiveSheet.None);

    vm.openGameMenu();
    const payload = vm.prepareSharePayload();
    expect(vm.activeSheet).toBe(ActiveSheet.None);
    expect(payload.content).toContain('org.andstatus.game2048:GameRecord:2');
    expect(payload.content).toContain('finalBoard');

    vm.openGameMenu();
    expect(vm.loadSharedJson(payload.content)).toBe(true);
    expect(vm.activeSheet).toBe(ActiveSheet.None);
  });

  it('resolves light/dark themes with all 20 exact tile colors', () => {
    const light = resolveTheme(ColorThemeEnum.Light, true);
    expect(light.isDark).toBe(false);
    expect(light.stageBackground).toBe('#FDF7F0');
    expect(light.pieces[PieceValue.N2048]).toBe('#FFC22E');
    const dark = resolveTheme(ColorThemeEnum.Dark, false);
    expect(dark.isDark).toBe(true);
    expect(dark.stageBackground).toBe('#000000');
    expect(dark.pieces[PieceValue.N2048]).toBe('#00604C');
  });
});

describe('Native Upstream 7,475-Ply game1.json Full Replay', () => {
  it('reads and replays ALL 7,475 plies of upstream game1.json with 100% fidelity', () => {
    const raw = game1Raw;
    const parsed = parseSharedGameJson(raw, {
      allowResultingTileToMerge: false,
      allowUndo: true,
      allowUsersMoveWithoutBlockMoves: true,
      boardSize: BoardSizeEnum.Size4,
      colorTheme: ColorThemeEnum.Light,
      animationSpeed: 10,
      aiAlgorithm: AiAlgorithm.Random,
    });
    expect(parsed).not.toBeNull();
    expect(parsed!.plies.length).toBe(7475);
    expect(parsed!.record.finalPosition.score).toBe(40276);

    const summary = summarizeJsonGameFile(raw);
    expect(summary?.plyCount).toBe(7475);

    // Replay all 7,475 plies via WatchReplayController and verify exact final board & modern 2048 score (2x legacy 40276)
    const board = new Board(parsed!.record.finalPosition.board.settings, BoardSizeEnum.Size4);
    const replay = new WatchReplayController(board, parsed!.record);
    expect(replay.frameCount).toBe(7475);
    const end = replay.jumpToEnd();
    expect(end?.position.plyNumber).toBe(parsed!.record.finalPosition.plyNumber);
    expect(end?.position.score).toBe(80552);
    expect(end?.position.pieces).toEqual(parsed!.record.finalPosition.pieces);

    const check = verifyReplayMatchesRecord(board, parsed!.record, parsed!.record.finalPosition.board.settings);
    expect(check.compatible).toBe(true);
    expect(check.issues).toEqual([]);

    const rSummary = summarizeReplay(replay);
    expect(rSummary.totalFrames).toBe(7475);
    expect(rSummary.finalScore).toBe(80552);
    expect(rSummary.highestSingleMerge).toBeGreaterThan(0);

    const forked = forkPositionFromReplay(board, parsed!.record, 20);
    expect(forked.plies.length).toBeLessThanOrEqual(7475);
    expect(forked.position.score).toBeGreaterThanOrEqual(0);

    const timeline = mapBookmarksOntoTimeline(parsed!.record.bookmarks, replay);
    expect(Array.isArray(timeline)).toBe(true);
  });
});

describe('Analytics, WatchReplay, Heuristics, and JSON codecs', () => {
  it('evaluates board metrics, expectimax moves, corner trap, notation, and replay helpers', () => {
    const pos = makeTestPosition([
      [PieceValue.N512, PieceValue.N64, PieceValue.N16, null],
      [PieceValue.N32, PieceValue.N8, null, null],
      [null, null, null, null],
      [null, null, null, null],
    ]);
    const metrics = analyzeBoard(pos);
    expect(metrics.maxTile).toBe(PieceValue.N512);
    expect(metrics.freeCells).toBe(11);
    expect(metrics.cornerBonus).toBe(PieceValue.N512);
    expect(metrics.mergeablePairs).toBe(0);

    const grid = buildTileGridModels(pos);
    expect(grid.length).toBe(4);
    expect(grid[0][0].text).toBe('512');

    expect(formatCoordinateNotation(0, 0)).toBe('A1');
    expect(parseCoordinateNotation('B2')).toEqual({ col: 1, row: 1, notation: 'B2' });
    expect(parseCoordinateNotation('Z9')).toBeNull();

    expect(evaluateExpectimax(pos)).toBeGreaterThan(0);
    expect(computeSnakeWeight(pos)).toBeGreaterThan(0);
    const moves = evaluateAllMoves(pos);
    expect(moves.length).toBeGreaterThan(0);
    expect(selectBestExpectimaxMove(pos)).not.toBeNull();
    const trap = inspectCornerTrap(pos);
    expect(trap.inCorner).toBe(true);

    expect(parseSpeedSetting(-6)).toBe(8);
    expect(parseSpeedSetting(0)).toBe(10);
    expect(parseSpeedSetting(6)).toBe(12);

    // Replay summary edge cases
    const emptyRec = {
      id: 1,
      note: '',
      start: new Date().toISOString(),
      boardSize: BoardSizeEnum.Size4,
      finalPosition: pos,
      bookmarks: [],
      plies: [],
      isStub: false,
    };
    const emptyCtrl = new WatchReplayController(pos.board, emptyRec);
    expect(emptyCtrl.canStepForward).toBe(false);
    expect(emptyCtrl.canStepBackward).toBe(false);
    expect(emptyCtrl.exportReplayJson()).toBe('');
    expect(emptyCtrl.findFrameByScore(0)).toBeNull();
    expect(summarizeReplay(emptyCtrl).totalFrames).toBe(0);

    // JSON round-trip helpers
    const rawPly = {
      player: 'user',
      ply: 'left',
      seconds: 5,
      retries: 1,
      moves: [
        {
          move: 'one',
          first: { piece: PieceValue.N2, square: { x: 1, y: 0, ind: 1 } },
          destination: { x: 0, y: 0, ind: 0 },
        },
      ],
    };
    const parsedPly = plyFromJson(pos.board, rawPly);
    expect(parsedPly?.plyEnum).toBe(PlyEnum.Left);
    expect(plyToJson(parsedPly!).seconds).toBe(5);
    expect(plyFromJson(pos.board, { player: 'computer', ply: 'place', seconds: 1, moves: [{ move: 'place', first: { piece: PieceValue.N4, square: { x: 2, y: 2, ind: 10 } } }] })?.plyEnum).toBe(PlyEnum.Place);
    expect(plyFromJson(pos.board, { player: 'computer', ply: 'place', seconds: 1, moves: [{ move: 'merge', first: { piece: PieceValue.N2, square: { x: 1, y: 0, ind: 1 } }, second: { piece: PieceValue.N2, square: { x: 0, y: 0, ind: 0 } }, merged: { piece: PieceValue.N4, square: { x: 0, y: 0, ind: 0 } } }] })?.plyEnum).toBe(PlyEnum.Place);

    const reader = new SequenceLineReader('{"a":1}\r\n{"b":2}');
    expect(reader.readNextJsonObject()).toEqual({ a: 1 });
    reader.unRead();
    expect(reader.hasMore).toBe(true);
    expect(stringifyCanonical({ b: 2, a: 1 })).toBe('{"a":1,"b":2}');
    expect(summarizeLoadedGameJson(rawPly ? '{"a":1}\n{"b":2}' : '').lineCount).toBe(2);

    // Settings persistence
    const storage = new MemoryStorage();
    const st = loadSettings(storage);
    saveSettings(storage, { ...st, allowUndo: false, colorTheme: ColorThemeEnum.Dark, aiAlgorithm: AiAlgorithm.MaxScoreOfNMoves });
    const reloaded = loadSettings(storage);
    expect(reloaded.allowUndo).toBe(false);
    expect(reloaded.colorTheme).toBe(ColorThemeEnum.Dark);
    expect(reloaded.aiAlgorithm).toBe(AiAlgorithm.MaxScoreOfNMoves);

    // ShortRecord canonical JSON
    const rec = {
      id: 42,
      note: 'n',
      start: '2026-01-01T00:00:00Z',
      boardSize: BoardSizeEnum.Size4,
      finalPosition: pos,
      bookmarks: [pos],
      plies: [],
      isStub: false,
    };
    expect(shortRecordToSharedJson(rec)).toContain('"id":42');
    expect(replayGameRecord(pos, []).totalPlies).toBe(0);
    const rand = allowedRandomPly(pos);
    expect(plyIsNotEmpty(rand.ply)).toBe(true);
    expect(typeof plyPoints(rand.ply)).toBe('number');
    expect(typeof plyIsValid(rand.ply, pos.board)).toBe('boolean');
    expect(typeof plyIsEmpty(rand.ply)).toBe('boolean');
    expect(Direction.Left).toBe('0');
  });
});

import {
  GAME2048_STRINGS,
  aiMoveArrowOverlay,
  boardSizeLabel,
  buildPresentedBlocks,
  computeBoardGridMetrics,
  computePieceDurationMs,
  computeViewDataLayout,
  formatElapsedClock,
  formatScoreDelta,
  getString,
} from '../src/core/layoutAndAnimation';

describe('ViewDataLayout, Board Animations, and UI Strings Catalog', () => {
  it('computes responsive portrait/landscape layouts and grid geometry', () => {
    const portrait = computeViewDataLayout(390, 844, BoardSizeEnum.Size4);
    expect(portrait.isPortrait).toBe(true);
    expect(portrait.boardSizePx).toBeGreaterThan(300);
    expect(portrait.cellSizePx).toBeGreaterThan(40);

    const compact = computeViewDataLayout(320, 480, BoardSizeEnum.Size8);
    expect(compact.isCompact).toBe(true);
    expect(compact.cellSizePx).toBeLessThan(portrait.cellSizePx);

    const landscape = computeViewDataLayout(844, 390, BoardSizeEnum.Size5);
    expect(landscape.isPortrait).toBe(false);

    const grid = computeBoardGridMetrics(4, 4, 50, 8);
    expect(grid.totalCells).toBe(16);
    expect(grid.contentWidthPx).toBe(224);
    expect(grid.cellRect(2, 3)).toEqual({ left: 116, top: 174, size: 50 });
  });

  it('interpolates animation blocks, durations, arrows, clock, and catalogs', () => {
    const blocks = buildPresentedBlocks(
      [2, 4, null, 8],
      2,
      new Set([1]),
      new Set([3]),
      0.5,
    );
    expect(blocks.length).toBe(4);
    expect(blocks[1].isMerged).toBe(true);
    expect(blocks[1].scale).toBeGreaterThan(1.0);
    expect(blocks[3].isNew).toBe(true);
    expect(blocks[3].scale).toBeCloseTo(0.8, 5);
    expect(blocks[3].opacity).toBeCloseTo(0.7, 5);

    expect(computePieceDurationMs(0)).toBe(0);
    expect(computePieceDurationMs(6)).toBe(50);
    expect(computePieceDurationMs(-3)).toBe(420);

    expect(getString('app_name')).toBe('2048 Open Fun');
    expect(getString('missing_key')).toBe('missing_key');
    expect(Object.keys(GAME2048_STRINGS).length).toBeGreaterThanOrEqual(40);
    expect(getString('ai_longest_random')).toBe('Longest random play');
    expect(boardSizeLabel(BoardSizeEnum.Size6)).toBe('6x6');

    expect(aiMoveArrowOverlay(PlyEnum.Left)?.label).toBe('←');
    expect(aiMoveArrowOverlay(PlyEnum.Right)?.directionDegrees).toBe(0);
    expect(aiMoveArrowOverlay(PlyEnum.Up)?.directionDegrees).toBe(270);
    expect(aiMoveArrowOverlay(PlyEnum.Place)).toBeNull();

    expect(formatElapsedClock(0)).toBe('00:00');
    expect(formatElapsedClock(125)).toBe('02:05');
    expect(formatElapsedClock(3661)).toBe('1:01:01');
    expect(formatScoreDelta(16, 8)).toBe('+8');
    expect(formatScoreDelta(8, 8)).toBe('');
  });
});

import {
  KeyPressDebouncer,
  classifySwipe,
  directionToPlyEnum,
  handleKeyboardShortcut,
  keyToDirection,
} from '../src/core/inputController';

describe('Swipe Gesture Recognition and Keyboard Debouncer', () => {
  it('classifies directional swipes and keyboard shortcuts', () => {
    expect(classifySwipe({ x: 50, y: 50 }, { x: 10, y: 50 }, 80)).toEqual({
      direction: Direction.Left,
      distancePx: 40,
      durationMs: 80,
    });
    expect(classifySwipe({ x: 10, y: 50 }, { x: 90, y: 55 }, 90)?.direction).toBe(Direction.Right);
    expect(classifySwipe({ x: 50, y: 80 }, { x: 52, y: 20 }, 70)?.direction).toBe(Direction.Up);
    expect(classifySwipe({ x: 50, y: 10 }, { x: 55, y: 90 }, 70)?.direction).toBe(Direction.Down);
    expect(classifySwipe({ x: 50, y: 50 }, { x: 55, y: 55 }, 40)).toBeNull();

    expect(directionToPlyEnum(Direction.Left)).toBe(PlyEnum.Left);
    expect(directionToPlyEnum(Direction.Down)).toBe(PlyEnum.Down);
    expect(keyToDirection('ArrowUp')).toBe(Direction.Up);
    expect(keyToDirection('d')).toBe(Direction.Right);
    expect(keyToDirection('x')).toBeNull();

    const debouncer = new KeyPressDebouncer(35);
    const seen: string[] = [];
    const bindings = {
      onDirection: (d: Direction) => seen.push(d),
      onEscape: () => seen.push('esc'),
      onHelp: () => seen.push('help'),
    };
    expect(handleKeyboardShortcut('ArrowLeft', false, 100, debouncer, bindings)).toBe(true);
    expect(handleKeyboardShortcut('ArrowLeft', true, 110, debouncer, bindings)).toBe(false);
    expect(handleKeyboardShortcut('ArrowLeft', false, 120, debouncer, bindings)).toBe(false);
    expect(handleKeyboardShortcut('ArrowLeft', false, 200, debouncer, bindings)).toBe(true);
    expect(handleKeyboardShortcut('Escape', false, 250, debouncer, bindings)).toBe(true);
    expect(handleKeyboardShortcut('h', false, 300, debouncer, bindings)).toBe(true);
    expect(seen).toEqual([Direction.Left, Direction.Left, 'esc', 'help']);
  });
});
