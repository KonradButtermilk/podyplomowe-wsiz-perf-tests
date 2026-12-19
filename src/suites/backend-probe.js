import https from 'node:https';
import zlib from 'node:zlib';
import path from 'node:path';
import { SITE_ORIGIN, VIEWS, DYNAMIC_PATHS, viewUrl } from '../settings.js';
import { DATA_DIR, delay, mkdirp, roundTo, calcStats, saveCsv, saveJson } from '../utils/io.js';

function requestOnce(targetUrl) {
  return new Promise((resolve, reject) => {
    const start = process.hrtime.bigint();
    const elapsed = () => Number(process.hrtime.bigint() - start) / 1e6;
    const timing = { dns: null, tcp: null, tls: null, ttfb: null, total: null };

    const req = https.get(
      targetUrl,
      {
        agent: false,
        headers: {
          'Accept-Encoding': 'gzip',
          'User-Agent': 'CSP-WSIiZ-QA/1.0',
          Accept: 'text/html,application/json;q=0.9,*/*;q=0.8',
        },
      },
      (res) => {
        timing.ttfb = elapsed();
        const parts = [];
        res.on('data', (chunk) => parts.push(chunk));
        res.on('end', () => {
          timing.total = elapsed();
          const raw = Buffer.concat(parts);
          let html = '';
          const enc = String(res.headers['content-encoding'] ?? '').toLowerCase();
          try {
            html = enc === 'gzip' ? zlib.gunzipSync(raw).toString('utf8') : raw.toString('utf8');
          } catch {
            html = '';
          }
          const cacheStamp = /WP Rocket.*?Debug:\s*cached@(\d+)/i.exec(html);
          resolve({
            status: res.statusCode,
            dnsMs: roundTo(timing.dns, 2),
            tcpMs: roundTo(timing.tcp, 2),
            tlsMs: roundTo(timing.tls, 2),
            ttfbMs: roundTo(timing.ttfb, 2),
            totalMs: roundTo(timing.total, 2),
            compressedBytes: raw.length,
            uncompressedBytes: Buffer.byteLength(html, 'utf8'),
            encoding: enc || 'none',
            server: res.headers['server'] ?? null,
            cacheControl: res.headers['cache-control'] ?? null,
            httpVersion: res.httpVersion,
            wpRocketCached: Boolean(cacheStamp),
            wpRocketTs: cacheStamp ? Number(cacheStamp[1]) : null,
          });
        });
      },
    );
    req.on('socket', (sock) => {
      sock.on('lookup', () => (timing.dns = elapsed()));
      sock.on('connect', () => (timing.tcp = elapsed()));
      sock.on('secureConnect', () => (timing.tls = elapsed()));
    });
    req.on('error', reject);
    req.setTimeout(30000, () => req.destroy(new Error('timeout')));
  });
}

async function sampleSeries(id, label, baseUrl, variant, samples, pauseMs, bypassCache) {
  const out = [];
  for (let i = 1; i <= samples; i++) {
    const sep = baseUrl.includes('?') ? '&' : '?';
    const target = bypassCache ? `${baseUrl}${sep}nocache=${Date.now()}_${i}` : baseUrl;
    try {
      const r = await requestOnce(target);
      out.push({ id, label, variant, run: i, url: baseUrl, ...r });
      console.log(`  ${id} [${variant}] #${i}: ${r.status} ${r.ttfbMs} ms (${r.wpRocketCached ? 'CACHE' : 'PHP'})`);
    } catch (err) {
      out.push({ id, label, variant, run: i, url: baseUrl, status: 0, error: err.message });
    }
    if (i < samples) await delay(pauseMs);
  }
  return out;
}

export default async function runProbe(flags = {}) {
  const samples = Number(flags.n ?? 10);
  const pauseMs = Number(flags.pause ?? 1500);
  const outDir = path.join(DATA_DIR, 'ttfb');
  mkdirp(outDir);

  const rows = [];
  for (const v of VIEWS) {
    rows.push(...(await sampleSeries(v.id, v.name, viewUrl(v), 'normal', samples, pauseMs, false)));
    await delay(pauseMs);
    rows.push(...(await sampleSeries(v.id, v.name, viewUrl(v), 'nocache', samples, pauseMs, true)));
    await delay(pauseMs);
  }
  for (const d of DYNAMIC_PATHS) {
    rows.push(...(await sampleSeries(d.id, d.name, `${SITE_ORIGIN}${d.path}`, 'dynamic', samples, pauseMs, false)));
    await delay(pauseMs);
  }

  saveCsv(
    path.join(outDir, 'pomiary-ttfb.csv'),
    ['id', 'label', 'variant', 'run', 'url', 'status', 'dnsMs', 'tcpMs', 'tlsMs', 'ttfbMs', 'totalMs',
      'compressedBytes', 'uncompressedBytes', 'encoding', 'server', 'cacheControl', 'httpVersion', 'wpRocketCached', 'wpRocketTs'],
    rows,
  );

  const summary = { baseUrl: SITE_ORIGIN, samples, totalRequests: rows.length, pages: {}, extra: {} };
  for (const v of VIEWS) {
    const okNormal = rows.filter((r) => r.id === v.id && r.variant === 'normal' && r.status >= 200 && r.status < 400);
    const okNocache = rows.filter((r) => r.id === v.id && r.variant === 'nocache' && r.status >= 200 && r.status < 400);
    const nm = calcStats(okNormal.map((r) => r.ttfbMs), 1);
    const cm = calcStats(okNocache.map((r) => r.ttfbMs), 1);
    summary.pages[v.id] = {
      label: v.name,
      path: v.path,
      normal: { ttfb: nm, cachedCount: okNormal.filter((r) => r.wpRocketCached).length, totalCount: okNormal.length },
      nocache: { ttfb: cm, cachedCount: okNocache.filter((r) => r.wpRocketCached).length, totalCount: okNocache.length },
      ratioNocacheToNormal: nm.median && cm.median ? roundTo(cm.median / nm.median, 2) : null,
    };
  }
  for (const d of DYNAMIC_PATHS) {
    const ok = rows.filter((r) => r.id === d.id && r.status >= 200 && r.status < 400);
    summary.extra[d.id] = { label: d.name, path: d.path, ttfb: calcStats(ok.map((r) => r.ttfbMs), 1) };
  }
  saveJson(path.join(outDir, 'statystyki-ttfb.json'), summary);
  console.log(`Zapisano ${rows.length} pomiarów TTFB do ${outDir}`);
}
