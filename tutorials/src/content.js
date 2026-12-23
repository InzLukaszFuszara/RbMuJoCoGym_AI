import install from '../content/install.yml';

const files = import.meta.glob('../content/[0-9]*.yml', { eager: true, import: 'default' });

// Obrazy, które zapisują programy z tutoriali (pole image kroku).
const images = import.meta.glob('../content/images/*.png', { eager: true, import: 'default', query: '?inline' });

export const picture = (name) => images[`../content/images/${name}`];

export const LEVELS = ['basic', 'intermediate', 'expert'];

export const tutorials = Object.keys(files)
  .sort()
  .map((path, index) => ({ ...files[path], number: index + 1, file: `${files[path].id.replaceAll('-', '_')}.rb` }));

export const byLevel = (level) => tutorials.filter((tutorial) => tutorial.level === level);

const fill = (text) =>
  text?.replaceAll('{{libtorch}}', __LIBTORCH_VERSION__).replaceAll('{{mujoco}}', __MUJOCO_VERSION__);

export const installSteps = install.steps.map((step) => ({ ...step, code: fill(step.code) }));
export const installIntro = install.intro;

// Kod kroków w jednym pliku, tak jak dopisuje go użytkownik.
export const program = (tutorial) => tutorial.steps.map((step) => step.code).join('\n');
