// The wallpaper: the app icon's shape (one tall box, two short ones) turned a quarter each time, like parquet.
// Two close tones, so it reads as texture and never competes with a window. Run: node scripts/wall.mjs
import { writeFileSync } from 'node:fs';

const GROUND = '#d6dfea';
const BOX = '#dee6ef';
const turns = [0, 90, 180, 270];
const SIZE = 480;

const groups = [];
for (let row = 0; row < 4; row++) {
  for (let column = 0; column < 4; column++) {
    // Each 2 by 2 block is a pinwheel.
    const turn = turns[[0, 1, 3, 2][(row % 2) * 2 + (column % 2)]];
    groups.push(
      `<g transform="translate(${column * 120} ${row * 120}) rotate(${turn} 60 60)">` +
        `<rect x="5" y="5" width="66" height="110" rx="12"/>` +
        `<rect x="77" y="5" width="38" height="46" rx="10"/>` +
        `<rect x="77" y="57" width="38" height="58" rx="10"/></g>`,
    );
  }
}
writeFileSync(
  'src/assets/wall.svg',
  `<svg xmlns="http://www.w3.org/2000/svg" width="${SIZE}" height="${SIZE}"><rect width="${SIZE}" height="${SIZE}" fill="${GROUND}"/><g fill="${BOX}">${groups.join('')}</g></svg>\n`,
);
console.log('wrote src/assets/wall.svg');
