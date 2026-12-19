import type { APIRoute } from 'astro';
import { faq } from '../data/faq';
import { links, releaseLinks, site, version } from '../data/site';

export const GET: APIRoute = () => {
  const availability = releaseLinks
    ? `Download: ${releaseLinks.download}\nSource: ${releaseLinks.repo}\nHomebrew: brew trust zawalid/aright, then brew install --cask zawalid/aright/aright`
    : `Not released yet: there is no download, public repository or Homebrew cask.`;
  const text = `# ${site.name}

> ${site.description}

- Platform: macOS ${site.minimumMacOS} or later (checked so far on macOS 26)
- Version: ${version}, beta
- Signed with a Developer ID and notarized by Apple, so macOS opens it normally
- Price: free. Open source, MIT license
- Made by Walid Zakan, ${links.author}

${availability}

## What it does

- Control, Option, A arranges the windows already open on the screen you are working in. The window in use gets the big place.
- Press again for another arrangement. Hold the keys to preview and choose before anything moves.
- Control, Option, Shift, A puts the windows it moved back where they were.
- Your own shapes, saved layouts, and automations that run when a screen, an app, a time or waking calls for them.
- No account, no analytics, no Screen Recording permission. It needs Accessibility, and goes online itself only for updates: daily if you allow it, or when you ask.

## Questions

${faq.map((item) => `### ${item.question}\n${item.answer}`).join('\n\n')}

## Pages

- [Home](${site.url}/)
- [Install](${site.url}/install)
- [Changelog](${site.url}/changelog)
- [Privacy](${site.url}/privacy)
`;
  return new Response(text, { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
};
