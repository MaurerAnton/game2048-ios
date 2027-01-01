// SPDX-License-Identifier: AGPL-3.0-only
// game2048ViewModel.ts - Complete Game2048ViewModel ported from Presenter/Game2048ViewModel.swift & Model.swift/History.swift

import {
  AiPlayer,
  AiResult,
} from './ai';
import {
  Board,
  GamePosition,
  Ply,
  PlyAndPosition,
  makeComposerPly,
  makeDelayPly,
  plyIsNotEmpty,
} from './board';
import {
  AiAlgorithm,
  BoardSizeEnum,
  ColorThemeEnum,
  PlyEnum,
  STUB_GAME_ID,
  Settings,
  aiAlgorithmLabel,
  boardSizeFromWidth,
  defaultSettings,
  plyEnumSymbol,
} from './pieces';
import {
  KeyValueStorage,
  ShortRecord,
  gamePliesToSharedJson,
  loadBestScore,
  loadSettings,
  parseSharedGameJson,
  saveBestScore,
  saveSettings,
  sharedJsonToId,
  stringifyCanonical,
} from './storageAndJson';

export enum ActiveSheet {
  None = 'none',
  GameMenu = 'gameMenu',
  Bookmarks = 'bookmarks',
  RecentGames = 'recentGames',
  Help = 'help',
  SelectTheme = 'selectTheme',
  SelectAiAlgorithm = 'selectAiAlgorithm',
  SelectBoardSize = 'selectBoardSize',
}

export interface AppBarButtonSpec {
  id: string;
  label: string;
  symbol: string;
}

export interface AiStatusDisplay {
  moveSymbol: string;
  scoreProjected: string;
  timeTakenMs: string;
  positionProjected: string;
}

export function formatAiStatus(result: AiResult): AiStatusDisplay {
  const forRef = result.referencePosition;
  const forMax = result.maxPosition;
  const diffScore = forRef.score - result.initialPosition.score;
  const diffScoreMax = forMax.score - result.initialPosition.score;
  const diffMoves = forRef.moveNumber - result.initialPosition.moveNumber;
  const diffMovesMax = forMax.moveNumber - result.initialPosition.moveNumber;
  return {
    moveSymbol: plyEnumSymbol(result.plyEnum),
    scoreProjected: `+${diffScore}` + (diffScoreMax > diffScore ? `..${diffScoreMax}` : ''),
    timeTakenMs: `${result.takenMillis}`,
    positionProjected:
      `+${diffMoves}` + (diffMovesMax > diffMoves ? `..${diffMovesMax} ` : ' ') + (result.note ?? ''),
  };
}

export interface SharePayload {
  fileName: string;
  content: string;
}

export class Game2048ViewModel {
  storage: KeyValueStorage;
  settings: Settings;
  board: Board;
  boardSize: BoardSizeEnum;
  position: GamePosition;
  boardViews: (number | null)[][] = [];

  activeSheet: ActiveSheet = ActiveSheet.None;
  isPresenting = false;
  presentedCounter = 0;
  demoBlocks: { x: number; y: number; piece: number }[] = [];

  aiStatus: AiStatusDisplay | null = null;
  isAiRunning = false;
  aiRunningGeneration = 0;

  recentRecords: ShortRecord[] = [];
  bookmarks: GamePosition[] = [];
  undoStack: Ply[] = [];
  redoStack: Ply[] = [];
  isBookmarked = false;
  retries = 0;

  currentGameId = STUB_GAME_ID;
  sharePayload: SharePayload | null = null;
  alertMessage: string | null = null;
  isAiTipVisible = false;
  isHelpVisible = false;

  private readonly aiPlayer: AiPlayer;

  constructor(storage: KeyValueStorage, initialSettings?: Settings) {
    this.storage = storage;
    this.settings = initialSettings ?? loadSettings(storage);
    this.boardSize = this.settings.boardSize;
    this.board = new Board(this.settings, this.boardSize);
    this.position = this.initializePosition();
    this.aiPlayer = new AiPlayer(() => this.settings.aiAlgorithm, 0.25);
    this.loadHistory();
    this.syncUI();
  }

  private initializePosition(): GamePosition {
    const base = new GamePosition(this.board);
    const p1 = base.randomComputerPly();
    const p2 = p1.position.randomComputerPly();
    return p2.position;
  }

  get score(): number {
    return this.position.score;
  }

  get bestScore(): number {
    return loadBestScore(this.storage, this.boardSize);
  }

  get moveNumber(): number {
    return this.position.moveNumber;
  }

  get canUndo(): boolean {
    return this.settings.allowUndo && this.undoStack.length > 0;
  }

  get canRedo(): boolean {
    return this.settings.allowUndo && this.redoStack.length > 0;
  }

  get isGameOver(): boolean {
    return this.position.noMoreMoves();
  }

