// Section 2: scrolling walks through the moves of a press; the visitor can also click the windows and the keys.
import { apps, moves, pile, pileOrder, scene, seats, type AppKey, type Scene } from './moves';
import { shapesFor, type Rect } from './planner';
import { rewrite } from './words';
import { showShapes } from './hud';

const GAP = 12;

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`press: ${selector} is missing`);
  return found;
}

function start(): void {
  const section = must<HTMLElement>(document, '[data-moves]');
  const screen = must<HTMLElement>(section, '[data-screen]');
  const headline = must<HTMLElement>(section, '[data-say]');
  const text = must<HTMLElement>(section, '[data-text]');
  const keys = [...section.querySelectorAll<HTMLElement>('[data-key]:not([data-shift])')];
  const shiftKey = must<HTMLElement>(section, '[data-shift]');
  const menu = [...section.querySelectorAll<HTMLButtonElement>('[data-move]')];
  const outlines = must<HTMLElement>(section, '[data-outlines]');
  const cursor = must<HTMLElement>(section, '[data-cursor]');
  const status = must<HTMLElement>(document, '[data-status]');
  const hud = must<HTMLElement>(section, '[data-map]');
  const windows = new Map(
    [...screen.querySelectorAll<HTMLElement>('[data-app]')].map((el) => [el.dataset.app as AppKey, el]),
  );
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const shapes = shapesFor(apps.length, false);

  let move = -1;
  let inUse: AppKey = 'xcode';
  let leader: AppKey = 'xcode';
  let shape = 0;
  const timers: number[] = [];
  const later = (ms: number, run: () => void) => timers.push(window.setTimeout(run, still.matches ? 0 : ms));

  const put = (key: AppKey, rect: Rect, delay = 0) => {
    const el = windows.get(key);
    if (!el) return;
    el.style.setProperty('--delay', `${still.matches ? 0 : delay}ms`);
    el.style.setProperty('--x', String(rect.x));
    el.style.setProperty('--y', String(rect.y));
    el.style.setProperty('--w', String(rect.w));
    el.style.setProperty('--h', String(rect.h));
  };

  const use = (key: AppKey) => {
    inUse = key;
    for (const [id, el] of windows) el.toggleAttribute('data-focused', id === key);
  };

  const hold = (down: boolean) => keys.forEach((k) => k.classList.toggle('down', down));
  const tap = () => {
    hold(true);
    later(260, () => hold(false));
  };

  const draw = (now: Scene) => {
    // In the pile the window in use is on top; arranged windows never overlap.
    pileOrder.forEach((key, i) => {
      const el = windows.get(key);
      if (el) el.style.zIndex = String(key === now.inUse ? pileOrder.length + 1 : i + 1);
    });
    apps.forEach((app, i) => put(app.key, now.places[app.key], i * 34));
    use(now.inUse);
    outlines.replaceChildren(
      ...now.outlines.map(({ key, rect }, i) => {
        const box = document.createElement('div');
        const number = document.createElement('b');
        const icon = windows.get(key)?.querySelector('img')?.cloneNode() as HTMLImageElement | undefined;
        box.className = 'outline';
        box.style.cssText = `left:${rect.x * 100}%;top:${rect.y * 100}%;width:${rect.w * 100}%;height:${rect.h * 100}%`;
        number.textContent = String(i + 1);
        box.append(number);
        if (icon) box.append(icon);
        return box;
      }),
    );
  };

  const go = (next: number) => {
    if (next === move) return;
    const from = move;
    move = next;
    timers.splice(0).forEach(clearTimeout);
    cursor.classList.remove('shown', 'click');
    const words = moves[next];
    if (!words) return;
    rewrite(headline, words.headline);
    text.textContent = words.text;
    menu.forEach((button, i) => button.setAttribute('aria-current', String(i === next)));
    shiftKey.classList.toggle('on', next === 4);
    hold(false);

    const now = scene(next, screen.clientWidth, screen.clientHeight, GAP);
    leader = next === 3 ? 'safari' : 'xcode';
    shape = next === 1 ? 1 : next === 2 ? 1 : 0;

    if (next === 3 && from !== -1 && !still.matches) {
      // The pointer goes to Safari, clicks it, and only then do the keys go down.
      const before = scene(1, screen.clientWidth, screen.clientHeight, GAP);
      draw(before);
      const target = before.places.safari;
      cursor.style.setProperty('--x', String(0.5));
      cursor.style.setProperty('--y', String(0.95));
      cursor.classList.add('shown');
      later(60, () => {
        cursor.style.setProperty('--x', String(target.x + target.w * 0.62));
        cursor.style.setProperty('--y', String(target.y + target.h * 0.62));
      });
      later(720, () => {
        cursor.classList.add('click');
        use('safari');
      });
      later(1080, () => {
        tap();
        draw(now);
        cursor.classList.remove('shown');
      });
      return;
    }
    draw(now);
    if (next === 1) showShapes(hud, shapes, shape, apps.length);
    else hud.classList.remove('shown');
    if (now.held) hold(true);
    else if (from !== -1) tap();
  };

  // A press made by the visitor, from wherever the scroll has put the screen.
  const press = (back: boolean) => {
    timers.splice(0).forEach(clearTimeout);
    cursor.classList.remove('shown');
    outlines.replaceChildren();
    hold(false);
    tap();
    shiftKey.classList.toggle('on', back);
    if (back) {
      apps.forEach((app) => put(app.key, pile[app.key]));
      shape = -1;
      status.textContent = 'Put back where they were.';
      return;
    }
    if (inUse !== leader || shape < 0) {
      leader = inUse;
      shape = 0;
    } else {
      shape = (shape + 1) % shapes.length;
    }
    for (const s of seats(leader, shapes[shape] ?? 'fourDefault', screen.clientWidth, screen.clientHeight, GAP)) {
      put(s.key, s.rect, s.seat * 34);
    }
    showShapes(hud, shapes, shape, apps.length);
    status.textContent = `Arranged. The big one is ${apps.find((a) => a.key === leader)?.name ?? ''}.`;
  };

  for (const [key, el] of windows) el.addEventListener('click', () => use(key));
  must<HTMLButtonElement>(section, '[data-keys]').addEventListener('click', (event) => press(event.shiftKey));

  // How far into the section the visitor has scrolled, as a move.
  const span = () => section.offsetHeight - screen.parentElement!.offsetHeight;
  const read = () => {
    if (!wide.matches) return;
    const into = -section.getBoundingClientRect().top;
    const at = Math.min(Math.max(Math.floor((into / span()) * (moves.length - 1) + 0.5), 0), moves.length - 1);
    go(at);
  };
  menu.forEach((button, i) =>
    button.addEventListener('click', () => {
      const top = section.getBoundingClientRect().top + scrollY;
      scrollTo({ top: top + (span() * i) / (moves.length - 1), behavior: still.matches ? 'auto' : 'smooth' });
    }),
  );

  let queued = false;
  addEventListener(
    'scroll',
    () => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(() => {
        queued = false;
        read();
      });
    },
    { passive: true },
  );
  addEventListener('keydown', (event) => {
    if (event.code !== 'KeyA' || event.metaKey || event.repeat || !wide.matches) return;
    if (!(event.ctrlKey && event.altKey)) return;
    const box = section.getBoundingClientRect();
    if (box.top > innerHeight / 2 || box.bottom < innerHeight / 2) return;
    event.preventDefault();
    press(event.shiftKey);
  });
  new ResizeObserver(() => {
    if (!wide.matches || move < 0) return;
    const at = move;
    move = -1;
    go(at);
  }).observe(screen);

  read();
}

start();
