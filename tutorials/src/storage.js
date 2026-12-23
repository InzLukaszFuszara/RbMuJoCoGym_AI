// localStorage bywa niedostępny (tryb prywatny, plik z dysku): strona działa wtedy bez zapamiętywania.
// Strony projektów jednego właściciela mają wspólną domenę github.io, więc klucze mają przedrostek.
const PREFIX = 'rbmujocogym_ai:';

export function load(key, fallback) {
  try {
    return JSON.parse(localStorage.getItem(PREFIX + key)) ?? fallback;
  } catch {
    return fallback;
  }
}

export function store(key, value) {
  try {
    localStorage.setItem(PREFIX + key, JSON.stringify(value));
  } catch {
    // Brak zapisu nie przeszkadza w korzystaniu ze strony.
  }
}
