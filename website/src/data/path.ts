/** The address a page is served at: no file extension and no trailing slash, except the home page. */
export const pagePath = (pathname: string): string =>
  pathname.replace(/(index)?\.html$/, '').replace(/(.)\/$/, '$1') || '/';
