// Section 3: drag a line to cut the screen, say what each box holds, save, arrange. The cutting rules are the app's.
import { cut, type Point, type Refusal } from './cut';
import type { Rect } from './planner';
import { choices, drawn, handedOut, type Choice } from './shapes';

type Mode = 'drawing' | 'saved' | 'arranged';
interface Seat {
  rect: Rect;
  choice: Choice;
}

// On a touch screen an upright drag scrolls the page, so the buttons come first there.
const HINT = matchMedia('(pointer: coarse)').matches
  ? 'Cut with the buttons. Tap a box to choose what goes there.'
  : 'Drag a line to cut. Click a box to choose what goes there.';
// The app's own words for a line it will not cut.
const refusals: Record<Refusal, string> = {
  nothingCrossed: 'Draw across at least half of a box to cut it.',
  tooSmall: 'That would make a box smaller than a tenth of the screen.',
  tooMany: 'A shape has at most six boxes.',
};

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`draw: ${selector} is missing`);
  return found;
}

function start(): void {
  const section = must<HTMLElement>(document, '[data-draw]');
  const board = must<HTMLElement>(section, '[data-board]');
  const surface = must<HTMLElement>(section, '[data-surface]');
  const stroke = must<HTMLElement>(section, '[data-stroke]');
  const pen = must<SVGElement>(section, '[data-pen]');
  const hint = must<HTMLElement>(section, '[data-hint]');
  const picks = must<HTMLElement>(section, '[data-picks]');
  const undo = must<HTMLButtonElement>(section, '[data-act="undo"]');
  const status = must<HTMLElement>(document, '[data-status]');
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  const still = matchMedia('(prefers-reduced-motion: reduce)');

  let seats: Seat[] = drawn.map((s) => ({ rect: { ...s.rect }, choice: s.choice }));
  let boxes = [...surface.querySelectorAll<HTMLButtonElement>('[data-seat]')];
  const history: Seat[][] = [];
  let selected: number | null = null;
  let mode: Mode = 'drawing';
  let touched = false;
  const timers: number[] = [];

  const place = (el: HTMLElement, r: Rect) => {
    el.style.left = `${r.x * 100}%`;
    el.style.top = `${r.y * 100}%`;
    el.style.width = `${r.w * 100}%`;
    el.style.height = `${r.h * 100}%`;
  };

  const fill = (el: HTMLButtonElement, choice: Choice, number: number) => {
    if (el.dataset.choice !== choice || !el.querySelector('.says')) {
      el.dataset.choice = choice;
      const template = must<HTMLTemplateElement>(section, `[data-template="${choice}"]`);
      const count = document.createElement('span');
      count.className = 'number';
      el.replaceChildren(count, template.content.cloneNode(true));
    }
    must<HTMLElement>(el, '.number').textContent = String(number);
  };

  const say = (text: string) => {
    hint.textContent = text;
    status.textContent = text;
  };

  const makeBox = (): HTMLButtonElement => {
    const el = document.createElement('button');
    el.type = 'button';
    el.className = 'seat';
    el.setAttribute('data-seat', '');
    return el;
  };

  const render = () => {
    boxes.splice(seats.length).forEach((el) => el.remove());
    seats.forEach((seat, i) => {
      let el = boxes[i];
      if (!el) {
        el = makeBox();
        boxes[i] = el;
        surface.insertBefore(el, stroke);
      }
      fill(el, seat.choice, i + 1);
      place(el, seat.rect);
      el.setAttribute('aria-pressed', String(selected === i));
    });
    board.dataset.mode = mode;
    for (const row of section.querySelectorAll<HTMLElement>('[data-when]')) row.hidden = row.dataset.when !== mode;
    picks.hidden = mode !== 'drawing' || selected === null || seats[selected]?.choice === 'current';
    for (const button of picks.querySelectorAll<HTMLButtonElement>('[data-pick]')) {
      button.setAttribute('aria-pressed', String(selected !== null && seats[selected]?.choice === button.dataset.pick));
    }
    undo.disabled = history.length === 0;
  };

  const remember = () => history.push(seats.map((s) => ({ rect: { ...s.rect }, choice: s.choice })));

  // Cuts along a line given in unit coordinates. New boxes grow out of the one they were cut from.
  const slice = (from: Point, to: Point): boolean => {
    const result = cut(seats.map((s) => s.rect), from, to, { w: surface.clientWidth, h: surface.clientHeight });
    if (result.refusal) {
      say(refusals[result.refusal]);
      return false;
    }
    remember();
    const used = seats.map((s) => s.choice);
    const next: Seat[] = [];
    const elements: HTMLButtonElement[] = [];
    const seen = new Set<number>();
    const born: { el: HTMLButtonElement; from: Rect }[] = [];
    for (const rect of result.seats) {
      const parent = seats.findIndex(
        (s) =>
          rect.x >= s.rect.x - 0.001 && rect.y >= s.rect.y - 0.001 &&
          rect.x + rect.w <= s.rect.x + s.rect.w + 0.001 && rect.y + rect.h <= s.rect.y + s.rect.h + 0.001,
      );
      const old = seats[parent];
      const element = boxes[parent];
      if (!old || !element) continue;
      if (!seen.has(parent)) {
        seen.add(parent);
        next.push({ rect, choice: old.choice });
        elements.push(element);
        continue;
      }
      const choice = handedOut.find((c) => c === 'next' || !used.includes(c)) ?? 'next';
      used.push(choice);
      next.push({ rect, choice });
      const el = makeBox();
      elements.push(el);
      born.push({ el, from: old.rect });
    }
    // Each new box goes right after the one before it, so reading and tab order follow the numbers.
    for (const { el, from: origin } of born) {
      place(el, origin);
      elements[elements.indexOf(el) - 1]?.after(el);
    }
    seats = next;
    boxes = elements;
    selected = null;
    void surface.offsetWidth;
    render();
    say(`${seats.length} boxes. Click one to choose what goes there.`);
    return true;
  };

  const reset = (list: Seat[]) => {
    seats = list.map((s) => ({ rect: { ...s.rect }, choice: s.choice }));
    selected = null;
    mode = 'drawing';
    render();
  };

  const whole: Seat[] = [{ rect: { x: 0, y: 0, w: 1, h: 1 }, choice: 'current' }];

  // Hands the screen to the visitor: the demonstration stops where it is going.
  const take = () => {
    if (touched) return;
    touched = true;
    if (!timers.length) return;
    timers.splice(0).forEach(clearTimeout);
    pen.classList.remove('shown');
    stroke.classList.remove('shown');
  };

  const showStroke = (from: Point, to: Point, level: boolean, position: number) => {
    const low = level ? Math.min(from.x, to.x) : Math.min(from.y, to.y);
    const high = level ? Math.max(from.x, to.x) : Math.max(from.y, to.y);
    place(stroke, level ? { x: low, y: position, w: high - low, h: 0 } : { x: position, y: low, w: 0, h: high - low });
    stroke.classList.toggle('level', level);
    stroke.classList.add('shown');
  };

  // The demonstration: two lines drawn by a pointer, which is how the three boxes come to be.
  const demonstrate = () => {
    const later = (ms: number, run: () => void) => timers.push(window.setTimeout(run, ms));
    const point = (p: Point) => {
      pen.style.left = `${p.x * 100}%`;
      pen.style.top = `${p.y * 100}%`;
    };
    const line = (at: number, from: Point, to: Point) => {
      const level = from.y === to.y;
      later(at, () => {
        pen.classList.add('shown');
        point(from);
      });
      later(at + 420, () => {
        point(to);
        showStroke(from, from, level, level ? from.y : from.x);
        void stroke.offsetWidth;
        showStroke(from, to, level, level ? from.y : from.x);
      });
      later(at + 960, () => {
        stroke.classList.remove('shown');
        slice(from, to);
      });
    };
    line(200, { x: 0.69, y: 0.03 }, { x: 0.69, y: 0.97 });
    line(1500, { x: 0.71, y: 0.5 }, { x: 0.99, y: 0.5 });
    later(2800, () => {
      pen.classList.remove('shown');
      history.length = 0;
      timers.length = 0;
      say('Your turn: drag a line across a box.');
      render();
    });
  };

  // Drawing by hand. A press that barely moves is a click on a box.
  let origin: { x: number; y: number; id: number } | null = null;
  let dragging = false;
  const unit = (event: PointerEvent): Point => {
    const box = surface.getBoundingClientRect();
    return {
      x: Math.min(Math.max((event.clientX - box.left) / box.width, 0), 1),
      y: Math.min(Math.max((event.clientY - box.top) / box.height, 0), 1),
    };
  };
  let from: Point = { x: 0, y: 0 };
  surface.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || mode !== 'drawing') return;
    take();
    origin = { x: event.clientX, y: event.clientY, id: event.pointerId };
    from = unit(event);
    dragging = false;
  });
  surface.addEventListener('pointermove', (event) => {
    if (!origin || event.pointerId !== origin.id) return;
    if (!dragging) {
      if (Math.hypot(event.clientX - origin.x, event.clientY - origin.y) < 10) return;
      dragging = true;
      surface.setPointerCapture(origin.id);
    }
    const to = unit(event);
    const result = cut(seats.map((s) => s.rect), from, to, { w: surface.clientWidth, h: surface.clientHeight });
    showStroke(from, to, result.level, result.position);
    stroke.classList.toggle('refused', Boolean(result.refusal));
  });
  const release = (event: PointerEvent) => {
    if (!origin || event.pointerId !== origin.id) return;
    origin = null;
    stroke.classList.remove('shown', 'refused');
    if (dragging && event.type === 'pointerup') slice(from, unit(event));
  };
  surface.addEventListener('pointerup', release);
  surface.addEventListener('pointercancel', release);

  surface.addEventListener('click', (event) => {
    take();
    if (dragging) {
      dragging = false;
      return;
    }
    if (mode !== 'drawing' || !(event.target instanceof Element)) return;
    const el = event.target.closest<HTMLButtonElement>('[data-seat]');
    if (!el) return;
    const index = boxes.indexOf(el);
    selected = selected === index ? null : index;
    say(
      selected === null ? HINT
        : seats[selected]?.choice === 'current' ? 'The window you are in. Every shape has one such box.'
          : `Box ${selected + 1} holds:`,
    );
    render();
  });

  // The same cuts without drawing: through the middle of the chosen box, or the largest one.
  const halve = (level: boolean) => {
    const target = selected !== null ? seats[selected] : [...seats].sort((a, b) => b.rect.w * b.rect.h - a.rect.w * a.rect.h)[0];
    if (!target) return;
    const { x, y, w, h } = target.rect;
    if (level) slice({ x: x + 0.01, y: y + h / 2 }, { x: x + w - 0.01, y: y + h / 2 });
    else slice({ x: x + w / 2, y: y + 0.01 }, { x: x + w / 2, y: y + h - 0.01 });
  };

  const act = (name: string) => {
    if (name === 'upright') return halve(false);
    if (name === 'level') return halve(true);
    if (name === 'undo') {
      const last = history.pop();
      if (last) reset(last);
      return say(HINT);
    }
    if (name === 'over') {
      remember();
      reset(whole);
      return say(HINT);
    }
    if (name === 'edit') mode = 'drawing';
    if (name === 'save') mode = 'saved';
    if (name === 'arrange') mode = 'arranged';
    selected = null;
    render();
    say(mode === 'saved' ? 'Saved My desk.' : mode === 'arranged' ? 'It now comes up as you press again.' : HINT);
  };

  board.addEventListener('click', (event) => {
    if (!(event.target instanceof Element)) return;
    const button = event.target.closest<HTMLButtonElement>('[data-act], [data-pick]');
    if (!button) return;
    take();
    if (button.dataset.act) return act(button.dataset.act);
    const choice = choices.find((c) => c.key === button.dataset.pick)?.key;
    const seat = selected === null ? undefined : seats[selected];
    if (!choice || !seat) return;
    remember();
    seat.choice = choice;
    render();
  });

  addEventListener('keydown', (event) => {
    if (!event.ctrlKey || !event.altKey || event.metaKey || event.repeat || !wide.matches) return;
    // Control-Option-D starts a new drawing, Control-Option-A arranges with the one on screen, as in the app.
    const name = event.code === 'KeyD' ? 'over' : event.code === 'KeyA' ? 'arrange' : null;
    if (!name) return;
    const box = section.getBoundingClientRect();
    if (box.top > innerHeight / 2 || box.bottom < innerHeight / 2) return;
    event.preventDefault();
    take();
    act(name);
  });

  board.classList.add('ready');
  say(HINT);
  status.textContent = '';
  // Where the demonstration can run, the screen waits whole until the visitor gets there.
  const plays = wide.matches && !still.matches;
  if (plays && section.getBoundingClientRect().top > innerHeight) {
    reset(whole);
    const watch = new IntersectionObserver(
      ([entry]) => {
        if (!entry?.isIntersecting) return;
        watch.disconnect();
        if (!touched) demonstrate();
      },
      { threshold: 0.6 },
    );
    watch.observe(board);
  } else {
    render();
  }
}

start();
