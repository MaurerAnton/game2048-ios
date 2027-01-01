// SPDX-License-Identifier: AGPL-3.0-only
// inputController.ts - Swipe gesture recognition, keyboard mapping & duplicate key press filter matching ViewsTests / Presenter

import { Direction, PlyEnum } from './pieces';

export interface PointerPoint {
  x: number;
  y: number;
}

export interface SwipeGestureResult {
  direction: Direction;
  distancePx: number;
  durationMs: number;
}

export function classifySwipe(
  start: PointerPoint,
  end: PointerPoint,
  durationMs: number,
  minDistancePx = 24,
): SwipeGestureResult | null {
  const dx = end.x - start.x;
  const dy = end.y - start.y;
  const absX = Math.abs(dx);
  const absY = Math.abs(dy);
  const distance = Math.hypot(dx, dy);
  if (Math.max(absX, absY) < minDistancePx) return null;
  if (absX >= absY) {
    return { direction: dx > 0 ? Direction.Right : Direction.Left, distancePx: distance, durationMs };
  }
  return { direction: dy > 0 ? Direction.Down : Direction.Up, distancePx: distance, durationMs };
}

export function directionToPlyEnum(direction: Direction): PlyEnum {
  switch (direction) {
    case Direction.Left:
      return PlyEnum.Left;
    case Direction.Right:
      return PlyEnum.Right;
    case Direction.Up:
      return PlyEnum.Up;
    case Direction.Down:
      return PlyEnum.Down;
  }
}

export function keyToDirection(key: string): Direction | null {
  switch (key) {
    case 'ArrowLeft':
    case 'a':
    case 'A':
      return Direction.Left;
    case 'ArrowRight':
    case 'd':
    case 'D':
      return Direction.Right;
    case 'ArrowUp':
    case 'w':
    case 'W':
      return Direction.Up;
    case 'ArrowDown':
    case 's':
    case 'S':
      return Direction.Down;
    default:
      return null;
  }
}

/** Filters rapid duplicate/repeat key presses matching upstream Presenter duplicate key check. */
export class KeyPressDebouncer {
  private lastKey: string | null = null;
  private lastTimeMs = -Infinity;
  private readonly windowMs: number;

  constructor(windowMs = 35) {
    this.windowMs = windowMs;
  }

  reset(): void {
    this.lastKey = null;
    this.lastTimeMs = -Infinity;
  }

  shouldAccept(key: string, nowMs: number, isRepeat = false): boolean {
    if (isRepeat) return false;
    if (this.lastKey === key && nowMs - this.lastTimeMs < this.windowMs) {
      return false;
    }
    this.lastKey = key;
    this.lastTimeMs = nowMs;
    return true;
  }
}

export interface SwipeBindings {
  onDirection: (direction: Direction) => void;
  onEscape?: () => void;
  onHelp?: () => void;
}

export function handleKeyboardShortcut(
  key: string,
  isRepeat: boolean,
  nowMs: number,
  debouncer: KeyPressDebouncer,
  bindings: SwipeBindings,
): boolean {
  if (!debouncer.shouldAccept(key, nowMs, isRepeat)) return false;
  const dir = keyToDirection(key);
  if (dir) {
    bindings.onDirection(dir);
    return true;
  }
  if (key === 'Escape') {
    bindings.onEscape?.();
    return true;
  }
  if (key === '?' || key === 'h' || key === 'H') {
    bindings.onHelp?.();
    return true;
  }
  return false;
}
