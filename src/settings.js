export const SITE_ORIGIN = 'https://podyplomowe.wsiz.edu.pl';

export const VIEWS = [
  { id: 'strona-glowna', path: '/', name: 'Strona główna', role: 'widok powitalny' },
  { id: 'katalog-kierunkow', path: '/studia-podyplomowe-lista-a-z/', name: 'Katalog kierunków A-Z', role: 'lista z filtrami AJAX' },
  { id: 'dzial-informatyka', path: '/kategoria-studiow/informatyka/', name: 'Dział Informatyka', role: 'archiwum kategorii' },
  {
    id: 'opis-kierunku',
    path: '/studia-podyplomowe/cyberbezpieczenstwo-systemow-informatycznych/',
    name: 'Opis kierunku',
    role: 'karta pojedynczego kierunku',
  },
  { id: 'kadra', path: '/kadra-trenerzy/', name: 'Kadra i trenerzy', role: 'rozbudowany wykaz osób' },
  { id: 'aktualnosci', path: '/aktualnosci/', name: 'Aktualności', role: 'lista wpisów' },
  { id: 'rekrutacja', path: '/rekrutacja/', name: 'Rekrutacja', role: 'strona informacyjna' },
];

export const DYNAMIC_PATHS = [
  { id: 'search', path: '/?s=informatyka', name: 'Wyszukiwarka (?s=)' },
  { id: 'rest-api', path: '/wp-json/wp/v2/posts?per_page=5', name: 'REST API (/wp-json/)' },
];

const mobileBase = {
  formFactor: 'mobile',
  throttlingMethod: 'simulate',
  throttling: {
    rttMs: 150,
    throughputKbps: 1638.4,
    requestLatencyMs: 562.5,
    downloadThroughputKbps: 1474.56,
    uploadThroughputKbps: 675,
    cpuSlowdownMultiplier: 4,
  },
  screenEmulation: { mobile: true, width: 412, height: 823, deviceScaleFactor: 1.75, disabled: false },
};

const mobileSlow = {
  ...mobileBase,
  throttling: {
    rttMs: 300,
    throughputKbps: 700,
    requestLatencyMs: 1125,
    downloadThroughputKbps: 630,
    uploadThroughputKbps: 630,
    cpuSlowdownMultiplier: 4,
  },
};

const desktopBase = {
  formFactor: 'desktop',
  throttlingMethod: 'simulate',
  throttling: {
    rttMs: 40,
    throughputKbps: 10240,
    requestLatencyMs: 0,
    downloadThroughputKbps: 0,
    uploadThroughputKbps: 0,
    cpuSlowdownMultiplier: 1,
  },
  screenEmulation: { mobile: false, width: 1350, height: 940, deviceScaleFactor: 1, disabled: false },
};

export const PROFILES = {
  'lte-zimny': { label: 'Smartfon LTE', settings: mobileBase },
  '3g-zimny': { label: 'Smartfon 3G', settings: mobileSlow },
  'pc-zimny': { label: 'Komputer (10 Mb/s)', settings: desktopBase },
  'pc-pelny': { label: 'Komputer (pełne łącze)', settings: { ...desktopBase, throttlingMethod: 'provided' } },
  'lte-powrot': { label: 'Smartfon LTE (powrót)', settings: mobileBase, warmCache: true },
  'pc-powrot': { label: 'Komputer (powrót)', settings: desktopBase, warmCache: true },
  'lte-bez-cache': { label: 'Smartfon LTE (bez cache)', settings: mobileBase, skipServerCache: true },
  'pc-bez-cache': { label: 'Komputer (bez cache)', settings: desktopBase, skipServerCache: true },
};

export const SLA = {
  scoreMin: 90,
  scoreWarn: 75,
  lcpGood: 2500,
  lcpPoor: 4000,
  fcpGood: 1800,
  fcpPoor: 3000,
  tbtGood: 200,
  tbtPoor: 600,
  clsGood: 0.1,
  clsPoor: 0.25,
  siGood: 3400,
  siPoor: 5800,
  ttfbGood: 600,
  ttfbPoor: 1000,
  domMax: 1500,
  maxTotalBytes: 1600 * 1024,
  maxImageBytes: 800 * 1024,
  maxScriptBytes: 350 * 1024,
  maxFontBytes: 150 * 1024,
  maxStylesheetBytes: 200 * 1024,
  maxDocumentBytes: 150 * 1024,
  maxRequests: 70,
};

export const viewUrl = (v) => `${SITE_ORIGIN}${v.path}`;
