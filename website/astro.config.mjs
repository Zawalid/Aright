// @ts-check
import { defineConfig } from 'astro/config';
import { DOMAIN } from './site.config.mjs';

export default defineConfig({
  site: `https://${DOMAIN}`,
  output: 'static',
  trailingSlash: 'ignore',
  // install.html is served at /install, which is also its canonical address.
  build: { format: 'file', inlineStylesheets: 'auto' },
  devToolbar: { enabled: false },
});
