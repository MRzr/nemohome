// node tools/scenes/icon.js SVG_DIR PNG_DIR: renders the icon SVGs at 1024 px without an alpha channel.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
(async () => {
  const [src, dst] = process.argv.slice(2), b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1024, height: 1024 } });
  for (const f of fs.readdirSync(src).filter(f => f.endsWith('.svg'))) {
    await p.setContent('<style>body{margin:0}svg{display:block}</style>' + fs.readFileSync(path.join(src, f), 'utf8'));
    await p.screenshot({ path: path.join(dst, f.replace('.svg', '.png')) });
  }
  await b.close();
})();
