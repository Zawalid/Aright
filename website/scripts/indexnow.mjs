// Tells IndexNow search engines (Bing and those that read its index) about every page in the live sitemap.
// Run after a deploy:  npm run indexnow   (add --dry-run to only print the list). The key file is public/<KEY>.txt.
import { DOMAIN } from '../site.config.mjs';

const KEY = 'e9ca782f4257f454e3e3747ba0ed5ef3';

const dry = process.argv.includes('--dry-run');
const res = await fetch(`https://${DOMAIN}/sitemap.xml`);
if (!res.ok) throw new Error(`sitemap returned ${res.status}`);
const urls = [...(await res.text()).matchAll(/<loc>([^<]+)<\/loc>/g)]
  .map((m) => m[1])
  .filter((u) => new URL(u).host === DOMAIN);
console.log(`${urls.length} URLs`);
if (dry) {
  urls.forEach((u) => console.log('  ' + u));
  process.exit(0);
}
const out = await fetch('https://api.indexnow.org/IndexNow', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json; charset=utf-8' },
  body: JSON.stringify({ host: DOMAIN, key: KEY, keyLocation: `https://${DOMAIN}/${KEY}.txt`, urlList: urls }),
});
console.log(`IndexNow answered ${out.status} ${out.statusText}`);
if (!out.ok && out.status !== 202) process.exit(1);
