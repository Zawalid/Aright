// The first screen: four windows that arrange the way the app arranges them (see planner.ts).
// A press: the window in use takes the big place, pressing again changes the shape, Shift puts back.
import { arrange, shapeNames, shapesFor, type Rect, type ShapeId } from './planner';
import { showShapes } from './hud';
import { rewrite } from './words';

const GAP = 12;
const STAGGER = 34;
// The entrance: the windows open one by one (desk.css), the headline is read, then the keys go down by themselves.
const KEYS_AT = [1750, 1880, 2010];
const PRESS_AT = 2100;

function must<T extends Element>(selector: string): T {
  const found = document.querySelector<T>(selector);
  if (!found) throw new Error(`first-desk: ${selector} is missing`);
  return found;
}

function start(): void {
  const root = document.documentElement;
  const desk = must<HTMLElement>('[data-desk]');
  const hud = must<HTMLElement>('[data-hud]');
  const status = must<HTMLElement>('[data-status]');
  const headline = must<HTMLElement>('[data-headline]');
  const keys = [...document.querySelectorAll<HTMLElement>('[data-window] [data-key]')];
  const windows = [...desk.querySelectorAll<HTMLElement>('[data-window]')];
  const ids = windows.map((el) => el.dataset.window ?? '');
  const byId = new Map(windows.map((el) => [el.dataset.window ?? '', el]));
  const shapes: ShapeId[] = shapesFor(ids.length, false);
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');

  const heap: Record<string, Rect> = {
    hello: { x: 0.14, y: 0.1, w: 0.54, h: 0.76 },
    app: { x: 0.47, y: 0.04, w: 0.48, h: 0.56 },
    get: { x: 0.62, y: 0.5, w: 0.33, h: 0.44 },
    info: { x: 0.025, y: 0.46, w: 0.29, h: 0.5 },
  };
  const heapOrder = ['app', 'info', 'get', 'hello'];

  const places = new Map<string, Rect>(ids.map((id) => [id, { ...(heap[id] ?? { x: 0, y: 0, w: 0.5, h: 0.5 }) }]));
  let before = new Map<string, Rect>(places);
  let shape: number | null = null;
  let focused = 'hello';
  let leader = 'hello';
  let top = heapOrder.length;
  const entrance: number[] = [];

  // The headline tells the truth about the page: "is a mess" while heaped, what it is once tidy.
  const say = (tidy: boolean) => rewrite(headline, (tidy ? headline.dataset.tidy : headline.dataset.heap) ?? '');

  const setPlace = (id: string, delay = 0) => {
    const el = byId.get(id);
    const rect = places.get(id);
    if (!el || !rect) return;
    el.style.setProperty('--delay', `${still.matches ? 0 : delay}ms`);
    el.style.setProperty('--x', String(rect.x));
    el.style.setProperty('--y', String(rect.y));
    el.style.setProperty('--w', String(rect.w));
    el.style.setProperty('--h', String(rect.h));
  };

  const setShape = (next: number | null) => {
    shape = next;
    document.querySelectorAll<HTMLButtonElement>('[data-putback]').forEach((b) => (b.disabled = next === null));
    say(next !== null);
  };

  const lay = (staggered = true) => {
    if (shape === null) return;
    const width = desk.clientWidth;
    const height = desk.clientHeight;
    const seated = [leader, ...ids.filter((id) => id !== leader)];
    const chosen = shapes[shape] ?? 'fourDefault';
    for (const { id, seat, rect } of arrange({ area: { x: 0, y: 0, w: width, h: height }, seated, shape: chosen, prefs: {}, gap: GAP })) {
      places.set(id, { x: rect.x / width, y: rect.y / height, w: rect.w / width, h: rect.h / height });
      setPlace(id, staggered ? seat * STAGGER : 0);
    }
  };

  const showHud = () => showShapes(hud, shapes, shape, ids.length);

  // Ends the entrance, whether it ran its course or the visitor got there first.
  const endEntrance = () => {
    entrance.splice(0).forEach(clearTimeout);
    root.classList.remove('intro');
    keys.forEach((key) => key.classList.remove('down'));
  };

  const focus = (id: string) => {
    focused = id;
    for (const el of windows) el.toggleAttribute('data-focused', el.dataset.window === id);
    const el = byId.get(id);
    if (el && shape === null) el.style.zIndex = String(++top);
  };

  const press = (announce = true) => {
    if (shape === null) {
      before = new Map([...places].map(([id, rect]) => [id, { ...rect }]));
      leader = focused;
      setShape(0);
    } else if (focused !== leader) {
      leader = focused;
      setShape(0);
    } else {
      setShape((shape + 1) % shapes.length);
    }
    lay();
    showHud();
    const name = shapeNames[shapes[shape ?? 0] ?? 'fourDefault'];
    if (announce) status.textContent = `Arranged: ${name}. The big one is ${byId.get(leader)?.dataset.name ?? ''}.`;
  };

  const putBack = () => {
    if (shape === null) return;
    setShape(null);
    hud.classList.remove('shown');
    for (const [id, rect] of before) {
      places.set(id, { ...rect });
      setPlace(id);
    }
    status.textContent = 'Put back where they were.';
  };

  const drag = (el: HTMLElement, id: string, down: PointerEvent) => {
    const from = places.get(id);
    if (!from || down.button !== 0 || !root.classList.contains('live')) return;
    const origin = { ...from };
    const handle = down.currentTarget as HTMLElement;
    handle.setPointerCapture(down.pointerId);
    const move = (event: PointerEvent) => {
      const dx = (event.clientX - down.clientX) / desk.clientWidth;
      const dy = (event.clientY - down.clientY) / desk.clientHeight;
      if (shape !== null && Math.hypot(dx, dy) < 0.004) return;
      if (shape !== null) setShape(null);
      el.classList.add('held');
      places.set(id, {
        ...origin,
        x: Math.min(Math.max(origin.x + dx, 0.08 - origin.w), 0.92),
        y: Math.min(Math.max(origin.y + dy, 0), 0.92),
      });
      el.style.zIndex = String(top);
      setPlace(id);
    };
    const up = () => {
      el.classList.remove('held');
      handle.removeEventListener('pointermove', move);
      handle.removeEventListener('pointerup', up);
      handle.removeEventListener('pointercancel', up);
    };
    handle.addEventListener('pointermove', move);
    handle.addEventListener('pointerup', up);
    handle.addEventListener('pointercancel', up);
  };

  for (const el of windows) {
    const id = el.dataset.window ?? '';
    el.addEventListener('pointerdown', () => focus(id));
    el.addEventListener('focusin', () => {
      // Tabbing to a window chooses it; the controls inside a window do not steal the choice.
      if (el.matches(':focus-visible')) focus(id);
    });
    for (const handle of el.querySelectorAll<HTMLElement>('[data-handle]')) {
      handle.addEventListener('pointerdown', (event) => drag(el, id, event));
    }
  }

  addEventListener('pointerdown', endEntrance, { capture: true });
  for (const button of document.querySelectorAll('[data-press]')) {
    button.addEventListener('click', () => {
      endEntrance();
      press();
    });
  }
  for (const button of document.querySelectorAll('[data-putback]')) button.addEventListener('click', putBack);

  // The app's shortcut works anywhere on the page; a bare A only while a window here has the keyboard.
  addEventListener('keydown', (event) => {
    if (event.code !== 'KeyA' || event.metaKey || event.repeat || !wide.matches) return;
    const chord = event.ctrlKey && event.altKey;
    const bare = !event.ctrlKey && !event.altKey && desk.contains(document.activeElement);
    if (!chord && !bare) return;
    // Only while this desk is the one on screen; further down, the next section answers.
    if (desk.getBoundingClientRect().bottom < innerHeight / 2) return;
    event.preventDefault();
    endEntrance();
    if (event.shiftKey) putBack();
    else press();
  });

  const begin = () => {
    if (!root.classList.contains('messy')) {
      setShape(0);
      lay(false);
      return;
    }
    heapOrder.forEach((id, i) => {
      const el = byId.get(id);
      if (el) el.style.zIndex = String(i + 1);
      setPlace(id);
    });
    root.classList.remove('messy');
    KEYS_AT.forEach((at, i) => entrance.push(window.setTimeout(() => keys[i]?.classList.add('down'), at)));
    entrance.push(window.setTimeout(() => press(false), PRESS_AT));
    entrance.push(window.setTimeout(endEntrance, PRESS_AT + 320));
  };

  wide.addEventListener('change', () => {
    endEntrance();
    root.classList.toggle('live', wide.matches);
    root.classList.remove('messy');
    if (wide.matches) {
      setShape(shape ?? 0);
      lay(false);
    } else {
      say(true);
    }
  });

  new ResizeObserver(() => {
    if (shape !== null && root.classList.contains('live')) lay(false);
  }).observe(desk);

  if (wide.matches) begin();
}

start();
