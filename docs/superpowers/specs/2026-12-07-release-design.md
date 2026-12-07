# Release: free beta, paid at 1.0

Status: approved (2026-12-07), source private. Stage 1 is built (2026-12-07), not committed; its hand checks are in
`docs/checks/first-use.md`. Stage 2 is built and the owner's two keys are made; its checks are in
`docs/checks/release.md`. Nothing is created or published online yet. This is the "own later
plan" for the public release that the two 2026-11-28 designs set aside.

## Intent

Get Aright onto other people's Macs to find what breaks and to learn whether they keep it, then charge for it. People
must know from the first day that 1.0 will be paid.

## Approaches

| Approach | For | Against | Result |
|---|---|---|---|
| Free beta, paid at 1.0 | real testing before anyone pays; reuses the proven release setup | some beta users will not pay later | **picked** |
| Free for good | least work | no income | not picked |
| Paid from the first release | income sooner | licensing, payments and notarization before one outside user | not picked |

## Goals

- A stranger can download, install, allow and use Aright without help.
- Updates reach testers.
- A problem can be reported in two clicks.
- Nothing about the person leaves the Mac. The only network use is the update check.

## Not in this plan

Mac App Store (the app cannot be sandboxed), accounts, analytics, crash reporting, subscriptions, other languages.

## Stage 1: ready for other people

| Work | Detail |
|---|---|
| Commit the first run, intro and tour | on your word |
| Name check | a proper search for "Aright" as a Mac app and trademark, before anything public carries it |
| The drawn browser address | `aright.app` in the intro becomes `aright.zawalid.com` |
| The network promise | "Never uses the network" and the similar lines in General and `README.md` become: goes online only to check for updates, if you allow it |
| Beta notice | "Beta, free for now, paid from 1.0" in General under About |
| Report a problem | a button in General and the menu bar panel: opens the issues page in the browser and shows the log file in Finder. The person attaches it; nothing is sent by itself. The page says the log holds app names |
| Flaky test | `anEndingWhileStillRunningStopsItAndPutsBack` must not depend on timing |
| Terms | a short beta licence: free to use, not to resell or redistribute, no warranty |

## Stage 2: package and update

Copied from the `mac-app-shipping` templates:

- A permanent self-signed release certificate, so the Accessibility grant survives updates. The key is backed up
  outside the Mac.
- DMG with a drawn background, checksum, version 0.1.0, notes from `CHANGELOG.md`.
- Sparkle updates, signed with their own key, also backed up. Aright asks once whether to check automatically
  (my call: a beta is only useful if testers stay current). It never installs without showing the notes. General gets
  Check for updates and the switch.
- The `disable-library-validation` entitlement, which a self-signed app needs to load Sparkle.

## Stage 3: where it lives

- **Source:** a private GitHub repository, so that the paid app cannot simply be built for free.
- **Downloads, update feed and issues:** a public repository holding releases and a README, no source.
- **Build:** tests and release run in GitHub Actions. A release is made as a draft, tried, then published. The
  workflow needs one change from your template: it publishes into the public repository, with a token limited to it.
  If the free minutes for private repositories are not enough, the release is built on your Mac instead.
- Beta releases are ordinary releases, not GitHub "pre-releases", which the update feed's `latest` link would skip.

## Stage 4: website

`aright.zawalid.com`, Astro on a Cloudflare Worker like your other apps: what it does, shown with the app's own
windows; download; how to open it the first time ("Open Anyway"); the Accessibility permission and why; privacy; the
beta notice; changelog. A Homebrew cask follows the first published release.

## Before the first public download

- [ ] Installed from the DMG on a clean user account, following only the website.
- [ ] An update from one version to the next works and keeps the permission.
- [ ] The first run and tour pass `docs/checks/first-use.md`.
- [ ] Tried with two screens.
- [ ] Tried on macOS 14 and 15 by someone who has them, or the site says only macOS 26 is verified.

## Stage 5: 1.0, paid

Starts when testers have used it for a month, no known bug moves windows wrongly, and some of them say they would pay.

- Apple Developer Program and notarization. Testers allow Aright once more, because the signature changes.
- Licence keys checked on the Mac itself, so licensing needs no network. A 14 day trial.
- About 15 US dollars, once.
- A payment service that handles sales tax. Whether it can pay out to Morocco is not checked.

Stage 5 gets its own design when it starts.

## Rules changed on approval

`CLAUDE.md` says no website, updates, DMG or release workflow, no network, and never push. The first three are lifted
for this plan, "no network" becomes "no network except the update check", and pushing stays something to ask for.

## What stays yours

Creating the repositories, the publishing token and the Cloudflare token, running the commands that make and store the two keys, and
publishing each release. Nothing goes public without your yes at that moment.

## Open

- What beta testers get at 1.0 (nothing, a discount or a free key). Nothing is promised until you decide.

## Name check

2026-12-07. Searched the web, the Mac and iOS App Stores, GitHub, Homebrew casks and the US trademark database.

- No Mac or iOS app called Aright in the stores, no cask, and no GitHub project of note.
- US trademarks: no live software mark. The live ones containing the word are slogans for online scripture classes and
  surgical equipment; a software application, `ARIGHTCO`, was abandoned in 2025.
- **`https://aright.app` is a live web service of the same name**, a paid team management tool with a contact at
  `aright.ir`. It is not a window or desktop app and shows no trademark claim. People searching the name will find it.
- Not checked: trademarks in the EU or Morocco, and unregistered rights. This is a search, not legal advice.

Result: no blocker found for a beta under this name. The owner can still change it before stage 3.
