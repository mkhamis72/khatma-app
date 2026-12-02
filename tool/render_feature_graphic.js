// Renders the Google Play feature graphic (1024x500) to
// docs/store/feature-graphic.png. Usage: node tool/render_feature_graphic.js <repo root>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const root = path.resolve(process.argv[2]);
const b64 = (f) => fs.readFileSync(path.join(root, f)).toString('base64');
const html = `<html dir="rtl"><head><style>
@font-face { font-family: Naskh; font-weight: bold; src: url(data:font/ttf;base64,${b64('assets/fonts/NotoNaskhArabic-Bold.ttf')}); }
@font-face { font-family: Naskh; src: url(data:font/ttf;base64,${b64('assets/fonts/NotoNaskhArabic-Regular.ttf')}); }
body { margin: 0; }
#g { width: 1024px; height: 500px; background: linear-gradient(135deg, #2E8A60, #1E6B4E);
     display: flex; align-items: center; justify-content: center; gap: 56px; font-family: Naskh; color: #fff; }
img { width: 260px; height: 260px; border-radius: 56px; box-shadow: 0 12px 40px rgba(0,0,0,.25); }
h1 { font-size: 92px; margin: 0; line-height: 1.2; }
p { font-size: 34px; margin: 8px 0 0; color: #F3E2B0; }
</style></head><body><div id="g">
<img src="data:image/png;base64,${b64('docs/store/icon-512.png')}">
<div><h1>ختمة</h1><p>اختم القرآن لوحدك أو مع عيلتك وأصحابك</p></div>
</div></body></html>`;
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 500 } });
  await page.setContent(html);
  await page.evaluate(() => document.fonts.ready);
  await page.locator('#g').screenshot({ path: path.join(root, 'docs/store/feature-graphic.png') });
  await browser.close();
})();
