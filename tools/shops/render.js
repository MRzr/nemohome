// Turns shop logos (SVG/PNG files named lidl.svg, ikea.svg…) into image sets for the loyalty cards.
// Trims the empty edges and fits the logo into 480×288 px on a transparent background.
// Usage: node tools/shops/render.js <folder with logos> NemoHome/Resources/Assets.xcassets
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [src, out] = process.argv.slice(2);
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  for (const file of fs.readdirSync(src).sort()) {
    const ext = path.extname(file).slice(1), key = path.basename(file, '.' + ext);
    if (!['svg', 'png'].includes(ext)) continue;
    const uri = `data:image/${ext === 'svg' ? 'svg+xml' : 'png'};base64,` + fs.readFileSync(path.join(src, file)).toString('base64');
    const png = await page.evaluate(async uri => {
      const img = new Image(); img.src = uri; await img.decode();
      const big = 1600, ratio = img.naturalWidth / img.naturalHeight || 1;
      const a = document.createElement('canvas');
      a.width = ratio >= 1 ? big : Math.round(big * ratio); a.height = ratio >= 1 ? Math.round(big / ratio) : big;
      const g = a.getContext('2d', { willReadFrequently: true }); g.drawImage(img, 0, 0, a.width, a.height);
      const d = g.getImageData(0, 0, a.width, a.height).data;
      let x0 = a.width, y0 = a.height, x1 = -1, y1 = -1;
      for (let y = 0; y < a.height; y++) for (let x = 0; x < a.width; x++) {
        const i = (y * a.width + x) * 4;
        if (d[i + 3] < 8 || (d[i] > 250 && d[i + 1] > 250 && d[i + 2] > 250)) continue;
        x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
      }
      const w = x1 - x0 + 1, h = y1 - y0 + 1, s = Math.min(480 / w, 288 / h);
      const b = document.createElement('canvas'); b.width = Math.round(w * s); b.height = Math.round(h * s);
      const c = b.getContext('2d'); c.imageSmoothingQuality = 'high';
      c.drawImage(a, x0, y0, w, h, 0, 0, b.width, b.height);
      return b.toDataURL('image/png').split(',')[1];
    }, uri);
    const dir = path.join(out, `shop-${key}.imageset`);
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, 'logo.png'), Buffer.from(png, 'base64'));
    fs.writeFileSync(path.join(dir, 'Contents.json'), JSON.stringify({
      images: [{ filename: 'logo.png', idiom: 'universal' }], info: { author: 'xcode', version: 1 } }, null, 2) + '\n');
    console.log(key);
  }
  await browser.close();
})();
