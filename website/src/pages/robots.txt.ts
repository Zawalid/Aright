import type { APIRoute } from 'astro';
import { site } from '../data/site';

// Search engines and the crawlers behind AI answers are welcome, named so nobody has to guess.
const crawlers = [
  'Googlebot',
  'Bingbot',
  'DuckDuckBot',
  'Applebot',
  'GPTBot',
  'OAI-SearchBot',
  'ChatGPT-User',
  'ClaudeBot',
  'Claude-SearchBot',
  'Claude-User',
  'PerplexityBot',
  'Google-Extended',
  'Applebot-Extended',
];

export const GET: APIRoute = () => {
  const named = crawlers.map((name) => `User-agent: ${name}\nAllow: /\n`).join('\n');
  return new Response(`User-agent: *\nAllow: /\n\n${named}\nSitemap: ${site.url}/sitemap.xml\n`, {
    headers: { 'Content-Type': 'text/plain; charset=utf-8' },
  });
};
