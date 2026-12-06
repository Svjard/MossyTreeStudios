import { availableCallsigns } from '../content/crew-callsigns.ts';
import { difficulties, enemyRanks, numberRanks, resumeSavedTurn, roles, suits, type Board } from './rules.ts';

export const slots = [1, 2, 3] as const;
export type Slot = typeof slots[number];
export interface Settings {
  music: number;
  effects: number;
}

// Keep the original namespace so existing slots and volume settings still load.
const prefix = 'last-hegemon:phaser:v1:';
const phases = ['deploy', 'repair', 'counterstrike', 'tag_repair', 'command', 'won', 'lost'];
const allRanks = [...numberRanks, ...enemyRanks, 'A'];
const integers = ['damage', 'shields', 'rounds', 'remaining', 'repairCount', 'captures'];
const flags = ['disrupted', 'paid', 'newShip'];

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

export function loadSlot(slot: Slot): Board | null | undefined {
  const data = read('slot:' + slot);
  if (data === undefined) return undefined;
  if (!isBoard(data)) return null;
  const names = availableCallsigns(data.crew.map(member => member.callsign));
  for (let seat = 1; seat < data.crew.length; seat++) {
    if (data.crew[seat].callsign === 'AI ' + seat) data.crew[seat].callsign = names.shift()!;
  }
  return resumeSavedTurn(data);
}

export function saveSlot(slot: Slot, board: Board): boolean {
  return write('slot:' + slot, board);
}

function object(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function has<T extends string>(choices: readonly T[], value: unknown): value is T {
  return typeof value === 'string' && (choices as readonly string[]).includes(value);
}

function count(value: unknown): value is number {
  return typeof value === 'number' && Number.isInteger(value) && value >= 0;
}

function enemy(value: unknown): boolean {
  return object(value) && has(enemyRanks, value.rank) && has(suits, value.suit);
}

function cards(value: unknown): value is Board['supply'] {
  return Array.isArray(value) && value.every(card => object(card) && (card.rank === 'EMP'
    ? card.suit === '' && (card.copy === 1 || card.copy === 2)
    : has(allRanks, card.rank) && has(suits, card.suit)));
}

function isBoard(value: unknown): value is Board {
  if (!object(value) || !has(difficulties, value.difficulty) || !Array.isArray(value.crew) ||
      value.crew.length < 1 || value.crew.length > 4 || value.handLimit !== 9 - value.crew.length ||
      !value.crew.every(member => object(member) && typeof member.callsign === 'string' &&
        has(roles, member.role) && cards(member.hand) && member.hand.length <= (value.handLimit as number))) return false;
  if (!Array.isArray(value.armada) || !value.armada.every(enemy) ||
      (value.sensorShip !== null && !enemy(value.sensorShip)) ||
      !cards(value.supply) || !cards(value.scrap) || !cards(value.reserve)) return false;
  const turn = value.turn;
  if (!object(turn) || !has(phases, turn.phase) || !count(turn.seat) || turn.seat >= value.crew.length ||
      !count(turn.first) || turn.first >= value.crew.length || !Array.isArray(turn.held) ||
      turn.held.length !== value.crew.length || !turn.held.every(held => typeof held === 'boolean') ||
      !Array.isArray(turn.usedRoles) || !turn.usedRoles.every(role => has(roles, role)) ||
      !cards(turn.line) || !cards(turn.tags) || typeof turn.message !== 'string' ||
      !integers.every(key => count(turn[key])) || !flags.every(key => typeof turn[key] === 'boolean') ||
      (turn.phase === 'won' ? value.currentShip !== null : !enemy(value.currentShip))) return false;
  if (turn.phase !== 'repair') return turn.deployment === null;
  const pending = turn.deployment;
  return object(pending) && cards(pending.cards) && pending.cards.length > 0 &&
    Array.isArray(pending.systems) && pending.systems.every(suit => has(suits, suit)) &&
    count(pending.total) && count(pending.bonus) && typeof pending.volley === 'boolean';
}
