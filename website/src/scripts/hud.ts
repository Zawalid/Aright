// The small map the app shows after a press: every shape, the current one marked.
import { shapeNames, unit, type ShapeId } from './planner';

const fades = new WeakMap<HTMLElement, number>();

export function showShapes(hud: HTMLElement, shapes: ShapeId[], current: number | null, windows: number): void {
  hud.replaceChildren(
    ...shapes.map((id, i) => {
      const entry = document.createElement('div');
      const thumb = document.createElement('div');
      const name = document.createElement('span');
      entry.className = i === current ? 'entry on' : 'entry';
      thumb.className = 'thumb';
      for (const box of unit(id, windows, false)) {
        const part = document.createElement('i');
        part.style.cssText = `left:${box.x * 100}%;top:${box.y * 100}%;width:${box.w * 100}%;height:${box.h * 100}%`;
        thumb.append(part);
      }
      name.textContent = shapeNames[id];
      entry.append(thumb, name);
      return entry;
    }),
  );
  hud.classList.add('shown');
  clearTimeout(fades.get(hud));
  fades.set(hud, window.setTimeout(() => hud.classList.remove('shown'), 1400));
}
