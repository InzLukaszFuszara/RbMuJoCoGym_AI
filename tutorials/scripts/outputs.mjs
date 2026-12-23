// Uruchamia kod tutoriali i porównuje wyniki z polami `output` w content/*.yml.
//   npm run outputs                     porównaj wszystkie
//   npm run outputs -- --write 03 14    zapisz wyniki i obrazy wybranych (początek nazwy pliku)
import { execFile } from 'node:child_process';
import { access, copyFile, mkdtemp, readFile, readdir, rm, writeFile } from 'node:fs/promises';
import { availableParallelism, tmpdir } from 'node:os';
import { join } from 'node:path';
import { promisify } from 'node:util';
import { isMap, parseDocument } from 'yaml';
import { withoutModelWarnings } from './stderr.mjs';

const content = new URL('../content/', import.meta.url);
const MARKER = '=====next step=====';
const args = process.argv.slice(2);
const write = args.includes('--write');
const selected = args.filter((arg) => arg !== '--write');

// images: pliki PNG, które program ma zapisać; z --write trafiają do content/images.
async function outputs(codes, images) {
  const directory = await mkdtemp(join(tmpdir(), 'tutorial-'));
  try {
    await writeFile(join(directory, 'tutorial.rb'), codes.join(`\nputs '${MARKER}'\n`));
    // Programy działają równolegle, więc każdy dostaje jeden wątek obliczeń.
    const env = { ...process.env, OMP_NUM_THREADS: process.env.OMP_NUM_THREADS ?? '1' };
    const { stdout, stderr } = await promisify(execFile)('ruby', ['tutorial.rb'], { cwd: directory, env });
    const problems = withoutModelWarnings(stderr);
    if (problems) throw new Error(problems);
    for (const image of images) {
      const saved = join(directory, image);
      await (write ? copyFile(saved, new URL(`images/${image}`, content)) : access(saved));
    }
    return stdout.split(`${MARKER}\n`);
  } finally {
    await rm(directory, { recursive: true });
  }
}

async function check(name) {
  const path = new URL(name, content);
  const document = parseDocument(await readFile(path, 'utf8'));
  const parts = [...document.get('steps').items, document.get('exercise')].filter(isMap);
  const images = parts.map((part) => part.getIn(['image', 'file'])).filter(Boolean);
  const results = await outputs(parts.map((part) => part.get('code')), images);
  const changed = parts.filter((part, index) => (part.get('output') ?? '') !== results[index]);
  if (write && changed.length) {
    parts.forEach((part, index) => (results[index] ? part.set('output', results[index]) : part.delete('output')));
    await writeFile(path, document.toString({ lineWidth: 0 }));
  }
  return changed.map((part) => part.getIn(['title', 'pl']) ?? 'ćwiczenie');
}

const names = (await readdir(content))
  .filter((name) => /^\d/.test(name) && (!selected.length || selected.some((prefix) => name.startsWith(prefix))))
  .sort();

async function worker() {
  for (let name = names.shift(); name; name = names.shift()) {
    try {
      const changed = await check(name);
      if (changed.length && !write) process.exitCode = 1;
      console.log(`${name}: ${changed.length ? `${write ? 'zapisano' : 'różnice'}: ${changed.join(', ')}` : 'zgodne'}`);
    } catch (error) {
      process.exitCode = 1;
      console.error(`${name}: ${error.message}`);
    }
  }
}

await Promise.all(Array.from({ length: availableParallelism() }, worker));
