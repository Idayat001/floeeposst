// Renders every 3D object of Floe Post (DESIGN_LANGUAGE §7) in headless
// Chromium with three.js and writes raw render passes as PNG.
//
// Nothing is fetched from the network: three.js and Playwright come from a
// local npm install OUTSIDE the project (a scratch folder), and this script
// serves the three.js build, the scene code and the bundled font to the page
// itself.
//
// Re-run (from the project folder):
//   1. once, in any scratch folder:  npm init -y && npm install three playwright
//      (Playwright's Chromium must be installed: npx playwright install chromium)
//   2. node tool/render3d/render.mjs --deps <scratch folder> --out <raw folder> [--only <prefix>]
//   3. python tool/make_art.py --raw <raw folder>
//
// Each job (see jobs.mjs) produces <raw>/<name>.png (lit colour pass, RGBA)
// and, for tintable objects, <raw>/<name>__id_<part>.png (the same scene with
// only <part> white and everything else black), so masks align exactly.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { jobs } from './jobs.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..', '..');
const arg = (k, d) => {
  const i = process.argv.indexOf(k);
  return i > 0 ? process.argv[i + 1] : d;
};
const deps = arg('--deps');
const out = arg('--out');
const only = arg('--only', '');
if (!deps || !out) {
  console.error('usage: node tool/render3d/render.mjs --deps <npm folder with three+playwright> --out <raw folder> [--only prefix]');
  process.exit(2);
}
mkdirSync(out, { recursive: true });
const req = createRequire(join(resolve(deps), 'package.json'));
const { chromium } = req('playwright');
const threeDir = join(resolve(deps), 'node_modules', 'three');

const types = { '.js': 'text/javascript', '.html': 'text/html', '.ttf': 'font/ttf' };
const serve = (route, file) => {
  const ext = file.slice(file.lastIndexOf('.'));
  route.fulfill({ status: 200, contentType: types[ext] || 'application/octet-stream', body: readFileSync(file) });
};

const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage();
page.on('console', (m) => console.log('[page]', m.text()));
page.on('pageerror', (e) => console.error('[page error]', e.message));
await page.route('http://r3d.local/**', (route) => {
  const p = new URL(route.request().url()).pathname;
  if (p === '/') return serve(route, join(here, 'page.html'));
  if (p.startsWith('/three/')) return serve(route, join(threeDir, 'build', p.slice(7)));
  if (p.startsWith('/addons/')) return serve(route, join(threeDir, 'examples', 'jsm', p.slice(8)));
  if (p === '/font.ttf') return serve(route, join(root, 'assets', 'fonts', 'AsapCondensed-Bold.ttf'));
  return serve(route, join(here, p.slice(1)));
});
await page.goto('http://r3d.local/');
await page.waitForFunction(() => window.ready === true, null, { timeout: 60000 });

let n = 0;
for (const job of jobs) {
  if (only && !job.name.startsWith(only)) continue;
  const passes = await page.evaluate((j) => window.renderJob(j), job);
  for (const [suffix, url] of Object.entries(passes)) {
    const file = join(out, job.name + suffix + '.png');
    writeFileSync(file, Buffer.from(url.split(',')[1], 'base64'));
    n++;
  }
  process.stdout.write('.');
}
console.log(`\nwrote ${n} passes to ${out}`);
await browser.close();
