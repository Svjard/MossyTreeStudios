import assert from 'node:assert/strict';
import test from 'node:test';
import * as rules from './rules.ts';
import { createTraining, train } from './tutorial.ts';
import { loadSlot, saveSlot } from './storage.ts';

const card = (rank, suit) => ({ rank, suit });
const mission = (hand = [], suit = '♦', teammates = 0, role = 'Gunner') => {
  const board = rules.createBoard('Ace', 'Veteran', role, teammates, () => 0);
  board.currentShip = card('J', suit);
  board.crew[0].hand = hand;
  board.supply = [];
  return board;
};

test('the deck, reserve, roles, and starting hands match each crew size', () => {
  for (let ai = 0; ai < 4; ai++) {
    const board = rules.createBoard('Ace', 'Admiral', 'Pilot', ai, () => 0.5);
    const allShips = [board.currentShip, board.sensorShip, ...board.armada];
    assert.equal(allShips.map(ship => ship.rank).join(''), 'JJJJQQQQKKKK');
    assert.equal(new Set(board.crew.map(member => member.role)).size, ai + 1);
    assert.ok(board.crew.every(member => member.hand.length === 8 - ai));
    const stock = board.supply.concat(...board.crew.map(member => member.hand));
    assert.equal(stock.length, 40 + [0, 1, 2, 2][ai]);
    assert.equal(stock.filter(item => item.rank === 'EMP').length, [0, 1, 2, 2][ai]);
    assert.equal(board.reserve.length, ai === 0 ? 2 : 0);
    assert.deepEqual(rules.stats(board), [12, 22]);
  }
});

test('validates attacks before mutating the hand and applies Swarm Screen', () => {
  const board = mission([card('3', '♦'), card('3', '♣'), card('3', '♠'), card('4', '♥')], '♥');
  assert.equal(rules.deploy(board, [0, 3]), false);
  assert.equal(rules.deploy(board, [0, 0]), false);
  assert.equal(board.crew[0].hand.length, 4);
  assert.equal(rules.deploy(board, [0, 1, 2]), true);
  assert.equal(board.turn.damage, 6);
  assert.equal(board.turn.shields, 9);
  assert.equal(board.turn.remaining, 1);
  assert.equal(rules.pay(board, [0]), true);
  assert.equal(board.turn.phase, 'deploy');
});

test('Repair precedes Scan and requires the exact number of Scrap cards', () => {
  const board = mission([card('2', '♥'), card('A', '♦')], '♣');
  board.scrap = [card('4', '♣'), card('5', '♠'), card('6', '♠'), card('7', '♥')];
  assert.equal(rules.deploy(board, [0, 1]), true);
  assert.equal(board.turn.phase, 'repair');
  assert.equal(rules.repair(board, [0]), false);
  assert.equal(rules.repair(board, [2, 1, 0]), true);
  assert.equal(board.crew[0].hand.length, 3);
  assert.equal(board.supply.length, 0);
  assert.equal(board.turn.remaining, 10);
  assert.equal(rules.pay(board, [0, 0]), false);
  assert.equal(rules.pay(board, [2, 1, 0]), true);
  assert.equal(board.turn.phase, 'deploy');
});

test('defeats all 12 ships, captures exact hits, and advances through the three tiers', () => {
  const board = rules.createBoard('Ace', 'Veteran', 'Gunner', 0, () => 0.3);
  for (let defeated = 0; defeated < 12; defeated++) {
    const ship = board.currentShip;
    const [, hull] = rules.stats(board);
    board.turn.damage = hull - (ship.suit === '♣' ? 7 : 10);
    board.crew[0].hand = [card('10', ship.suit)];
    assert.equal(rules.deploy(board, [0]), true);
    assert.deepEqual(board.supply[0], ship);
    assert.equal(board.turn.captures, defeated + 1);
    assert.equal(board.turn.damage, 0);
  }
  assert.equal(board.currentShip, null);
  assert.equal(board.turn.phase, 'won');
});

test('EMP Disruption, Emergency Pulse, and specialist recharging follow mission phases', () => {
  const emp = { rank: 'EMP', suit: '', copy: 1 };
  const board = mission([emp, card('2', '♣'), card('10', '♣')], '♣');
  assert.equal(rules.deploy(board, [0]), true);
  assert.equal(board.turn.disrupted, true);
  assert.equal(rules.deploy(board, [0], true), true);
  assert.equal(board.turn.damage, 9);
  assert.equal(board.turn.phase, 'counterstrike');
  assert.equal(rules.pulse(board, 0, 0, true), true);
  assert.equal(board.reserve.length, 1);
  assert.equal(rules.canUseRole(board, 0, 'Gunner'), false);
  assert.equal(rules.deploy(board, [0]), true);
  assert.equal(rules.canUseRole(board, 0, 'Gunner'), true);
});

test('AI deploys, pays Counterstrike, and returns the turn to the human', () => {
  const board = mission([card('10', '♣')], '♠', 1, 'Pilot');
  board.turn.seat = 1;
  board.crew[1].role = 'Engineer';
  board.crew[1].hand = [card('9', '♣'), card('10', '♠')];
  assert.equal(rules.stepAI(board), true);
  assert.equal(board.turn.phase, 'counterstrike');
  assert.equal(rules.stepAI(board), true);
  assert.equal(board.turn.seat, 0);
  assert.equal(board.turn.phase, 'deploy');
});

test('each interactive tutorial exercise resolves through the real rules', () => {
  for (const step of [2, 4, 5, 6, 7, 8]) {
    const training = createTraining(step);
    assert.equal(train(training, [1]), false);
    assert.equal(train(training, [0]), true);
    if (step === 5) {
      assert.equal(training.done, false);
      assert.equal(train(training, [0]), false);
      assert.equal(train(training, [0, 1]), true);
    }
    assert.equal(training.done, true);
  }
});

test('save slots start empty, round-trip an in-progress Repair, and reject malformed saves', () => {
  const data = new Map();
  globalThis.localStorage = { getItem: key => data.get(key) ?? null, setItem: (key, value) => data.set(key, value) };
  try {
    assert.equal(loadSlot(1), undefined);
    const board = mission([card('2', '♥')]);
    board.scrap = [card('4', '♣')];
    assert.equal(rules.deploy(board, [0]), true);
    assert.equal(board.turn.phase, 'repair');
    assert.equal(saveSlot(2, board), true);
    const restored = loadSlot(2);
    assert.deepEqual(restored, board);
    assert.equal(rules.repair(restored, [0]), true);
    assert.equal(loadSlot(1), undefined);
    assert.equal(saveSlot(3, { ...board, turn: { ...board.turn, deployment: null } }), true);
    assert.equal(loadSlot(3), null);
  } finally {
    delete globalThis.localStorage;
  }
});
