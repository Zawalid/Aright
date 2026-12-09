// Section 5: a click brings one picture forward to fill the space, another click or Escape puts it back.

function must<T extends Element>(root: ParentNode, selector: string): T {
  const found = root.querySelector<T>(selector);
  if (!found) throw new Error(`spread: ${selector} is missing`);
  return found;
}

function start(): void {
  const section = must<HTMLElement>(document, '[data-apps]');
  const spread = must<HTMLElement>(section, '[data-spread]');
  const told = must<HTMLElement>(section, '[data-told]');
  const back = must<HTMLButtonElement>(section, '[data-back]');
  const pages = [...section.querySelectorAll<HTMLElement>('[data-page]')];
  const wide = matchMedia('(min-width: 761px) and (min-height: 600px)');
  let open: number | null = null;

  // Moves the chosen picture, by transform only, to the largest size that fits the space, and centres it.
  const fit = (link: HTMLElement) => {
    link.style.transform = '';
    const space = spread.getBoundingClientRect();
    const now = link.getBoundingClientRect();
    const scale = Math.min(space.width / now.width, space.height / now.height);
    const x = space.left + (space.width - now.width * scale) / 2 - now.left;
    const y = space.top + (space.height - now.height * scale) / 2 - now.top;
    link.style.transform = `translate(${x}px, ${y}px) scale(${scale})`;
  };

  const show = (index: number | null) => {
    const before = open === null ? null : pages[open];
    open = index;
    spread.classList.toggle('looking', index !== null);
    back.hidden = index === null;
    pages.forEach((page, i) => {
      const link = must<HTMLElement>(page, '[data-look]');
      const front = i === index;
      page.classList.toggle('front', front);
      page.classList.toggle('behind', index !== null && !front);
      link.setAttribute('tabindex', index !== null && !front ? '-1' : '0');
      if (!front) link.style.transform = '';
    });
    // The picture on its way back stays above the others until it lands.
    pages.forEach((page) => page.classList.toggle('leaving', page === before && index === null));
    const page = index === null ? null : pages[index];
    told.textContent = page ? (page.dataset.says ?? '') : (told.dataset.rest ?? '');
    if (page) fit(must<HTMLElement>(page, '[data-look]'));
  };

  pages.forEach((page, i) => {
    must<HTMLAnchorElement>(page, '[data-look]').addEventListener('click', (event) => {
      if (!wide.matches || event.metaKey || event.ctrlKey || event.shiftKey) return;
      event.preventDefault();
      show(open === i ? null : i);
    });
  });
  back.addEventListener('click', () => {
    const from = open;
    show(null);
    if (from !== null) pages[from]?.querySelector<HTMLElement>('[data-look]')?.focus();
  });

  addEventListener('keydown', (event) => {
    if (open === null) return;
    if (event.key === 'Escape') {
      back.click();
    } else if (event.key === 'ArrowRight' || event.key === 'ArrowLeft') {
      event.preventDefault();
      const next = (open + (event.key === 'ArrowRight' ? 1 : pages.length - 1)) % pages.length;
      show(next);
      pages[next]?.querySelector<HTMLElement>('[data-look]')?.focus({ preventScroll: true });
    }
  });

  // Scrolling away puts everything back.
  new IntersectionObserver(([entry]) => entry && !entry.isIntersecting && open !== null && show(null), { threshold: 0.3 }).observe(section);
  addEventListener('resize', () => show(null));
}

start();
