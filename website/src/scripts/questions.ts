// Section 8: type to narrow the questions, pick one with a click or the arrow keys. On a phone each question
// instead opens and closes its own answer.
const section = document.querySelector<HTMLElement>('[data-qa]');
if (section) run(section);

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`Missing ${selector}`);
  return found;
}

function run(section: HTMLElement) {
  const items = [...section.querySelectorAll<HTMLElement>('[data-item]')];
  const find = must<HTMLInputElement>(section, '[data-find]');
  const none = must<HTMLElement>(section, '[data-none]');
  const status = must<HTMLElement>(document, '[data-status]');
  const words = items.map((item) => (item.textContent ?? '').toLowerCase());

  const beside = document.documentElement.classList.contains('live');

  const pick = (item: HTMLElement | undefined) => {
    items.forEach((other) => {
      const on = other === item;
      other.classList.toggle('on', on);
      const button = must<HTMLButtonElement>(other, 'button');
      if (!beside) button.setAttribute('aria-expanded', String(on));
      if (on && beside) button.setAttribute('aria-current', 'true');
      else button.removeAttribute('aria-current');
    });
  };
  const shown = () => items.filter((item) => !item.hidden);

  items.forEach((item) =>
    must(item, 'button').addEventListener('click', () => pick(!beside && item.classList.contains('on') ? undefined : item)),
  );
  pick(items[0]);

  find.addEventListener('input', () => {
    const wanted = find.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
    items.forEach((item, i) => (item.hidden = !wanted.every((word) => words[i]?.includes(word))));
    const left = shown();
    none.hidden = left.length > 0;
    if (!left.some((item) => item.classList.contains('on'))) pick(left[0]);
    status.textContent = wanted.length ? `${left.length} of ${items.length} questions match.` : '';
  });

  section.addEventListener('keydown', (event) => {
    if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
    const left = shown();
    const at = left.findIndex((item) => item.classList.contains('on'));
    const next = left[Math.min(Math.max(at + (event.key === 'ArrowDown' ? 1 : -1), 0), left.length - 1)];
    if (!next) return;
    event.preventDefault();
    pick(next);
    const button = must<HTMLButtonElement>(next, 'button');
    if (event.target !== find) button.focus({ preventScroll: true });
    button.scrollIntoView({ block: 'nearest' });
  });

  section.classList.add('ready');
}
