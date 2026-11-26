// smoke test sederhana buat ngecek hasil build
// jalan di pipeline pake `npm test` habis `npm run build`
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const BUILD_DIR = 'build';
let failed = 0;

function check(name, ok) {
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}`);
  if (!ok) failed++;
}

check('folder build/ ada', existsSync(BUILD_DIR));

const indexPath = join(BUILD_DIR, 'index.html');
check('build/index.html ada', existsSync(indexPath));

if (existsSync(indexPath)) {
  const html = readFileSync(indexPath, 'utf8');
  check('index.html punya <div id="root">', html.includes('<div id="root"></div>'));
  check('index.html punya <title>', /<title>.+<\/title>/.test(html));

  const scripts = [...html.matchAll(/src="\/(assets\/[^"]+\.js)"/g)].map((m) => m[1]);
  check('index.html memuat bundle JavaScript', scripts.length > 0);
  for (const s of scripts) check(`file ${s} benar-benar ada`, existsSync(join(BUILD_DIR, s)));
}

const assetsDir = join(BUILD_DIR, 'assets');
if (existsSync(assetsDir)) {
  const files = readdirSync(assetsDir);
  check('ada file CSS/JS di build/assets', files.some((f) => f.endsWith('.js')));
}

if (failed) {
  console.error(`\n${failed} pengecekan gagal`);
  process.exit(1);
}
console.log('\nSemua smoke test lulus');
