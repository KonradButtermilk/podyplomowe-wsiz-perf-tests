import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import lighthouse from 'lighthouse';
import * as constants from 'lighthouse/core/config/constants.js';
import { ReportGenerator } from 'lighthouse/report/generator/report-generator.js';
import { VIEWS, PROFILES, viewUrl } from '../settings.js';
import { startBrowser } from '../utils/browser.js';
import { DATA_DIR, delay, hasFile, mkdirp, readJson, roundTo, calcStats, saveCsv, saveJson } from '../utils/io.js';

function pickResource(lhr, kind) {
  const list = lhr.audits?.['resource-summary']?.details?.items ?? [];
  const item = list.find((r) => r.resourceType === kind);
  return { bytes: item?.transferSize ?? 0, count: item?.requestCount ?? 0 };
}

function readLcpPhases(lhr) {
  const legacy = lhr.audits?.['largest-contentful-paint-element']?.details?.items ?? [];
  for (const block of legacy) {
    if (!Array.isArray(block.items)) continue;
    const rows = block.items.filter((x) => x.timing !== undefined);
    if (!rows.length) continue;
    const pick = (re) => roundTo(rows.find((x) => re.test(String(x.phase ?? '')))?.timing ?? null, 1);
    return {
      ttfb: pick(/ttfb|first byte/i),
      loadDelay: pick(/load delay/i),
      loadTime: pick(/load time|duration/i),
      renderDelay: pick(/render delay/i),
    };
  }
  return { ttfb: null, loadDelay: null, loadTime: null, renderDelay: null };
}

function extractLhr(lhr) {
  const a = lhr.audits ?? {};
  const tot = pickResource(lhr, 'total');
  const node = (a['largest-contentful-paint-element']?.details?.items ?? []).flatMap((i) => i.items ?? []).find((x) => x.node)?.node;
  return {
    score: lhr.categories?.performance?.score != null ? roundTo(lhr.categories.performance.score * 100, 0) : null,
    fcp: roundTo(a['first-contentful-paint']?.numericValue, 0),
    lcp: roundTo(a['largest-contentful-paint']?.numericValue, 0),
    tbt: roundTo(a['total-blocking-time']?.numericValue, 0),
    cls: a['cumulative-layout-shift']?.numericValue != null ? roundTo(a['cumulative-layout-shift'].numericValue, 4) : null,
    si: roundTo(a['speed-index']?.numericValue, 0),
    ttfb: roundTo(a['server-response-time']?.numericValue, 0),
    totalBytes: tot.bytes,
    documentBytes: pickResource(lhr, 'document').bytes,
    scriptBytes: pickResource(lhr, 'script').bytes,
    imageBytes: pickResource(lhr, 'image').bytes,
    fontBytes: pickResource(lhr, 'font').bytes,
    stylesheetBytes: pickResource(lhr, 'stylesheet').bytes,
    requests: tot.count,
    modernImageSavingsBytes: roundTo(a['modern-image-formats']?.details?.overallSavingsBytes ?? 0, 0),
    unusedJsSavingsBytes: roundTo(a['unused-javascript']?.details?.overallSavingsBytes ?? 0, 0),
    lcpPhases: readLcpPhases(lhr),
    lcpElement: node ? { selector: node.selector ?? null, nodeLabel: node.nodeLabel ?? null } : null,
  };
}

const KEYS = ['score', 'fcp', 'lcp', 'tbt', 'cls', 'si', 'ttfb', 'totalBytes', 'documentBytes', 'scriptBytes', 'imageBytes', 'fontBytes', 'stylesheetBytes', 'requests'];

