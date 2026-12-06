import { asset, cardFrame, cardLabel, cardSheets } from '../assets/art.ts';
import type { Card } from '../logic/rules.ts';
import { Button } from './Button.tsx';

function cardStyle(card: Card) {
  const frame = cardFrame(card);
  return {
    backgroundImage: 'url("' + asset(cardSheets[card.rank] + '.png') + '")',
    backgroundPosition: (frame % 2) * 100 + '% ' + Math.floor(frame / 2) * 100 + '%',
  };
}

export function CardView({ card, className = '', label = cardLabel(card), active = false, onClick }: {
  card: Card; className?: string; label?: string; active?: boolean; onClick?: () => void;
}) {
  const face = <><span className="card-art" style={cardStyle(card)} /><span className="card-name">{cardLabel(card)}</span></>;
  return onClick
    ? <Button className={'card ' + className} aria-label={label} aria-pressed={active} onClick={onClick}>{face}</Button>
    : <div className={'card-face ' + className} aria-label={label}>{face}</div>;
}
