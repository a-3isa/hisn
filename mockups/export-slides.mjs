import puppeteer from 'puppeteer';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const outDir = path.join(__dirname, 'exported');

const slides = [
  { id: 'slide1', name: 'hisn_store_01_overlay.png' },
  { id: 'slide2', name: 'hisn_store_02_progress.png' },
  { id: 'slide3', name: 'hisn_store_03_apps.png' },
  { id: 'slide4', name: 'hisn_store_04_integration.png' },
  { id: 'slide5', name: 'hisn_store_05_quran.png' },
  { id: 'slide6', name: 'hisn_store_06_final.png' },
  { id: 'slide7', name: 'hisn_store_07_prayer_widget.png' },
];

const WIDTH = 1290;
const HEIGHT = 2796;
const SLIDE_CSS_W = 430;
const SLIDE_CSS_H = 932;
const DPR = WIDTH / SLIDE_CSS_W; // 3x

(async () => {
  const browser = await puppeteer.launch({ headless: true });
  const page = await browser.newPage();
  await page.setViewport({ width: 1920, height: 1080, deviceScaleFactor: DPR });

  console.log('Loading page...');
  await page.goto('http://localhost:8080/appstore-mockups.html', { waitUntil: 'networkidle0', timeout: 30000 });
  await page.waitForSelector('.slide img', { timeout: 10000 });
  await new Promise(r => setTimeout(r, 2000));

  const { mkdir } = await import('fs/promises');
  await mkdir(outDir, { recursive: true });

  for (const s of slides) {
    const el = await page.$(`#${s.id}`);
    if (!el) { console.error(`Slide ${s.id} not found`); continue; }

    const outPath = path.join(outDir, s.name);
    await el.screenshot({ path: outPath, type: 'png', omitBackground: true });
    console.log(`Saved: ${s.name} (${WIDTH}x${HEIGHT})`);
  }

  await browser.close();
  console.log(`\nAll done! Files in: ${outDir}`);
})();
