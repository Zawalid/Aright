// Section 4 as data: three layouts, the things that can start one, and the untidy desk they start from.
import type { Rect } from './planner';

export type Id = 'finder' | 'messages' | 'music' | 'notes' | 'safari' | 'claude' | 'chrome' | 'terminal' | 'facetime';
export type LayoutKey = 'shipping' | 'writing' | 'calls';
export type TriggerKey = 'screen' | 'time' | 'app' | 'wake' | 'keys';

/** In the Dock's order. */
export const dock: { id: Id; name: string }[] = [
  { id: 'finder', name: 'Finder' },
  { id: 'safari', name: 'Safari' },
  { id: 'chrome', name: 'Chrome' },
  { id: 'claude', name: 'Claude' },
  { id: 'terminal', name: 'Terminal' },
  { id: 'notes', name: 'Notes' },
  { id: 'messages', name: 'Messages' },
  { id: 'facetime', name: 'FaceTime' },
  { id: 'music', name: 'Music' },
];

export const layouts: Record<LayoutKey, { name: string; keys: string | null; code: string | null; places: { id: Id; title: string; rect: Rect }[] }> = {
  shipping: {
    name: 'Shipping',
    keys: '⌃⌥S',
    code: 'KeyS',
    places: [
      { id: 'claude', title: 'Release notes', rect: { x: 0, y: 0, w: 0.62, h: 1 } },
      { id: 'chrome', title: 'github.com/pulls', rect: { x: 0.62, y: 0, w: 0.38, h: 0.55 } },
      { id: 'terminal', title: 'npm run dev', rect: { x: 0.62, y: 0.55, w: 0.38, h: 0.45 } },
    ],
  },
  writing: {
    name: 'Writing',
    keys: '⌃⌥W',
    code: 'KeyW',
    places: [
      { id: 'safari', title: 'aright.zawalid.com', rect: { x: 0, y: 0, w: 0.25, h: 1 } },
      { id: 'notes', title: 'Draft', rect: { x: 0.25, y: 0, w: 0.52, h: 1 } },
      { id: 'music', title: 'Focus', rect: { x: 0.77, y: 0, w: 0.23, h: 1 } },
    ],
  },
  calls: {
    name: 'Calls',
    keys: null,
    code: null,
    places: [
      { id: 'facetime', title: 'FaceTime', rect: { x: 0, y: 0, w: 0.62, h: 1 } },
      { id: 'notes', title: 'Call notes', rect: { x: 0.62, y: 0, w: 0.38, h: 1 } },
    ],
  },
};

/** What starts it. `end` is the button that undoes it: only a screen or an opened app has a moment when it is over. */
export const triggers: Record<TriggerKey, { says: string; end: string }> = {
  screen: { says: 'my screen is plugged in', end: 'Unplug the screen' },
  time: { says: 'it is nine on Monday', end: 'Put back' },
  app: { says: 'FaceTime opens', end: 'Quit FaceTime' },
  wake: { says: 'my Mac wakes', end: 'Put back' },
  keys: { says: 'I press its keys', end: 'Put back' },
};

/** The desk before: back to front. */
export const mess: { id: Id; title: string; rect: Rect }[] = [
  { id: 'finder', title: 'Downloads', rect: { x: 0.06, y: 0.05, w: 0.4, h: 0.66 } },
  { id: 'music', title: 'Library', rect: { x: 0.55, y: 0.34, w: 0.37, h: 0.62 } },
  { id: 'notes', title: 'This week', rect: { x: 0.5, y: 0.03, w: 0.34, h: 0.6 } },
  { id: 'messages', title: 'Weekend plans', rect: { x: 0.24, y: 0.3, w: 0.38, h: 0.64 } },
];
