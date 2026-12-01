import { stormIntro } from '../shared/storm-intro.ts';
import { loadSettings, saveSettings } from './storage.ts';

const storm = document.querySelector<HTMLElement>('#storm')!;
const settings = loadSettings();
const motionPreference = matchMedia('(prefers-reduced-motion: reduce)');
const music = new Audio();
music.preload = 'none';
// music.src = asset('menu_music.mp3');
music.loop = true;

enum ScreenType {
  Intro,
  Menu,
}

let currentScreen: ScreenType = ScreenType.Intro;

function resetView(next: ScreenType): void {
  currentScreen = next;
}

function intro(): void {
  resetView(ScreenType.Intro);
  stormIntro(storm, { effects: settings.effects, reduceMotion: motionPreference.matches }, () => {
    if (settings.music) {
      music.muted = true;
      void music.play().catch(() => {});
    }
  }, () => {
    
  });
}