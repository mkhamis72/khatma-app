// Renders the app icon PNGs from assets/branding/icon-foreground.svg.
// Usage: node tool/render_icons.js <repo root>   (needs Playwright + Chromium)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const fg = fs.readFileSync(path.join(root, 'assets/branding/icon-foreground.svg'), 'utf8');
const inner = fg.replace(/^[\s\S]*?<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '');
const font = fs.readFileSync(path.join(root, 'assets/fonts/UthmanicHafs-v3.0.ttf')).toString('base64');
const bg = '#2E8A60'; // keep in sync with res/values/ic_launcher_background.xml
// Full icons show the mark at 1.22x; the adaptive foreground shrinks it so
// that what shows through the launcher's mask (72 of 108) looks the same.
const FULL = 1.22, ADAPTIVE = FULL * 72 / 108;
const svg = (zoom, background, rounded) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="100%" height="100%">
  ${background ? `<rect width="108" height="108" rx="${rounded ? 24 : 0}" fill="${bg}"/>` : ''}
  <g transform="translate(54 54) scale(${zoom}) translate(-54 -54)">${inner}</g></svg>`;
const jobs = [];
const res = path.join(root, 'android/app/src/main/res');
for (const [d, s] of [['mdpi', 48], ['hdpi', 72], ['xhdpi', 96], ['xxhdpi', 144], ['xxxhdpi', 192]]) {
  jobs.push([svg(FULL, true, true), s, `${res}/mipmap-${d}/ic_launcher.png`]);
  jobs.push([svg(ADAPTIVE, false), s * 2.25, `${res}/mipmap-${d}/ic_launcher_foreground.png`]);
}
jobs.push([svg(FULL, true, true), 192, `${root}/web/icons/Icon-192.png`]);
jobs.push([svg(FULL, true, true), 512, `${root}/web/icons/Icon-512.png`]);
jobs.push([svg(ADAPTIVE, true, false), 192, `${root}/web/icons/Icon-maskable-192.png`]);
jobs.push([svg(ADAPTIVE, true, false), 512, `${root}/web/icons/Icon-maskable-512.png`]);
jobs.push([svg(FULL, true, true), 32, `${root}/web/favicon.png`]);
jobs.push([svg(FULL, true, false), 512, `${root}/docs/store/icon-512.png`]);
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const [content, size, out] of jobs) {
    fs.mkdirSync(path.dirname(out), { recursive: true });
    await page.setViewportSize({ width: size, height: size });
    await page.setContent(`<html><head><style>
      @font-face { font-family: Hafs; src: url(data:font/ttf;base64,${font}); }
      body { margin: 0; background: transparent; }</style></head>
      <body><div id="i" style="width:${size}px;height:${size}px">${content}</div></body></html>`);
    await page.evaluate(() => document.fonts.ready);
    await page.locator('#i').screenshot({ path: out, omitBackground: true });
  }
  await browser.close();
})();
