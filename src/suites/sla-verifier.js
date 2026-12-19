import fs from 'node:fs';
import path from 'node:path';
import { VIEWS, SLA } from '../settings.js';
import { DATA_DIR, hasFile, mkdirp, readJson, roundTo, saveCsv } from '../utils/io.js';

export default async function runSla() {
  const outDir = path.join(DATA_DIR, 'sla');
  mkdirp(outDir);

  const cwvPath = path.join(DATA_DIR, 'lighthouse', 'cwv-zbiorcze.json');
  const ttfbPath = path.join(DATA_DIR, 'ttfb', 'statystyki-ttfb.json');
  const e2ePath = path.join(DATA_DIR, 'e2e', 'testy-funkcjonalne.json');
  const qualPath = path.join(DATA_DIR, 'jakosc', 'audyt-wcag-seo.json');

  const cwv = hasFile(cwvPath) ? readJson(cwvPath) : null;
  const ttfb = hasFile(ttfbPath) ? readJson(ttfbPath) : null;
  const e2e = hasFile(e2ePath) ? readJson(e2ePath) : null;
  const qual = hasFile(qualPath) ? readJson(qualPath) : null;

  const checks = [];
  if (cwv) {
    for (const prof of ['lte-zimny', 'pc-zimny']) {
      for (const v of VIEWS) {
        const entry = cwv.profiles?.[prof]?.[v.id];
        if (!entry) continue;
        const s = entry.stats;
        const addMetric = (name, val, good, poor, unit) => {
          const status = val <= good ? 'PASS' : val <= poor ? 'WARN' : 'FAIL';
          checks.push({ profile: prof, view: v.id, metric: name, value: val, target: `<= ${good} ${unit}`, status });
        };
        checks.push({
          profile: prof,
          view: v.id,
          metric: 'Score',
          value: s.score.median,
          target: `>= ${SLA.scoreMin} pkt`,
          status: s.score.median >= SLA.scoreMin ? 'PASS' : s.score.median >= SLA.scoreWarn ? 'WARN' : 'FAIL',
        });
        addMetric('LCP', s.lcp.median, SLA.lcpGood, SLA.lcpPoor, 'ms');
        addMetric('FCP', s.fcp.median, SLA.fcpGood, SLA.fcpPoor, 'ms');
        addMetric('TBT', s.tbt.median, SLA.tbtGood, SLA.tbtPoor, 'ms');
        addMetric('CLS', s.cls.median, SLA.clsGood, SLA.clsPoor, '');
        addMetric('SI', s.si.median, SLA.siGood, SLA.siPoor, 'ms');
        addMetric('TTFB', s.ttfb.median, SLA.ttfbGood, SLA.ttfbPoor, 'ms');
        const totalCheck = (val, limit, name, unit) => {
          checks.push({
            profile: prof,
            view: v.id,
            metric: name,
            value: unit === 'KB' ? Math.round(val / 1024) : val,
            target: `<= ${unit === 'KB' ? Math.round(limit / 1024) : limit} ${unit}`,
            status: val <= limit ? 'PASS' : 'WARN',
          });
        };
        totalCheck(s.totalBytes.median, SLA.maxTotalBytes, 'Transfer', 'KB');
        totalCheck(s.imageBytes.median, SLA.maxImageBytes, 'Obrazy', 'KB');
        totalCheck(s.scriptBytes.median, SLA.maxScriptBytes, 'JS', 'KB');
        totalCheck(s.fontBytes.median, SLA.maxFontBytes, 'Czcionki', 'KB');
        totalCheck(s.stylesheetBytes.median, SLA.maxStylesheetBytes, 'CSS', 'KB');
        totalCheck(s.documentBytes.median, SLA.maxDocumentBytes, 'HTML', 'KB');
        totalCheck(s.requests.median, SLA.maxRequests, 'Zadania', 'szt.');
      }
    }
  }

  saveCsv(path.join(outDir, 'kryteria-sla.csv'), ['profile', 'view', 'metric', 'value', 'target', 'status'], checks);

  const counts = {
    total: checks.length,
    pass: checks.filter((c) => c.status === 'PASS').length,
    warn: checks.filter((c) => c.status === 'WARN').length,
    fail: checks.filter((c) => c.status === 'FAIL').length,
  };

  const lines = [
    '# Raport zbiorczy SLA (podyplomowe.wsiz.edu.pl)',
    '',
    `Wygenerowano: ${new Date().toISOString()}`,
    '',
    `- Kontrole wydajnościowe: ${counts.total} (PASS: ${counts.pass}, WARN: ${counts.warn}, FAIL: ${counts.fail})`,
  ];
  if (e2e) lines.push(`- Testy funkcjonalne E2E: ${e2e.totals.total} (PASS: ${e2e.totals.pass}, FAIL: ${e2e.totals.fail}, ERROR: ${e2e.totals.error})`);
  if (ttfb) {
    lines.push('', '## Czas odpowiedzi serwera (TTFB)');
    for (const v of VIEWS) {
      const p = ttfb.pages?.[v.id];
      if (!p) continue;
      lines.push(`- ${v.id}: zwykły ${p.normal.ttfb.median} ms (WPR ${p.normal.cachedCount}/${p.normal.totalCount}), nocache ${p.nocache.ttfb.median} ms (x${p.ratioNocacheToNormal})`);
    }
  }
  if (qual) {
    const avg = (k) => roundTo(VIEWS.reduce((acc, v) => acc + (qual.pages[v.id]?.[k] ?? 0), 0) / VIEWS.length, 1);
    lines.push('', `## Średnie oceny jakości (desktop): WCAG ${avg('accessibility')}, BP ${avg('bestPractices')}, SEO ${avg('seo')}`);
  }
  fs.writeFileSync(path.join(outDir, 'raport-zbiorczy.md'), lines.join('\n') + '\n', 'utf8');
  console.log(`SLA: ${counts.total} kontroli | PASS=${counts.pass} WARN=${counts.warn} FAIL=${counts.fail}`);
}
