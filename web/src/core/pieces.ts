// SPDX-License-Identifier: AGPL-3.0-only
// pieces.ts - Piece, BoardSizeEnum, ColorThemeEnum, AnimationSpeed, AiAlgorithm, PlyEnum, PlayerEnum, Settings & exact 20 tile colors

export enum PieceValue {
  N2 = 2,
  N4 = 4,
  N8 = 8,
  N16 = 16,
  N32 = 32,
  N64 = 64,
  N128 = 128,
  N256 = 256,
  N512 = 512,
  N1024 = 1024,
  N2048 = 2048,
  N4096 = 4096,
  N8192 = 8192,
  N16K = 16384,
  N32K = 32768,
  N64K = 65536,
  N128K = 131072,
  N256K = 263944,
  N512K = 527888,
  N1M = 1055776,
}

export const ALL_PIECES: PieceValue[] = [
  PieceValue.N2,
  PieceValue.N4,
  PieceValue.N8,
  PieceValue.N16,
  PieceValue.N32,
  PieceValue.N64,
  PieceValue.N128,
  PieceValue.N256,
  PieceValue.N512,
  PieceValue.N1024,
  PieceValue.N2048,
  PieceValue.N4096,
  PieceValue.N8192,
  PieceValue.N16K,
  PieceValue.N32K,
  PieceValue.N64K,
  PieceValue.N128K,
  PieceValue.N256K,
  PieceValue.N512K,
  PieceValue.N1M,
];

export function pieceText(piece: PieceValue): string {
  switch (piece) {
    case PieceValue.N2:
      return '2';
    case PieceValue.N4:
      return '4';
    case PieceValue.N8:
      return '8';
    case PieceValue.N16:
      return '16';
    case PieceValue.N32:
      return '32';
    case PieceValue.N64:
      return '64';
    case PieceValue.N128:
      return '128';
    case PieceValue.N256:
      return '256';
    case PieceValue.N512:
      return '512';
    case PieceValue.N1024:
      return '1024';
    case PieceValue.N2048:
      return '2048';
    case PieceValue.N4096:
      return '4096';
    case PieceValue.N8192:
      return '8192';
    case PieceValue.N16K:
      return '16K';
    case PieceValue.N32K:
      return '32K';
    case PieceValue.N64K:
      return '64K';
    case PieceValue.N128K:
      return '128K';
    case PieceValue.N256K:
      return '256K';
    case PieceValue.N512K:
      return '512K';
    case PieceValue.N1M:
      return '1M';
  }
}

export function pieceOrdinal(piece: PieceValue): number {
  return ALL_PIECES.indexOf(piece);
}

export function pieceId(piece: PieceValue): number {
  return pieceOrdinal(piece) + 1;
}

export function pieceNext(piece: PieceValue): PieceValue {
  const idx = pieceOrdinal(piece);
  return ALL_PIECES[(idx + 1) % ALL_PIECES.length];
}

export function pieceFromId(id: number): PieceValue | null {
  return ALL_PIECES[id - 1] ?? null;
}

export function pieceScoreWeight(piece: PieceValue): number {
  // Upstream Piece.weight uses ordinal for heuristic comparisons where needed
  return pieceOrdinal(piece) + 1;
}

export enum BoardSizeEnum {
  Size3 = '3x3',
  Size4 = '4x4',
  Size5 = '5x5',
  Size6 = '6x6',
  Size7 = '7x7',
  Size8 = '8x8',
}

export const ALL_BOARD_SIZES: BoardSizeEnum[] = [
  BoardSizeEnum.Size3,
  BoardSizeEnum.Size4,
  BoardSizeEnum.Size5,
  BoardSizeEnum.Size6,
  BoardSizeEnum.Size7,
  BoardSizeEnum.Size8,
];

export function boardWidth(size: BoardSizeEnum): number {
  return Number.parseInt(size[0], 10);
}

export function boardSizeCount(size: BoardSizeEnum): number {
  const w = boardWidth(size);
  return w * w;
}

export function boardSizeKeyBest(size: BoardSizeEnum): string {
  const w = boardWidth(size);
  return w === 4 ? 'best' : `best${w}`;
}

export function boardSizeFromWidth(width: number | undefined): BoardSizeEnum {
  return ALL_BOARD_SIZES.find((s) => boardWidth(s) === width) ?? BoardSizeEnum.Size4;
}

export function boardSizeFromCount(size: number): BoardSizeEnum | null {
  return ALL_BOARD_SIZES.find((s) => boardSizeCount(s) === size) ?? null;
}

export enum Direction {
  Left = '0',
  Right = '1',
  Up = '2',
  Down = '3',
}

export enum PlyEnum {
  Empty = 'empty',
  Place = 'place',
  Load = 'load',
  Left = 'left',
  Right = 'right',
  Up = 'up',
  Down = 'down',
  Delay = 'delay',
}

