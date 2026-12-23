import { execFile } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { After, AfterAll, Before, BeforeAll, World, setDefaultTimeout, setWorldConstructor } from '@cucumber/cucumber';
import { chromium } from 'playwright';
import { withoutModelWarnings } from '../../scripts/stderr.mjs';

setDefaultTimeout(120_000);

// Strona otwierana z dysku, tak jak po sklonowaniu repozytorium.
export const SITE = new URL('../../../docs/index.html', import.meta.url).href;
export const REPOSITORY = fileURLToPath(new URL('../../../', import.meta.url));
// Katalog domowy z gemem zainstalowanym według instrukcji (npm run test:install).
export const HOME = fileURLToPath(new URL('../../.home', import.meta.url));

// Wartość, którą instrukcja instalacji dopisuje do .bashrc. W trakcie instalacji jeszcze jej nie ma.
function installedMujoco() {
  const profile = join(HOME, '.bashrc');
  return existsSync(profile) ? readFileSync(profile, 'utf8').match(/^export MUJOCO_LIB="(.+)"$/m)[1] : '';
}

let browser;

class Reader extends World {
  open(route) {
    return this.page.goto(`${SITE}#/${route}`);
  }

  button(name, scope = this.page) {
    return scope.getByRole('button', { name, exact: true });
  }

  // Kod trafia do pliku przez schowek, jak u użytkownika klikającego „Kopiuj”.
  async copyCode(section) {
    await this.page.evaluate(() => navigator.clipboard.writeText(''));
    await section.locator('.copy').click();
    await section.getByText(/^(Skopiowano|Copied)$/).waitFor();
    return this.page.evaluate(() => navigator.clipboard.readText());
  }

  async shownOutput(section) {
    const output = section.locator('.output');
    return (await output.count()) ? output.textContent() : '';
  }

  run(command, args) {
    const env = { ...process.env, OMP_NUM_THREADS: process.env.OMP_NUM_THREADS ?? '1' };
    if (existsSync(HOME)) Object.assign(env, { HOME, MUJOCO_LIB: installedMujoco() });
    return new Promise((resolve) => {
      execFile(command, args, { cwd: this.directory, env, maxBuffer: 2 ** 26 }, (error, stdout, stderr) =>
        resolve({ code: error ? (error.code ?? error.signal) : 0, stdout, stderr: withoutModelWarnings(stderr) }),
      );
    });
  }
}

setWorldConstructor(Reader);

BeforeAll(async () => {
  browser = await chromium.launch();
});

AfterAll(() => browser.close());

Before(async function () {
  this.directory = await mkdtemp(join(tmpdir(), 'rbmujocogym-tutorial-'));
  this.context = await browser.newContext({ acceptDownloads: true, locale: 'pl-PL' });
  await this.context.grantPermissions(['clipboard-read', 'clipboard-write']);
  this.page = await this.context.newPage();
  this.problems = [];
  this.page.on('pageerror', (error) => this.problems.push(error.message));
  this.page.on('console', (message) => message.type() === 'error' && this.problems.push(message.text()));
});

After(async function () {
  await this.context.close();
  await rm(this.directory, { recursive: true, force: true });
  if (this.problems.length) throw new Error(`Błędy strony: ${this.problems.join('\n')}`);
});
