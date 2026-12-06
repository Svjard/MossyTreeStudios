import { availableCallsigns } from '../content/crew-callsigns.ts';

export const suits = ['♥', '♦', '♣', '♠'] as const;
export const roles = ['Pilot', 'Gunner', 'Engineer', 'Navigator'] as const;
export const difficulties = ['Cadet', 'Veteran', 'Admiral'] as const;
export const numberRanks = ['2', '3', '4', '5', '6', '7', '8', '9', '10'] as const;
export const enemyRanks = ['J', 'Q', 'K'] as const;

export type Suit = typeof suits[number];
export type Role = typeof roles[number];
export type Difficulty = typeof difficulties[number];
export type EnemyRank = typeof enemyRanks[number];
export type Rank = typeof numberRanks[number] | EnemyRank | 'A' | 'EMP';
export type Card = { rank: Exclude<Rank, 'EMP'>; suit: Suit } | { rank: 'EMP'; suit: ''; copy: number };
export type Enemy = { rank: EnemyRank; suit: Suit };
export type Phase = 'deploy' | 'repair' | 'counterstrike' | 'tag_repair' | 'command' | 'won' | 'lost';
export type Player = { callsign: string; role: Role; hand: Card[] };

interface Deployment {
  cards: Card[];
  systems: Suit[];
  total: number;
  volley: boolean;
  bonus: number;
}

export interface Turn {
  phase: Phase;
  seat: number;
  first: number;
  held: boolean[];
  damage: number;
  shields: number;
  rounds: number;
  disrupted: boolean;
  line: Card[];
  tags: Card[];
  usedRoles: Role[];
  remaining: number;
  paid: boolean;
  repairCount: number;
  captures: number;
  message: string;
  deployment: Deployment | null;
  newShip: boolean;
}

export interface Board {
  difficulty: Difficulty;
  crew: Player[];
  handLimit: number;
  currentShip: Enemy | null;
  sensorShip: Enemy | null;
  armada: Enemy[];
  supply: Card[];
  scrap: Card[];
  reserve: Card[];
  turn: Turn;
}

export const systemNames = { '♥': 'Repair', '♦': 'Scan', '♣': 'Overcharge', '♠': 'Shields' };
export const factions = { '♥': 'The Brood', '♦': 'The Syndicate', '♣': 'The Iron Dominion', '♠': 'The Void Corsairs' };
export const ships = { J: 'Vanguard', Q: 'Commander', K: 'Hegemon' };
export const enemyStats = {
  Cadet: { J: [7, 16], Q: [11, 24], K: [15, 32] },
  Veteran: { J: [10, 20], Q: [15, 30], K: [20, 40] },
  Admiral: { J: [12, 22], Q: [17, 33], K: [23, 44] },
};

function shuffle<T>(items: T[], random: () => number): T[] {
  for (let index = items.length - 1; index > 0; index--) {
    const swap = Math.floor(random() * (index + 1));
    [items[index], items[swap]] = [items[swap], items[index]];
  }
  return items;
}

export function createBoard(callsign: string, difficulty: Difficulty, role: Role, ai: number, random = Math.random): Board {
  const armada = enemyRanks.flatMap(rank => shuffle(suits.map(suit => ({ rank, suit })), random));
  const supply: Card[] = suits.flatMap(suit => [...numberRanks, 'A' as const].map(rank => ({ rank, suit })));
  const emp = (index: number): Card => ({ rank: 'EMP', suit: '', copy: index + 1 });
  supply.push(...Array.from({ length: [0, 1, 2, 2][ai] }, (_, index) => emp(index)));
  shuffle(supply, random);
  const availableRoles = shuffle(roles.filter(candidate => candidate !== role), random);
  const availableNames = ai > 0 ? shuffle(availableCallsigns([callsign]), random) : [];
  const crew: Player[] = [{ callsign, role, hand: [] }];
  for (let index = 0; index < ai; index++) {
    crew.push({ callsign: availableNames[index], role: availableRoles.pop()!, hand: [] });
  }
  const handLimit = [8, 7, 6, 5][ai];
  for (let index = 0; index < handLimit; index++) {
    for (const player of crew) player.hand.push(supply.shift()!);
  }
  return {
    difficulty, armada, crew, supply, handLimit, scrap: [], reserve: ai === 0 ? [emp(0), emp(1)] : [],
    currentShip: armada.shift()!, sensorShip: armada.shift()!,
    turn: {
      phase: 'deploy', seat: 0, first: 0, held: crew.map(() => false), damage: 0, shields: 0,
      rounds: 0, disrupted: false, line: [], tags: [], usedRoles: [], remaining: 0,
      paid: false, repairCount: 0, captures: 0, message: '', deployment: null, newShip: false,
    },
  };
}

