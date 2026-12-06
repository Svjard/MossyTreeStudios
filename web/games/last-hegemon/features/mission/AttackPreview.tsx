import { Log } from '../../components/Log.tsx';
import { attackText } from '../../content/combat-text.ts';
import type { Board, Card } from '../../logic/rules.ts';

export function AttackPreview({ board, cards }: { board: Board; cards: Card[] }) {
  return <Log>{attackText(board, cards)}</Log>;
}
