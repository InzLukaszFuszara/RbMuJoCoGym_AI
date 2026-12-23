import { createContext, useContext } from 'react';

const messages = {
  pl: {
    title: 'Tutoriale RbMuJoCoGym_AI',
    lead: 'Steruj robotami w Ruby: od pierwszego kroku symulacji MuJoCo po uczenie ze wzmocnieniem i ROS 2.',
    install: 'Instalacja',
    start: 'Zacznij od instalacji',
    list: 'Lista tutoriali',
    basic: 'Podstawowy',
    intermediate: 'Średnio zaawansowany',
    expert: 'Ekspercki',
    basicLead: 'Środowiska, akcje, nagrody, obraz i pierwsze regulatory.',
    intermediateLead: 'Własne środowiska, wiele kopii i agentów, fizyka, zbiory danych.',
    expertLead: 'SAC z HER, PPO, uczenie z obrazu, planowanie i ROS 2.',
    done: 'ukończone',
    markDone: 'Oznacz jako ukończony',
    markUndone: 'Oznacz jako nieukończony',
    howTo: (file) => (
      <>
        Utwórz pusty plik <code>{file}</code>. Kod każdego kroku dopisz na jego końcu i uruchom całość poleceniem{' '}
        <code>ruby {file}</code>. Pod kodem widzisz, co wypisze ten krok.
      </>
    ),
    requires: 'Potrzebne dodatkowe gemy:',
    copy: 'Kopiuj',
    copied: 'Skopiowano',
    download: 'Pobierz cały plik',
    output: 'Wynik',
    picture: 'Plik',
    exercise: 'Ćwiczenie',
    solution: 'Pokaż rozwiązanie',
    solutionHint: 'Dopisz rozwiązanie na końcu pliku.',
    previous: 'Poprzedni',
    next: 'Następny',
    step: 'Krok',
    theme: 'Zmień motyw',
    missing: 'Nie ma takiej strony.',
    source: 'Kod źródłowy',
    license: 'Licencja: GPL-3.0-only, taka jak gema.',
  },
  en: {
    title: 'RbMuJoCoGym_AI tutorials',
    lead: 'Control robots in Ruby: from the first step of a MuJoCo simulation to reinforcement learning and ROS 2.',
    install: 'Installation',
    start: 'Start with installation',
    list: 'Tutorial list',
    basic: 'Basic',
    intermediate: 'Intermediate',
    expert: 'Expert',
    basicLead: 'Environments, actions, rewards, images and first controllers.',
    intermediateLead: 'Custom environments, many copies and agents, physics, datasets.',
    expertLead: 'SAC with HER, PPO, learning from images, planning and ROS 2.',
    done: 'completed',
    markDone: 'Mark as completed',
    markUndone: 'Mark as not completed',
    howTo: (file) => (
      <>
        Create an empty file named <code>{file}</code>. Add the code of each step at the end of it and run the whole
        file with <code>ruby {file}</code>. Below the code you can see what that step prints.
      </>
    ),
    requires: 'Additional gems needed:',
    copy: 'Copy',
    copied: 'Copied',
    download: 'Download the whole file',
    output: 'Output',
    picture: 'File',
    exercise: 'Exercise',
    solution: 'Show the solution',
    solutionHint: 'Add the solution at the end of the file.',
    previous: 'Previous',
    next: 'Next',
    step: 'Step',
    theme: 'Change theme',
    missing: 'There is no such page.',
    source: 'Source code',
    license: 'License: GPL-3.0-only, the same as the gem.',
  },
};

export const LANGUAGES = Object.keys(messages);

const Language = createContext('pl');
export const LanguageProvider = Language.Provider;

export function useLanguage() {
  const lang = useContext(Language);
  return { lang, t: messages[lang] };
}
