import { useEffect, useRef, useState } from 'react';
import { cardLabel } from '../../assets/art.ts';
import { Button } from '../../components/Button.tsx';
import { sequence, type Board } from '../../logic/rules.ts';

export function SupplyOrder({ board, confirm }: { board: Board; confirm: (order: number[]) => void }) {
  const [order, setOrder] = useState(() => sequence(Math.min(4, board.supply.length)));
  const moved = useRef<number | null>(null);
  const earlierButtons = useRef(new Map<number, HTMLButtonElement>());
  const submit = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (moved.current !== null) (earlierButtons.current.get(moved.current) ?? submit.current)?.focus();
  }, [order]);
  return <div className="stack">
    <p>Cards are drawn from the top of this list.</p>
    <ol className="stack">
      {order.map((index, position) => {
        const label = cardLabel(board.supply[index]);
        return <li key={index}>{label}{' '}{position > 0 && <Button
          ref={element => {
            if (element) earlierButtons.current.set(index, element);
            else earlierButtons.current.delete(index);
          }}
          aria-label={'Move ' + label + ' earlier'} onClick={() => {
            const next = [...order];
            [next[position - 1], next[position]] = [next[position], next[position - 1]];
            moved.current = index;
            setOrder(next);
          }}>Move earlier</Button>}</li>;
      })}
    </ol>
    <Button primary ref={submit} onClick={() => confirm(order)}>Set Supply order</Button>
  </div>;
}