  get appBarLabels(): AppBarButtonSpec[] {
    return [
      { id: 'pause', label: 'Pause', symbol: '⏸' },
      { id: 'undo', label: 'Undo', symbol: '↶' },
      { id: 'redo', label: 'Redo', symbol: '↷' },
      { id: 'bookmark', label: 'Bookmark', symbol: '★' },
      { id: 'ai', label: 'AI', symbol: '🤖' },
      { id: 'gameMenu', label: 'Menu', symbol: '☰' },
    ];
  }

  syncUI(): void {
    if (this.position.score > this.bestScore) {
      saveBestScore(this.storage, this.boardSize, this.position.score);
    }
    this.rebuildBoardViews();
    this.isBookmarked = this.bookmarks.some((b) => b.plyNumber === this.position.plyNumber);
  }

  private rebuildBoardViews(): void {
    const w = this.board.width;
    const h = this.board.height;
    const grid: (number | null)[][] = [];
    for (let y = 0; y < h; y++) {
      const row: (number | null)[] = [];
      for (let x = 0; x < w; x++) {
        row.push(this.position.pieces[x + y * w] ?? null);
      }
      grid.push(row);
    }
    this.boardViews = grid;
  }

  dismissSheet(): void {
    this.activeSheet = ActiveSheet.None;
    this.syncUI();
  }

  openGameMenu(): void {
    this.activeSheet = ActiveSheet.GameMenu;
  }

  openBookmarks(): void {
    this.activeSheet = ActiveSheet.Bookmarks;
  }

  openRecentGames(): void {
    this.activeSheet = ActiveSheet.RecentGames;
  }

  openHelp(): void {
    this.activeSheet = ActiveSheet.Help;
  }

  openSelectTheme(): void {
    this.activeSheet = ActiveSheet.SelectTheme;
  }

  openSelectBoardSize(): void {
    this.activeSheet = ActiveSheet.SelectBoardSize;
  }

  openSelectAiAlgorithm(): void {
    this.activeSheet = ActiveSheet.SelectAiAlgorithm;
  }

  private commitPlyAndPosition(res: PlyAndPosition, isUndo = false): void {
    if (!plyIsNotEmpty(res.ply)) return;
    this.position = res.position;
    if (!isUndo) {
      this.undoStack.push(res.ply);
      this.redoStack = [];
    }
    this.syncUI();
  }

  userMove(plyEnum: PlyEnum): boolean {
    if (this.isGameOver) return false;
    const res = this.position.userPly(plyEnum);
    if (!plyIsNotEmpty(res.ply)) return false;
    this.commitPlyAndPosition(res);
    if (this.isGameOver) {
      this.saveCurrentGame();
    }
    return true;
  }

  computerMove(): boolean {
    const res = this.position.randomComputerPly();
    if (!plyIsNotEmpty(res.ply)) return false;
    this.commitPlyAndPosition(res);
    return true;
  }

  undo(): boolean {
    if (!this.canUndo) return false;
    const last = this.undoStack.pop();
    if (!last) return false;
    const reversed = this.position.playReversed(last);
    this.redoStack.push(last);
    this.position = reversed.position;
    this.syncUI();
    return true;
  }

  redo(): boolean {
    if (!this.canRedo) return false;
    const next = this.redoStack.pop();
    if (!next) return false;
    this.undoStack.push(next);
    const res = this.position.play(next, true);
    this.position = res.position;
    this.syncUI();
    return true;
  }

  tryAgain(): void {
    this.activeSheet = ActiveSheet.None;
    this.position = this.initializePosition();
    this.undoStack = [];
    this.redoStack = [];
    this.bookmarks = [];
    this.syncUI();
  }

  toggleBookmark(): void {
    const existingIdx = this.bookmarks.findIndex((b) => b.plyNumber === this.position.plyNumber);
    if (existingIdx >= 0) {
      this.bookmarks.splice(existingIdx, 1);
    } else {
      this.bookmarks.push(this.position.copy());
    }
    this.syncUI();
  }

  goToBookmark(position: GamePosition): void {
    this.activeSheet = ActiveSheet.None;
    this.position = position.copy();
    this.syncUI();
  }

  selectTheme(theme: ColorThemeEnum): void {
    this.settings = { ...this.settings, colorTheme: theme };
    saveSettings(this.storage, this.settings);
    this.activeSheet = ActiveSheet.None;
    this.syncUI();
  }

  selectBoardSize(size: BoardSizeEnum): void {
    this.settings = { ...this.settings, boardSize: size };
    saveSettings(this.storage, this.settings);
    this.boardSize = size;
    this.board = new Board(this.settings, size);
    this.activeSheet = ActiveSheet.None;
    this.tryAgain();
  }

