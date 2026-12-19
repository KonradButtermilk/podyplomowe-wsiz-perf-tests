import { parseFlags } from './utils/io.js';

const cmd = process.argv[2];
const flags = parseFlags(process.argv.slice(3));

const COMMANDS = {
  probe: () => import('./suites/backend-probe.js'),
  cwv: () => import('./suites/cwv-benchmark.js'),
  inspect: () => import('./suites/network-inspector.js'),
  e2e: () => import('./suites/functional-e2e.js'),
  wcag: () => import('./suites/wcag-seo-check.js'),
  sla: () => import('./suites/sla-verifier.js'),
};

async function run() {
  if (!cmd || cmd === 'help' || !(cmd in COMMANDS) && cmd !== 'all') {
    console.log('Użycie: node src/cli.js <probe|cwv|inspect|e2e|wcag|sla|all> [flagi]');
    process.exit(cmd && cmd !== 'help' ? 1 : 0);
  }

  if (cmd === 'all') {
    for (const step of ['probe', 'inspect', 'wcag', 'cwv', 'e2e', 'sla']) {
      console.log(`\n>>> Etap: ${step}`);
      const mod = await COMMANDS[step]();
      await mod.default(flags);
    }
    return;
  }

  const mod = await COMMANDS[cmd]();
  await mod.default(flags);
}

run().catch((err) => {
  console.error(err);
  process.exit(1);
});
