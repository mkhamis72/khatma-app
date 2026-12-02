// Renders the user guide PDF (served with the web version, linked from
// Settings) from docs/user-guide/guide.html.
// Usage: node tool/render_guide.js <repo root>   (needs Playwright + Chromium)
const { chromium } = require('playwright');
const path = require('path');
const root = path.resolve(process.argv[2]);
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto('file://' + path.join(root, 'docs/user-guide/guide.html'));
  await page.evaluate(() => document.fonts.ready);
  await page.pdf({
    path: path.join(root, 'web/guide.pdf'),
    printBackground: true,
    preferCSSPageSize: true,
  });
  await browser.close();
})();
