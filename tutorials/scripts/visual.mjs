// Zrzuty strony do testu wizualnego według VISUAL.md: po każdym pojedynczym kroku myszy albo klawiatury trzy zrzuty,
// po 1, 3 i 6 klatkach. Użycie: node scripts/visual.mjs KATALOG [mysz|klawiatura|telefon|motyw]
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { chromium } from 'playwright';

const [directory, only] = process.argv.slice(2);
const page = new URL('../../docs/index.html', import.meta.url).href;
const DESKTOP = { width: 960, height: 640 };
const PHONE = { width: 375, height: 667 };

const browser = await chromium.launch();

class Session {
  constructor(tab, columns) {
    Object.assign(this, { tab, columns, rows: [] });
  }

  async frames(count) {
    await this.tab.evaluate(
      (left) =>
        new Promise((resolve) => {
          const next = () => (left-- > 0 ? requestAnimationFrame(next) : resolve());
          next();
        }),
      count,
    );
  }

  // Jeden krok obsługi i jego sekwencja zrzutów.
  async step(name, action) {
    await action?.();
    const shots = [];
    for (const wait of [1, 2, 3]) {
      await this.frames(wait);
      shots.push((await this.tab.screenshot()).toString('base64'));
    }
    const state = await this.tab.evaluate(() => {
      const { activeElement: focus, documentElement: root } = document;
      return `${location.hash} y=${Math.round(scrollY)} ${root.lang} ${root.dataset.bsTheme} fokus: ${
        focus === document.body ? 'brak' : `${focus.tagName} ${focus.textContent.trim().slice(0, 30)}`
      }`;
    });
    this.rows.push({ name: `${String(this.rows.length + 1).padStart(2, '0')} ${name}`, shots, state });
  }

  // Mysz: przesunięcie, naciśnięcie i puszczenie to osobne kroki.
  async click(name, locator) {
    await this.step(`${name}: najechanie`, async () => {
      const box = await locator.boundingBox();
      await this.tab.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
    });
    await this.step(`${name}: naciśnięcie`, () => this.tab.mouse.down());
    await this.step(`${name}: puszczenie`, () => this.tab.mouse.up());
  }

  async key(name, key) {
    await this.step(`${name}: naciśnięcie`, () => this.tab.keyboard.down(key));
    await this.step(`${name}: puszczenie`, () => this.tab.keyboard.up(key));
  }

  // Przewija element na środek, żeby mysz mogła do niego dojechać.
  scrollTo(name, locator) {
    return this.step(`przewinięcie do: ${name}`, async () => {
      const box = await locator.boundingBox();
      await this.tab.mouse.wheel(0, box.y - this.tab.viewportSize().height / 2);
    });
  }
}

