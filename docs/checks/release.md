# Release, to check by hand (not verified)

Needs the two keys, and for the update check a published release.

- [ ] Open `build/Aright.dmg`: the window shows the background, Aright on the left, Applications on the right.
- [ ] On a clean user account: drag to Applications, open (no warning, it is notarized), allow Accessibility, the first run starts.
- [ ] With the real update key in `App/project.yml`, General, This Mac can switch update checks, and Aright asks once on
  the second launch.
- [ ] An update from one version to the next installs, shows what is new first, and keeps the Accessibility permission.
- [ ] An update found while another app is in front shows a tile at the top of the menu bar panel, which brings its
  window forward.
- [ ] `ARIGHT_RELEASE=1 scripts/build-app.sh` succeeds with the imported certificate, timestamp included.
- [ ] `codesign -d -r-` on a release build names a certificate leaf that stays the same between releases.
