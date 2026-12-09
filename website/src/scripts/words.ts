// Rewrites a headline in place: only the words that changed rise into position.
export function rewrite(el: HTMLElement, next: string): void {
  if (el.textContent === next) return;
  const old = (el.textContent ?? '').split(' ');
  let rising = 0;
  el.replaceChildren(
    ...next.split(' ').flatMap((word, i) => {
      const span = document.createElement('span');
      span.textContent = word;
      if (old[i] !== word) {
        span.className = 'rise';
        span.style.animationDelay = `${rising++ * 55}ms`;
      }
      return i ? [' ', span] : [span];
    }),
  );
}
