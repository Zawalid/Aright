// Section 4: runs the sentence. Apps outside the layout slide into the Dock, its apps come out of it into place.
// Ending it brings the hidden windows back and quits nothing, as the app does.
import { dock, layouts, mess, triggers, type Id, type LayoutKey, type TriggerKey } from './layouts';
import type { Rect } from './planner';
import { chooser } from './choose';

interface Open {
  id: Id;
  title: string;
  rect: Rect;
}

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`layouts: ${selector} is missing`);
  return found;
}

function start(): void {
  const section = must<HTMLElement>(document, '[data-day]');
  const area = must<HTMLElement>(section, '[data-windows]');
  const when = chooser(must<HTMLElement>(section, '[data-choose="when"]'), () => act(() => { dress(); go(); }));
  const open = chooser(must<HTMLElement>(section, '[data-choose="open"]'), () => act(() => { dress(); go(); }));
  const end = must<HTMLButtonElement>(section, '[data-end]');
  const run = must<HTMLButtonElement>(section, '[data-run]');
  const keys = must<HTMLElement>(section, '[data-keys]');
  const status = must<HTMLElement>(document, '[data-status]');
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const names = new Map(dock.map((d) => [d.id, d.name]));

  const running = new Set<Id>();
  /** Windows on screen, back to front. */
  let screen: Open[] = [];
  let before: Open[] = mess;
  const timers: number[] = [];
  let touched = false;

  const layoutKey = () => open.value as LayoutKey;
  const triggerKey = () => when.value as TriggerKey;

  // Where a window goes when it is not on the desk: into its Dock icon.
  const intoDock = (id: Id): Rect => {
    const icon = must<HTMLElement>(section, `[data-dock="${id}"]`).getBoundingClientRect();
    const box = area.getBoundingClientRect();
    return {
      x: (icon.left + icon.width / 2 - box.left) / box.width,
      y: (icon.top + icon.height / 2 - box.top) / box.height,
      w: 0,
      h: 0,
    };
  };

  const place = (el: HTMLElement, r: Rect) => {
    el.style.left = `${r.x * 100}%`;
    el.style.top = `${r.y * 100}%`;
    el.style.width = `${r.w * 100}%`;
    el.style.height = `${r.h * 100}%`;
  };

  const show = (next: Open[]) => {
    const wanted = new Map(next.map((o, i) => [o.id, { o, i }]));
    let order = 0;
    for (const { id } of dock) {
      const el = must<HTMLElement>(area, `[data-win="${id}"]`);
      const target = wanted.get(id);
      must<HTMLElement>(section, `[data-dock="${id}"]`).classList.toggle('running', running.has(id));
      if (!target) {
        if (!el.classList.contains('away')) {
          el.style.setProperty('--delay', '0ms');
          place(el, intoDock(id));
          el.classList.add('away');
        }
        continue;
      }
      if (el.classList.contains('away')) {
        // Start from the Dock, then spring to its place.
        el.style.transition = 'none';
        place(el, intoDock(id));
        void el.offsetWidth;
        el.style.transition = '';
      }
      el.style.setProperty('--delay', `${still.matches ? 0 : order++ * 60}ms`);
      el.style.zIndex = String(target.i + 1);
      must<HTMLElement>(el, '[data-title]').textContent = target.o.title;
      el.classList.remove('away');
      place(el, target.o.rect);
    }
    screen = next;
  };

  const list = (ids: Id[]) => {
    const all = ids.map((id) => names.get(id) ?? id);
    return all.length > 1 ? `${all.slice(0, -1).join(', ')} and ${all.at(-1)}` : (all[0] ?? '');
  };

  const reset = () => {
    running.clear();
    mess.forEach((m) => running.add(m.id));
    before = mess;
    show(mess);
  };

  const dress = () => {
    const layout = layouts[layoutKey()];
    end.textContent = triggers[triggerKey()].end;
    keys.hidden = triggerKey() !== 'keys' || !layout.keys;
    keys.textContent = layout.keys ?? '';
    // A layout without keys of its own cannot be started by them.
    when.allow('keys', Boolean(layout.keys));
    if (!layout.keys && triggerKey() === 'keys') {
      when.set('screen');
      dress();
    }
  };

  const flash = () => {
    for (const slot of section.querySelectorAll<HTMLElement>('[data-choose]')) {
      slot.classList.remove('fired');
      void slot.offsetWidth;
      slot.classList.add('fired');
    }
  };

  const go = () => {
    timers.splice(0).forEach(clearTimeout);
    const layout = layouts[layoutKey()];
    // Running again starts from what is on the desk now, unless that already is this layout.
    const already = layout.places.every((p) => screen.some((o) => o.id === p.id && o.rect === p.rect)) && screen.length === layout.places.length;
    if (already) reset();
    flash();
    timers.push(
      window.setTimeout(
        () => {
          before = screen;
          const hidden = screen.map((o) => o.id).filter((id) => !layout.places.some((p) => p.id === id));
          layout.places.forEach((p) => running.add(p.id));
          show(layout.places);
          end.disabled = false;
          status.textContent = `Opened ${layout.name}: ${list(layout.places.map((p) => p.id))}.${hidden.length ? ` ${list(hidden)} hidden.` : ''}`;
        },
        still.matches ? 0 : already ? 550 : 260,
      ),
    );
  };

  const stop = () => {
    timers.splice(0).forEach(clearTimeout);
    // The windows that were there come back on top; what the layout opened stays behind them, still open.
    const returned = new Set(before.map((o) => o.id));
    show([...screen.filter((o) => !returned.has(o.id)), ...before]);
    end.disabled = true;
    status.textContent = 'The hidden windows are back where they were. Nothing was quit.';
  };

  const act = (action: () => void) => {
    touched = true;
    action();
  };
  run.addEventListener('click', () => act(go));
  end.addEventListener('click', () => act(stop));
  addEventListener('keydown', (event) => {
    if (!event.ctrlKey || !event.altKey || event.metaKey || event.repeat || !wide.matches) return;
    const box = section.getBoundingClientRect();
    if (box.top > innerHeight / 2 || box.bottom < innerHeight / 2) return;
    if (event.shiftKey && event.code === 'KeyA') {
      event.preventDefault();
      if (!end.disabled) act(stop);
      return;
    }
    const found = (Object.keys(layouts) as LayoutKey[]).find((key) => layouts[key].code === event.code);
    if (!found || event.shiftKey) return;
    event.preventDefault();
    act(() => {
      open.set(found);
      when.set('keys');
      dress();
      go();
    });
  });

  dress();

  // Where it can play, the desk waits untidy until the visitor arrives; otherwise the layout is simply open.
  layouts.shipping.places.forEach((p) => running.add(p.id));
  screen = layouts.shipping.places;
  mess.forEach((m) => running.add(m.id));
  show(screen);
  if (still.matches || section.getBoundingClientRect().top <= innerHeight) return;
  reset();
  const watch = new IntersectionObserver(
    ([entry]) => {
      if (!entry?.isIntersecting) return;
      watch.disconnect();
      timers.push(window.setTimeout(() => !touched && go(), 700));
    },
    { threshold: 0.6 },
  );
  watch.observe(section);
}

start();
