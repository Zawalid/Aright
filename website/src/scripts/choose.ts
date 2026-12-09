// The behaviour of a Choose: opens its list under the word, moves with the arrows, picks with Return or a click, and
// closes with Escape, Tab or a click elsewhere.

export interface Chooser {
  readonly value: string;
  set(value: string): void;
  allow(value: string, allowed: boolean): void;
}

export function chooser(root: HTMLElement, changed: (value: string) => void): Chooser {
  const chip = root.querySelector<HTMLButtonElement>('.chip');
  const list = root.querySelector<HTMLElement>('[role="listbox"]');
  if (!chip || !list) throw new Error('choose: the chip or its list is missing');
  const options = [...list.querySelectorAll<HTMLElement>('[role="option"]')];
  const usable = () => options.filter((o) => o.getAttribute('aria-disabled') !== 'true');
  const current = () => options.find((o) => o.getAttribute('aria-selected') === 'true');

  const set = (value: string) => {
    for (const option of options) option.setAttribute('aria-selected', String(option.dataset.value === value));
    const text = current()?.querySelector('.name')?.textContent ?? '';
    chip.textContent = text;
    chip.setAttribute('aria-label', `${root.dataset.label}: ${text}`);
  };

  const close = (refocus: boolean) => {
    if (list.hidden) return;
    list.hidden = true;
    chip.setAttribute('aria-expanded', 'false');
    if (refocus) chip.focus({ preventScroll: true });
  };

  const open = () => {
    list.hidden = false;
    chip.setAttribute('aria-expanded', 'true');
    // Keep the list on the screen where the word sits near an edge.
    list.style.marginLeft = '0px';
    const box = list.getBoundingClientRect();
    const over = box.right - (document.documentElement.clientWidth - 12);
    if (over > 0) list.style.marginLeft = `${-Math.min(over, box.left - 12)}px`;
    (current() ?? usable()[0])?.focus({ preventScroll: true });
  };

  const pick = (option: HTMLElement) => {
    if (option.getAttribute('aria-disabled') === 'true') return;
    const value = option.dataset.value ?? '';
    close(true);
    set(value);
    changed(value);
  };

  chip.addEventListener('click', () => (list.hidden ? open() : close(true)));
  chip.addEventListener('keydown', (event) => {
    if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
    event.preventDefault();
    open();
  });
  list.addEventListener('click', (event) => {
    const option = event.target instanceof Element ? event.target.closest<HTMLElement>('[role="option"]') : null;
    if (option) pick(option);
  });
  list.addEventListener('pointermove', (event) => {
    const option = event.target instanceof Element ? event.target.closest<HTMLElement>('[role="option"]') : null;
    if (option && option !== document.activeElement && option.getAttribute('aria-disabled') !== 'true') {
      option.focus({ preventScroll: true });
    }
  });
  list.addEventListener('keydown', (event) => {
    const rows = usable();
    const at = rows.indexOf(document.activeElement as HTMLElement);
    const go = (i: number) => rows[(i + rows.length) % rows.length]?.focus({ preventScroll: true });
    if (event.key === 'ArrowDown') go(at + 1);
    else if (event.key === 'ArrowUp') go(at - 1);
    else if (event.key === 'Home') go(0);
    else if (event.key === 'End') go(rows.length - 1);
    else if (event.key === 'Escape') close(true);
    else if (event.key === 'Enter' || event.key === ' ') {
      const row = rows[at];
      if (row) pick(row);
    } else if (event.key === 'Tab') {
      close(false);
      return;
    } else {
      return;
    }
    event.preventDefault();
  });
  document.addEventListener('pointerdown', (event) => {
    if (event.target instanceof Node && !root.contains(event.target)) close(false);
  });

  return {
    get value() {
      return current()?.dataset.value ?? '';
    },
    set,
    allow(value, allowed) {
      options.find((o) => o.dataset.value === value)?.setAttribute('aria-disabled', String(!allowed));
    },
  };
}
