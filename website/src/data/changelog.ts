// The app's own CHANGELOG.md, read at build time so the page cannot fall behind it.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

export interface Release {
  /** A version number, or "Unreleased". */
  name: string;
  intro: string[];
  groups: { name: string; items: string[] }[];
}

function read(): string {
  for (const file of [resolve(process.cwd(), '../CHANGELOG.md'), resolve(process.cwd(), 'CHANGELOG.md')]) {
    try {
      return readFileSync(file, 'utf8');
    } catch {
      // try the next place
    }
  }
  throw new Error('Could not read CHANGELOG.md.');
}

export function releases(): Release[] {
  const found: Release[] = [];
  let release: Release | undefined;
  let group: Release['groups'][number] | undefined;
  // Whether the next indented or plain line carries on the one before it.
  let open: 'item' | 'intro' | null = null;
  for (const line of read().split('\n')) {
    if (line.startsWith('## ')) {
      release = { name: line.slice(3).replace(/[[\]]/g, '').trim(), intro: [], groups: [] };
      found.push(release);
      group = undefined;
      open = null;
    } else if (!release) {
      continue;
    } else if (line.startsWith('### ')) {
      group = { name: line.slice(4).trim(), items: [] };
      release.groups.push(group);
      open = null;
    } else if (line.startsWith('- ') && group) {
      group.items.push(line.slice(2).trim());
      open = 'item';
    } else if (!line.trim()) {
      open = null;
    } else if (open === 'item' && group) {
      group.items[group.items.length - 1] += ` ${line.trim()}`;
    } else if (open === 'intro') {
      release.intro[release.intro.length - 1] += ` ${line.trim()}`;
    } else {
      release.intro.push(line.trim());
      open = 'intro';
    }
  }
  return found;
}