export const USER_PLIES: PlyEnum[] = [
  PlyEnum.Left,
  PlyEnum.Right,
  PlyEnum.Up,
  PlyEnum.Down,
];

export function plyEnumIsEmpty(ply: PlyEnum): boolean {
  return ply === PlyEnum.Empty || ply === PlyEnum.Delay;
}

export function plyEnumFromId(id: string | undefined): PlyEnum {
  switch (id) {
    case 'empty':
      return PlyEnum.Empty;
    case 'place':
      return PlyEnum.Place;
    case 'load':
      return PlyEnum.Load;
    case 'left':
      return PlyEnum.Left;
    case 'right':
      return PlyEnum.Right;
    case 'up':
      return PlyEnum.Up;
    case 'down':
      return PlyEnum.Down;
    case 'delay':
      return PlyEnum.Delay;
    default:
      return PlyEnum.Place;
  }
}

export function plyEnumReverse(ply: PlyEnum): PlyEnum {
  switch (ply) {
    case PlyEnum.Left:
      return PlyEnum.Right;
    case PlyEnum.Right:
      return PlyEnum.Left;
    case PlyEnum.Up:
      return PlyEnum.Down;
    case PlyEnum.Down:
      return PlyEnum.Up;
    default:
      return ply;
  }
}

export function plyEnumSymbol(ply: PlyEnum): string {
  switch (ply) {
    case PlyEnum.Left:
      return '←';
    case PlyEnum.Right:
      return '→';
    case PlyEnum.Up:
      return '↑';
    case PlyEnum.Down:
      return '↓';
    default:
      return '•';
  }
}

export enum PlayerEnum {
  Computer = 'computer',
  User = 'user',
  Composer = 'composer',
}

export function playerEnumFromId(id: string | undefined): PlayerEnum {
  if (id === 'user') return PlayerEnum.User;
  if (id === 'composer') return PlayerEnum.Composer;
  return PlayerEnum.Computer;
}

export enum PieceMoveEnum {
  One = 'one',
  Merge = 'merge',
  Place = 'place',
  Load = 'load',
  Delay = 'delay',
}

export function pieceMoveEnumFromId(id: string | undefined): PieceMoveEnum | null {
  switch (id) {
    case 'one':
      return PieceMoveEnum.One;
    case 'merge':
      return PieceMoveEnum.Merge;
    case 'place':
      return PieceMoveEnum.Place;
    case 'load':
      return PieceMoveEnum.Load;
    case 'delay':
      return PieceMoveEnum.Delay;
    default:
      return null;
  }
}

export enum ColorThemeEnum {
  DeviceDefault = 'device_default',
  Dark = 'dark',
  Light = 'light',
}

export function colorThemeFromString(val: string | null | undefined): ColorThemeEnum {
  if (val === 'dark') return ColorThemeEnum.Dark;
  if (val === 'light') return ColorThemeEnum.Light;
  return ColorThemeEnum.DeviceDefault;
}

export enum AiAlgorithm {
  Random = 'ai_random',
  MaxScoreOfOneMove = 'ai_max_score_one',
  MaxEmptyBlocksOfNMoves = 'ai_max_empty_n',
  MaxScoreOfNMoves = 'ai_max_score_n',
  LongestRandomPlay = 'ai_longest_random',
}

export const ALL_AI_ALGORITHMS: AiAlgorithm[] = [
  AiAlgorithm.Random,
  AiAlgorithm.MaxScoreOfOneMove,
  AiAlgorithm.MaxEmptyBlocksOfNMoves,
  AiAlgorithm.MaxScoreOfNMoves,
  AiAlgorithm.LongestRandomPlay,
];

export function aiAlgorithmFromId(id: string | null | undefined): AiAlgorithm {
  return ALL_AI_ALGORITHMS.find((a) => a === id) ?? AiAlgorithm.LongestRandomPlay;
}

export function aiAlgorithmLabel(alg: AiAlgorithm): string {
  switch (alg) {
    case AiAlgorithm.Random:
      return 'Random move';
    case AiAlgorithm.MaxScoreOfOneMove:
      return 'Max score one move';
    case AiAlgorithm.MaxEmptyBlocksOfNMoves:
      return 'Max empty blocks';
    case AiAlgorithm.MaxScoreOfNMoves:
      return 'Max score N moves';
    case AiAlgorithm.LongestRandomPlay:
      return 'Longest random play';
  }
}

/** Maps AnimationSpeed setting (8..12) to multiplier 0.3..2.0x matching AnimationSpeed.swift. */
export function animationSpeedMultiplier(speed: number): number {
  const clamped = Math.max(8, Math.min(12, Math.round(speed)));
  // 8 -> 0.3x, 10 -> 1.0x, 12 -> 2.0x
  const steps = clamped - 8;
  if (steps <= 2) return 0.3 + (steps / 2.0) * 0.7;
  return 1.0 + ((steps - 2) / 2.0) * 1.0;
}

