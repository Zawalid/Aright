// The planner's own Swift, read at build time and coloured, for the Xcode window on the desks. It is the real
// source, so the picture cannot show code that does not exist.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const keyword = 'public|private|static|func|let|var|enum|struct|return|if|else|switch|case|guard|for|in|default|import';
const parts = new RegExp(`(//.*$)|\\b(${keyword})\\b|\\b([A-Z][A-Za-z0-9]*)\\b|\\b(\\d+(?:\\.\\d+)?)\\b`, 'g');
const safe = (text: string) => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

function source(): string {
  const path = 'Sources/ArightCore/Planning/Planner.swift';
  for (const file of [resolve(process.cwd(), '..', path), resolve(process.cwd(), path)]) {
    try {
      return readFileSync(file, 'utf8');
    } catch {
      // try the next place
    }
  }
  throw new Error('Could not read Planner.swift.');
}

/** Lines of the planner from its declaration on, as numbered, coloured HTML. */
export function planner(count = 48): { number: number; html: string }[] {
  const lines = source().split('\n');
  const from = Math.max(0, lines.findIndex((line) => line.startsWith('public enum Planner')) - 1);
  return lines.slice(from, from + count).map((line, i) => ({
    number: from + i + 1,
    html: safe(line).replace(parts, (match, comment?: string, word?: string, type?: string, digits?: string) =>
      `<i class="${comment ? 'c' : word ? 'k' : type ? 't' : digits ? 'n' : ''}">${match}</i>`,
    ),
  }));
}
