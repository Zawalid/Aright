// The site's demo must arrange the way the app does. These cases are read off Planner.swift, ShapeCatalog.swift,
// Cycle.swift, LayoutNode.swift and ShapeEditor.swift.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { arrange, column, cycleSteps, shapesFor, unit } from '../src/scripts/planner.ts';
import { cut, treeIsWhole } from '../src/scripts/cut.ts';
import { desk, pressLines, shapes } from '../src/scripts/log.ts';

const area = { x: 0, y: 0, w: 1000, h: 600 };

test('four windows are offered in the app order', () => {
  assert.deepEqual(shapesFor(4, false), ['fourDefault', 'fourHalf', 'fourTop', 'fourGrid']);
  assert.deepEqual(shapesFor(3, false), ['threeDefault', 'threeColumns', 'threeMirrored', 'threeTop']);
  assert.deepEqual(shapesFor(4, true), ['portraitTop', 'portraitBottom', 'portraitBands']);
});

test('six open windows make two groups that keep the window in use', () => {
  const steps = cycleSteps(['a', 'b', 'c', 'd', 'e', 'f'], 4, false);
  assert.equal(steps.length, 8);
  assert.deepEqual(steps[0].group, ['a', 'b', 'c', 'd']);
  assert.deepEqual(steps[4].group, ['a', 'e', 'f']);
  assert.equal(steps[4].shape, 'threeDefault');
});

test('one small window goes on top of the column with 24 percent', () => {
  assert.deepEqual(column(['either', 'either', 'small']).map((r) => r.index), [2, 0, 1]);
  assert.equal(column(['either', 'either', 'small'])[0].share, 0.24);
  assert.equal(column(['either', 'tall', 'either'])[0].share, 0.44);
});

test('the window in use takes 69 percent and the gap is kept around every box', () => {
  const placed = arrange({ area, seated: ['a', 'b', 'c', 'd'], shape: 'fourDefault', prefs: {}, gap: 8 });
  assert.deepEqual(placed[0].rect, { x: 8, y: 8, w: 678, h: 584 });
  assert.equal(placed[0].id, 'a');
  assert.equal(placed[1].rect.x, 694);
});

test('a shape thumbnail fills the unit square', () => {
  const boxes = unit('fourGrid', 4, false);
  assert.equal(boxes.length, 4);
  assert.equal(boxes.reduce((sum, b) => sum + b.w * b.h, 0), 1);
});

const whole = [{ x: 0, y: 0, w: 1, h: 1 }];

test('a mostly upright line cuts side by side and snaps to a snap line', () => {
  const result = cut(whole, { x: 0.505, y: 0.05 }, { x: 0.49, y: 0.9 }, { w: 1200, h: 750 });
  assert.equal(result.seats.length, 2);
  assert.equal(result.seats[0].w, 0.5);
});

test('a line covering less than half a box cuts nothing', () => {
  const result = cut(whole, { x: 0.5, y: 0.1 }, { x: 0.5, y: 0.4 }, { w: 1200, h: 750 });
  assert.equal(result.seats.length, 1);
  assert.equal(result.refusal, 'nothingCrossed');
});

test('a line across two boxes cuts both, and there are never more than six', () => {
  let seats = cut(whole, { x: 0.5, y: 0 }, { x: 0.5, y: 1 }, { w: 1200, h: 750 }).seats;
  seats = cut(seats, { x: 0, y: 0.5 }, { x: 1, y: 0.5 }, { w: 1200, h: 750 }).seats;
  assert.equal(seats.length, 4);
  assert.ok(treeIsWhole(seats));
  const over = cut(seats, { x: 0, y: 0.25 }, { x: 1, y: 0.25 }, { w: 1200, h: 750 });
  assert.equal(over.seats.length, 6);
  const tooMany = cut(over.seats, { x: 0, y: 0.75 }, { x: 1, y: 0.75 }, { w: 1200, h: 750 });
  assert.equal(tooMany.refusal, 'tooMany');
});

test('the demo log names apps and frames, never a window title', () => {
  for (let step = 0; step < shapes.length; step++) {
    const text = pressLines('09:00:00.000', step, step === 0).map((l) => l.before + (l.app ?? '') + (l.after ?? '')).join('\n');
    for (const w of desk) {
      assert.ok(text.includes(w.bundle), w.bundle);
      assert.ok(!text.includes(w.title), w.title);
    }
  }
});
