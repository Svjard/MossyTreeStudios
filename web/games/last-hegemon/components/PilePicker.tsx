import { useState } from 'react';
import type { Card } from '../logic/rules.ts';
import { Button } from './Button.tsx';
import { CardView } from './CardView.tsx';
import { Log } from './Log.tsx';

export function PilePicker({ title, cards, min, max, confirm, className = '' }: {
  title: string; cards: Card[]; min: number; max: number; confirm: (indices: number[]) => void; className?: string;
}) {
  const [chosen, setChosen] = useState<number[]>([]);
  function toggle(index: number) {
    setChosen(previous => previous.includes(index) ? previous.filter(value => value !== index)
      : previous.length < max ? [...previous, index] : previous);
  }
  return <div className={'stack ' + className}>
    <div className="cards pile-cards">
      {cards.map((card, index) => <CardView key={index} card={card} onClick={() => toggle(index)} active={chosen.includes(index)} />)}
    </div>
    <Log>{chosen.length} selected</Log>
    <Button primary disabled={chosen.length < min} onClick={() => confirm(chosen)}>{title}</Button>
  </div>;
}
