import { readFileSync } from 'node:fs';
import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';
import { viteSingleFile } from 'vite-plugin-singlefile';
import { parse } from 'yaml';

// Wersje bibliotek na stronie Instalacja są takie same jak w CI.
const ci = parse(readFileSync(new URL('../.github/workflows/ci.yml', import.meta.url), 'utf8'));

// Pliki content/*.yml jako moduły JS.
const yaml = {
  name: 'yaml',
  transform(source, id) {
    if (id.endsWith('.yml')) return { code: `export default ${JSON.stringify(parse(source))}`, map: null };
  },
};

// Jeden plik docs/index.html bez zasobów zewnętrznych: otwiera się z dysku, bez serwera.
export default defineConfig({
  base: './',
  plugins: [yaml, react(), viteSingleFile()],
  define: {
    __LIBTORCH_VERSION__: JSON.stringify(ci.env.LIBTORCH_VERSION),
    __MUJOCO_VERSION__: JSON.stringify(ci.env.MUJOCO_VERSION),
  },
  build: { outDir: '../docs', emptyOutDir: true },
});
