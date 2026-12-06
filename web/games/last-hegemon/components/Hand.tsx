import { useRef, useState, type ReactNode } from 'react';
import type { Card } from '../logic/rules.ts';
import { Button } from './Button.tsx';
import { highlight } from './highlight.ts';

export function Hand({ cards, renderCard, gridClass = '', gridWrapper, highlightBrowse = false }: {
  cards: Card[]; renderCard: (card: Card, index: number) => ReactNode; gridClass?: string;
  gridWrapper?: (grid: ReactNode) => ReactNode; highlightBrowse?: boolean;
}) {
  const grid = useRef<HTMLDivElement>(null);
  const [position, setPosition] = useState(0);
  const page = Math.min(position, Math.max(0, cards.length - 1));

  function browse(index: number) {
    if (!grid.current) return;
    const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
    grid.current.scrollTo({ left: grid.current.clientWidth * index, behavior: reducedMotion ? 'instant' : 'smooth' });
    setPosition(index);
  }

  const row = <div ref={grid} className={'hand-grid ' + gridClass} onScroll={event => {
    const target = event.currentTarget;
    if (target.clientWidth) setPosition(Math.round(target.scrollLeft / target.clientWidth));
  }}>
    {cards.map((card, index) => <div className="hand-slot" key={index}>{renderCard(card, index)}</div>)}
  </div>;

  return <>
    {gridWrapper ? gridWrapper(row) : row}
    {cards.length > 0 && <div className={'hand-navigation' + highlight(highlightBrowse)}>
      <Button aria-label="Previous card" disabled={page === 0} onClick={() => browse(page - 1)} />
      <span>{page + 1} / {cards.length}</span>
      <Button aria-label="Next card" disabled={page === cards.length - 1} onClick={() => browse(page + 1)} />
    </div>}
  </>;
}