export function value(card: Card): number {
  const special = { A: 1, J: 10, Q: 15, K: 20, EMP: 0 };
  return card.rank in special ? special[card.rank as keyof typeof special] : Number(card.rank);
}
export const totalValue = (cards: readonly Card[]) => cards.reduce((total, card) => total + value(card), 0);
export const currentHand = (board: Board) => board.crew[board.turn.seat].hand;
export const stats = (board: Board) => board.currentShip ? enemyStats[board.difficulty][board.currentShip.rank] : [0, 0];
export const canUseRole = (board: Board, seat: number, role: Role) =>
  board.crew[seat]?.role === role && !board.turn.usedRoles.includes(role);

function validIndices(cards: Card[], indices: number[]): boolean {
  return new Set(indices).size === indices.length &&
    indices.every(index => Number.isInteger(index) && index >= 0 && index < cards.length);
}

function take(cards: Card[], indices: number[]): Card[] {
  const selected = indices.map(index => cards[index]);
  for (const index of [...indices].sort((a, b) => b - a)) cards.splice(index, 1);
  return selected;
}

export function canHold(board: Board): boolean {
  const { seat, held } = board.turn;
  return held.length === 1 ? !held[0] : held.some((didHold, index) => index !== seat && !didHold);
}

export function attackError(cards: Card[]): string {
  if (cards.length === 0) return 'Select a card to deploy.';
  if (cards.length === 1) return '';
  if (cards.some(card => card.rank === 'EMP')) return 'Deploy an EMP by itself.';
  if (cards.some(card => card.rank === 'A')) return cards.length === 2 ? '' : 'A Drone links with one other card.';
  const rank = cards[0].rank;
  if (cards.length > 4 || !numberRanks.some(number => number === rank) || !cards.every(card => card.rank === rank)) {
    return 'A Volley needs two to four number cards of the same rank.';
  }
  return totalValue(cards) > 10 ? 'A Volley can total at most 10.' : '';
}

export function activeSystems(board: Board, cards: Card[]): Suit[] {
  return suits.filter(suit =>
    (board.turn.disrupted || board.currentShip?.suit !== suit) && cards.some(card => card.suit === suit));
}

function planDeployment(board: Board, cards: Card[], alpha: boolean): Deployment {
  return {
    cards, systems: activeSystems(board, cards), total: totalValue(cards),
    volley: cards.length > 1 && cards.every(card => card.rank !== 'A'), bonus: alpha ? 5 : 0,
  };
}

function deploymentRepairCount(board: Board, deployment: Deployment): number {
  return deployment.systems.includes('♥') ? Math.min(deployment.total, board.scrap.length) : 0;
}

function deploymentPower(board: Board, { cards, systems, total, volley, bonus }: Deployment) {
  const overcharge = systems.includes('♣');
  const multiplier = overcharge ? 2 : 1;
  const attack = total * multiplier;
  let damage = attack;
  if (!board.turn.disrupted && board.currentShip?.suit === '♥' && volley) damage = value(cards[0]) * multiplier;
  if (!board.turn.disrupted && board.currentShip?.suit === '♣' && !volley) damage = Math.max(0, damage - 3);
  return { attack, overcharge, damage: damage + tagCount(board, '♣') + bonus };
}

export function previewAttack(board: Board, cards: readonly Card[], alpha = false) {
  const deployment = planDeployment(board, [...cards], alpha);
  const { systems, total } = deployment;
  const { attack, overcharge, damage } = deploymentPower(board, deployment);
  const repairCount = deploymentRepairCount(board, deployment);
  const openSlots = board.crew.reduce((count, member) => count + board.handLimit - member.hand.length, cards.length);
  const emp = cards[0]?.rank === 'EMP';
  const enemySuit = board.currentShip?.suit;
  return {
    attack, overcharge,
    damage: emp ? 0 : damage,
    repair: systems.includes('♥') ? repairCount : null,
    scan: systems.includes('♦') ? Math.min(total, board.supply.length + repairCount, openSlots) : null,
    shield: systems.includes('♠') ? total : null,
    blocked: enemySuit && !board.turn.disrupted && cards.some(card => card.suit === enemySuit)
      ? systemNames[enemySuit] : null,
  };
}

