import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const PROJECT_ROOT = path.resolve(__dirname, '../..');
export const DATA_DIR = path.join(PROJECT_ROOT, 'dane');

export const mkdirp = (dir) => fs.mkdirSync(dir, { recursive: true });
export const hasFile = (p) => fs.existsSync(p);
export const readJson = (p) => JSON.parse(fs.readFileSync(p, 'utf8'));
export const saveJson = (p, data) => {
  mkdirp(path.dirname(p));
  fs.writeFileSync(p, JSON.stringify(data, null, 2), 'utf8');
};

export const saveCsv = (p, cols, rows) => {
  mkdirp(path.dirname(p));
  const esc = (v) => {
    if (v === null || v === undefined) return '';
    const s = String(v);
    return /[",\n\r;]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const body = [cols.map(esc).join(','), ...rows.map((r) => cols.map((c) => esc(r[c])).join(','))];
  fs.writeFileSync(p, body.join('\n') + '\n', 'utf8');
};

export const delay = (ms) => new Promise((r) => setTimeout(r, ms));

export function parseFlags(argv = process.argv.slice(2)) {
  const flags = {};
  for (const arg of argv) {
    if (!arg.startsWith('--')) continue;
    const eq = arg.indexOf('=');
    if (eq === -1) flags[arg.slice(2)] = true;
    else flags[arg.slice(2, eq)] = arg.slice(eq + 1);
  }
  return flags;
}

export const roundTo = (n, d = 1) => {
  if (n === null || n === undefined || Number.isNaN(Number(n))) return null;
  const k = 10 ** d;
  return Math.round(Number(n) * k) / k;
};

export const sortedNums = (xs) => xs.filter((v) => typeof v === 'number' && !Number.isNaN(v)).sort((a, b) => a - b);

export function calcMedian(xs) {
  const s = sortedNums(xs);
  if (!s.length) return null;
  const mid = Math.floor(s.length / 2);
  return s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

export function calcPercentile(xs, p) {
  const s = sortedNums(xs);
  if (!s.length) return null;
  const pos = (p / 100) * (s.length - 1);
  const lo = Math.floor(pos);
  const hi = Math.ceil(pos);
  return lo === hi ? s[lo] : s[lo] + (s[hi] - s[lo]) * (pos - lo);
}

export function calcStats(xs, digits = 1) {
  const s = sortedNums(xs);
  if (!s.length) return { count: 0, min: null, max: null, median: null, mean: null, p75: null, p95: null, stdev: null };
  const mean = s.reduce((a, b) => a + b, 0) / s.length;
  const stdev = s.length < 2 ? 0 : Math.sqrt(s.reduce((acc, v) => acc + (v - mean) ** 2, 0) / (s.length - 1));
  return {
    count: s.length,
    min: roundTo(s[0], digits),
    max: roundTo(s[s.length - 1], digits),
    median: roundTo(calcMedian(s), digits),
    mean: roundTo(mean, digits),
    p75: roundTo(calcPercentile(s, 75), digits),
    p95: roundTo(calcPercentile(s, 95), digits),
    stdev: roundTo(stdev, digits),
  };
}
