import { useEffect, useRef } from 'react';
import { Button } from '../../components/Button.tsx';

export function Menu({ newGame, load, learn, settings }: { newGame: () => void; load: () => void; learn: () => void; settings: () => void }) {
  const start = useRef<HTMLButtonElement>(null);
  useEffect(() => { start.current?.focus({ preventScroll: true }); }, []);
  return <nav className="menu-actions" aria-label="Game menu">
    <Button ref={start} primary onClick={newGame}>New Game</Button>
    <Button onClick={load}>Load Game</Button>
    <Button onClick={learn}>Learn to Play</Button>
    <Button onClick={settings}>Settings</Button>
  </nav>;
}