export function deploy(board: Board, indices: number[], alpha = false): boolean {
  const { turn } = board;
  const hand = currentHand(board);
  if (turn.phase !== 'deploy' || !validIndices(hand, indices)) return false;
  const cards = indices.map(index => hand[index]);
  if (attackError(cards)) return false;
  const emp = cards[0].rank === 'EMP';
  if (alpha && (emp || !canUseRole(board, turn.seat, 'Gunner'))) return false;
  take(hand, indices);
  turn.held[turn.seat] = false;
  if (emp) {
    board.scrap.push(cards[0]);
    turn.disrupted = true;
    turn.message = 'Disruption disabled enemy immunity and traits.';
    turn.newShip = false;
    next(board);
    return true;
  }
  if (alpha) turn.usedRoles.push('Gunner');
  turn.deployment = planDeployment(board, cards, alpha);
  turn.repairCount = deploymentRepairCount(board, turn.deployment);
  if (turn.repairCount > 0) turn.phase = 'repair';
  else resolveAttack(board);
  return true;
}

export function hold(board: Board): boolean {
  if (board.turn.phase !== 'deploy' || !canHold(board)) return false;
  board.turn.held[board.turn.seat] = true;
  board.turn.message = 'Held fire.';
  counterstrike(board);
  return true;
}

export function repair(board: Board, indices: number[]): boolean {
  const { phase, repairCount } = board.turn;
  if ((phase !== 'repair' && phase !== 'tag_repair') || indices.length !== repairCount ||
      !validIndices(board.scrap, indices)) return false;
  board.supply.push(...take(board.scrap, indices));
  if (phase === 'repair') resolveAttack(board);
  else next(board);
  return true;
}

export function salvage(board: Board, indices: number[]): boolean {
  const hand = currentHand(board);
  if (board.turn.phase !== 'deploy' || !canUseRole(board, board.turn.seat, 'Engineer') ||
      indices.length === 0 || indices.length > Math.min(2, board.handLimit - hand.length) ||
      !validIndices(board.scrap, indices)) return false;
  hand.push(...take(board.scrap, indices));
  board.turn.usedRoles.push('Engineer');
  board.turn.message = 'Salvage Run recovered ' + indices.length + ' from Scrap.';
  return true;
}

export function plotCourse(board: Board, order: number[]): boolean {
  const peek = board.supply.slice(0, 4);
  if (board.turn.phase !== 'deploy' || !canUseRole(board, board.turn.seat, 'Navigator') ||
      order.length === 0 || order.length !== peek.length || !validIndices(peek, order)) return false;
  board.supply.splice(0, order.length, ...order.map(index => peek[index]));
  board.turn.usedRoles.push('Navigator');
  board.turn.message = 'Plot Course reordered the top of Supply.';
  return true;
}

export function evade(board: Board, seat: number): boolean {
  const { turn } = board;
  if (turn.phase !== 'counterstrike' || !canUseRole(board, seat, 'Pilot')) return false;
  turn.usedRoles.push('Pilot');
  const absorbed = Math.min(5, turn.remaining);
  turn.remaining -= absorbed;
  turn.message += '\nEvasive Maneuvers absorbed ' + absorbed + ' damage. ' +
    (turn.remaining > 0 ? turn.remaining + ' Counterstrike damage remains.' : 'Counterstrike covered.');
  if (turn.remaining === 0) afterCounterstrike(board);
  return true;
}

export function pay(board: Board, indices: number[]): boolean {
  const { turn } = board;
  const hand = currentHand(board);
  if (turn.phase !== 'counterstrike' || !indices.length || !validIndices(hand, indices)) return false;
  const cards = take(hand, indices);
  board.scrap.push(...cards);
  turn.paid = true;
  const amount = totalValue(cards);
  turn.remaining = Math.max(0, turn.remaining - amount);
  turn.message += '\nScrapped cards worth ' + amount + ' against the Counterstrike.';
  if (turn.remaining === 0) afterCounterstrike(board);
  return true;
}

export function pulse(board: Board, seat: number, index: number, reserve = false): boolean {
  const { turn } = board;
  const pile = reserve ? board.reserve : board.crew[seat]?.hand;
  if (turn.phase !== 'counterstrike' || turn.paid || pile?.[index]?.rank !== 'EMP') return false;
  board.scrap.push(...take(pile, [index]));
  turn.message = 'Emergency Pulse cancelled the Counterstrike.';
  next(board);
  return true;
}

