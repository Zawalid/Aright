// Marks, in the contents window, the part being read: the last heading that has passed the top third of the screen.
const links = [...document.querySelectorAll<HTMLAnchorElement>('.dc-side a')];
const parts = links.map((link) => document.getElementById(link.hash.slice(1)));

let queued = false;
function mark() {
  queued = false;
  // At the very end the last part is the one being read, however short it is.
  const end = innerHeight + scrollY >= document.documentElement.scrollHeight - 4;
  let at = end ? parts.length - 1 : 0;
  if (!end) parts.forEach((part, i) => part && part.getBoundingClientRect().top < innerHeight / 3 && (at = i));
  links.forEach((link, i) => {
    if (i === at) link.setAttribute('aria-current', 'true');
    else link.removeAttribute('aria-current');
  });
}

if (links.length) {
  addEventListener(
    'scroll',
    () => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(mark);
    },
    { passive: true },
  );
  mark();
}

export {};
