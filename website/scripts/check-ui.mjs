// Works the home page the way a visitor would: the shortcut on the desk, dragging a window, drawing a shape, the
// layouts, the app pictures, the log, the install rehearsal, the questions, and the same page on a phone.
//   npm run build && npx astro preview --port 4321 &   then   node scripts/check-ui.mjs [http://localhost:4321]
import { chromium } from 'playwright-core';

const base = (process.argv[2] ?? 'http://localhost:4321').replace(/\/$/, '');
const browser = await chromium.launch({ channel: 'chrome' });
let failures = 0;
const check = (name, ok, detail = '') => {
  if (!ok) failures++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${ok || !detail ? '' : `  (${detail})`}`);
};

async function open(options) {
  const page = await browser.newPage(options);
  const errors = [];
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(`${base}/`, { waitUntil: 'networkidle' });
  return { page, errors };
}
const wait = (page, ms = 900) => page.waitForTimeout(ms);
const to = async (page, selector) => {
  await page.evaluate((s) => scrollTo({ top: document.querySelector(s).getBoundingClientRect().top + scrollY - 38, behavior: 'instant' }), selector);
  await wait(page);
};
const status = async (page) => (await page.textContent('[data-status]')) ?? '';
const sideways = (page) => page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
const desk = (page) =>
  page.$$eval('[data-window]', (els) => els.map((el) => { const r = el.getBoundingClientRect(); return `${Math.round(r.left)},${Math.round(r.top)},${Math.round(r.width)}`; }).join(' '));

{
  const { page, errors } = await open({ viewport: { width: 1440, height: 900 } });
  await wait(page, 3200);

  const tidy = await desk(page);
  const bar = await page.locator('[data-window="hello"] .bar').boundingBox();
  await page.mouse.move(bar.x + 200, bar.y + 10);
  await page.mouse.down();
  await page.mouse.move(bar.x + 420, bar.y + 140, { steps: 8 });
  await page.mouse.up();
  check('a window can be dragged', (await desk(page)) !== tidy);
  await page.keyboard.press('Control+Alt+KeyA');
  await wait(page);
  check('the shortcut arranges the desk', (await status(page)).startsWith('Arranged'), await status(page));
  await page.keyboard.press('Control+Alt+Shift+KeyA');
  await wait(page);
  check('shift puts the windows back', (await status(page)).startsWith('Put back'), await status(page));

  await to(page, '#press');
  await page.locator('[data-move]').nth(4).click();
  await wait(page);
  check('a move can be chosen from the list', (await page.locator('[data-move]').nth(4).getAttribute('aria-current')) === 'true');

  await to(page, '#draw');
  await wait(page, 3800);
  const seats = () => page.locator('[data-draw] [data-seat]').count();
  const before = await seats();
  const surface = await page.locator('[data-surface]').boundingBox();
  await page.mouse.move(surface.x + surface.width * 0.02, surface.y + surface.height * 0.6);
  await page.mouse.down();
  await page.mouse.move(surface.x + surface.width * 0.6, surface.y + surface.height * 0.6, { steps: 8 });
  await page.mouse.up();
  await wait(page);
  check('dragging cuts a box', (await seats()) === before + 1, `${before} then ${await seats()}`);
  await page.click('[data-act="undo"]');
  check('the cut can be undone', (await seats()) === before);
  await page.click('[data-act="save"]');
  await wait(page);
  await page.click('[data-act="arrange"]');
  await wait(page);
  check('a saved shape arranges', (await page.locator('[data-draw] [data-mode="arranged"], [data-draw][data-mode="arranged"]').count()) > 0);

  await to(page, '#layouts');
  await wait(page, 1200);
  const shown = () => page.$$eval('.lw:not(.away)', (els) => els.map((el) => el.dataset.win).sort().join(','));
  check('the shipping layout opens by itself', (await shown()) === 'chrome,claude,terminal', await shown());
  await page.click('[data-choose="open"] .chip');
  await page.click('[data-choose="open"] [data-value="writing"]');
  await wait(page, 1600);
  check('another layout can be chosen', (await shown()) === 'music,notes,safari', await shown());

  await to(page, '#app');
  await page.locator('[data-look]').first().click();
  await wait(page);
  check('an app picture comes forward', await page.isVisible('[data-back]'));
  await page.keyboard.press('Escape');
  await wait(page);
  check('escape puts it back', !(await page.isVisible('[data-back]')));

  await to(page, '#never');
  await page.click('[data-arrange]');
  await wait(page);
  check('the log writes a press', (await page.locator('[data-log] .ln').count()) > 1);
  check('the log holds no window title', !/Blood|Mum|landlord/i.test((await page.textContent('[data-log]')) ?? ''));

  await to(page, '#install');
  const step = () => page.getAttribute('[data-setup] li.on', 'data-step');
  const first = await step();
  const from = await page.locator('[data-drag]').boundingBox();
  const into = await page.locator('[data-folder]').boundingBox();
  await page.mouse.move(from.x + from.width / 2, from.y + from.height / 2);
  await page.mouse.down();
  await page.mouse.move(into.x + into.width / 2, into.y + into.height / 2, { steps: 12 });
  await page.mouse.up();
  await wait(page, 1200);
  check('dragging to Applications moves the rehearsal on', (await step()) !== first, `${first} then ${await step()}`);

  await to(page, '#questions');
  await page.fill('[data-find]', 'screen');
  const found = await page.locator('[data-item]:not([hidden])').count();
  check('the questions can be searched', found > 0 && found < (await page.locator('[data-item]').count()), `${found} found`);

  check('no sideways scroll', (await sideways(page)) === 0);
  check('no console errors', errors.length === 0, errors.join(' | '));
  await page.close();
}

for (const [name, options] of [
  ['phone', { viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true }],
  ['without script', { viewport: { width: 1440, height: 900 }, javaScriptEnabled: false }],
  ['reduced motion', { viewport: { width: 1440, height: 900 }, reducedMotion: 'reduce' }],
]) {
  const { page, errors } = await open(options);
  await wait(page, 500);
  check(`${name}: the headline reads`, ((await page.textContent('h1')) ?? '').includes('aright'));
  check(`${name}: no sideways scroll`, (await sideways(page)) === 0);
  check(`${name}: no console errors`, errors.length === 0, errors.join(' | '));
  await page.close();
}

await browser.close();
console.log(failures ? `\n${failures} check(s) failed.` : '\nOK.');
process.exit(failures ? 1 : 0);
