# Aright website

The site for `aright.zawalid.com`: Astro, static, served by a Cloudflare Worker.

    npm install
    npm run dev

## Switching the download on

`site.config.mjs` holds `RELEASED`. Turn it on only once the repository is public and its latest release carries
`Aright.dmg` and `Aright.dmg.sha256`. Every download, GitHub, license and issues link follows from it, as do the words
that say the beta is not out.

The version comes from `App/project.yml` and the changelog page from `CHANGELOG.md`, both read at build time.

## Check before deploying

    npm test
    npm run build
    npx astro preview --port 4321
    npm run check:seo
    npm run check:ui
    npm run check:a11y
    npx astro preview stop

## Other scripts

- `npm run shots`: retakes the five pictures of the app and copies its icon. Real app windows with the app's preview
  data appear on screen for about 15 seconds; needs a Retina screen, Xcode, xcodegen and Screen Recording permission.
- `npm run og`: renders the share image.
- `npm run indexnow`: after a deploy, tells search engines about the pages.

## What mirrors the app

`src/scripts/planner.ts` and `cut.ts` are a port of the app's arrangement and cutting rules, and `styles/desk.css` has its
window spring (`--spring`). `components/desk/AppBody.astro` reads `Planner.swift` at build time. If those change in the app, change them here and run `npm test`.

## Deploying

`npx wrangler deploy` after a build. Nothing has been deployed yet.

## Not covered by the license

The app icons in `src/assets/apps/`, and those visible in the pictures in `src/assets/shots/`, belong to their owners.
They show the apps Aright arranges and are not part of what the MIT license grants.
