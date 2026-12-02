// Renders the app icon PNGs from assets/branding/icon-foreground.svg.
// Usage: node tool/render_icons.js <repo root>   (needs Playwright + Chromium)
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const fg = fs.readFileSync(path.join(root, 'assets/branding/icon-foreground.svg'), 'utf8');
const inner = fg.replace(/^[\s\S]*?<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '');
const bg = '#1E6B4E';
// full: square background (optionally rounded) + foreground scaled up a bit.
const full = (rounded, zoom) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">
  <rect width="108" height="108" rx="${rounded ? 24 : 0}" fill="${bg}"/>
  <g transform="translate(54 54) scale(${zoom}) translate(-54 -56)">${inner}</g></svg>`;
const jobs = [];
const res = path.join(root, 'android/app/src/main/res');
for (const [d, s] of [['mdpi', 48], ['hdpi', 72], ['xhdpi', 96], ['xxhdpi', 144], ['xxxhdpi', 192]]) {
  jobs.push([full(true, 1.35), s, `${res}/mipmap-${d}/ic_launcher.png`]);
  jobs.push([fg, s * 2.25, `${res}/mipmap-${d}/ic_launcher_foreground.png`]);
}
jobs.push([full(true, 1.35), 192, `${root}/web/icons/Icon-192.png`]);
jobs.push([full(true, 1.35), 512, `${root}/web/icons/Icon-512.png`]);
jobs.push([full(false, 1.0), 192, `${root}/web/icons/Icon-maskable-192.png`]);
jobs.push([full(false, 1.0), 512, `${root}/web/icons/Icon-maskable-512.png`]);
jobs.push([full(true, 1.35), 32, `${root}/web/favicon.png`]);
jobs.push([full(false, 1.35), 512, `${root}/docs/store/icon-512.png`]);
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const [svg, size, out] of jobs) {
    fs.mkdirSync(path.dirname(out), { recursive: true });
    await page.setViewportSize({ width: size, height: size });
    await page.setContent(`<html><body style="margin:0;background:transparent">
      <img src="data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}" width="${size}" height="${size}"></body></html>`);
    await page.locator('img').screenshot({ path: out, omitBackground: true });
  }
  await browser.close();
})();
