// What the app's press log says, in its own wording (App/ArightApp/PressLog.swift and Engine.swift), for a desk of
// three windows on a 1728 by 1084 screen. The frames come from the same planner as the app's, with the app's gap.
// App names and frames only: a window's title is never part of a line.
import { arrange, shapesFor, type Rect } from './planner.ts';

export const area: Rect = { x: 0, y: 33, w: 1728, h: 1084 };

// The window in use comes first.
export const desk = [
  { key: 'safari', name: 'Safari', title: 'Blood test results', bundle: 'com.apple.Safari', number: 5121, heap: { x: 0.05, y: 0.4, w: 0.5, h: 0.54 } },
  { key: 'notes', name: 'Notes', title: 'Party for Mum', bundle: 'com.apple.Notes', number: 5188, heap: { x: 0.27, y: 0.22, w: 0.48, h: 0.58 } },
  { key: 'messages', name: 'Messages', title: 'The landlord', bundle: 'com.apple.MobileSMS', number: 5204, heap: { x: 0.5, y: 0.05, w: 0.45, h: 0.55 } },
] as const;

export const shapes = shapesFor(desk.length, false);

export function places(step: number) {
  const shape = shapes[step % shapes.length] ?? 'oneFull';
  return arrange({ area, seated: desk.map((w) => w.key), shape, prefs: {}, gap: 8 });
}

const short = (r: Rect) => `${r.x},${r.y} ${r.w}x${r.h}`;

export interface Line {
  /** The text before the app's name, the name, and the rest. A first line has only `before`. */
  before: string;
  app?: string;
  after?: string;
}

export function pressLines(time: string, step: number, first: boolean): Line[] {
  const at = step % shapes.length;
  const head = `${time} press: ${first ? 'fresh: nothing was arranged' : 'again'}; step ${at + 1} of ${shapes.length}, shape ${shapes[at]}; focused ${desk[0].number}, screen ${short(area)}`;
  const lines: Line[] = [{ before: head }];
  const asked = new Map(places(step).map((p) => [p.id, p.rect]));
  for (const w of desk) {
    const rect = asked.get(w.key);
    if (!rect) continue;
    lines.push({ before: `window ${w.number} `, app: w.bundle, after: ` asked ${short(rect)} got ${short(rect)}` });
  }
  return lines;
}
