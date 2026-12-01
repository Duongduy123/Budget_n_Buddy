// Runner for test/web/exact_number_web_entry.dart (compiled Flutter Web regression).
//
//   node run_exact_number_web.js <url-of-local-static-host> [expectedChecks=24] [timeoutMs=120000]
//
// Requires puppeteer-core (resolve through NODE_PATH) and an installed Chrome
// (CHROME_PATH, default: Windows Google Chrome). Exit status:
//   0  every check passed and the expected count was reached
//   1  a check failed, wrong count, page error, wrong platform or a non-local request
//   2  timeout (the run never produced its RESULT line)
// A successful process exit alone is never evidence: the full PASS/FAIL console
// lines are printed and must be retained with it.
const puppeteer = require('puppeteer-core');

const url = process.argv[2];
const expected = Number(process.argv[3] || 24);
const timeoutMs = Number(process.argv[4] || 120000);
if (!url) {
  console.error('usage: node run_exact_number_web.js <url> [expected] [timeoutMs]');
  process.exit(1);
}
const host = new URL(url).host;
const chrome = process.env.CHROME_PATH || 'C:/Program Files/Google/Chrome/Application/chrome.exe';

(async () => {
  const browser = await puppeteer.launch({ executablePath: chrome, headless: 'new', args: ['--no-sandbox'] });
  const page = await browser.newPage();
  const lines = [];
  const foreign = [];
  const pageErrors = [];
  page.on('console', (m) => {
    const t = m.text();
    if (t.includes('[web-test]')) {
      lines.push(t);
      console.log(t);
    }
  });
  page.on('pageerror', (e) => pageErrors.push(String(e.message).slice(0, 300)));
  page.on('request', (r) => {
    const u = new URL(r.url());
    if (u.protocol.startsWith('http') && u.host !== host) foreign.push(`${r.method()} ${r.url()}`);
  });
  await page.goto(url, { waitUntil: 'load' });
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs && !lines.some((l) => l.includes('RESULT'))) {
    await new Promise((r) => setTimeout(r, 500));
  }
  await browser.close();

  const failLines = lines.filter((l) => l.includes(' FAIL '));
  const passCount = lines.filter((l) => l.includes(' PASS ')).length;
  const summary = lines.find((l) => l.includes('SUMMARY'));
  const finished = lines.some((l) => l.includes('RESULT'));
  console.log(`RUNNER pass=${passCount} fail=${failLines.length} expected=${expected} finished=${finished}`);
  console.log(`RUNNER foreignRequests=${JSON.stringify(foreign)} pageErrors=${JSON.stringify(pageErrors)}`);
  if (!finished) {
    console.log('RUNNER VERDICT: TIMEOUT');
    process.exit(2);
  }
  const ok =
    failLines.length === 0 &&
    passCount === expected &&
    summary && summary.includes(`pass=${expected} fail=0`) &&
    lines.some((l) => l.includes('RESULT OK')) &&
    foreign.length === 0 &&
    pageErrors.length === 0;
  console.log(`RUNNER VERDICT: ${ok ? 'PASS' : 'FAIL'}`);
  process.exit(ok ? 0 : 1);
})().catch((e) => {
  console.error('RUNNER FAIL', e.message);
  process.exit(1);
});
