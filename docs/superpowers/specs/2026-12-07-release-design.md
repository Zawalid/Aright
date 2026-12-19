# Release: a free, open source app

Status: approved (2026-12-07). Changed the same day: Aright is free and open source, with no paid version. Stage 1 is
built; its hand checks are in `docs/checks/first-use.md`. Stage 2 is built and the owner's two keys are made; its checks
are in `docs/checks/release.md`. Nothing is created or published online yet. This is the "own later plan" for the public
release that the two 2026-11-28 designs set aside.

## Intent

Get Aright onto other people's Macs, find what breaks, and keep it a good open source project.

## Approaches

| Approach | For | Against | Result |
|---|---|---|---|
| Free and open source (MIT) | people can read what an app with the Accessibility permission does; one repository; free CI | no income; anyone may fork, under another name and icon | **picked** |
| Free beta, paid at 1.0, source private | income later | licensing, payments and notarization to build and keep | picked first, then dropped |
| Paid from the first release | income sooner | all of the above before one outside user | not picked |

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
| Beta notice | "Beta", "Free and open source." in General under About |
| Report a problem | a button in General and the menu bar panel: opens the issues page in the browser and shows the log file in Finder. The person attaches it; nothing is sent by itself. The page says the log holds app names |
| Flaky test | `anEndingWhileStillRunningStopsItAndPutsBack` must not depend on timing |
| License | MIT in `LICENSE`, as Cursorlight: the name, icon and artwork are not covered |

## Stage 2: package and update

Copied from the `mac-app-shipping` templates:

- Developer ID signing and Apple notarization (changed 2026-12-19, from a self-signed certificate): macOS opens it without
  a warning and the Accessibility grant survives updates. The certificate and notary key are the owner's shared ones.
- DMG with a drawn background, checksum, version 0.1.0, notes from `CHANGELOG.md`.
- Sparkle updates, signed with their own key, also backed up. Aright asks once whether to check automatically
  (my call: a beta is only useful if testers stay current). It never installs without showing the notes. General gets
  Check for updates and the switch.
- The `disable-library-validation` entitlement, which a self-signed app needs to load Sparkle.

## Stage 3: where it lives

- **One public repository,** `Zawalid/Aright`: source, releases, update feed and issues.
- **Before it goes public:** the whole history is read for anything that should not be seen, and `CONTRIBUTING.md`,
  `SECURITY.md` and a code of conduct are added, as Cursorlight has them.
- **Build:** tests and release run in GitHub Actions. A release is made as a draft, tried, then published.
- Beta releases are ordinary releases, not GitHub "pre-releases", which the update feed's `latest` link would skip.

## Stage 4: website

`aright.zawalid.com`, Astro on a Cloudflare Worker like your other apps: what it does, shown with the app's own
windows; download; how to open it the first time ("Open Anyway"); the Accessibility permission and why; privacy; the
source; changelog. A Homebrew cask follows the first published release.

## Before the first public download

- [ ] Installed from the DMG on a clean user account, following only the website.
- [ ] An update from one version to the next works and keeps the permission.
- [ ] The first run and tour pass `docs/checks/first-use.md`.
- [ ] Tried with two screens.
- [ ] Tried on macOS 14 and 15 by someone who has them, or the site says only macOS 26 is verified.

## Rules changed on approval

`CLAUDE.md` says no website, updates, DMG or release workflow, no network, and never push. The first three are lifted
for this plan, "no network" becomes "no network except the update check", and pushing stays something to ask for.

## What stays yours

Creating the repository and the Cloudflare token, running the commands that store the two keys, and publishing each
release. Nothing goes public without your yes at that moment.

## Name check

2026-12-07. Searched the web, the Mac and iOS App Stores, GitHub, Homebrew casks and the US trademark database.

- No Mac or iOS app called Aright in the stores, no cask, and no GitHub project of note.
- US trademarks: no live software mark. The live ones containing the word are slogans for online scripture classes and
  surgical equipment; a software application, `ARIGHTCO`, was abandoned in 2025.
- **`https://aright.app` is a live web service of the same name**, a paid team management tool with a contact at
  `aright.ir`. It is not a window or desktop app and shows no trademark claim. People searching the name will find it.
- Not checked: trademarks in the EU or Morocco, and unregistered rights. This is a search, not legal advice.

Result: no blocker found for a beta under this name. The owner can still change it before stage 3.
