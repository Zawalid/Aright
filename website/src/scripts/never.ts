// Section 6: arrange the three windows and watch what the log keeps of them; switch the permission off and nothing
// moves; ask for an update and see the one thing that is sent.
import { area, desk, places, pressLines, shapes, type Line } from './log';

const section = document.querySelector<HTMLElement>('[data-never]');
if (section) run(section);

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`Missing ${selector}`);
  return found;
}

function run(section: HTMLElement) {
  const log = must<HTMLElement>(section, '[data-log]');
  const arrangeButton = must<HTMLButtonElement>(section, '[data-arrange]');
  const undo = must<HTMLButtonElement>(section, '[data-undo]');
  const trust = must<HTMLButtonElement>(section, '[data-trust]');
  const trustSays = must<HTMLElement>(section, '[data-trust-says]');
  const daily = must<HTMLButtonElement>(section, '[data-daily]');
  const check = must<HTMLButtonElement>(section, '[data-check]');
  const sent = must<HTMLElement>(section, '[data-sent]');
  const status = must<HTMLElement>(document, '[data-status]');
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  const usual = trustSays.textContent ?? '';
  const windows = new Map(desk.map((w) => [w.key as string, must<HTMLElement>(section, `[data-nv="${w.key}"]`)]));
  // -1 while the windows are heaped.
  let step = 0;
  let touched = false;

  const two = (n: number) => String(n).padStart(2, '0');
  const clock = () => {
    const now = new Date();
    return `${two(now.getHours())}:${two(now.getMinutes())}:${two(now.getSeconds())}.${String(now.getMilliseconds()).padStart(3, '0')}`;
  };

  function put(key: string, x: number, y: number, w: number, h: number, z: number) {
    const el = windows.get(key);
    if (!el) return;
    Object.assign(el.style, { left: `${x * 100}%`, top: `${y * 100}%`, width: `${w * 100}%`, height: `${h * 100}%`, zIndex: String(z) });
  }

  function heap() {
    step = -1;
    desk.forEach((w, i) => put(w.key, w.heap.x, w.heap.y, w.heap.w, w.heap.h, desk.length - i));
    undo.disabled = true;
  }

  // The newest press replaces the one shown; putting back adds its line under it.
  function write(lines: Line[], under = false) {
    if (!under) log.replaceChildren();
    log.querySelector('.none')?.remove();
    lines.forEach((line, i) => {
      const row = document.createElement('span');
      row.className = i ? 'ln sub new' : 'ln new';
      row.style.animationDelay = `${i * 45}ms`;
      row.append(line.before);
      if (line.app) {
        const app = document.createElement('mark');
        app.textContent = line.app;
        row.append(app, line.after ?? '');
      }
      log.append(row);
    });
    log.scrollTop = under ? log.scrollHeight : 0;
    while (log.childElementCount > 6) log.lastElementChild?.previousElementSibling?.remove();
  }

  function press() {
    if (trust.getAttribute('aria-checked') !== 'true') {
      status.textContent = 'Nothing moved. Without Accessibility, Aright cannot move a window.';
      trustSays.classList.remove('nudge');
      void trustSays.offsetWidth;
      trustSays.classList.add('nudge');
      return;
    }
    const first = step < 0;
    step = first ? 0 : (step + 1) % shapes.length;
    for (const p of places(step))
      put(p.id, p.rect.x / area.w, (p.rect.y - area.y) / area.h, p.rect.w / area.w, p.rect.h / area.h, 1);
    undo.disabled = false;
    write(pressLines(clock(), step, first));
    status.textContent = 'Arranged. The log gained the app names and frames, and no window titles.';
  }

  function putBack() {
    if (step < 0 || trust.getAttribute('aria-checked') !== 'true') return;
    heap();
    write([{ before: `${clock()} put back: ${desk.length} of ${desk.length} windows returned` }], true);
    status.textContent = 'Put back where they were.';
  }

  const act = (what: () => void) => {
    touched = true;
    what();
  };
  arrangeButton.addEventListener('click', () => act(press));
  undo.addEventListener('click', () => act(putBack));

  const flip = (button: HTMLButtonElement) => {
    const on = button.getAttribute('aria-checked') !== 'true';
    button.setAttribute('aria-checked', String(on));
    return on;
  };
  trust.addEventListener('click', () => {
    const on = flip(trust);
    trustSays.textContent = on ? usual : (trustSays.dataset.off ?? usual);
  });

  function sending(when: string, what: string) {
    sent.querySelector('.none')?.remove();
    const row = document.createElement('li');
    row.className = 'new';
    const time = document.createElement('time');
    time.textContent = when;
    row.append(time, what);
    sent.append(row);
    while (sent.childElementCount > 2) sent.firstElementChild?.remove();
  }
  daily.addEventListener('click', () => {
    const on = flip(daily);
    sent.querySelector('[data-every]')?.remove();
    if (on) {
      sending('Daily', 'Is there a newer version?');
      sent.lastElementChild?.setAttribute('data-every', '');
    } else if (!sent.childElementCount) {
      const none = document.createElement('li');
      none.className = 'none';
      none.textContent = 'Nothing.';
      sent.append(none);
    }
  });
  check.addEventListener('click', () => {
    const now = new Date();
    sending(`${two(now.getHours())}:${two(now.getMinutes())}`, 'Is there a newer version?');
  });

  addEventListener('keydown', (event) => {
    if (!event.ctrlKey || !event.altKey || event.metaKey || event.repeat || !wide.matches) return;
    if (event.code !== 'KeyA') return;
    const box = section.getBoundingClientRect();
    if (box.top > innerHeight / 2 || box.bottom < innerHeight / 2) return;
    event.preventDefault();
    act(event.shiftKey ? putBack : press);
  });

  // Where it can play, the windows wait in a heap and the log is empty until the visitor arrives.
  if (still.matches || section.getBoundingClientRect().top <= innerHeight) return;
  heap();
  const empty = document.createElement('span');
  empty.className = 'ln sub none';
  empty.textContent = 'Nothing written yet.';
  log.replaceChildren(empty);
  const watch = new IntersectionObserver(
    ([entry]) => {
      if (!entry?.isIntersecting) return;
      watch.disconnect();
      window.setTimeout(() => !touched && press(), 700);
    },
    { threshold: 0.45 },
  );
  watch.observe(section);
}
