import type { APIRoute } from 'astro';
import { site } from '../data/site';

const pages = ['/', '/install', '/changelog', '/privacy'];

export const GET: APIRoute = () => {
  const entries = pages
    .map((path) => `  <url>\n    <loc>${new URL(path, site.url).toString()}</loc>\n    <lastmod>${site.updated}</lastmod>\n  </url>`)
    .join('\n');
  const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${entries}\n</urlset>\n`;
  return new Response(xml, { headers: { 'Content-Type': 'application/xml; charset=utf-8' } });
};
