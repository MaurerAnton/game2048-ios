// SPDX-License-Identifier: AGPL-3.0-only
// storageAndJson.ts - SequenceLineReader, upstream v1/v2 JSON game record codec, bookmarks, history & localStorage persistence

import {
  Board,
  GamePosition,
  PieceMove,
  Ply,
  plyIsNotEmpty,
  plyPoints,
} from './board';
import { parsePieceMoveFromJson, pieceMoveToJson } from './ai';
import {
  AiAlgorithm,
  BoardSizeEnum,
  ColorThemeEnum,
  PieceValue,
  PlayerEnum,
  PlyEnum,
  STUB_GAME_ID,
  Settings,
  aiAlgorithmFromId,
  boardSizeFromWidth,
  colorThemeFromString,
  defaultSettings,
  pieceFromId,
  playerEnumFromId,
  plyEnumFromId,
} from './pieces';

export interface KeyValueStorage {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

/** Splits concatenated JSON objects on arbitrary line endings (CRLF / LF / CR) matching SequenceLineReader.swift. */
export class SequenceLineReader {
  private readonly text: string;
  private pos = 0;

  constructor(text: string) {
    this.text = text;
  }

  get hasMore(): boolean {
    while (this.pos < this.text.length && /\s/.test(this.text[this.pos])) {
      this.pos++;
    }
    return this.pos < this.text.length;
  }

  unRead(): void {
    if (this.pos > 0) this.pos--;
  }

  readNextLine(): string | null {
    if (this.pos >= this.text.length) return null;
    let end = this.pos;
    while (end < this.text.length && this.text[end] !== '\n' && this.text[end] !== '\r') {
      end++;
    }
    const line = this.text.slice(this.pos, end);
    if (end < this.text.length) {
      if (this.text[end] === '\r' && end + 1 < this.text.length && this.text[end + 1] === '\n') {
        end += 2;
      } else {
        end += 1;
      }
    }
    this.pos = end;
    return line;
  }

