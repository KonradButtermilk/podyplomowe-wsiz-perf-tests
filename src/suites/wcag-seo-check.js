import path from 'node:path';
import lighthouse from 'lighthouse';
import * as constants from 'lighthouse/core/config/constants.js';
import { VIEWS, PROFILES, viewUrl } from '../settings.js';
import { startBrowser } from '../utils/browser.js';
import { DATA_DIR, delay, mkdirp, roundTo, saveCsv, saveJson } from '../utils/io.js';

function pickFailures(lhr, catId, max = 5) {
  const cat = lhr.categories?.[catId];
  if (!cat) return [];
  return (cat.auditRefs ?? [])
    .map((ref) => ({ ref, a: lhr.audits?.[ref.id] }))
    .filter(({ a }) => a && a.score !== null && a.score < 1 && !['notApplicable', 'informative'].includes(a.scoreDisplayMode))
    .sort((x, y) => (y.ref.weight ?? 0) - (x.ref.weight ?? 0))
    .slice(0, max)
    .map(({ ref, a }) => ({ id: a.id, title: a.title, score: roundTo(a.score, 2), weight: ref.weight ?? 0 }));
}

export default async function runWcag() {
  const outDir = path.join(DATA_DIR, 'jakosc');
  mkdirp(outDir);
  const browser = await startBrowser();
  const data = { generatedAt: new Date().toISOString(), profile: 'desktop', pages: {} };
  const rows = [];

  try {
    for (const v of VIEWS) {
      const cfg = {
        extends: 'lighthouse:default',
        settings: {
          ...PROFILES['pc-zimny'].settings,
          onlyCategories: ['performance', 'accessibility', 'best-practices', 'seo'],
          emulatedUserAgent: constants.userAgents.desktop,
        },
      };
      const res = await lighthouse(viewUrl(v), { port: browser.port, output: 'json', logLevel: 'error' }, cfg);
      const c = res.lhr.categories;
      const rec = {
        id: v.id,
        label: v.name,
        path: v.path,
        performance: roundTo((c.performance?.score ?? 0) * 100, 0),
        accessibility: roundTo((c.accessibility?.score ?? 0) * 100, 0),
        bestPractices: roundTo((c['best-practices']?.score ?? 0) * 100, 0),
        seo: roundTo((c.seo?.score ?? 0) * 100, 0),
        topIssues: {
          accessibility: pickFailures(res.lhr, 'accessibility'),
          bestPractices: pickFailures(res.lhr, 'best-practices'),
          seo: pickFailures(res.lhr, 'seo'),
        },
      };
      data.pages[v.id] = rec;
      rows.push(rec);
      console.log(`  [${v.id}] Perf=${rec.performance} WCAG=${rec.accessibility} BP=${rec.bestPractices} SEO=${rec.seo}`);
      await delay(500);
    }
  } finally {
    await browser.kill();
  }

  saveJson(path.join(outDir, 'audyt-wcag-seo.json'), data);
  saveCsv(path.join(outDir, 'oceny-jakosci.csv'), ['id', 'label', 'performance', 'accessibility', 'bestPractices', 'seo'], rows);
}
