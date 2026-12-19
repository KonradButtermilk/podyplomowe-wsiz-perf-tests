import fs from 'node:fs';
import path from 'node:path';
import puppeteer from 'puppeteer-core';
import { harFromMessages } from 'chrome-har';
import { VIEWS, viewUrl } from '../settings.js';
import { locateBrowser, HEADLESS_FLAGS } from '../utils/browser.js';
import { DATA_DIR, delay, mkdirp, saveCsv, saveJson } from '../utils/io.js';

const FIRST_PARTY = 'podyplomowe.wsiz.edu.pl';

function normProto(p) {
  const s = String(p ?? '').toLowerCase();
  if (s.includes('h3') || s.includes('quic')) return 'h3';
  if (s.includes('h2') || s === 'http/2.0') return 'h2';
  if (s.includes('http/1')) return 'http/1.1';
  return 'other';
}

export default async function runInspect() {
  const outDir = path.join(DATA_DIR, 'siec-har');
  mkdirp(outDir);

  const browser = await puppeteer.launch({ executablePath: locateBrowser(), headless: true, args: HEADLESS_FLAGS });
  const report = { generatedAt: new Date().toISOString(), pages: {} };
  const csvRows = [];

  try {
    for (const v of VIEWS) {
      const tab = await browser.newPage();
      await tab.setCacheEnabled(false);
      await tab.setViewport({ width: 1350, height: 940 });
      const cdp = await tab.createCDPSession();
      const events = [];
      const reqs = new Map();

      await cdp.send('Network.enable');
      await cdp.send('Page.enable');
      for (const name of [
        'Page.frameStartedLoading', 'Page.loadEventFired', 'Network.requestWillBeSent',
        'Network.responseReceived', 'Network.dataReceived', 'Network.loadingFinished',
      ]) {
        cdp.on(name, (params) => {
          events.push({ method: name, params });
          if (name === 'Network.requestWillBeSent') {
            reqs.set(params.requestId, { url: params.request.url, type: params.type ?? 'Other', status: 0, protocol: '', headers: {}, bytes: 0, mimeType: '' });
          } else if (name === 'Network.responseReceived') {
            const rec = reqs.get(params.requestId);
            if (!rec) return;
            rec.status = params.response.status;
            rec.protocol = params.response.protocol;
            rec.mimeType = params.response.mimeType;
            rec.type = params.type ?? rec.type;
            rec.headers = Object.fromEntries(Object.entries(params.response.headers ?? {}).map(([k, val]) => [k.toLowerCase(), String(val)]));
          } else if (name === 'Network.loadingFinished') {
            const rec = reqs.get(params.requestId);
            if (rec) rec.bytes = params.encodedDataLength ?? 0;
          }
        });
      }

      await tab.goto(viewUrl(v), { waitUntil: 'networkidle2', timeout: 60000 }).catch(() => {});
      await delay(600);
      const before = [...reqs.values()].filter((r) => !r.url.startsWith('data:'));
      await tab.evaluate(async () => {
        for (let y = 0; y < Math.min(document.body.scrollHeight, 24000); y += 600) {
          window.scrollTo(0, y);
          await new Promise((r) => setTimeout(r, 100));
        }
        window.scrollTo(0, 0);
      });
      await delay(1000);

      fs.writeFileSync(path.join(outDir, `${v.id}.har`), JSON.stringify(harFromMessages(events)), 'utf8');
      const dom = await tab.evaluate(() => ({
        domNodes: document.querySelectorAll('*').length,
        imgCount: document.querySelectorAll('img').length,
      }));
      await tab.close();

      const all = [...reqs.values()].filter((r) => !r.url.startsWith('data:'));
      const proto = { 'http/1.1': 0, h2: 0, h3: 0, other: 0 };
      const byTypeBytes = {};
      let broken = 0;
      let docHeaders = {};
      for (const r of all) {
        proto[normProto(r.protocol)]++;
        byTypeBytes[r.type] = (byTypeBytes[r.type] ?? 0) + r.bytes;
        if (r.status >= 400 || r.status === 0) broken++;
        if (r.type === 'Document' && r.status === 200 && r.url.includes(FIRST_PARTY) && !Object.keys(docHeaders).length) docHeaders = r.headers;
        csvRows.push({ page: v.id, url: r.url.slice(0, 200), type: r.type, status: r.status, protocol: normProto(r.protocol), bytes: r.bytes });
      }
      report.pages[v.id] = {
        id: v.id,
        label: v.name,
        path: v.path,
        requestsBeforeScroll: before.length,
        requestsAfterScroll: all.length,
        bytesBeforeScroll: before.reduce((a, r) => a + r.bytes, 0),
        bytesAfterScroll: all.reduce((a, r) => a + r.bytes, 0),
        byProtocol: proto,
        byTypeBytes,
        brokenRequestsCount: broken,
        dom,
        securityHeaders: {
          hsts: docHeaders['strict-transport-security'] ?? null,
          csp: docHeaders['content-security-policy'] ?? null,
          xFrameOptions: docHeaders['x-frame-options'] ?? null,
          xContentTypeOptions: docHeaders['x-content-type-options'] ?? null,
          referrerPolicy: docHeaders['referrer-policy'] ?? null,
          permissionsPolicy: docHeaders['permissions-policy'] ?? null,
        },
      };
      console.log(`  Inspekcja ${v.id}: ${all.length} żądań, ${dom.domNodes} węzłów DOM, błędy=${broken}`);
    }
  } finally {
    await browser.close();
  }

  saveJson(path.join(outDir, 'inspekcja-http.json'), report);
  saveCsv(path.join(outDir, 'zasoby-sieciowe.csv'), ['page', 'url', 'type', 'status', 'protocol', 'bytes'], csvRows);
}
