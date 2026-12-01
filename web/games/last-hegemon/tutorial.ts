import { createBoard, deploy, pay, repair, currentHand, type Board, type Card, type Suit } from './rules.ts';

export const lessons = [
  {
    title: 'Your mission',
    copy: `Command a carrier and defeat the enemy armada before it destroys your crew.

Play alone or work together: use cards to attack enemy ships, activate your systems, and survive their return fire. Defeat all twelve ships — Vanguards, Commanders, then Hegemons — to win.

Your cards are both weapons and protection. Spend them wisely. This short training exercise will teach you one step at a time.`,
  },
  { title: 'Board Layout', copy: 'This is the ship your crew is fighting. This panel shows its identity, remaining Hull, Attack, Shields and the Battle Line.' },
  {
    title: 'Step 1 · Deploy or Hold Fire',
    copy: `Deploy cards to attack, or Hold Fire to go straight to Counterstrike.

Drones (Aces) are worth 1. Play one alone or link it with one other card to combine their values and activate both suits if available.

Swarms (Volleys) use 2–4 number cards of the same rank with a combined value of 10 or less. For example, 4♦ + 4♣ has a value of 8.

Play an EMP alone to disrupt the enemy’s suit immunity and faction trait. You can also spend it as an Emergency Pulse to cancel a Counterstrike before you scrap cards.

For this exercise, select 4♠ and tap Deploy. It deals 4 damage and activates Shields in Step 2.`,
    target: '4♠',
    feedback: 'The enemy took 4 damage. The hull fell from 20 to 16 in the enemy panel. Your card also activated 4 Shields. In a normal turn, the surviving enemy fires back during Counterstrike for 10 - 4 = 6 damage. Next, we’ll learn the systems.',
  },
  {
    title: 'Step 2 · Systems Online',
    copy: `Each suit in your attack activates a system using the attack value.

♥ Repair: Choose cards from the Scrap pile equal to the attack value (or all of them, if there are fewer) and place them face-down on the bottom of the Supply deck.
♦ Scan: Going clockwise, players draw one card at a time from the Supply until a number of cards equal to the attack value has been drawn. Skip anyone at their hand limit; nobody may ever exceed it.
♣ Overcharge: Damage from the current attack is doubled.
♠ Shields: During the Counterstrike step, reduce the ship’s attack by the attack value you played. Shields stack across every ♠ played by any player and last until the ship is defeated.

Systems are mandatory. Repair resolves before Scan. An enemy is immune to its own suit system unless disrupted. Next, we will show how each system behaves.`,
  },
  { title: 'Step 2 · Scan System ♦', copy: 'Deploying 3♦ from your hand will allow 3 cards to be drawn from the Supply. With AI teammates, draw one card at a time clockwise, skipping full hands, until 3 cards have been drawn.', target: '3♦', feedback: 'Scan drew three cards. Notice your hand and Supply count.' },
  { title: 'Step 2 · Repair System ♥', copy: 'Deploying 2♥ from your hand will allow you to select 2 cards from the Scrap pile and place them at the bottom of the Supply pile. Repair does not put them directly in your hand.', target: '2♥', feedback: 'Both cards moved from Scrap to the bottom of Supply.' },
  {
    title: 'Step 2 · Overcharge System ♣',
    copy: 'Deploying 5♣ from your hand doubles the attack value from 5 to 10. Other suits use their original attack value.',
    target: '5♣',
    feedback: '5 × 2 = 10 damage. The Battle Line records 10 total damage against this enemy.',
  },
  {
    title: 'Step 3 · Hull Check',
    copy: 'The crew has dealt 15 of this Vanguard’s 20 Hull. Deploy 5♥ to reach exactly 20 for a Perfect Capture. Exact damage puts the ship on top of Supply; excess damage sends it to Scrap. Either defeats it and skips Counterstrike.',
    target: '5♥',
    feedback: 'Perfect Capture! The Vanguard is on top of Supply. Sensor Range became the current enemy, and damage and Shields reset. No Counterstrike on a finishing blow.',
  },
  {
    title: 'Step 4 · Counterstrike',
    copy: `If the enemy survives, it fires at the active player.

The enemy strikes for 10, its attack value. Your 4 Shields reduce that to 6. To cover the 6 damage, scrap cards from your hand. Tap 6♥ and scrap it to pay the damage. Systems do not activate when scrapping. If your hand cannot cover the damage, everyone loses. After payment, play passes clockwise.`,
    target: '6♥',
    feedback: '6♥ paid the remaining 6 damage and went to Scrap. Your next turn can begin.',
  },
  {
    title: 'Training complete',
    copy: `Every turn: Deploy or Hold Fire → Systems Online → Hull Check → Counterstrike.

Damage already dealt to an enemy carries over to the next player’s turn. Shields also remain active, protecting each player during Counterstrike. Both reset when that enemy is defeated. Defeat all twelve enemy ships to win.

Roles, enemy traits, Drone links, Volleys and EMPs add further tactics in a full mission.`,
  },
] satisfies { title: string; copy: string; target?: string; feedback?: string }[];

