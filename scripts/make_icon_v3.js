#!/usr/bin/env node
/* Render the Koke app icon from the live mascot artwork.
   Usage: node scripts/make_icon_v3.js   (then run scripts/build_iconset_v3.py) */
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');
let chromium;
try { ({ chromium } = require('playwright-core')); }
catch (e) {
  if (!process.env.PLAYWRIGHT_CORE_PATH) {
    throw new Error('Install playwright-core, or set PLAYWRIGHT_CORE_PATH to its folder.');
  }
  ({ chromium } = require(process.env.PLAYWRIGHT_CORE_PATH));
}

(async () => {
  const root = path.resolve(__dirname, '..');
  const index = path.join(root, 'Resources', 'index.html');
  const browser = await chromium.launch({ headless: true, executablePath: process.env.CHROME_PATH || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' });
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  await page.goto('file://' + index);
  await page.waitForTimeout(350);
  const svg = await page.evaluate(() => document.querySelector('#kokeMascot svg').outerHTML);
  const html = `<!doctype html><html><head><style>
    *{box-sizing:border-box} html,body{margin:0;width:1024px;height:1024px;background:transparent}
    .tile{position:absolute;left:72px;top:72px;width:880px;height:880px;border-radius:204px;overflow:hidden;
      background:
        radial-gradient(560px 460px at 24% 8%, rgba(255,255,255,.95), rgba(255,255,255,0) 62%),
        radial-gradient(520px 500px at 86% 96%, rgba(126,170,96,.20), rgba(126,170,96,0) 64%),
        linear-gradient(152deg,#FAF6EC 0%,#F0E9D8 56%,#E7EEDB 100%);
      box-shadow:0 46px 80px rgba(32,42,28,.26), inset 0 2px 0 rgba(255,255,255,.9), inset 0 -10px 24px rgba(88,96,68,.08);
      border:2px solid rgba(255,255,255,.65);
      display:grid;place-items:center;
    }
    .tile::before{content:"";position:absolute;width:620px;height:620px;border-radius:50%;border:2px solid rgba(72,104,66,.13);left:130px;top:122px}
    .tile::after{content:"";position:absolute;inset:0;opacity:.055;mix-blend-mode:multiply;
      background-image:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='160' height='160'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.86' numOctaves='2' stitchTiles='stitch'/%3E%3C/filter%3E%3Crect width='100%25' height='100%25' filter='url(%23n)' opacity='.65'/%3E%3C/svg%3E");}
    .hero{position:relative;z-index:2;width:700px;height:662px;margin-top:26px;filter:drop-shadow(0 30px 30px rgba(10,48,36,.26))}
    .hero svg{width:100%;height:100%;display:block;overflow:visible}
    .sparkle{position:absolute;z-index:3;color:#D6503A}
    .sparkle.a{left:158px;top:150px;width:54px;height:54px;opacity:.9}
    .sparkle.b{right:150px;top:214px;width:30px;height:30px;opacity:.62}
  </style></head><body>
    <div class="tile">
      <div class="hero">${svg}</div>
      <svg class="sparkle a" viewBox="0 0 24 24" fill="currentColor"><path d="M12 1.8c.6 5.4 2.9 7.7 8.3 8.3v3.2c-5.4.6-7.7 2.9-8.3 8.3h-3.2c-.6-5.4-2.9-7.7-8.3-8.3v-3.2c5.4-.6 7.7-2.9 8.3-8.3Z"/></svg>
      <svg class="sparkle b" viewBox="0 0 24 24" fill="currentColor"><path d="M12 1.8c.6 5.4 2.9 7.7 8.3 8.3v3.2c-5.4.6-7.7 2.9-8.3 8.3h-3.2c-.6-5.4-2.9-7.7-8.3-8.3v-3.2c5.4-.6 7.7-2.9 8.3-8.3Z"/></svg>
    </div>
  </body></html>`;
  await page.setContent(html);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(250);
  const outDir = path.join(root, 'Resources', 'IconSources');
  fs.mkdirSync(outDir, { recursive: true });
  const master = path.join(outDir, 'koke-master-1024.png');
  await page.screenshot({ path: master, omitBackground: true, type: 'png' });
  console.log('wrote', master);
  await browser.close();
})().catch(e => { console.error(e); process.exit(1); });
