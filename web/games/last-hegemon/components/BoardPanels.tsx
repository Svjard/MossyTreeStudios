import type { ComponentProps, ReactNode } from 'react';
import { cardLabel } from '../assets/art.ts';
import { factions, ships, stats, type Board, type Card } from '../logic/rules.ts';
import { Button } from './Button.tsx';
import { CardView } from './CardView.tsx';
import { highlight } from './highlight.ts';

export type Inspect = (title: string, cards: Card[]) => void;

export function EnemyPanel({ board, inspect, ship, target, className = '', children }: {
  board: Board; inspect: Inspect; ship: ReactNode; target?: string; className?: string; children?: ReactNode;
}) {
  const { currentShip, turn } = board;
  const [attack, hull] = stats(board);
  return <section className={'panel stack enemy-panel ' + className + highlight(target === 'enemy')}>
    <h3>{currentShip ? 'Current Enemy — ' + ships[currentShip.rank] + ' (' + factions[currentShip.suit] + ')' : 'Armada defeated'}</h3>
    {ship}
    <dl className="metrics">
      {[
        ['Hull', Math.max(0, hull - turn.damage) + ' / ' + hull],
        ['Attack', attack], ['Shields', turn.shields],
      ].map(([name, value]) => <div key={name} className={highlight(target === String(name).toLowerCase())}><dt>{name}</dt><dd>{value}</dd></div>)}
    </dl>
    <Button className={highlight(target === 'battle-line')} onClick={() => inspect('Battle Line', [...turn.line, ...turn.tags])}>
      Battle Line — {turn.damage} damage
    </Button>
    {turn.disrupted && <p className="muted">Enemy disrupted</p>}
    {children}
  </section>;
}

export function DeckPanel({ board, inspect, onScrap, target, className = '', scrapRef }: {
  board: Board; inspect: Inspect; onScrap?: () => void; target?: string; className?: string;
  scrapRef?: ComponentProps<'button'>['ref'];
}) {
  const { sensorShip } = board;
  return <section className={'panel stack deck-panel ' + className + highlight(target === 'decks')}>
    <h3>Sensor Range</h3>
    <div className="sensor-content">
      {sensorShip && <CardView card={sensorShip} label={ships[sensorShip.rank] + ' ' + cardLabel(sensorShip)}
        className={highlight(target === 'sensor')} />}
      <div className="deck-data">
        <span className={highlight(target === 'armada')}>Armada ({board.armada.length})</span>
        <span className={highlight(target === 'supply')}>Supply <span className={highlight(target === 'supply-count')}>({board.supply.length})</span></span>
        <Button ref={scrapRef} className={highlight(target === 'scrap')} onClick={onScrap ?? (() => inspect('Scrap', board.scrap))}>
          Scrap ({board.scrap.length})
        </Button>
        {board.reserve.length > 0 && <span>Reserve EMP ({board.reserve.length})</span>}
      </div>
    </div>
  </section>;
}
