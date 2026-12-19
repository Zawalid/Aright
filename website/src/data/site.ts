import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { DOMAIN, RELEASED, REPO } from '../../site.config.mjs';

/** The version, read from the app's own project file so the site never disagrees with the app. */
function readVersion(): string {
  const candidates = [resolve(process.cwd(), '../App/project.yml'), resolve(process.cwd(), 'App/project.yml')];
  for (const file of candidates) {
    try {
      const match = readFileSync(file, 'utf8').match(/MARKETING_VERSION:\s*(\S+)/);
      if (match?.[1]) return match[1];
    } catch {
      // try the next place
    }
  }
  throw new Error('Could not read MARKETING_VERSION from App/project.yml: the site would show the wrong version.');
}

export const version = readVersion();
export const released: boolean = RELEASED;

const repo = `https://github.com/${REPO}`;

/** Null until the release is public, so nothing can link to something that is not there. */
export const releaseLinks = released
  ? {
      repo,
      releases: `${repo}/releases`,
      download: `${repo}/releases/latest/download/Aright.dmg`,
      checksum: `${repo}/releases/download/v${version}/Aright-${version}.dmg.sha256`,
      issues: `${repo}/issues`,
      license: `${repo}/blob/main/LICENSE`,
    }
  : null;

export const links = {
  author: 'https://www.zawalid.com',
  macApps: 'https://mac.zawalid.com',
};

export const site = {
  name: 'Aright',
  tagline: 'One shortcut. Everything in its place.',
  domain: DOMAIN,
  url: `https://${DOMAIN}`,
  title: 'Aright: arrange your Mac windows with one shortcut',
  description:
    'A free, open source Mac app that arranges the windows you already have open with one shortcut. Press again for another shape, or put them back.',
  minimumMacOS: '14',
  /** The day the pages last changed in a way worth telling a search engine about. */
  updated: '2026-12-19',
};
