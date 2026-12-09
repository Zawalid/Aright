// Section 7: do each step in its own window and the next one opens. Any step can also be picked from the list.
import { arrange } from './planner';

const section = document.querySelector<HTMLElement>('[data-setup]');
if (section) run(section);

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`Missing ${selector}`);
  return found;
}

function run(section: HTMLElement) {
  const steps = [...section.querySelectorAll<HTMLElement>('[data-step]')];
  const picks = [...section.querySelectorAll<HTMLButtonElement>('[data-go]')];
  const app = must<HTMLButtonElement>(section, '[data-drag]');
  const folder = must<HTMLElement>(section, '[data-folder]');
  const trash = must<HTMLButtonElement>(section, '[data-trash]');
  const oops = must<HTMLElement>(section, '[data-oops]');
  const allow = must<HTMLButtonElement>(section, '[data-allow]');
  const finish = must<HTMLButtonElement>(section, '[data-finish]');
  const over = must<HTMLButtonElement>(section, '[data-over]');
  const minis = [...section.querySelectorAll<HTMLElement>('[data-mini]')];
  const status = must<HTMLElement>(document, '[data-status]');
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  let at = 0;
  let waiting = 0;

  // The three windows of the last step: a heap, until the press.
  const heap = [
    { x: 0.03, y: 0.36, w: 0.46, h: 0.6 },
    { x: 0.29, y: 0.05, w: 0.43, h: 0.58 },
    { x: 0.55, y: 0.3, w: 0.42, h: 0.56 },
  ];
  const tidy = new Map(
    arrange({ area: { x: 0, y: 0, w: 1000, h: 620 }, seated: minis.map((m) => m.dataset.mini ?? ''), shape: 'threeDefault', prefs: {}, gap: 12 }).map(
      (p) => [p.id, { x: p.rect.x / 1000, y: p.rect.y / 620, w: p.rect.w / 1000, h: p.rect.h / 620 }],
    ),
  );
  function lay(arranged: boolean) {
    minis.forEach((mini, i) => {
      const r = arranged ? tidy.get(mini.dataset.mini ?? '') : heap[i];
      if (!r) return;
      Object.assign(mini.style, { left: `${r.x * 100}%`, top: `${r.y * 100}%`, width: `${r.w * 100}%`, height: `${r.h * 100}%`, zIndex: String(minis.length - i) });
    });
    over.hidden = !arranged;
  }

  // A step starts as it was before anyone touched it.
  function reset(key: string) {
    if (key === 'drag') {
      app.classList.remove('gone');
      app.style.translate = '';
      folder.classList.remove('took');
    }
    if (key === 'done') oops.hidden = true;
    if (key === 'allow') allow.setAttribute('aria-checked', 'false');
    if (key === 'press') lay(false);
  }

  function go(next: number, focus = false) {
    window.clearTimeout(waiting);
    at = Math.min(Math.max(next, 0), steps.length - 1);
    steps.forEach((step, i) => {
      step.classList.toggle('on', i === at);
      step.classList.toggle('past', i < at);
      if (i === at) picks[i]?.setAttribute('aria-current', 'step');
      else picks[i]?.removeAttribute('aria-current');
    });
    reset(steps[at]?.dataset.step ?? '');
    if (focus) steps[at]?.querySelector<HTMLElement>('.iv-stage button:not([hidden])')?.focus({ preventScroll: true });
  }

  // Where only one step shows at a time, doing it opens the next. In the list, its number is marked instead.
  function done(from: Element, said: string, after = 450) {
    status.textContent = said;
    if (!wide.matches) {
      from.closest('li')?.classList.add('past');
      return;
    }
    const keyboard = section.contains(document.activeElement);
    window.clearTimeout(waiting);
    waiting = window.setTimeout(() => go(at + 1, keyboard), after);
  }

  picks.forEach((pick, i) => pick.addEventListener('click', () => go(i)));
  section.querySelectorAll<HTMLButtonElement>('[data-next]').forEach((button) =>
    button.addEventListener('click', () => done(button, button.textContent?.trim() === 'Done' ? 'Done. The app stays.' : 'Open Anyway chosen.', 250)),
  );
  trash.addEventListener('click', () => (oops.hidden = false));
  allow.addEventListener('click', () => {
    const on = allow.getAttribute('aria-checked') !== 'true';
    allow.setAttribute('aria-checked', String(on));
    if (on) done(allow, 'Accessibility allowed.', 700);
  });
  finish.addEventListener('click', () => {
    lay(true);
    if (!wide.matches) finish.closest('li')?.classList.add('past');
    status.textContent = 'Arranged. Setup is over.';
  });
  over.addEventListener('click', () => {
    status.textContent = 'Back to the first step.';
    if (wide.matches) go(0, true);
    else
      steps.forEach((step) => {
        step.classList.remove('past');
        reset(step.dataset.step ?? '');
      });
  });

  // Drag the app onto the folder, or just click it.
  let from: { x: number; y: number; moved: boolean } | null = null;
  // Set when a press turned into a drag, so the click that follows it does nothing.
  let dragged = false;
  const overFolder = (x: number, y: number) => {
    const box = folder.getBoundingClientRect();
    return x > box.left - 20 && x < box.right + 20 && y > box.top - 20 && y < box.bottom + 20;
  };
  const install = () => {
    const a = app.getBoundingClientRect();
    const b = folder.getBoundingClientRect();
    const [x = 0, y = 0] = app.style.translate.split(' ').map((v) => parseFloat(v) || 0);
    app.style.translate = `${x + b.left - a.left}px ${y + b.top - a.top}px`;
    app.classList.add('gone');
    folder.classList.add('took');
    done(app, 'Aright is in Applications.', 800);
  };
  app.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || app.classList.contains('gone')) return;
    dragged = false;
    from = { x: event.clientX, y: event.clientY, moved: false };
    app.setPointerCapture(event.pointerId);
  });
  app.addEventListener('pointermove', (event) => {
    if (!from) return;
    const dx = event.clientX - from.x;
    const dy = event.clientY - from.y;
    if (!from.moved && Math.hypot(dx, dy) < 5) return;
    from.moved = true;
    app.classList.add('held');
    app.style.translate = `${dx}px ${dy}px`;
    folder.classList.toggle('near', overFolder(event.clientX, event.clientY));
  });
  const drop = (event: PointerEvent) => {
    if (!from) return;
    const { moved } = from;
    from = null;
    dragged = moved;
    app.classList.remove('held');
    folder.classList.remove('near');
    if (!moved) return;
    if (event.type === 'pointerup' && overFolder(event.clientX, event.clientY)) install();
    else app.style.translate = '';
  };
  app.addEventListener('pointerup', drop);
  app.addEventListener('pointercancel', drop);
  // A click that was not the end of a drag, from the mouse or the keyboard.
  app.addEventListener('click', () => {
    if (!dragged && !app.classList.contains('gone')) install();
    dragged = false;
  });

  addEventListener('keydown', (event) => {
    if (!event.ctrlKey || !event.altKey || event.metaKey || event.repeat || !wide.matches) return;
    if (event.code !== 'KeyA' || event.shiftKey || steps[at]?.dataset.step !== 'press') return;
    const box = section.getBoundingClientRect();
    if (box.top > innerHeight / 2 || box.bottom < innerHeight / 2) return;
    event.preventDefault();
    finish.click();
  });

  section.classList.add('ready');
  lay(false);
}
