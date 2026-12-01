const prefix = 'brickcraft:phaser:v1:';

export interface Settings {
  music: number;
  effects: number;
}

function read(key: string): unknown {
  try {
    const raw = localStorage.getItem(prefix + key);
    return raw === null ? undefined : JSON.parse(raw);
  } catch {
    return null;
  }
}

function write(key: string, value: unknown): boolean {
  try {
    localStorage.setItem(prefix + key, JSON.stringify(value));
    return true;
  } catch {
    return false;
  }
}

export function loadSettings(): Settings {
  const saved = read('settings');
  const record = object(saved) ? saved : {};
  const volume = (value: unknown, fallback: number) =>
    typeof value === 'number' && value >= 0 && value <= 100 ? value : fallback;
  return {
    music: volume(record.music, 70),
    effects: volume(record.effects, 80),
  };
}

export function saveSettings(settings: Settings): boolean {
  return write('settings', settings);
}

function object(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}