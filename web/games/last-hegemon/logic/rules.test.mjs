import assert from 'node:assert/strict';
import test from 'node:test';
import * as rules from './rules.ts';
import { clearPreviousTurnMessage, damageImpact, previewAiMove } from './mission.ts';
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
    assert.equal(board.turn.seat, 0);
    assert.equal(board.turn.first, 0);
    assert.equal(board.turn.damage, 0);
  }
});

test('AI crew callsigns are unique and do not match the human callsign', () => {
  const board = rules.createBoard('arden', 'Veteran', 'Pilot', 3, () => 0);
  const names = board.crew.map(member => member.callsign.toLowerCase());
  assert.equal(new Set(names).size, board.crew.length);
  assert.equal(names[0], 'arden');
  assert.ok(names.slice(1).every(name => !/^ai \d+$/.test(name)));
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

test('Disruption follows crew order', () => {
  const [, diamonds] = rules.suits;
  const board = mission([], diamonds, 2, 'Pilot');
  board.crew.forEach((player, seat) => {
    player.hand = [{ rank: 'EMP', suit: '', copy: seat + 1 }];
  });
  for (const seat of [1, 2, 0]) {
    assert.equal(rules.deploy(board, [0]), true);
    assert.equal(board.turn.phase, 'deploy');
    assert.equal(board.turn.seat, seat);
  }
  assert.equal(board.turn.rounds, 1);
});

test('Evasive Maneuvers leaves the active player owing the rest of a Counterstrike', () => {
  const [hearts, diamonds, clubs] = rules.suits;
  const board = mission([card('2', diamonds), card('2', clubs)], hearts, 1, 'Pilot');
  board.difficulty = 'Cadet';
  assert.equal(rules.deploy(board, [0]), true);
  assert.equal(board.turn.remaining, 7);

  assert.equal(rules.evade(board, 0), true);
  assert.equal(board.turn.phase, 'counterstrike');
  assert.equal(board.turn.seat, 0);
  assert.equal(board.turn.remaining, 2);
  assert.match(board.turn.message, /2 Counterstrike damage remains/);
  assert.equal(previewAiMove(board), null);

  assert.equal(rules.pay(board, [0]), true);
  assert.equal(board.turn.remaining, 0);
  assert.equal(board.turn.seat, 1);
  assert.ok(board.scrap.some(item => item.rank === '2' && item.suit === clubs));

  board.crew[1].hand = [card('2', diamonds), card('2', clubs)];
  board.turn.usedRoles = [];
  assert.equal(rules.deploy(board, [0]), true);
  assert.equal(rules.evade(board, 0), true);
  const defense = previewAiMove(board);
  assert.equal(defense.playback.incoming, 2);
  assert.equal(defense.playback.move.seat, 1);
  assert.equal(defense.playback.move.kind, 'pay');
  assert.equal(defense.next.turn.seat, 0);
});

test('Counterstrike payment uses card value without activating suit systems or Drone tags', () => {
  const [hearts, diamonds, clubs, spades] = rules.suits;
  const payment = [card('A', hearts), card('9', hearts)];
  const board = mission([...payment, card('2', spades)], diamonds);
  assert.equal(rules.hold(board), true);
  assert.equal(rules.pay(board, [0, 1]), true);
  assert.equal(board.turn.phase, 'deploy');
  assert.deepEqual(board.scrap, payment);
  assert.deepEqual(board.turn.tags, []);
  assert.deepEqual(board.supply, []);

  const tagged = mission([card('A', hearts), card('10', clubs)], diamonds);
  assert.equal(rules.deploy(tagged, [0]), true);
  assert.equal(rules.pay(tagged, [0]), true);
  assert.equal(tagged.turn.phase, 'tag_repair');
  assert.equal(tagged.turn.repairCount, 1);
  assert.deepEqual(tagged.turn.tags, [card('A', hearts)]);
});

test('a finishing blow passes the next enemy encounter to the next crew member', () => {
  const [hearts, diamonds, , spades] = rules.suits;
  for (const [finisher, opener] of [[0, 1], [1, 2], [2, 0]]) {
    const board = mission([], diamonds, 2, 'Pilot');
    board.sensorShip = card('J', hearts);
    board.turn.seat = finisher;
    board.turn.damage = 10;
    board.turn.rounds = 2;
    board.crew.forEach(player => { player.hand = [{ rank: 'EMP', suit: '', copy: 1 }]; });
    board.crew[finisher].hand.unshift(card('10', spades));

    assert.equal(rules.deploy(board, [0]), true);
    assert.deepEqual(board.currentShip, card('J', hearts));
    assert.equal(board.turn.phase, 'deploy');
    assert.equal(board.turn.seat, opener);
    assert.equal(board.turn.first, opener);
    assert.equal(board.turn.rounds, 0);
    assert.equal(previewAiMove(board)?.playback.move.seat, opener === 0 ? undefined : opener);

    for (let turn = 0; turn < board.crew.length; turn++) {
      assert.equal(rules.deploy(board, [0]), true);
      assert.equal(board.turn.rounds, turn === board.crew.length - 1 ? 1 : 0);
    }
    assert.equal(board.turn.seat, opener);
  }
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

test('attack preview shows Overcharge, enemy traits, and direct suit effects without changing the board', () => {
  const [hearts, diamonds, clubs, spades] = rules.suits;
  const overcharge = mission([card('10', clubs)], diamonds);
  const before = structuredClone(overcharge);
  assert.deepEqual(rules.previewAttack(overcharge, overcharge.crew[0].hand), {
    attack: 20, overcharge: true, damage: 20, repair: null, scan: null, shield: null, blocked: null,
  });
  assert.deepEqual(overcharge, before);
  assert.equal(rules.deploy(overcharge, [0]), true);
  assert.equal(overcharge.turn.captures, 1);

  const volley = mission([card('3', diamonds), card('3', clubs), card('3', spades)], hearts);
  const preview = rules.previewAttack(volley, volley.crew[0].hand);
  assert.equal(preview.attack, 18);
  assert.equal(preview.damage, 6);
  assert.equal(preview.shield, 9);
  assert.equal(preview.scan, 0);
  rules.deploy(volley, [0, 1, 2]);
  assert.equal(volley.turn.damage, preview.damage);
  assert.equal(volley.turn.shields, preview.shield);

  const resistance = mission([card('5', clubs)], clubs);
  assert.equal(rules.previewAttack(resistance, resistance.crew[0].hand).blocked, 'Overcharge');
  assert.equal(rules.previewAttack(resistance, resistance.crew[0].hand).damage, 2);
  resistance.turn.disrupted = true;
  assert.equal(rules.previewAttack(resistance, resistance.crew[0].hand).damage, 10);

  const repairAndScan = mission([card('2', hearts), card('A', diamonds)], clubs);
  repairAndScan.scrap = [card('4', clubs)];
  const supplyPreview = rules.previewAttack(repairAndScan, repairAndScan.crew[0].hand);
  assert.equal(supplyPreview.repair, 1);
  assert.equal(supplyPreview.scan, 1);
  rules.deploy(repairAndScan, [0, 1]);
  rules.repair(repairAndScan, [0]);
  assert.match(repairAndScan.turn.message, /Repair returned 1, Scan drew 1/);
});

test('AI playback reveals the exact deployment and Counterstrike payment before committing either', () => {
  const [hearts, diamonds, clubs] = rules.suits;
  const board = mission([card('10', clubs)], diamonds, 1, 'Pilot');
  board.turn.seat = 1;
  const attack = card('4', clubs);
  const defense = [card('6', hearts), card('5', diamonds)];
  board.crew[1].role = 'Navigator';
  board.crew[1].hand = [attack, ...defense];

  const deployment = previewAiMove(board);
  assert.equal(board.turn.damage, 0);
  assert.deepEqual(board.crew[1].hand, [attack, ...defense]);
  assert.equal(deployment.playback.move.kind, 'deploy');
  assert.deepEqual(deployment.playback.move.cards, [attack]);
  assert.equal(deployment.next.turn.damage, 8);
  assert.equal(deployment.playback.attack, 'Attack: 8 (Overcharge)\nExpected Damage: 8');
  assert.equal(deployment.playback.outcome, '');
  assert.equal(deployment.playback.damage, 8);

  const counterstrike = previewAiMove(deployment.next);
  assert.equal(counterstrike.playback.incoming, 10);
  assert.equal(counterstrike.playback.move.kind, 'pay');
  assert.deepEqual(counterstrike.playback.move.cards, defense);
  assert.deepEqual(counterstrike.next.scrap, defense);
  assert.equal(counterstrike.next.turn.seat, 0);
  assert.match(counterstrike.playback.outcome, /Scrapped cards worth 11/);
  assert.equal(counterstrike.next.turn.message, '');
  assert.equal(counterstrike.playback.damage, null);
  assert.equal(deployment.next.turn.remaining, 10);
});

test('AI Alpha Strike shows shield and expected damage even when the enemy is defeated', () => {
  const [, diamonds, , spades] = rules.suits;
  const board = mission([], diamonds, 1, 'Pilot');
  board.turn.seat = 1;
  board.turn.damage = 10;
  board.crew[1].role = 'Gunner';
  board.crew[1].hand = [card('9', spades)];
  const { next, playback } = previewAiMove(board);
  assert.equal(playback.move.kind, 'alpha');
  assert.equal(playback.attack, 'Attack: 9\nShield: 9 (Shields)\nExpected Damage: 14');
  assert.equal(playback.outcome, 'Enemy ship defeated. The ship goes to Scrap.');
  assert.equal(next.turn.damage, 0);
  assert.equal(next.turn.message, '');
  assert.equal(playback.damage, rules.stats(board)[1] - 10);
  assert.deepEqual(damageImpact(board, next)?.target, board.currentShip);
});

test('new human turns clear combat reports, including a solo handoff or a new enemy', () => {
  const [, diamonds, , spades] = rules.suits;
  const before = mission([card('2', spades), card('10', spades)], diamonds);
  const solo = structuredClone(before);
  assert.equal(rules.deploy(solo, [0]), true);
  assert.equal(solo.turn.phase, 'counterstrike');
  const afterPayment = structuredClone(solo);
  assert.equal(rules.pay(afterPayment, [0]), true);
  assert.equal(afterPayment.turn.phase, 'deploy');
  assert.equal(afterPayment.turn.seat, solo.turn.seat);
  assert.equal(afterPayment.turn.rounds, solo.turn.rounds + 1);
  clearPreviousTurnMessage(afterPayment, solo);
  assert.equal(afterPayment.turn.message, '');

  const finishing = mission([card('9', spades), card('2', spades)], diamonds);
  finishing.turn.damage = rules.stats(finishing)[1] - 8;
  finishing.sensorShip = card('J', spades);
  const nextEnemy = structuredClone(finishing);
  assert.equal(rules.deploy(nextEnemy, [0]), true);
  assert.equal(nextEnemy.turn.phase, 'deploy');
  assert.match(nextEnemy.turn.message, /Enemy ship defeated/);
  clearPreviousTurnMessage(nextEnemy, finishing);
  assert.equal(nextEnemy.turn.message, '');

  const sameTurn = structuredClone(before);
  assert.equal(rules.reboot(sameTurn), true);
  clearPreviousTurnMessage(sameTurn, before);
  assert.match(sameTurn.turn.message, /Reboot replaced your hand/);
});

test('damage impact waits for Repair and skips attacks that deal zero damage', () => {
  const [hearts, diamonds, clubs] = rules.suits;
  const board = mission([card('4', hearts)], diamonds);
  board.scrap = [card('5', clubs)];
  const pending = structuredClone(board);
  assert.equal(rules.deploy(pending, [0]), true);
  assert.equal(pending.turn.phase, 'repair');
  assert.equal(damageImpact(board, pending), undefined);

  const resolved = structuredClone(pending);
  assert.equal(rules.repair(resolved, [0]), true);
  assert.deepEqual(damageImpact(pending, resolved), { target: board.currentShip, hullLost: 4 });

  const armored = mission([card('2', clubs)], clubs);
  const hit = structuredClone(armored);
  assert.equal(rules.deploy(hit, [0]), true);
  assert.equal(damageImpact(armored, hit), undefined);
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

    const legacy = mission([], rules.suits[1], 2);
    legacy.crew[1].callsign = 'AI 1';
    legacy.crew[2].callsign = 'Hale';
    legacy.turn.phase = 'command';
    legacy.turn.seat = 1;
    assert.equal(saveSlot(1, legacy), true);
    assert.equal(loadSlot(1).turn.seat, 2);
    assert.notEqual(loadSlot(1).crew[1].callsign, 'AI 1');
    assert.equal(loadSlot(1).crew[2].callsign, 'Hale');
    assert.deepEqual(loadSlot(1).crew, loadSlot(1).crew);
    legacy.turn.newShip = true;
    assert.equal(saveSlot(1, legacy), true);
    const encounter = loadSlot(1).turn;
    assert.equal(encounter.seat, 2);
    assert.equal(encounter.first, 2);
    assert.equal(encounter.phase, 'deploy');
  } finally {
    delete globalThis.localStorage;
  }
});
