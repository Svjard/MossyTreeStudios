import { factions, previewAttack, type Board, type Card } from '../logic/rules.ts';

export function attackText(board: Board, cards: readonly Card[], alpha = false) {
  const { attack, overcharge, shield, scan, repair, blocked, damage } = previewAttack(board, cards, alpha);
  const cardCount = (count: number) => count + (count === 1 ? ' card' : ' cards');
  return [
    'Attack: ' + attack + (overcharge ? ' (Overcharge)' : ''),
    shield !== null && 'Shield: ' + shield + ' (Shields)',
    scan !== null && 'Scan: ' + cardCount(scan) + ' drawn from Supply',
    repair !== null && 'Repair: ' + cardCount(repair) + ' returned from Scrap',
    cards[0]?.rank === 'EMP' && 'Disruption disables immunity and the faction trait.',
    blocked && board.currentShip && `${blocked}: ${factions[board.currentShip.suit]} Immune`,
    'Expected Damage: ' + damage,
  ].filter(Boolean).join('\n');
}

export function counterstrikeText(incoming: number, selected?: number) {
  return 'Counterstrike: ' + incoming + (selected === undefined ? '' : '\nSelected: ' + selected);
}