export function reboot(board: Board): boolean {
  const { turn } = board;
  if (!board.reserve.length || (turn.phase !== 'deploy' && turn.phase !== 'counterstrike') ||
      (turn.phase === 'counterstrike' && turn.paid)) return false;
  board.scrap.push(board.reserve.shift()!, ...currentHand(board).splice(0));
  drawCards(board, turn.seat, board.handLimit);
  turn.message = 'Reboot replaced your hand.';
  if (turn.phase === 'deploy') begin(board, turn.seat);
  return true;
}

export function failCounterstrike(board: Board): boolean {
  if (board.turn.phase !== 'counterstrike' || totalValue(currentHand(board)) >= board.turn.remaining) return false;
  board.turn.phase = 'lost';
  board.turn.message = 'The carrier could not pay for the Counterstrike.';
  return true;
}

export function resumeSavedTurn(board: Board): Board {
  // Older saves can be paused at the removed command picker.
  if (board.turn.phase === 'command') {
    if (board.turn.newShip) startEncounter(board);
    else next(board);
  }
  return board;
}

function resolveAttack(board: Board): void {
  const { turn } = board;
  const deployment = turn.deployment!;
  const { cards, systems, total } = deployment;
  const report: string[] = [];
  if (systems.includes('♥')) report.push('Repair returned ' + turn.repairCount);
  if (systems.includes('♦')) {
    const stock = board.supply.length;
    drawCards(board, turn.seat, total);
    report.push('Scan drew ' + (stock - board.supply.length));
  }
  if (systems.includes('♠')) {
    turn.shields += total;
    report.push('Shields +' + total);
  }
  const { overcharge, damage } = deploymentPower(board, deployment);
  if (overcharge) report.push('Overcharge doubled attack value');
  turn.damage += damage;
  const hull = stats(board)[1];
  turn.message = (report.join(', ') || 'Enemy immunity blocked the suit system') +
    '.\n' + damage + ' damage dealt (' + turn.damage + ' of ' + hull + ' hull).';
  for (const card of cards) (card.rank === 'A' ? turn.tags : turn.line).push(card);
  turn.deployment = null;
  if (turn.damage >= hull) defeatShip(board, turn.damage === hull);
  else counterstrike(board);
}

function defeatShip(board: Board, exact: boolean): void {
  const { turn } = board;
  if (exact) {
    board.supply.unshift(board.currentShip!);
    turn.captures++;
  } else {
    board.scrap.push(board.currentShip!);
  }
  board.scrap.push(...turn.line, ...turn.tags);
  Object.assign(turn, {
    line: [], tags: [], usedRoles: [], damage: 0, shields: 0, rounds: 0,
    remaining: 0, disrupted: false,
  });
  turn.message += exact ? '\nPerfect Capture. The ship goes on top of Supply.' : '\nEnemy ship defeated. The ship goes to Scrap.';
  board.currentShip = board.sensorShip;
  board.sensorShip = board.armada.shift() ?? null;
  if (!board.currentShip) {
    turn.phase = 'won';
    turn.message += '\nThe last Hegemon has fallen.';
    return;
  }
  startEncounter(board);
}

function startEncounter(board: Board): void {
  const seat = nextSeat(board);
  board.turn.first = seat;
  board.turn.newShip = false;
  begin(board, seat);
}

function counterstrike(board: Board): void {
  const { turn } = board;
  const hand = currentHand(board);
  const scans = Math.min(tagCount(board, '♦'), board.handLimit - hand.length, board.supply.length);
  hand.push(...board.supply.splice(0, scans));
  const escalation = board.currentShip?.suit === '♠' && !turn.disrupted ? Math.min(10, turn.rounds * 2) : 0;
  turn.remaining = Math.max(0, stats(board)[0] - turn.shields - 2 * tagCount(board, '♠') + escalation);
  turn.paid = false;
  turn.phase = 'counterstrike';
  if (turn.remaining === 0) {
    turn.message += '\nNo Counterstrike damage to pay.';
    afterCounterstrike(board);
  }
}

function afterCounterstrike(board: Board): void {
  board.turn.repairCount = Math.min(tagCount(board, '♥'), board.scrap.length);
  if (board.turn.repairCount > 0) board.turn.phase = 'tag_repair';
  else next(board);
}

