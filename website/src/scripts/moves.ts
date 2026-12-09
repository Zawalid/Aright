// Section 2 as data: each move is a picture of four real apps on a screen. The build draws the still versions,
// the browser animates between them. Positions come from the port of the app's rules.
import { arrange, type Rect, type ShapeId } from './planner';

export type AppKey = 'xcode' | 'safari' | 'notes' | 'messages';

export const apps: { key: AppKey; name: string; title: string }[] = [
  { key: 'xcode', name: 'Xcode', title: 'Planner.swift' },
  { key: 'safari', name: 'Safari', title: 'aright.zawalid.com' },
  { key: 'notes', name: 'Notes', title: 'This week' },
  { key: 'messages', name: 'Messages', title: 'Weekend plans' },
];

export const moves = [
  {
    menu: 'Arrange',
    keys: '⌃⌥A',
    headline: 'One press, four places.',
    text: 'The window you are in takes the big place. The others sit beside it.',
  },
  {
    menu: 'Another shape',
    keys: 'press again',
    headline: 'Again, another shape.',
    text: 'The same windows, the next arrangement. A small map shows where you are.',
  },
  {
    menu: 'Look first',
    keys: 'hold the keys',
    headline: 'Hold it, and look first.',
    text: 'Outlines show where everything would go. Nothing moves until you let go.',
  },
  {
    menu: 'Choose the big one',
    keys: 'click, then press',
    headline: 'Click Safari, then press.',
    text: 'Whichever window you are in gets the big place on the next press.',
  },
  {
    menu: 'Put back',
    keys: '⌃⌥⇧A',
    headline: 'Add Shift. All of it back.',
    text: 'The windows Aright moved return to exactly where they were.',
  },
];

/** The untidy screen the moves start from and return to. The last one drawn is on top. */
export const pile: Record<AppKey, Rect> = {
  notes: { x: 0.57, y: 0.05, w: 0.38, h: 0.5 },
  safari: { x: 0.3, y: 0.2, w: 0.56, h: 0.64 },
  messages: { x: 0.04, y: 0.48, w: 0.38, h: 0.47 },
  xcode: { x: 0.08, y: 0.07, w: 0.6, h: 0.66 },
};
export const pileOrder: AppKey[] = ['notes', 'safari', 'messages', 'xcode'];

export interface Scene {
  places: Record<AppKey, Rect>;
  inUse: AppKey;
  /** Where the windows would go, while the keys are held. In seat order. */
  outlines: { key: AppKey; rect: Rect }[];
  held: boolean;
  shift: boolean;
}

/** The apps in a shape, the leader first, as unit rectangles of the given screen. */
export function seats(leader: AppKey, shape: ShapeId, width: number, height: number, gap: number) {
  const seated = [leader, ...apps.map((a) => a.key).filter((key) => key !== leader)];
  // This is a Mac screen, so it keeps the wide shapes even where the space on the page is a little taller than wide.
  const wide = Math.max(width, height + 1);
  return arrange({ area: { x: 0, y: 0, w: wide, h: height }, seated, shape, prefs: {}, gap }).map((p) => ({
    key: p.id as AppKey,
    seat: p.seat,
    rect: { x: p.rect.x / wide, y: p.rect.y / height, w: p.rect.w / wide, h: p.rect.h / height },
  }));
}

export function scene(move: number, width: number, height: number, gap: number): Scene {
  const at = (leader: AppKey, shape: ShapeId) =>
    Object.fromEntries(seats(leader, shape, width, height, gap).map((s) => [s.key, s.rect])) as Record<AppKey, Rect>;
  const base = { inUse: 'xcode' as AppKey, outlines: [], held: false, shift: false };
  if (move === 1) return { ...base, places: at('xcode', 'fourHalf') };
  if (move === 2) {
    return { ...base, places: at('xcode', 'fourHalf'), held: true, outlines: seats('xcode', 'fourGrid', width, height, gap) };
  }
  if (move === 3) return { ...base, inUse: 'safari', places: at('safari', 'fourDefault') };
  if (move === 4) return { ...base, inUse: 'safari', shift: true, places: pile };
  return { ...base, places: at('xcode', 'fourDefault') };
}