  readNextJsonObject(): unknown {
    while (this.pos < this.text.length && /\s/.test(this.text[this.pos])) {
      this.pos++;
    }
    if (this.pos >= this.text.length) return null;
    const start = this.pos;
    let depth = 0;
    let inString = false;
    let escaped = false;
    let foundStart = false;
    let end = start;

    while (end < this.text.length) {
      const ch = this.text[end];
      if (inString) {
        if (escaped) escaped = false;
        else if (ch === '\\') escaped = true;
        else if (ch === '"') inString = false;
      } else {
        if (ch === '"') {
          if (foundStart) inString = true;
        } else if (ch === '{') {
          foundStart = true;
          depth++;
        } else if (ch === '}') {
          if (foundStart) {
            depth--;
            if (depth === 0) {
              end++;
              break;
            }
          }
        }
      }
      end++;
    }
    if (!foundStart) return null;
    const slice = this.text.slice(start, end);
    this.pos = end;
    try {
      return JSON.parse(slice);
    } catch {
      return null;
    }
  }
}

export function stringifyCanonical(obj: unknown): string {
  if (obj === null || typeof obj !== 'object') return JSON.stringify(obj);
  if (Array.isArray(obj)) return '[' + obj.map(stringifyCanonical).join(',') + ']';
  const entries = Object.keys(obj as Record<string, unknown>)
    .sort()
    .map((k) => JSON.stringify(k) + ':' + stringifyCanonical((obj as Record<string, unknown>)[k]));
  return '{' + entries.join(',') + '}';
}

export function plyFromJson(board: Board, raw: unknown): Ply | null {
  if (!raw || typeof raw !== 'object') return null;
  const map = raw as Record<string, unknown>;
  const player = playerEnumFromId(String(map.player ?? map.playerEnum ?? 'computer'));
  const plyEnum = plyEnumFromId(String(map.ply ?? map.moveEnum ?? 'place'));
  const seconds = Number.isFinite(Number(map.seconds)) ? Number(map.seconds) : 0;
  const retries = Number.isFinite(Number(map.retries)) ? Number(map.retries) : 0;
  if (!Array.isArray(map.moves)) return null;
  const pieceMoves: PieceMove[] = [];
  for (const m of map.moves) {
    const parsed = parsePieceMoveFromJson(board, m);
    if (parsed) pieceMoves.push(parsed);
  }
  return { player, plyEnum, seconds, retries, pieceMoves };
}

export function plyToJson(ply: Ply): Record<string, unknown> {
  const out: Record<string, unknown> = {
    seconds: ply.seconds,
    moves: ply.pieceMoves.map(pieceMoveToJson),
  };
  if (ply.player !== PlayerEnum.Computer) out.player = ply.player;
  if (ply.plyEnum !== PlyEnum.Place) out.ply = ply.plyEnum;
  if (ply.retries !== 0) out.retries = ply.retries;
  return out;
}

export function positionFromJson(board: Board, raw: unknown): GamePosition | null {
  if (!raw || typeof raw !== 'object') return null;
  const map = raw as Record<string, unknown>;
  const score = Number.isFinite(Number(map.score)) ? Number(map.score) : 0;
  const plyNumber = Number.isFinite(Number(map.plyNumber ?? map.moveNumber))
    ? Number(map.plyNumber ?? map.moveNumber)
    : 0;
  const playedSeconds = Number.isFinite(Number(map.playedSeconds)) ? Number(map.playedSeconds) : 0;
  const retries = Number.isFinite(Number(map.retries)) ? Number(map.retries) : 0;
  const rawTime = typeof map.time === 'string' ? map.time : '';
  const start = rawTime ? new Date(rawTime) : new Date();
  const pieces = new Array<PieceValue | null>(board.size).fill(null);
  if (typeof map.pieces === 'string') {
    const parts = map.pieces.split(',').map((s) => Number(s.trim()));
    for (let i = 0; i < Math.min(board.size, parts.length); i++) {
      const val = parts[i];
      if (val && val > 0) {
        pieces[i] = pieceFromId(val);
      }
    }
  } else if (Array.isArray(map.pieces)) {
    for (let i = 0; i < Math.min(board.size, map.pieces.length); i++) {
      const v = Number(map.pieces[i]);
      pieces[i] = v > 0 ? pieceFromId(v) : null;
    }
  }
  return new GamePosition(
    board,
    pieces,
    score,
    Number.isNaN(start.getTime()) ? new Date() : start,
    playedSeconds,
    retries,
    plyNumber,
  );
}

export function positionToJson(pos: GamePosition): Record<string, unknown> {
  return {
    score: pos.score,
    plyNumber: pos.plyNumber,
    time: pos.startingDateTime.toISOString().replace(/\.\d{3}Z$/, 'Z'),
    playedSeconds: pos.playedSeconds,
    retries: pos.retries,
    pieces: pos.pieces.map((p) => (p === null ? 0 : p)),
  };
}

export interface ShortRecord {
  id: number;
  note: string;
  start: string;
  boardSize: BoardSizeEnum;
  finalPosition: GamePosition;
  bookmarks: GamePosition[];
  plies: Ply[];
  isStub: boolean;
}

export function sharedJsonToId(json: string, defaultId: number): number {
  try {
    const obj = JSON.parse(json) as Record<string, unknown>;
    const id = Number(obj?.id);
    return Number.isFinite(id) ? Math.trunc(id) : defaultId;
  } catch {
    return defaultId;
  }
}

export function shortRecordToSharedJson(rec: ShortRecord): string {
  return stringifyCanonical({
    id: rec.id,
    note: rec.note,
    start: rec.start,
    type: 'org.andstatus.game2048:GameRecord:2',
    finalBoard: positionToJson(rec.finalPosition),
    bookmarks: rec.bookmarks.map(positionToJson),
  });
}

export function gamePliesToSharedJson(plies: Ply[]): string {
  return plies.map((p) => stringifyCanonical(plyToJson(p))).join('\n');
}

export function parseSharedGameJson(text: string, settings: Settings): { record: ShortRecord; plies: Ply[] } | null {
  const reader = new SequenceLineReader(text);
  const firstObj = reader.readNextJsonObject();
  if (!firstObj || typeof firstObj !== 'object') return null;
  const map = firstObj as Record<string, unknown>;
  const finalPosRaw = map.finalBoard ?? map.finalPosition;
  const tmpBoard = new Board(settings, settings.boardSize);
  const finalPos = positionFromJson(tmpBoard, finalPosRaw);
  if (!finalPos) return null;
  const board = new Board(settings, finalPos.board.boardSize);
  const fixedFinal = new GamePosition(
    board,
    finalPos.pieces,
    finalPos.score,
    finalPos.startingDateTime,
    finalPos.playedSeconds,
    finalPos.retries,
    finalPos.plyNumber,
  );
  const bookmarks: GamePosition[] = [];
  if (Array.isArray(map.bookmarks)) {
    for (const b of map.bookmarks) {
      const p = positionFromJson(board, b);
      if (p) bookmarks.push(p);
    }
  }
  const plies: Ply[] = [];
  let nextObj = reader.readNextJsonObject();
  while (nextObj) {
    const ply = plyFromJson(board, nextObj);
    if (ply) plies.push(ply);
    nextObj = reader.readNextJsonObject();
  }
  const note = typeof map.note === 'string' ? map.note : '';
  const start = typeof map.start === 'string' ? map.start : finalPos.startingDateTime.toISOString();
  const id = Number.isFinite(Number(map.id)) ? Math.trunc(Number(map.id)) : STUB_GAME_ID;
  const record: ShortRecord = {
    id,
    note,
    start,
    boardSize: finalPos.board.boardSize,
    finalPosition: fixedFinal,
    bookmarks,
    plies,
    isStub: id === STUB_GAME_ID,
  };
  return { record, plies };
}

export function loadSettings(storage: KeyValueStorage): Settings {
  const def = defaultSettings();
  const raw = storage.getItem('game2048.settings');
  if (!raw) return def;
  try {
    const p = JSON.parse(raw) as Record<string, unknown>;
    return {
      allowResultingTileToMerge: Boolean(p.allowResultingTileToMerge ?? def.allowResultingTileToMerge),
      allowUndo: Boolean(p.allowUndo ?? def.allowUndo),
      allowUsersMoveWithoutBlockMoves: Boolean(
        p.allowUsersMoveWithoutBlockMoves ?? def.allowUsersMoveWithoutBlockMoves,
      ),
      boardSize: boardSizeFromWidth(Number(p.boardSizeWidth ?? 4)),
      colorTheme: colorThemeFromString(typeof p.colorTheme === 'string' ? p.colorTheme : null),
      animationSpeed: Number.isFinite(Number(p.animationSpeed)) ? Number(p.animationSpeed) : def.animationSpeed,
      aiAlgorithm: aiAlgorithmFromId(typeof p.aiAlgorithm === 'string' ? p.aiAlgorithm : null),
    };
  } catch {
    return def;
  }
}

export function saveSettings(storage: KeyValueStorage, settings: Settings): void {
  storage.setItem(
    'game2048.settings',
    JSON.stringify({
      allowResultingTileToMerge: settings.allowResultingTileToMerge,
      allowUndo: settings.allowUndo,
      allowUsersMoveWithoutBlockMoves: settings.allowUsersMoveWithoutBlockMoves,
      boardSizeWidth: Number.parseInt(settings.boardSize[0], 10),
      colorTheme: settings.colorTheme,
      animationSpeed: settings.animationSpeed,
      aiAlgorithm: settings.aiAlgorithm,
    }),
  );
}

export function loadBestScore(storage: KeyValueStorage, size: BoardSizeEnum): number {
  const key = Number.parseInt(size[0], 10) === 4 ? 'best' : `best${size[0]}`;
  const n = Number(storage.getItem(`game2048.${key}`));
  return Number.isFinite(n) ? n : 0;
}

export function saveBestScore(storage: KeyValueStorage, size: BoardSizeEnum, score: number): void {
  const key = Number.parseInt(size[0], 10) === 4 ? 'best' : `best${size[0]}`;
  storage.setItem(`game2048.${key}`, String(score));
}

export { ColorThemeEnum, AiAlgorithm, plyIsNotEmpty, plyPoints };
