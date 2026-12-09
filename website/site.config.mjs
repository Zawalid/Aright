// The one place that names the domain and the repository, and says what is public.
// Astro config, links, robots.txt, the sitemap, structured data and the check scripts all read it.
// wrangler.jsonc cannot import this file, so change its "routes" host by hand if DOMAIN changes.
export const DOMAIN = 'aright.zawalid.com';
export const REPO = 'Zawalid/Aright';

// Turn this on once the repository is public AND a release carries an asset named exactly Aright.dmg.
// While it is off the site links to no repository, release or download, and says the beta is not out.
export const RELEASED = false;
