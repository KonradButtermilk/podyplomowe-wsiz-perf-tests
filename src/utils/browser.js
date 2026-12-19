import fs from 'node:fs';
import path from 'node:path';
import { launch } from 'chrome-launcher';

function edgeCoreBins() {
  const dir = 'C:\\Program Files (x86)\\Microsoft\\EdgeCore';
  if (!fs.existsSync(dir)) return [];
  try {
    return fs.readdirSync(dir).map((sub) => path.join(dir, sub, 'msedge.exe')).filter((p) => fs.existsSync(p));
  } catch {
    return [];
  }
}

export function locateBrowser() {
  const list = [
    process.env.CHROME_PATH,
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
    'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe',
    process.env.LOCALAPPDATA ? path.join(process.env.LOCALAPPDATA, 'Google\\Chrome\\Application\\chrome.exe') : null,
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
    ...edgeCoreBins(),
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  ].filter(Boolean);

  const hit = list.find((p) => fs.existsSync(p));
  if (!hit) throw new Error('Brak zainstalowanego Chrome/Chromium/Edge. Ustaw zmienną CHROME_PATH.');
  return hit;
}

export const HEADLESS_FLAGS = [
  '--headless=new',
  '--no-sandbox',
  '--disable-gpu',
  '--disable-dev-shm-usage',
  '--disable-extensions',
  '--no-first-run',
];

export const startBrowser = () => launch({ chromePath: locateBrowser(), chromeFlags: HEADLESS_FLAGS });
