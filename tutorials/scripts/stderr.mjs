// MuJoCo 4.2 ostrzega o ustawieniu w oryginalnym modelu geparda, a tekst tutoriali uprzedza o tym czytelnika.
// Każda inna treść na stderr jest błędem tutorialu.
export const withoutModelWarnings = (stderr) =>
  stderr.replace(/^WARNING: compiler attribute 'settotalmass' is deprecated.*$/gm, '').trim();
