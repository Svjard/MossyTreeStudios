import { attackText } from '../content/combat-text.ts';
import { canUseRole, stats, stepAI, type AiMove, type Board, type Enemy } from './rules.ts';

export type BoardAction = (board: Board) => boolean;

export function isTerminal(board: Board) {
  return board.turn.phase === 'won' || board.turn.phase === 'lost';
}

export function hasHumanReaction(board: Board) {
  return board.turn.phase === 'counterstrike' && (canUseRole(board, 0, 'Pilot') ||
    (!board.turn.paid && board.crew[0].hand.some(card => card.rank === 'EMP')));
}

export interface AiPlayback {
  move: AiMove;
  callsign: string;
  incoming: number | null;
  attack: string | null;
  outcome: string;
  damage: number | null;
}

export interface DamageImpact {
  target: Enemy;
  hullLost: number;
}

function sameEnemy(before: Board, after: Board) {
  return before.currentShip?.rank === after.currentShip?.rank && before.currentShip?.suit === after.currentShip?.suit;
}

export function clearPreviousTurnMessage(board: Board, previous?: Board) {
  if (board.turn.phase === 'deploy' && (!previous || previous.turn.phase !== 'deploy' ||
      previous.turn.seat !== board.turn.seat || previous.turn.rounds !== board.turn.rounds || !sameEnemy(previous, board))) {
    board.turn.message = '';
  }
}

export function damageImpact(before: Board, after: Board): DamageImpact | undefined {
  const target = before.currentShip;
  if (!target) return;
  const hull = stats(before)[1];
  const hullLost = Math.min(hull, sameEnemy(before, after) ? after.turn.damage : hull) - before.turn.damage;
  if (hullLost > 0) return { target, hullLost };
}

function attackOutcome(board: Board, next: Board) {
  if (!sameEnemy(board, next)) {
    const result = next.turn.captures > board.turn.captures
      ? 'Perfect Capture. The ship goes on top of Supply.'
      : 'Enemy ship defeated. The ship goes to Scrap.';
    return next.turn.phase === 'won' ? result + '\nThe last Hegemon has fallen.' : result;
  }
  return next.turn.phase === 'lost' ? next.turn.message : '';
}

export function previewAiMove(board: Board): { next: Board; playback: AiPlayback } | null {
  const next = structuredClone(board);
  const moves: AiMove[] = [];
  if (!stepAI(next, move => moves.push(move))) return null;
  const [move] = moves;
  const before = board.turn.message;
  const after = next.turn.message;
  const deploying = move.kind === 'deploy' || move.kind === 'alpha';
  const attackPending = deploying && next.turn.phase === 'repair';
  const resolvesAttack = (deploying && !attackPending && move.cards[0]?.rank !== 'EMP') ||
    (move.kind === 'repair' && board.turn.phase === 'repair');
  const message = after === before ? '' : before && after.startsWith(before + '\n') ? after.slice(before.length + 1) : after;
  const outcome = attackPending ? 'Repair resolves before damage is applied.'
    : resolvesAttack ? attackOutcome(board, next) : message;
  clearPreviousTurnMessage(next, board);
  return {
    next,
    playback: {
      move,
      callsign: board.crew[move.seat].callsign,
      incoming: board.turn.phase === 'counterstrike' ? board.turn.remaining : null,
      attack: deploying ? attackText(board, move.cards, move.kind === 'alpha') : null,
      outcome,
      damage: resolvesAttack ? damageImpact(board, next)?.hullLost ?? 0 : null,
    },
  };
}
