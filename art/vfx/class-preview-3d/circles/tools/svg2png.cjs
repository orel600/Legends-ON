// node svg2png.cjs <svgdir> <outdir> <px> : renders each svg to a white-on-transparent png
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
(async () => { const [src, out, px] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true }); const N = +px || 2048;
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: N, height: N } });
  for (const f of fs.readdirSync(src).filter(f => f.endsWith('.svg')).sort()) {
    const svg = fs.readFileSync(path.join(src, f), 'utf8').replace(/width="\d+" height="\d+"/, `width="${N}" height="${N}"`);
    await p.setContent(`<html><head><style>html,body{margin:0;background:transparent}</style></head><body>${svg}</body></html>`);
    await p.screenshot({ path: path.join(out, f.replace('.svg', '.png')), omitBackground: true, clip: { x: 0, y: 0, width: N, height: N } }) }
  await b.close() })();
