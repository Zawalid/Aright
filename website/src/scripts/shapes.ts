// Section 3 as data: what a box of a drawn shape can hold, and the shape the demo draws. The names are the app's own.
import type { Rect } from './planner';

export type Choice = 'current' | 'browser' | 'terminal' | 'notes' | 'next' | 'empty';

export const choices: { key: Choice; label: string; note: string }[] = [
  { key: 'current', label: 'Your current window', note: 'The one you are working in' },
  { key: 'browser', label: 'Any browser', note: 'Or any window if none' },
  { key: 'terminal', label: 'Any terminal', note: 'Empty if none' },
  { key: 'notes', label: 'Notes', note: 'Or any window if closed' },
  { key: 'next', label: 'Next window', note: 'The one you used last' },
  { key: 'empty', label: 'Always empty', note: 'Left free' },
];

/** What a new box holds, in the order boxes are made. */
export const handedOut: Choice[] = ['browser', 'terminal', 'notes', 'next', 'next'];

export const drawn: { rect: Rect; choice: Choice }[] = [
  { rect: { x: 0, y: 0, w: 0.69, h: 1 }, choice: 'current' },
  { rect: { x: 0.69, y: 0, w: 0.31, h: 0.5 }, choice: 'browser' },
  { rect: { x: 0.69, y: 0.5, w: 0.31, h: 0.5 }, choice: 'terminal' },
];