  selectAiAlgorithm(alg: AiAlgorithm): void {
    this.settings = { ...this.settings, aiAlgorithm: alg };
    saveSettings(this.storage, this.settings);
    this.activeSheet = ActiveSheet.None;
    this.syncUI();
  }

  setAllowResultingTileToMerge(enabled: boolean): void {
    this.settings = { ...this.settings, allowResultingTileToMerge: enabled };
    this.board = new Board(this.settings, this.boardSize);
    saveSettings(this.storage, this.settings);
    this.tryAgain();
  }

  setAllowUndo(enabled: boolean): void {
    this.settings = { ...this.settings, allowUndo: enabled };
    saveSettings(this.storage, this.settings);
    this.syncUI();
  }

  requestAiSuggestion(): AiResult {
    const result = this.aiPlayer.calcNextPly(this.position);
    this.aiStatus = formatAiStatus(result);
    return result;
  }

  async runAiMove(): Promise<AiResult> {
    const startPos = this.position;
    const result = this.aiPlayer.calcNextPly(startPos);
    this.aiStatus = formatAiStatus(result);
    if (result.plyEnum !== PlyEnum.Empty) {
      const res = this.position.userPly(result.plyEnum);
      if (plyIsNotEmpty(res.ply)) {
        this.commitPlyAndPosition(res);
      }
    }
    return result;
  }

  saveCurrentGame(): ShortRecord | null {
    const json = this.serializeCurrentGame();
    const id = sharedJsonToId(json, STUB_GAME_ID);
    const finalPos = this.position.copy();
    const rec: ShortRecord = {
      id,
      note: '',
      start: this.position.startingDateTime.toISOString(),
      boardSize: this.boardSize,
      finalPosition: finalPos,
      bookmarks: this.bookmarks.slice(),
      plies: this.undoStack.slice(),
      isStub: false,
    };
    this.storage.setItem(`game2048.record.${id}`, json);
    this.currentGameId = id;
    this.loadHistory();
    return rec;
  }

  serializeCurrentGame(): string {
    const id = this.currentGameId;
    const header = stringifyCanonical({
      id,
      note: '',
      start: this.position.startingDateTime.toISOString(),
      type: 'org.andstatus.game2048:GameRecord:2',
      finalBoard: this.position.toJsonMap(),
      bookmarks: this.bookmarks.map((b) => b.toJsonMap()),
    });
    const pliesText = gamePliesToSharedJson(this.undoStack);
    return pliesText ? `${header}\n${pliesText}` : header;
  }

  prepareSharePayload(): SharePayload {
    this.activeSheet = ActiveSheet.None;
    const content = this.serializeCurrentGame();
    const fileName = `game_${this.position.score}.game2048.json`;
    const payload: SharePayload = { fileName, content };
    this.sharePayload = payload;
    return payload;
  }

  loadSharedJson(text: string): boolean {
    this.activeSheet = ActiveSheet.None;
    const parsed = parseSharedGameJson(text, this.settings);
    if (!parsed) {
      this.alertMessage = 'Invalid game JSON';
      return false;
    }
    const { record, plies } = parsed;
    if (record.boardSize !== this.boardSize) {
      this.boardSize = record.boardSize;
      this.settings = { ...this.settings, boardSize: record.boardSize };
      this.board = new Board(this.settings, this.boardSize);
    }
    this.tryAgain();
    let cursor = this.position;
    this.undoStack = [];
    for (const ply of plies) {
      const applied = cursor.play(ply, false);
      this.undoStack.push(ply);
      cursor = applied.position;
    }
    if (plies.length === 0) {
      cursor = record.finalPosition.copy();
    }
    this.position = cursor;
    this.bookmarks = record.bookmarks.slice();
    this.currentGameId = record.id;
    this.syncUI();
    return true;
  }

  loadHistory(): void {
    const raw = this.storage.getItem('game2048.recent.ids');
    const ids: number[] = raw ? (JSON.parse(raw) as number[]) : [];
    const records: ShortRecord[] = [];
    for (const id of ids) {
      const json = this.storage.getItem(`game2048.record.${id}`);
      if (!json) continue;
      const parsed = parseSharedGameJson(json, this.settings);
      if (parsed) records.push(parsed.record);
    }
    records.sort((a, b) => b.finalPosition.score - a.finalPosition.score);
    this.recentRecords = records.slice(0, 20);
  }

  deleteCurrentGame(): void {
    this.activeSheet = ActiveSheet.None;
    if (this.recentRecords.length > 0) {
      const top = this.recentRecords.shift();
      if (top) this.storage.removeItem(`game2048.record.${top.id}`);
    }
    this.tryAgain();
  }
}

export { AiAlgorithm, AiPlayer, BoardSizeEnum, ColorThemeEnum, aiAlgorithmLabel, makeComposerPly, makeDelayPly, boardSizeFromWidth, defaultSettings };
