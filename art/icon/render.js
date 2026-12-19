const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const svg = fs.readFileSync(process.argv[2], 'utf8');
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 512, height: 512 } });
  await p.setContent(`<html><body style="margin:0">${svg.replace('<svg ', '<svg width="512" height="512" ')}</body></html>`);
  await p.screenshot({ path: process.argv[3], clip: { x: 0, y: 0, width: 512, height: 512 } });
  await b.close();
})();