function aggregateAll(outDir) {
  const agg = {
    generatedAt: new Date().toISOString(),
    environment: { platform: `${os.platform()} ${os.release()}`, node: process.version, benchmarkIndex: null, lighthouseVersion: null },
    profiles: {},
  };
  const csvRows = [];

  for (const profName of Object.keys(PROFILES)) {
    const pDir = path.join(outDir, profName);
    if (!hasFile(pDir)) continue;
    agg.profiles[profName] = {};

    for (const v of VIEWS) {
      const vDir = path.join(pDir, v.id);
      if (!hasFile(vDir)) continue;
      const files = fs.readdirSync(vDir).filter((f) => /^seria-\d+\.json$/.test(f)).sort();
      if (!files.length) continue;

      const lhrs = files.map((f) => readJson(path.join(vDir, f)));
      const parsed = lhrs.map(extractLhr);
      if (!agg.environment.benchmarkIndex && lhrs[0]?.environment?.benchmarkIndex) {
        agg.environment.benchmarkIndex = roundTo(lhrs[0].environment.benchmarkIndex, 1);
        agg.environment.lighthouseVersion = lhrs[0].lighthouseVersion ?? null;
      }

      const stats = {};
      for (const k of KEYS) stats[k] = calcStats(parsed.map((x) => x[k]), k === 'cls' ? 4 : k === 'score' ? 0 : 1);

      const medLcp = stats.lcp.median;
      let medIdx = 0;
      let best = Infinity;
      parsed.forEach((x, idx) => {
        if (typeof x.lcp === 'number' && typeof medLcp === 'number' && Math.abs(x.lcp - medLcp) < best) {
          best = Math.abs(x.lcp - medLcp);
          medIdx = idx;
        }
      });

      agg.profiles[profName][v.id] = { runs: files.length, stats, medianRun: medIdx + 1, medianMetrics: parsed[medIdx] };
      csvRows.push({
        profile: profName,
        page: v.id,
        label: v.name,
        score: stats.score.median,
        fcpMs: stats.fcp.median,
        lcpMs: stats.lcp.median,
        tbtMs: stats.tbt.median,
        cls: stats.cls.median,
        siMs: stats.si.median,
        ttfbMs: stats.ttfb.median,
        totalKB: stats.totalBytes.median != null ? Math.round(stats.totalBytes.median / 1024) : null,
        requests: stats.requests.median,
      });
    }
  }

  saveJson(path.join(outDir, 'cwv-zbiorcze.json'), agg);
  saveCsv(
    path.join(outDir, 'cwv-tabela.csv'),
    ['profile', 'page', 'label', 'score', 'fcpMs', 'lcpMs', 'tbtMs', 'cls', 'siMs', 'ttfbMs', 'totalKB', 'requests'],
    csvRows,
  );
  console.log(`Zapisano zbiorcze dane Core Web Vitals (${csvRows.length} kombinacji).`);
}

export default async function runCwv(flags = {}) {
  const outDir = path.join(DATA_DIR, 'lighthouse');
  mkdirp(outDir);
  if (flags['aggregate-only']) {
    aggregateAll(outDir);
    return;
  }

  const runs = Number(flags.runs ?? 3);
  const pauseMs = Number(flags.pause ?? 500);
  const resume = Boolean(flags.resume);
  const selectedProfiles = flags.profiles ? String(flags.profiles).split(',') : Object.keys(PROFILES);

  for (const profName of selectedProfiles) {
    const prof = PROFILES[profName];
    if (!prof) throw new Error(`Nieznany profil: ${profName}`);
    const browser = await startBrowser();
    try {
      for (const v of VIEWS) {
        const vDir = path.join(outDir, profName, v.id);
        mkdirp(vDir);
        const lhrs = [];
        for (let i = 1; i <= runs; i++) {
          const outFile = path.join(vDir, `seria-${i}.json`);
          if (resume && hasFile(outFile)) {
            lhrs.push(readJson(outFile));
            continue;
          }
          const target = prof.skipServerCache ? `${viewUrl(v)}?nocache=${Date.now()}_${i}` : viewUrl(v);
          const baseSettings = { ...prof.settings, onlyCategories: ['performance'] };
          if (baseSettings.formFactor === 'desktop') baseSettings.emulatedUserAgent = constants.userAgents.desktop;
          if (prof.warmCache) {
            await lighthouse(target, { port: browser.port, output: 'json', logLevel: 'error' },
              { extends: 'lighthouse:default', settings: { ...baseSettings, disableStorageReset: false } });
            await delay(300);
          }
          const res = await lighthouse(target, { port: browser.port, output: 'json', logLevel: 'error' },
            { extends: 'lighthouse:default', settings: { ...baseSettings, disableStorageReset: Boolean(prof.warmCache) } });
          saveJson(outFile, res.lhr);
          lhrs.push(res.lhr);
          console.log(`  [${profName}] ${v.id} #${i}: Score=${Math.round((res.lhr.categories.performance.score ?? 0) * 100)}`);
          if (pauseMs > 0) await delay(pauseMs);
        }
        if (lhrs.length) {
          const html = ReportGenerator.generateReport(lhrs[Math.floor(lhrs.length / 2)], 'html');
          fs.writeFileSync(path.join(vDir, 'raport.html'), html, 'utf8');
        }
      }
    } finally {
      await browser.kill();
    }
  }
  if (!flags['no-aggregate']) aggregateAll(outDir);
}