export interface Settings {
  allowResultingTileToMerge: boolean;
  allowUndo: boolean;
  allowUsersMoveWithoutBlockMoves: boolean;
  boardSize: BoardSizeEnum;
  colorTheme: ColorThemeEnum;
  animationSpeed: number;
  aiAlgorithm: AiAlgorithm;
  repeatMoveSpeed?: number;
}

export const STUB_GAME_ID = 1000000000;

export function defaultSettings(): Settings {
  return {
    allowResultingTileToMerge: false,
    allowUndo: true,
    allowUsersMoveWithoutBlockMoves: true,
    boardSize: BoardSizeEnum.Size4,
    colorTheme: ColorThemeEnum.DeviceDefault,
    animationSpeed: 10,
    aiAlgorithm: AiAlgorithm.LongestRandomPlay,
  };
}

export interface ThemeColors {
  isDark: boolean;
  stageBackground: string;
  buttonBackground: string;
  buttonLabelText: string;
  buttonText: string;
  cellBackground: string;
  labelText: string;
  labelTextOver: string;
  labelTextDown: string;
  myWindowBackground: string;
  myWindowBorder: string;
  pieces: Record<PieceValue, string>;
  pieceText(piece: PieceValue): string;
}

const LIGHT_PIECE_HEX: Record<PieceValue, string> = {
  [PieceValue.N2]: '#F0E4DA',
  [PieceValue.N4]: '#ECE0C9',
  [PieceValue.N8]: '#FFB278',
  [PieceValue.N16]: '#FE965C',
  [PieceValue.N32]: '#F77B61',
  [PieceValue.N64]: '#EB5837',
  [PieceValue.N128]: '#ECDC92',
  [PieceValue.N256]: '#F0D479',
  [PieceValue.N512]: '#F4CE60',
  [PieceValue.N1024]: '#F8C847',
  [PieceValue.N2048]: '#FFC22E',
  [PieceValue.N4096]: '#6882F9',
  [PieceValue.N8192]: '#3355F7',
  [PieceValue.N16K]: '#0A2F16',
  [PieceValue.N32K]: '#092BCA',
  [PieceValue.N64K]: '#B525BC',
  [PieceValue.N128K]: '#AA2A51',
  [PieceValue.N256K]: '#CC2A31',
  [PieceValue.N512K]: '#EE2A11',
  [PieceValue.N1M]: '#EE6A21',
};

const DARK_PIECE_HEX: Record<PieceValue, string> = {
  [PieceValue.N2]: '#A3ABC2',
  [PieceValue.N4]: '#5F70A6',
  [PieceValue.N8]: '#395094',
  [PieceValue.N16]: '#273D7E',
  [PieceValue.N32]: '#A3BAC2',
  [PieceValue.N64]: '#678A95',
  [PieceValue.N128]: '#426772',
  [PieceValue.N256]: '#274149',
  [PieceValue.N512]: '#98C5BB',
  [PieceValue.N1024]: '#679C8F',
  [PieceValue.N2048]: '#00604C',
  [PieceValue.N4096]: '#003F2C',
  [PieceValue.N8192]: '#C2ABA3',
  [PieceValue.N16K]: '#937063',
  [PieceValue.N32K]: '#5A3B34',
  [PieceValue.N64K]: '#3C2723',
  [PieceValue.N128K]: '#7A6765',
  [PieceValue.N256K]: '#5C4B49',
  [PieceValue.N512K]: '#4B8988',
  [PieceValue.N1M]: '#376B6A',
};

export function resolveTheme(setting: ColorThemeEnum, systemDark: boolean): ThemeColors {
  const isDark =
    setting === ColorThemeEnum.Dark ||
    (setting === ColorThemeEnum.DeviceDefault && systemDark);
  const pieceMap = isDark ? DARK_PIECE_HEX : LIGHT_PIECE_HEX;
  return {
    isDark,
    stageBackground: isDark ? '#000000' : '#FDF7F0',
    buttonBackground: isDark ? '#212121' : '#B9AEA0',
    buttonLabelText: '#EFE2D2',
    buttonText: '#FFFFFF',
    cellBackground: isDark ? '#424242' : '#CEC0B2',
    labelText: isDark ? '#FFFFFF' : '#000000',
    labelTextOver: isDark ? '#CACACA' : '#5A5A5A',
    labelTextDown: isDark ? '#DEDEDE' : '#787878',
    myWindowBackground: isDark ? '#000000' : '#FFFFFF',
    myWindowBorder: isDark ? '#A9A9A9' : '#000000',
    pieces: pieceMap,
    pieceText(piece: PieceValue): string {
      return piece === PieceValue.N2 || piece === PieceValue.N4 ? '#000000' : '#FFFFFF';
    },
  };
}
