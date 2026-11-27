// Renders assets/icon/src/*.svg to the PNGs that flutter_launcher_icons needs.
// Run from the project root:  node tool/generate_icons.mjs
import { Resvg } from '@resvg/resvg-js';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const out = 'assets/icon';
mkdirSync(out, { recursive: true });

const jobs = [
  { src: 'ic_foreground.svg', dest: 'ic_foreground.png', size: 432 },   // adaptive foreground (108dp @ xxxhdpi)
  { src: 'ic_monochrome.svg', dest: 'ic_monochrome.png', size: 432 },   // themed icon layer
  { src: 'ic_full.svg', dest: 'icon_full_1024.png', size: 1024 },       // image_path for the package
  { src: 'ic_full.svg', dest: 'play_store_512.png', size: 512 },        // Google Play listing icon
];

for (const { src, dest, size } of jobs) {
  const svg = readFileSync(`${out}/src/${src}`);
  const png = new Resvg(svg, { fitTo: { mode: 'width', value: size } }).render().asPng();
  writeFileSync(`${out}/${dest}`, png);
  console.log(`${dest}  ${size}x${size}`);
}
