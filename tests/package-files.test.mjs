import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createRequire } from 'node:module';
import { mkdtemp, mkdir, writeFile, copyFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const require = createRequire(import.meta.url);
const { listFiles, PackageManager } = require('@vscode/vsce');

test('VSCE ships only intended extension files and excludes private artifacts', async t => {
  const cwd = await mkdtemp(join(tmpdir(), 'buddy-package-'));
  t.after(() => rm(cwd, { recursive: true, force: true }));
  for (const name of ['package.json', '.vscodeignore']) {
    await copyFile(new URL('../packages/vscode/' + name, import.meta.url), join(cwd, name));
  }
  const allowed = ['package.json', 'README.md', 'LICENSE', 'out/extension.js', 'out/tts.d.ts'];
  const excluded = ['.env.local', 'private/notes.md', 'src/extension.ts', 'out/extension.js.map',
    'out/other.js', 'out/.env', 'test/session.log', 'credentials.json', 'signing.p12'];
  for (const path of [...allowed.slice(1), ...excluded]) {
    await mkdir(join(cwd, path, '..'), { recursive: true });
    await writeFile(join(cwd, path), 'synthetic fixture');
  }
  const files = await listFiles({ cwd, packageManager: PackageManager.None });
  assert.deepEqual(files.sort(), allowed.sort());
});
