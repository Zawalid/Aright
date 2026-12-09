// Takes the site's pictures of the app, and brings its icon along. Run by hand when the app's look changes:
// npm run shots. The results are committed with the site.
//
// It builds a small host (shot-host/main.swift) from the app's own sources, which opens real windows filled with the
// app's preview data in the middle of the screen for about 15 seconds and captures only those windows. An Aright that
// is running, and its data, are not touched. Needs a Retina screen, xcodegen, Xcode and Screen Recording permission
// for the terminal. `npm run shots -- --icon` only refreshes the icon.
import { execFileSync } from 'node:child_process';
import { mkdir, mkdtemp, readFile, stat, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const site = join(dirname(fileURLToPath(import.meta.url)), '..');
const app = join(site, '..');
const out = join(site, 'src/assets/shots');
await mkdir(out, { recursive: true });
await mkdir(join(site, 'public'), { recursive: true });

const icon = join(app, 'App/ArightApp/Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png');
await sharp(icon).resize(512, 512).png().toFile(join(site, 'src/assets/icon.png'));
await sharp(icon).resize(64, 64).png().toFile(join(site, 'public/favicon.png'));
await sharp(icon).resize(180, 180).png().toFile(join(site, 'public/apple-touch-icon.png'));
console.log('Icon updated.');
if (process.argv.includes('--icon')) process.exit(0);

const work = await mkdtemp(join(tmpdir(), 'aright-shots-'));
await mkdir(join(work, 'Sources'));
await writeFile(join(work, 'Sources/main.swift'), await readFile(join(site, 'scripts/shot-host/main.swift')));

// The app's preview scenes draw a pretend window inside a picture. Here the window is real, so the one view that
// draws the pretend corners and buttons is swapped, in a copy.
const scenes = await readFile(join(app, 'App/ArightApp/Preview/ShapesScenes.swift'), 'utf8');
const start = scenes.indexOf('struct PreviewShell<Content: View>: View {');
const end = scenes.indexOf('\n}\n', start);
if (start < 0 || end < 0) throw new Error('PreviewShell has moved; update scripts/shots.mjs.');
const real = `struct PreviewShell<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WindowGlass())
            .ignoresSafeArea()
    }`;
await writeFile(join(work, 'Sources/ShapesScenes.swift'), scenes.slice(0, start) + real + scenes.slice(end));

await writeFile(
  join(work, 'project.yml'),
  `name: ShotHost
options:
  deploymentTarget:
    macOS: "14.0"
packages:
  Aright:
    path: ${JSON.stringify(app)}
settings:
  base:
    SWIFT_VERSION: "6.0"
    CODE_SIGN_IDENTITY: "-"
    CODE_SIGN_STYLE: Manual
targets:
  ShotHost:
    type: tool
    platform: macOS
    sources:
      - path: ${JSON.stringify(join(app, 'App/ArightApp'))}
        excludes:
          - ArightApp.swift
          - Info.plist
          - Preview/ShapesScenes.swift
      - Sources
    dependencies:
      - package: Aright
        product: ArightCore
      - package: Aright
        product: ArightSystem
    settings:
      base:
        PRODUCT_NAME: ShotHost
        PRODUCT_BUNDLE_IDENTIFIER: com.zawalid.aright.shothost
        GENERATE_INFOPLIST_FILE: YES
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: "$(inherited) PREVIEW_RENDER"
schemes:
  ShotHost:
    build:
      targets:
        ShotHost: all
`,
);

const run = (command, args) => execFileSync(command, args, { cwd: work, stdio: 'inherit' });
console.log('Building the host (a few minutes the first time)...');
run('xcodegen', ['generate', '--quiet']);
run('xcodebuild', ['build', '-project', 'ShotHost.xcodeproj', '-scheme', 'ShotHost', '-destination', 'platform=macOS',
  '-derivedDataPath', 'dd', '-quiet']);
const taken = join(work, 'taken');
run(join(work, 'dd/Build/Products/Debug/ShotHost'), [taken]);

const sizeOf = async (file) => {
  await stat(file);
  const { width, height } = await sharp(file).metadata();
  return `${width}x${height}`;
};

for (const [scene, name] of [
  ['now-arranged', 'now-real'],
  ['shapes-editing', 'shapes-real'],
  ['layouts', 'layouts-real'],
  ['automations', 'automations-real'],
]) {
  const file = join(taken, `${scene}.png`);
  // The first screen and the phone layout crop these by position.
  if ((await sizeOf(file)) !== '2360x1480') throw new Error(`${scene} is not 2360x1480; is the screen Retina?`);
  await sharp(file).png({ compressionLevel: 9 }).toFile(join(out, `${name}.png`));
  console.log(`wrote src/assets/shots/${name}.png`);
}

// The menu panel: only its tiles. The faint shadow around them is dropped, because the page casts its own.
const menu = join(taken, 'menu.png');
const { data, info } = await sharp(menu).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
for (let at = 3; at < data.length; at += 4) if (data[at] < 48) data[at] = 0;
const margin = 40;
await sharp(data, { raw: info })
  .extract({ left: margin, top: margin, width: info.width - margin * 2, height: info.height - margin * 2 })
  .png({ compressionLevel: 9 })
  .toFile(join(out, 'menu-float.png'));
console.log('wrote src/assets/shots/menu-float.png');
