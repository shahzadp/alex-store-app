#!/usr/bin/env node
/**
 * Render assets/icon/app_icon.svg into the Android launcher mipmaps and the
 * GitHub-side app icon.
 *
 * # WHY A SCRIPT AND NOT flutter_launcher_icons
 *
 * That package is a Dart-only solution: it scales an existing PNG into every
 * density. Android does not accept SVG for a launcher icon, so something has to
 * rasterise first, and that is the part it does not do. `sharp` bundles
 * librsvg, so it handles both steps.
 *
 * # The density ladder
 *
 * Android picks `ic_launcher` per density bucket. Getting one size wrong shows
 * up as a blurry or clipped icon on real hardware, so all five are written:
 *
 *   mdpi    48    xxhdpi  144
 *   hdpi    72    xxxhdpi 192
 *   xhdpi   96
 *
 * The source is 108x108 (the Play Store's legacy asset size). Each render is
 * scaled from that, not upscaled from mdpi, so edges stay clean.
 *
 * # The GitHub icon
 *
 * `.github/ic_launcher_icon.png`, 512x512, the same convention every other
 * project in the workspace uses. The density PNGs above are the *legacy*
 * (pre-API-26) rendering: full 108x108 square, no mask. But what a shopper
 * actually sees on any current device is the *adaptive* icon
 * (mipmap-anydpi-v26): white background + `ic_launcher_foreground`, where
 * Android renders only the inner 72x72 of the 108x108 viewport, scaled up,
 * under a launcher-chosen mask, and the artwork is centred. A full-square
 * render would therefore look zoomed out next to the app on the home screen.
 *
 * So the GitHub icon is rendered the way Android renders the app on device:
 * the same 108x108 viewport, white base + artwork, inner 72x72 cropped,
 * scaled to 512, rounded-square corner radius 8, transparent outside, and
 * the artwork is NOT rescaled down. Same single source SVG, nothing to drift.
 *
 * Usage:  node scripts/render-launcher-icons.mjs
 */

import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '..');
const SRC = resolve(REPO, 'assets', 'icon', 'app_icon.svg');
const RES = resolve(REPO, 'android', 'app', 'src', 'main', 'res');
const GH_ICON = resolve(REPO, '.github', 'ic_launcher_icon.png');

const DENSITIES = [
  ['mipmap-mdpi', 48],
  ['mipmap-hdpi', 72],
  ['mipmap-xhdpi', 96],
  ['mipmap-xxhdpi', 144],
  ['mipmap-xxxhdpi', 192],
];

// `sharp` is a dev-time renderer only. It is NOT a dependency of the app, and
// it is deliberately not in the repo's package.json: the icons are committed
// once generated, so a fresh clone never needs an image toolchain to build.
const require = createRequire(import.meta.url);
let sharp;
try {
  sharp = require('sharp');
} catch {
  console.error('sharp is not installed. This script is only needed when the icon changes:\n');
  console.error('  npm install --no-save sharp\n');
  process.exit(1);
}

const svg = readFileSync(SRC);

for (const [dir, size] of DENSITIES) {
  const out = join(RES, dir, 'ic_launcher.png');
  mkdirSync(dirname(out), { recursive: true });
  await sharp(svg, { density: 384 })
    .resize(size, size, { fit: 'fill' })
    .png({ compressionLevel: 9 })
    .toFile(out);
  console.log(`  ${dir}/ic_launcher.png  ${size}x${size}`);
}

// The GitHub icon renders what Android renders on device (adaptive icon):
// 108x108 viewport, opaque white base + artwork, inner 72x72 cropped, scaled
// up, rounded-square corner radius 8, transparent outside. 512x512, matching
// the `.github/ic_launcher_icon.png` convention used by every other project.
const GH_SIZE = 512;
const GH_RADIUS = 8;

// Adaptive foreground drawables carry no background; Android paints
// `ic_launcher_background` (@color, white) behind `ic_launcher_foreground`.
// The SVG already has an opaque white base layer, so rendering it whole at
// 108x108 reproduces Android's composed viewport exactly.
const composed108 = await sharp(svg, { density: 384 }).resize(108, 108).png().toBuffer();

const inner = await sharp(composed108)
  .extract({ left: 18, top: 18, width: 72, height: 72 }) // Android's 72x72 safe viewport
  .resize(GH_SIZE, GH_SIZE, { fit: 'fill' })
  .png()
  .toBuffer();

const mask = Buffer.from(
  `<svg xmlns="http://www.w3.org/2000/svg" width="${GH_SIZE}" height="${GH_SIZE}">` +
    `<rect x="0" y="0" width="${GH_SIZE}" height="${GH_SIZE}" rx="${GH_RADIUS}" ry="${GH_RADIUS}" fill="white"/>` +
    `</svg>`,
);

mkdirSync(dirname(GH_ICON), { recursive: true });
await sharp(inner)
  .composite([{ input: mask, blend: 'dest-in' }])
  .png({ compressionLevel: 9 })
  .toFile(GH_ICON);
console.log(`  .github/ic_launcher_icon.png  ${GH_SIZE}x${GH_SIZE}`);

console.log('\nWrote the launcher icon to every density bucket and .github/ic_launcher_icon.png.');
