// A port of the app's arrangement rules, so that what the page does is what a press does:
// Sources/ArightCore/Planning (ShapeCatalog, Planner, LayoutNode) and Session/Cycle.swift.

export type Pref = 'tall' | 'small' | 'either';

export type ShapeId =
  | 'oneFull'
  | 'oneCentered'
  | 'twoDefault'
  | 'twoHalves'
  | 'twoMirrored'
  | 'threeDefault'
  | 'threeColumns'
  | 'threeMirrored'
  | 'threeTop'
  | 'fourDefault'
  | 'fourHalf'
  | 'fourTop'
  | 'fourGrid'
  | 'fiveGrid'
  | 'fiveMiddle'
  | 'fiveTop'
  | 'sixMiddle'
  | 'sixGrid'
  | 'sixTop'
  | 'portraitTop'
  | 'portraitBottom'
  | 'portraitBands';

export interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface Step {
  group: string[];
  shape: ShapeId;
  groupIndex: number;
}

export interface Placement {
  id: string;
  seat: number;
  rect: Rect;
}

export const shapeNames: Record<ShapeId, string> = {
  oneFull: 'Full',
  oneCentered: 'Centered',
  twoDefault: 'Main and side',
  twoHalves: 'Halves',
  twoMirrored: 'Mirrored',
  threeDefault: 'Main and two',
  threeColumns: 'Columns',
  threeMirrored: 'Mirrored',
  threeTop: 'Main on top',
  fourDefault: 'Main and three',
  fourHalf: 'Half and three',
  fourTop: 'Main on top',
  fourGrid: 'Grid',
  fiveGrid: 'Main and four',
  fiveMiddle: 'Middle and four',
  fiveTop: 'Main on top',
  sixMiddle: 'Middle and five',
  sixGrid: 'Grid',
  sixTop: 'Main on top',
  portraitTop: 'Main on top',
  portraitBottom: 'Main below',
  portraitBands: 'Bands',
};

/** The shapes for a number of seated windows, in the order "press again" offers them. */
export function shapesFor(count: number, portrait: boolean): ShapeId[] {
  if (count <= 1) return ['oneFull', 'oneCentered'];
  if (portrait) return ['portraitTop', 'portraitBottom', 'portraitBands'];
  if (count === 2) return ['twoDefault', 'twoHalves', 'twoMirrored'];
  if (count === 3) return ['threeDefault', 'threeColumns', 'threeMirrored', 'threeTop'];
  if (count === 4) return ['fourDefault', 'fourHalf', 'fourTop', 'fourGrid'];
  if (count === 5) return ['fiveGrid', 'fiveMiddle', 'fiveTop'];
  return ['sixMiddle', 'sixGrid', 'sixTop'];
}

/** Every step of "press again": the window in use stays, the others take turns in groups. */
export function cycleSteps(ordered: string[], perScreen: number, portrait: boolean): Step[] {
  const [leader, ...others] = ordered;
  if (leader === undefined) return [];
  const beside = Math.max(perScreen - 1, 1);
  const groups: string[][] = [];
  for (let i = 0; i < others.length; i += beside) groups.push([leader, ...others.slice(i, i + beside)]);
  if (!groups.length) groups.push([leader]);
  return groups.flatMap((group, groupIndex) =>
    shapesFor(group.length, portrait).map((shape) => ({ group, shape, groupIndex })),
  );
}

type Node = { seat: number } | { axis: 'h' | 'v'; parts: [number, Node][] } | { inset: [number, number]; seat: number };

/** Order and heights, top to bottom, for a column of windows given by their preferences in recency order. */
export function column(prefs: Pref[]): { index: number; share: number }[] {
  const count = prefs.length;
  if (count <= 1) return prefs.map((_, index) => ({ index, share: 1 }));
  const only = (wanted: Pref): number | null => {
    const matches = prefs.flatMap((p, i) => (p === wanted ? [i] : []));
    return matches.length === 1 ? (matches[0] ?? null) : null;
  };
  const lifted = (top: number, share: number) => [
    { index: top, share },
    ...prefs.flatMap((_, i) => (i === top ? [] : [{ index: i, share: (1 - share) / (count - 1) }])),
  ];
  const small = only('small');
  if (small !== null) return lifted(small, count === 2 ? 0.3 : 0.24);
  const tall = only('tall');
  if (tall !== null && !prefs.includes('small')) return lifted(tall, count === 2 ? 0.6 : 0.44);
  return prefs.map((_, index) => ({ index, share: 1 / count }));
}

interface Drawn {
  tree: Node;
  /** order[k] is the index among the others of the window that takes seat k + 1. */
  order: number[];
}