const parts = {
  async mysz(s) {
    const { tab } = s;
    const link = (name) => tab.getByRole('link', { name, exact: true });
    const button = (name) => tab.getByRole('button', { name, exact: true });
    await s.step('start');
    await s.step('ruch nad pustym miejscem', () => tab.mouse.move(20, 300));
    await s.step('klik w puste miejsce', () => tab.mouse.click(20, 300));
    await s.click('język EN', link('EN'));
    await s.click('język PL', link('PL'));
    const first = tab.locator('.list-group-item').first();
    await s.scrollTo('pierwszy tutorial', first);
    await s.click('pierwszy tutorial', first);
    const copy = button('Kopiuj').first();
    await s.scrollTo('Kopiuj', copy);
    await s.click('Kopiuj', copy);
    await s.step('Kopiuj: po 2 sekundach', () => tab.waitForTimeout(2000));
    const solution = button('Pokaż rozwiązanie');
    await s.scrollTo('rozwiązanie', solution);
    await s.click('rozwiązanie', solution);
    await s.step('rozwiązanie: po 1 sekundzie', () => tab.waitForTimeout(1000));
    const done = button('Oznacz jako ukończony');
    await s.scrollTo('ukończony', done);
    await s.click('ukończony', done);
    const next = tab.locator('article nav a').last();
    await s.scrollTo('następny', next);
    await s.click('następny', next);
    await s.click('nazwa projektu', tab.locator('.navbar-brand'));
    await s.scrollTo('lista z postępem', first);
    await s.click('instalacja', link('Instalacja'));
  },

  async klawiatura(s) {
    const { tab } = s;
    await s.step('start');
    await s.key('nieznany klawisz F8', 'F8');
    for (const name of ['nazwa projektu', 'Instalacja', 'PL', 'EN', 'motyw']) await s.key(`Tab, ${name}`, 'Tab');
    await s.key('Enter na motywie', 'Enter');
    await s.key('Spacja na motywie', 'Space');
    await s.key('Tab, start', 'Tab');
    await s.key('Tab, pierwszy tutorial', 'Tab');
    await s.key('Enter, pierwszy tutorial', 'Enter');
    await s.key('PageDown', 'PageDown');
    await s.key('End', 'End');
    await s.step('fokus na rozwiązaniu', () => tab.getByRole('button', { name: 'Pokaż rozwiązanie' }).focus());
    await s.key('Enter na rozwiązaniu', 'Enter');
    await s.step('po 1 sekundzie', () => tab.waitForTimeout(1000));
    await s.key('Tab do Kopiuj', 'Tab');
    await s.step('krótkie naciśnięcie Enter', () => tab.keyboard.press('Enter'));
    await s.step('wstecz w przeglądarce', () => tab.goBack());
  },

  async telefon(s) {
    const { tab } = s;
    const tap = (locator) => () => locator.tap();
    await s.step('start');
    await s.step('dotknięcie EN', tap(tab.getByRole('link', { name: 'EN', exact: true })));
    await s.step('dotknięcie motywu', tap(tab.getByRole('button', { name: 'Change theme' })));
    await s.step('dotknięcie instalacji', tap(tab.getByRole('link', { name: 'Installation', exact: true })));
    await s.step('powrót do listy', tap(tab.locator('.navbar-brand')));
    await s.step('dotknięcie tutorialu z obrazem', tap(tab.locator('.list-group-item').nth(7)));
    await s.step('przewinięcie do obrazu', () => tab.locator('figure').first().scrollIntoViewIfNeeded());
    await s.step('przewinięcie kodu w bok', () =>
      tab.locator('.code pre').first().evaluate((code) => {
        code.scrollIntoView({ block: 'center' });
        code.scrollLeft = 200;
      }),
    );
    await s.step('przewinięcie na koniec', () => tab.locator('footer').scrollIntoViewIfNeeded());
  },

  // Każdy rodzaj strony w ciemnym motywie i z obrazami.
  async motyw(s) {
    const { tab } = s;
    await s.step('start');
    await s.click('motyw', tab.getByRole('button', { name: 'Zmień motyw' }));
    for (const number of [8, 12, 18, 20, 31, 35]) {
      const item = tab.locator('.list-group-item').nth(number - 1);
      await s.step(`tutorial ${number}`, () => item.click());
      const figure = tab.locator('figure').first();
      if (await figure.count()) await s.step(`obraz ${number}`, () => figure.scrollIntoViewIfNeeded());
      await s.step(`powrót z ${number}`, () => tab.locator('.navbar-brand').click());
    }
    await s.click('motyw z powrotem', tab.getByRole('button', { name: 'Zmień motyw' }));
  },
};

// Arkusz: wiersz to krok, kolumny to zrzuty po 1, 3 i 6 klatkach.
async function sheet({ rows, columns }, file) {
  const cell = ({ name, shots }) =>
    `<figure><figcaption>${name}</figcaption>${shots.map((shot) => `<img src="data:image/png;base64,${shot}">`).join('')}</figure>`;
  const tab = await browser.newPage({ viewport: { width: 1500, height: 800 } });
  await tab.setContent(`<style>
    body { margin: 0; padding: 6px; font: 13px sans-serif; display: grid; gap: 8px; grid-template-columns: repeat(${columns}, 1fr) }
    figure { margin: 0; border: 1px solid #888 } figcaption { padding: 2px 6px; background: #ddd }
    img { width: 33.33%; vertical-align: top; box-sizing: border-box; border-right: 1px solid #888 }
  </style>${rows.map(cell).join('')}`);
  await tab.screenshot({ path: file, fullPage: true });
  await tab.close();
}

await mkdir(directory, { recursive: true });
for (const [name, part] of Object.entries(parts)) {
  if (only && only !== name) continue;
  const phone = name === 'telefon';
  const context = await browser.newContext({
    viewport: phone ? PHONE : DESKTOP,
    hasTouch: phone,
    isMobile: phone,
    locale: 'pl-PL',
    colorScheme: 'light',
  });
  const tab = await context.newPage();
  const errors = [];
  tab.on('pageerror', (error) => errors.push(error.message));
  tab.on('console', (message) => message.type() === 'error' && errors.push(message.text()));
  await tab.goto(page);
  const session = new Session(tab, phone ? 3 : 2);
  await part(session);
  await sheet(session, join(directory, `${name}.png`));
  const log = session.rows.map((row) => `${row.name} | ${row.state}`);
  await writeFile(join(directory, `${name}.txt`), [...log, `błędy strony: ${errors.length}`, ...errors, ''].join('\n'));
  console.log(`${name}: ${session.rows.length} kroków, błędy strony: ${errors.length}`);
  await context.close();
}
await browser.close();