function nextSeat(board: Board): number {
  return (board.turn.seat + 1) % board.crew.length;
}

function next(board: Board): void {
  const seat = nextSeat(board);
  if (seat === board.turn.first) board.turn.rounds++;
  begin(board, seat);
}

function begin(board: Board, seat: number): void {
  const { turn } = board;
  turn.seat = seat;
  turn.phase = 'deploy';
  const canSalvage = canUseRole(board, seat, 'Engineer') && board.scrap.length > 0;
  if (!currentHand(board).length && !canHold(board) && !board.reserve.length && !canSalvage) {
    turn.phase = 'lost';
    turn.message = 'No cards to deploy and Hold Fire is unavailable.';
  }
}

function drawCards(board: Board, seat: number, amount: number): void {
  let skipped = 0;
  while (amount > 0 && board.supply.length && skipped < board.crew.length) {
    const hand = board.crew[seat].hand;
    if (hand.length < board.handLimit) {
      hand.push(board.supply.shift()!);
      amount--;
      skipped = 0;
    } else {
      skipped++;
    }
    seat = (seat + 1) % board.crew.length;
  }
}

function tagCount(board: Board, suit: Suit): number {
  return board.currentShip?.suit === suit ? 0 : board.turn.tags.filter(card => card.suit === suit).length;
}

export interface AiMove {
  seat: number;
  kind: 'deploy' | 'alpha' | 'hold' | 'salvage' | 'repair' | 'evade' | 'pulse' | 'pay' | 'defeat';
  cards: readonly Card[];
}

export function stepAI(board: Board, reveal?: (move: AiMove) => void): boolean {
  const { turn } = board;
  if (turn.seat === 0) return false;
  const actor = turn.seat;
  const hand = currentHand(board);
  function perform(kind: AiMove['kind'], action: () => boolean, cards: readonly Card[] = [], seat = actor): boolean {
    if (!action()) return false;
    reveal?.({ seat, kind, cards });
    return true;
  }

  switch (turn.phase) {
    case 'deploy': {
      const count = Math.min(2, board.handLimit - hand.length, board.scrap.length);
      if (count && canUseRole(board, actor, 'Engineer')) {
        return perform('salvage', () => salvage(board, sequence(count)), board.scrap.slice(0, count));
      }
      if (!hand.length) return perform('hold', () => hold(board));
      const systems = activeSystems(board, hand);
      const score = (card: Card) => value(card) *
        (!card.suit || !systems.includes(card.suit) ? 1 : { '♥': 1, '♦': 3, '♣': 2, '♠': 3 }[card.suit]);
      const index = hand.reduce((best, card, i) => score(card) > score(hand[best]) ? i : best, 0);
      const alpha = hand[index].rank !== 'EMP' && canUseRole(board, actor, 'Gunner');
      return perform(alpha ? 'alpha' : 'deploy', () => deploy(board, [index], alpha), [hand[index]]);
    }
    case 'repair':
    case 'tag_repair':
      return perform('repair', () => repair(board, sequence(turn.repairCount)), board.scrap.slice(0, turn.repairCount));
    case 'counterstrike': {
      if (totalValue(hand) < turn.remaining) {
        const pilot = board.crew.findIndex((_, seat) => seat > 0 && canUseRole(board, seat, 'Pilot'));
        if (pilot >= 0) return perform('evade', () => evade(board, pilot), [], pilot);
        if (!turn.paid) {
          for (let seat = 1; seat < board.crew.length; seat++) {
            const index = board.crew[seat].hand.findIndex(card => card.rank === 'EMP');
            if (index >= 0) return perform('pulse', () => pulse(board, seat, index), [board.crew[seat].hand[index]], seat);
          }
        }
        return perform('defeat', () => failCounterstrike(board));
      }
      const sorted = sequence(hand.length).sort((a, b) => value(hand[a]) - value(hand[b]));
      const single = sorted.find(index => value(hand[index]) >= turn.remaining);
      const payment = single === undefined ? [] : [single];
      if (single === undefined) {
        let covered = 0;
        for (const index of sorted.reverse()) {
          payment.push(index);
          covered += value(hand[index]);
          if (covered >= turn.remaining) break;
        }
      }
      return perform('pay', () => pay(board, payment), payment.map(index => hand[index]));
    }
    default:
      return false;
  }
}

export const sequence = (count: number) => Array.from({ length: count }, (_, index) => index);
