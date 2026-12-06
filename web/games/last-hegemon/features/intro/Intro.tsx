import { useLayoutEffect, useRef, useState } from 'react';
import { mountStorm } from '../../../shared/storm-intro.ts';
import { asset } from '../../assets/art.ts';
import { Button } from '../../components/Button.tsx';

export function Intro({ effects, start, finish }: { effects: number; start: () => void; finish: () => void }) {
  const host = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);
  const storm = useRef<ReturnType<typeof mountStorm> | null>(null);
  const [started, setStarted] = useState(false);
  useLayoutEffect(() => {
    const effect = mountStorm(host.current!, {
      effects,
      reduceMotion: matchMedia('(prefers-reduced-motion: reduce)').matches,
    }, finish);
    storm.current = effect;
    return effect.dispose;
  }, [effects, finish]);
  useLayoutEffect(() => { button.current?.focus({ preventScroll: true }); }, [started]);
  return <main id="storm" className="storm" aria-label="Mossy Tree Studio intro" onKeyDown={event => {
    if (started && event.key === 'Escape') storm.current?.finish();
  }}>
    <img src={asset('mossy_tree_studio.png')} alt="Mossy Tree Studio" />
    <div ref={host} className="storm-layer" aria-hidden="true" />
    {started ? <Button ref={button} onClick={() => storm.current?.finish()}>Skip Intro</Button>
      : <Button ref={button} primary className="start-game" onClick={() => {
        start();
        storm.current?.play();
        setStarted(true);
      }}>Start Game</Button>}
  </main>;
}
