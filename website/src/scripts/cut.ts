// Cutting boxes by drawing a line, as on the app's Shapes page (ShapeEditor.swift). Boxes are in the unit square.
import type { Rect } from './planner';

export interface Point {
  x: number;
  y: number;
}

export type Refusal = 'nothingCrossed' | 'tooSmall' | 'tooMany';

export interface Cut {
  seats: Rect[];
  /** True when the line was mostly level, so it cuts top from bottom. */
  level: boolean;
  position: number;
  refusal?: Refusal;
}

const maximum = 6;
const smallest = 0.1;
const tolerance = 0.001;
const lines = [0.25, 1 / 3, 0.5, 2 / 3, 0.75, 0.31, 0.69];
const reach = 0.015;

function snapped(value: number, others: number[]): number {
  let best = value;
  let distance = reach;
  for (const line of [...others, ...lines]) {
    if (Math.abs(line - value) <= distance) {
      best = line;
      distance = Math.abs(line - value);
    }
  }
  return best;
}

/** Cuts every box the line crosses by at least half, along the line's main direction. */
export function cut(seats: Rect[], from: Point, to: Point, size: { w: number; h: number }): Cut {
  const level = Math.abs(to.x - from.x) * size.w >= Math.abs(to.y - from.y) * size.h;
  const edges = seats.flatMap((s) => (level ? [s.y, s.y + s.h] : [s.x, s.x + s.w])).filter((v) => v > 0 && v < 1);
  const position = snapped(level ? (from.y + to.y) / 2 : (from.x + to.x) / 2, edges);
  const stroke: [number, number] = level
    ? [Math.min(from.x, to.x), Math.max(from.x, to.x)]
    : [Math.min(from.y, to.y), Math.max(from.y, to.y)];
  const targets: number[] = [];
  let crossed = false;
  seats.forEach((seat, index) => {
    const [alongStart, alongLength] = level ? [seat.x, seat.w] : [seat.y, seat.h];
    const [acrossStart, acrossLength] = level ? [seat.y, seat.h] : [seat.x, seat.w];
    const covered = Math.min(stroke[1], alongStart + alongLength) - Math.max(stroke[0], alongStart);
    const end = acrossStart + acrossLength;
    if (covered < alongLength / 2 - tolerance) return;
    if (position <= acrossStart + tolerance || position >= end - tolerance) return;
    crossed = true;
    if (position - acrossStart >= smallest - tolerance && end - position >= smallest - tolerance) targets.push(index);
  });
  const base = { level, position };
  if (!targets.length) return { ...base, seats, refusal: crossed ? 'tooSmall' : 'nothingCrossed' };
  if (seats.length + targets.length > maximum) return { ...base, seats, refusal: 'tooMany' };
  const next = [...seats];
  for (const index of [...targets].reverse()) {
    const seat = next[index];
    if (!seat) continue;
    const first = level ? { ...seat, h: position - seat.y } : { ...seat, w: position - seat.x };
    const second = level
      ? { ...seat, y: position, h: seat.y + seat.h - position }
      : { ...seat, x: position, w: seat.x + seat.w - position };
    next.splice(index, 1, first, second);
  }
  return { ...base, seats: next };
}

/** Whether the boxes cover the whole screen without overlapping. */
export function treeIsWhole(seats: Rect[]): boolean {
  const area = seats.reduce((sum, s) => sum + s.w * s.h, 0);
  const overlaps = seats.some((a, i) =>
    seats.some(
      (b, j) =>
        j > i &&
        a.x < b.x + b.w - tolerance &&
        b.x < a.x + a.w - tolerance &&
        a.y < b.y + b.h - tolerance &&
        b.y < a.y + a.h - tolerance,
    ),
  );
  return Math.abs(area - 1) < tolerance && !overlaps;
}
