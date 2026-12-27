#!/usr/bin/env node
/**
 * Collect and summarize Buy button timing from the Android app.
 *
 * The app logs one `AlexStoreBench|...` line per Buy tap via debugPrint.
 *
 * Usage:
 *   node scripts/benchmark-collect.mjs --clear      # reset logcat before a test
 *   node scripts/benchmark-collect.mjs              # pull from adb logcat -d
 *   node scripts/benchmark-collect.mjs --file log.txt
 */
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const args = process.argv.slice(2);
const fileArg = args[args.indexOf('--file') + 1];
let text = '';
if (args.includes('--clear')) {
  execFileSync('adb', ['logcat', '-c'], { stdio: 'inherit' });
  console.log('logcat cleared. Now tap Buy on the phone, then run without --clear.');
  process.exit(0);
}
if (fileArg && args.includes('--file')) {
  text = readFileSync(fileArg, 'utf8');
} else {
  text = execFileSync('adb', ['logcat', '-d', '-v', 'raw'], {
    encoding: 'utf8',
    maxBuffer: 64 * 1024 * 1024,
  });
}

const runs = [];
for (const line of text.split(/\r?\n/)) {
  const i = line.indexOf('AlexStoreBench|');
  if (i < 0) continue;
  const fields = Object.fromEntries(
    line.slice(i + 'AlexStoreBench|'.length).trim().split('|').map((kv) => {
      const [k, v] = kv.split('=');
      return [k, v];
    }),
  );
  runs.push({
    total: Number(fields.total) || 0,
    location: Number(fields.location) || 0,
    perm: Number(fields.perm) || 0,
    fix: Number(fields.fix) || 0,
    launch: Number(fields.launch) || 0,
    accuracy: fields.accuracy === '-' ? null : Number(fields.accuracy),
    shared: fields.shared === '1',
    opened: fields.opened === '1',
    status: fields.status || '?',
  });
}

if (!runs.length) {
  console.log('No AlexStoreBench lines found. Tap a Buy button first, or check adb devices.');
  process.exit(0);
}

const stats = (values) => {
  const s = [...values].sort((a, b) => a - b);
  const avg = Math.round(values.reduce((a, b) => a + b, 0) / values.length);
  return {
    avg,
    p50: s[Math.floor(s.length * 0.5)],
    p95: s[Math.min(s.length - 1, Math.round((s.length - 1) * 0.95))],
    max: s[s.length - 1],
  };
};
const fmt = (s) =>
  `avg ${String(s.avg).padStart(5)}ms  p50 ${String(s.p50).padStart(5)}ms  p95 ${String(s.p95).padStart(5)}ms  max ${String(s.max).padStart(5)}ms`;

console.log('\nAlex Store — Buy button timing');
console.log('run | total | loc  | perm | fix  | launch | acc(m) | shared | status');
runs.forEach((r, i) => {
  console.log(
    `${String(i + 1).padStart(3)} | ${String(r.total).padStart(5)} | ${String(r.location).padStart(4)} | ${String(r.perm).padStart(4)} | ${String(r.fix).padStart(4)} | ${String(r.launch).padStart(6)} | ${String(r.accuracy ?? '-').padStart(6)} | ${r.shared ? 'yes   ' : 'no    '} | ${r.status}`,
  );
});

const report = (label, list) => {
  if (!list.length) return;
  const total = stats(list.map((r) => r.total));
  const loc = stats(list.map((r) => r.location));
  const launch = stats(list.map((r) => r.launch));
  console.log(`\n${label} (${list.length} runs)`);
  console.log('  total :', fmt(total));
  console.log('  loc   :', fmt(loc));
  console.log('  launch:', fmt(launch));
  console.log(`  location share of total: ${Math.round((loc.avg / Math.max(1, total.avg)) * 100)}%`);
};

report('ALL', runs);
report('WARM (permission already granted, location shared)', runs.filter((r) => r.shared && r.perm === 0));
report('COLD (permission dialog shown)', runs.filter((r) => r.perm > 0));
report('NO LOCATION (denied / timeout / unavailable)', runs.filter((r) => !r.shared));
