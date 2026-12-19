import path from 'node:path';
import puppeteer from 'puppeteer-core';
import { SITE_ORIGIN } from '../settings.js';
import { locateBrowser, HEADLESS_FLAGS } from '../utils/browser.js';
import { DATA_DIR, delay, mkdirp, roundTo, saveJson } from '../utils/io.js';

async function timedCase(id, title, target, fn) {
  const t0 = performance.now();
  try {
    const detail = await fn();
    return {
      id,
      title,
      target,
      status: detail.passed ? 'PASS' : 'FAIL',
      durationMs: roundTo(performance.now() - t0, 0),
      evidence: detail.evidence,
    };
  } catch (err) {
    return {
      id,
      title,
      target,
      status: 'ERROR',
      durationMs: roundTo(performance.now() - t0, 0),
      evidence: err.message,
    };
  }
}

export default async function runE2e() {
  const outDir = path.join(DATA_DIR, 'e2e');
  mkdirp(outDir);
  console.log('=== Uruchamianie testów funkcjonalnych E2E (TC-01..TC-06) ===');

  const browser = await puppeteer.launch({ executablePath: locateBrowser(), headless: true, args: HEADLESS_FLAGS });
  const cases = [];

  try {
    // TF-1: Mobilne Mega Menu
    cases.push(
      await timedCase('TF-1', 'Przełączanie menu mobilnego (Mega Menu)', '/', async () => {
        const page = await browser.newPage();
        await page.setViewport({ width: 412, height: 823, isMobile: true, hasTouch: true });
        await page.goto(`${SITE_ORIGIN}/`, { waitUntil: 'domcontentloaded', timeout: 30000 });
        await delay(500);
        const btn = await page.$('button[aria-controls="mega-menu-main_menu"]');
        if (!btn) {
          await page.close();
          return { passed: false, evidence: 'Nie znaleziono przycisku menu mobilnego' };
        }
        const before = await page.evaluate((el) => el.getAttribute('aria-expanded'), btn);
        await btn.click();
        await delay(300);
        const after = await page.evaluate((el) => el.getAttribute('aria-expanded'), btn);
        await page.close();
        return { passed: before !== after, evidence: `aria-expanded: ${before} -> ${after}` };
      }),
    );

    // TF-2: Filtrowanie AJAX katalogu kierunków A-Z
    cases.push(
      await timedCase('TF-2', 'Filtrowanie katalogu A-Z (Toolset AJAX)', '/studia-podyplomowe-lista-a-z/', async () => {
        const page = await browser.newPage();
        await page.setViewport({ width: 1350, height: 940 });
        await page.goto(`${SITE_ORIGIN}/studia-podyplomowe-lista-a-z/`, { waitUntil: 'networkidle2', timeout: 45000 });
        const result = await page.evaluate(async () => {
          const sel = document.querySelector('#wpv-kategoria-studiow-v1');
          const countLinks = () => document.querySelectorAll('a[href*="/studia-podyplomowe/"]').length;
          if (!sel) return { ok: false, msg: 'Brak pola select #wpv-kategoria-studiow-v1' };
          const before = countLinks();
          const itOpt = [...sel.options].find((o) => /informatyk/i.test(o.textContent || '') || /informatyk/i.test(o.value || ''));
          if (!itOpt) return { ok: false, msg: 'Brak opcji Informatyka w filtrze' };
          sel.value = itOpt.value;
          sel.dispatchEvent(new Event('change', { bubbles: true }));
          await new Promise((r) => setTimeout(r, 2200));
          const after = countLinks();
          return { ok: after > 0 && after <= before, msg: `Opcja="${itOpt.textContent.trim()}", linki kierunków: ${before} -> ${after}` };
        });
        await page.close();
        return { passed: result.ok, evidence: result.msg };
      }),
    );

    // TF-3: Wyszukiwarka pełnotekstowa
    cases.push(
      await timedCase('TF-3', 'Wyszukiwarka serwisowa (?s=informatyka)', '/?s=informatyka', async () => {
        const page = await browser.newPage();
        const resp = await page.goto(`${SITE_ORIGIN}/?s=informatyka`, { waitUntil: 'domcontentloaded', timeout: 30000 });
        const info = await page.evaluate(() => {
          const items = document.querySelectorAll('article, .search-entry, .search-results a').length;
          return { items, title: document.title };
        });
        await page.close();
        return { passed: resp?.status() === 200 && info.items > 0, evidence: `HTTP ${resp?.status()}, znalezione elementy: ${info.items}` };
      }),
    );

    // TF-4: Rozwijanie programu na karcie kierunku
    cases.push(
      await timedCase('TF-4', 'Rozwinięcie programu studiów (akordeon)', '/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/', async () => {
        const page = await browser.newPage();
        await page.setViewport({ width: 1350, height: 940 });
        await page.goto(`${SITE_ORIGIN}/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/`, { waitUntil: 'networkidle2', timeout: 45000 });
        const btn = await page.$('button[data-target="#container_program"]');
        if (!btn) {
          await page.close();
          return { passed: false, evidence: 'Brak przycisku button[data-target="#container_program"]' };
        }
        const before = await page.evaluate(() => {
          const c = document.querySelector('#container_program');
          return c ? { h: Math.round(c.getBoundingClientRect().height), cls: c.className } : null;
        });
        await btn.evaluate((el) => el.scrollIntoView({ block: 'center' }));
        await btn.click();
        await delay(700);
        const after = await page.evaluate(() => {
          const c = document.querySelector('#container_program');
          return c ? { h: Math.round(c.getBoundingClientRect().height), cls: c.className } : null;
        });
        await page.close();
        const expanded = after && before && (after.h > before.h || (after.cls.includes('in') && !before.cls.includes('in')) || (after.cls.includes('show') && !before.cls.includes('show')));
        return { passed: Boolean(expanded), evidence: `wysokość #container_program: ${before?.h ?? 0} px -> ${after?.h ?? 0} px` };
      }),
    );

    // TF-5: Integralność obrazów na stronie głównej (brak HTTP 404)
    cases.push(
      await timedCase('TF-5', 'Integralność osadzonych obrazów (brak 404)', '/', async () => {
        const page = await browser.newPage();
        await page.setViewport({ width: 1350, height: 940 });
        const badImgs = [];
        page.on('response', (res) => {
          if (res.request().resourceType() === 'image' && res.status() >= 400) {
            badImgs.push(`${res.status()} ${res.url().replace(SITE_ORIGIN, '')}`);
          }
        });
        await page.goto(`${SITE_ORIGIN}/`, { waitUntil: 'networkidle2', timeout: 45000 });
        await page.close();
        return {
          passed: badImgs.length === 0,
          evidence: badImgs.length ? `Błędne obrazy (${badImgs.length}): ${badImgs.slice(0, 4).join('; ')}` : 'Wszystkie obrazy zwróciły HTTP 2xx/3xx',
        };
      }),
    );

    // TF-6: Nagłówki bezpieczeństwa HTTP na dokumencie głównym
    cases.push(
      await timedCase('TF-6', 'Obecność nagłówków bezpieczeństwa HTTP', '/', async () => {
        const page = await browser.newPage();
        const resp = await page.goto(`${SITE_ORIGIN}/`, { waitUntil: 'domcontentloaded', timeout: 30000 });
        const h = resp?.headers() ?? {};
        const req = ['strict-transport-security', 'x-content-type-options', 'x-frame-options', 'content-security-policy'];
        const missing = req.filter((k) => !h[k]);
        await page.close();
        return {
          passed: missing.length === 0,
          evidence: missing.length ? `Brakujące nagłówki (${missing.length}/4): ${missing.join(', ')}` : 'Wszystkie wymagane nagłówki obecne',
        };
      }),
    );
  } finally {
    await browser.close();
  }

  const out = {
    executedAt: new Date().toISOString(),
    targetOrigin: SITE_ORIGIN,
    totals: {
      total: cases.length,
      pass: cases.filter((c) => c.status === 'PASS').length,
      fail: cases.filter((c) => c.status === 'FAIL').length,
      error: cases.filter((c) => c.status === 'ERROR').length,
    },
    cases,
  };
  saveJson(path.join(outDir, 'testy-funkcjonalne.json'), out);
  for (const c of cases) {
    console.log(`  ${c.id} [${c.status}] (${c.durationMs} ms) ${c.title} -> ${c.evidence}`);
  }
}