export const hullCheckIntroduction = `After the systems step, we compare accumulated damage to the enemy’s hull.

The Battle Line shows 15 damage already dealt. Hull shows 5 / 20: this enemy has 5 Hull left. Next, use a card to finish the attack.`;

export const boardTour = [
  { panel: 'enemy', target: 'enemy', title: 'Enemy Panel', copy: lessons[1].copy },
  { panel: 'enemy', target: 'current-enemy', title: 'Current Enemy', copy: 'The face-up card identifies your target. Jacks are Vanguards, Queens are Commanders, and Kings are Hegemons. Its suit determines its immunity and faction trait.' },
  { panel: 'enemy', target: 'hull', title: 'Hull', copy: 'Hull is the enemy’s health. Here, 20 / 20 means 20 Hull remains out of 20. Reach that total to defeat it or match it exactly for a Perfect Capture.' },
  { panel: 'enemy', target: 'attack', title: 'Attack', copy: 'This enemy fires back for 10 damage if it survives your turn. You pay the remaining Counterstrike by scrapping cards from your hand.' },
  { panel: 'enemy', target: 'shields', title: 'Shields', copy: 'Shields reduce the enemy’s Counterstrike. Playing spades adds Shields. They stack across crew turns and reset when the enemy is defeated.' },
  { panel: 'enemy', target: 'battle-line', title: 'Battle Line', copy: 'Cards deployed against this ship stay here. Their accumulated damage helps the whole crew defeat it. Select Battle Line to inspect the played cards.' },
  { panel: 'decks', target: 'decks', title: 'Card Decks', copy: 'This section previews the next enemy and tracks the shared decks. The numbers in parentheses show how many cards remain.' },
  { panel: 'decks', target: 'sensor', title: 'Sensor Range', copy: 'This face-up card becomes the current enemy when your crew defeats the ship above.' },
  { panel: 'decks', target: 'armada', title: 'Armada', copy: 'The Armada holds the enemies waiting beyond Sensor Range. A full mission begins with twelve enemies.' },
  { panel: 'decks', target: 'supply', title: 'Supply', copy: 'Scan draws from Supply, and Repair returns cards to its bottom. In a full solo mission, two EMPs are kept separately in Reserve.' },
  { panel: 'decks', target: 'scrap', title: 'Scrap', copy: 'Discarded cards go here. Select Scrap to inspect the pile. Repair can recycle these cards into Supply.' },
  { panel: 'hand', target: 'hand', title: 'Your Hand', copy: 'These are your available cards. You use them both to attack and to survive Counterstrikes.' },
  { panel: 'hand', target: 'hand-card', title: 'A Card in Your Hand', copy: 'Number cards are worth their rank, and Aces are worth 1. The suit activates a system when deployed. This four of spades can attack for 4 and raise 4 Shields.' },
  { panel: 'hand', target: 'browse', title: 'Browse Your Cards', copy: 'Swipe or use the arrows to browse. The counter shows your position in the hand. In the next lesson, select a card and press Deploy.' },
] as const;

export interface Training {
  step: number;
  done: boolean;
  board: Board;
}

export function createTraining(step: number): Training {
  const board = createBoard('Cadet', 'Veteran', 'Pilot', 0);
  const card = (rank: Exclude<Card['rank'], 'EMP'>, suit: Suit): Card => ({ rank, suit });
  board.currentShip = { rank: 'J', suit: step === 4 ? '♥' : '♦' };
  board.sensorShip = { rank: 'J', suit: '♠' };
  board.armada = [];
  board.reserve = [];
  board.supply = [card('2', '♠'), card('8', '♥'), card('9', '♣'), card('A', '♦')];
  board.crew[0].hand = [card('4', '♠'), card('6', '♥'), card('2', '♣')];
  board.turn.usedRoles = ['Pilot'];
  if (step === 4) board.crew[0].hand = [card('3', '♦'), card('4', '♥')];
  if (step === 5) {
    board.crew[0].hand = [card('2', '♥'), card('4', '♣')];
    board.scrap = [card('6', '♦'), card('7', '♠')];
  }
  if (step === 6) board.crew[0].hand = [card('5', '♣'), card('2', '♥')];
  if (step >= 4 && step <= 6) board.turn.shields = 10;
  if (step === 7) {
    board.armada = [{ rank: 'Q', suit: '♥' }];
    board.crew[0].hand = [card('5', '♥'), card('2', '♠')];
    board.turn.damage = 15;
    board.turn.line = [card('8', '♥'), card('7', '♦')];
  }
  if (step === 8) deploy(board, [0]);
  if (step === lessons.length - 1) board.crew[0].hand = [card('3', '♥'), card('4', '♣')];
  return { step, done: !lessons[step].target, board };
}

export function train(training: Training, indices: number[]): boolean {
  const { board, step } = training;
  if (training.done) return false;
  if (board.turn.phase === 'repair') {
    if (!repair(board, indices)) return false;
  } else {
    const card = currentHand(board)[indices[0]];
    if (indices.length !== 1 || !card || card.rank + card.suit !== lessons[step].target) return false;
    if (!(step === 8 ? pay(board, indices) : deploy(board, indices))) return false;
  }
  training.done = board.turn.phase !== 'repair';
  return true;
}