function draw(shape: ShapeId, count: number, prefs: Pref[], areaWidth: number, mainShare: number): Drawn {
  const others = Array.from({ length: Math.max(count - 1, 0) }, (_, i) => i);
  let order = others;
  const rest = others.map((i) => i + 1);
  const big: Node = { seat: 0 };
  const seat = (n: number): Node => ({ seat: n });
  const even = (axis: 'h' | 'v', seats: number[]): Node =>
    seats.length === 1 ? seat(seats[0] ?? 0) : { axis, parts: seats.map((s) => [1 / seats.length, seat(s)]) };
  const pair = (axis: 'h' | 'v', first: number, a: Node, b: Node): Node => ({
    axis,
    parts: [
      [first, a],
      [1 - first, b],
    ],
  });
  const preferenceColumn = (): Node => {
    if (others.length === 1) return seat(1);
    const rows = column(others.map((i) => prefs[i] ?? 'either'));
    order = rows.map((r) => r.index);
    return { axis: 'v', parts: rows.map((r, i) => [r.share, seat(i + 1)]) };
  };
  const portraitOthers = (): Node =>
    areaWidth / Math.max(others.length, 1) < 480 ? preferenceColumn() : even('h', rest);

  let tree: Node;
  switch (shape) {
    case 'oneFull':
      tree = big;
      break;
    case 'oneCentered':
      tree = { inset: [0.8, 0.9], seat: 0 };
      break;
    case 'twoDefault':
    case 'threeDefault':
    case 'fourDefault':
      tree = pair('h', mainShare, big, preferenceColumn());
      break;
    case 'twoMirrored':
    case 'threeMirrored':
      tree = pair('h', 1 - mainShare, preferenceColumn(), big);
      break;
    case 'twoHalves':
      tree = pair('h', 0.5, big, seat(1));
      break;
    case 'threeColumns':
      tree = {
        axis: 'h',
        parts: [
          [0.5, big],
          [0.25, seat(1)],
          [0.25, seat(2)],
        ],
      };
      break;
    case 'threeTop':
    case 'fourTop':
    case 'fiveTop':
      tree = pair('v', 0.65, big, even('h', rest));
      break;
    case 'fourHalf':
      tree = pair('h', 0.5, big, even('v', rest));
      break;
    case 'fourGrid':
      tree = pair('v', 0.5, even('h', [0, 1]), even('h', [2, 3]));
      break;
    case 'fiveGrid':
      tree = pair('h', 0.6, big, pair('h', 0.5, even('v', [1, 2]), even('v', [3, 4])));
      break;
    case 'fiveMiddle':
    case 'sixMiddle':
      tree = {
        axis: 'h',
        parts: [
          [0.25, even('v', [1, 2])],
          [0.5, big],
          [0.25, even('v', shape === 'fiveMiddle' ? [3, 4] : [3, 4, 5])],
        ],
      };
      break;
    case 'sixTop':
      tree = pair('v', 0.6, big, even('h', rest));
      break;
    case 'sixGrid':
      tree = pair('v', 0.5, even('h', [0, 1, 2]), even('h', [3, 4, 5]));
      break;
    case 'portraitTop':
      tree = pair('v', 0.6, big, portraitOthers());
      break;
    case 'portraitBottom':
      tree = pair('v', 0.4, portraitOthers(), big);
      break;
    case 'portraitBands':
      tree = even('v', [0, ...rest]);
      break;
  }
  return { tree, order };
}

function rawFrames(node: Node, rect: Rect, out: Rect[]): Rect[] {
  if ('inset' in node) {
    const w = rect.w * node.inset[0];
    const h = rect.h * node.inset[1];
    out[node.seat] = { x: rect.x + (rect.w - w) / 2, y: rect.y + (rect.h - h) / 2, w, h };
  } else if ('seat' in node) {
    out[node.seat] = rect;
  } else {
    let used = 0;
    for (const [share, child] of node.parts) {
      const part =
        node.axis === 'h'
          ? { x: rect.x + used * rect.w, y: rect.y, w: share * rect.w, h: rect.h }
          : { x: rect.x, y: rect.y + used * rect.h, w: rect.w, h: share * rect.h };
      rawFrames(child, part, out);
      used += share;
    }
  }
  return out;
}

/** The gap in full at the screen's edge, and half on each side of a shared line. */
export function withGap(rect: Rect, area: Rect, gap: number): Rect {
  const near = (a: number, b: number) => Math.abs(a - b) < 0.001;
  const left = near(rect.x, area.x) ? gap : gap / 2;
  const top = near(rect.y, area.y) ? gap : gap / 2;
  const right = near(rect.x + rect.w, area.x + area.w) ? gap : gap / 2;
  const bottom = near(rect.y + rect.h, area.y + area.h) ? gap : gap / 2;
  const x = Math.round(rect.x + left);
  const y = Math.round(rect.y + top);
  return {
    x,
    y,
    w: Math.max(Math.round(rect.x + rect.w - right) - x, 1),
    h: Math.max(Math.round(rect.y + rect.h - bottom) - y, 1),
  };
}

export interface Request {
  area: Rect;
  seated: string[];
  shape: ShapeId;
  prefs: Partial<Record<string, Pref>>;
  gap: number;
  mainShare?: number;
}

/** Where each seated window goes, the window in use first. */
export function arrange({ area, seated, shape, prefs, gap, mainShare = 0.69 }: Request): Placement[] {
  const allowed = shapesFor(seated.length, area.h > area.w);
  const chosen = allowed.includes(shape) ? shape : (allowed[0] ?? 'oneFull');
  const others = seated.slice(1);
  const { tree, order } = draw(
    chosen,
    seated.length,
    others.map((id) => prefs[id] ?? 'either'),
    area.w,
    mainShare,
  );
  const frames = rawFrames(tree, area, []);
  const windows = [...seated.slice(0, 1), ...order.map((i) => others[i] ?? '')];
  return windows.flatMap((id, seat) => {
    const raw = frames[seat];
    if (!raw) return [];
    return [{ id, seat, rect: chosen === 'oneCentered' ? raw : withGap(raw, area, gap) }];
  });
}

/** The boxes of a shape in the unit square, for the thumbnails of the shape map. */
export function unit(shape: ShapeId, count: number, portrait: boolean): Rect[] {
  const { tree } = draw(shape, count, [], portrait ? 400 : 1000, 0.69);
  return rawFrames(tree, { x: 0, y: 0, w: 1, h: 1 }, []);
}
