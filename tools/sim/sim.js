// Fast balance sim with Playwright's fake clock (headless Chrome's --virtual-time-budget stopped working).
// usage: node sim.js <file.html> <runs> [parallel=4] > results.txt   (file = index.html with drv.js injected)
const { chromium } = require('playwright');
const [file, runs = 20, par = 4] = process.argv.slice(2);
(async () => {
  const browser = await chromium.launch();
  let next = 0;
  async function worker() {
    while (next < +runs) {
      next++;
      const ctx = await browser.newContext();
      const page = await ctx.newPage();
      await page.clock.install();
      await page.goto('file://' + require('path').resolve(file));
      let log = null;
      for (let i = 0; i < 4000 && !log; i++) {
        await page.clock.runFor(5000);
        log = await page.evaluate(() => document.documentElement.getAttribute('data-log') || document.documentElement.getAttribute('data-err'));
      }
      console.log(log || 'TIMEOUT');
      await ctx.close();
    }
  }
  await Promise.all(Array.from({ length: +par }, worker));
  await browser.close();
})();
