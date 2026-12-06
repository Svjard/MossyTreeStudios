import { useEffect, useRef } from 'react';
import { CardView } from '../../components/CardView.tsx';
import { Log } from '../../components/Log.tsx';
import { counterstrikeText } from '../../content/combat-text.ts';
import type { AiPlayback } from '../../logic/mission.ts';
import { totalValue, type AiMove } from '../../logic/rules.ts';

const actionNames: Record<AiMove['kind'], string> = {
  deploy: 'Deploy',
  alpha: 'Alpha Strike +5',
  hold: 'Hold Fire',
  salvage: 'Salvage Run',
  repair: 'Return cards to Supply',
  evade: 'Evasive Maneuvers -5',
  pulse: 'Emergency Pulse',
  pay: 'Scrap cards',
  defeat: 'Unable to defend',
};

export function AiTurnPlayback({ playback, preview }: { playback: AiPlayback; preview: boolean }) {
  const panel = useRef<HTMLElement>(null);
  const { callsign, incoming, move, attack, outcome, damage } = playback;
  const action = move.kind === 'repair' && damage === null ? 'Repair Drone' : actionNames[move.kind];
  const heading = callsign + ' · ' + action;
  const selected = move.kind === 'pay' ? totalValue(move.cards) : undefined;
  const detail = attack ?? (incoming === null ? '' : counterstrikeText(incoming, selected));
  const result = [damage != null && `${damage} hull damage dealt.`, outcome].filter(Boolean).join('\n');

  useEffect(() => {
    panel.current?.closest('.enemy-panel')?.scrollIntoView({ block: 'nearest' });
  }, []);

  return <section ref={panel} className="panel stack ai-playback" aria-label="AI turn">
    <Log><strong>{heading}</strong>
      <span className="ai-playback-phase">{preview ? 'Resolving…' : 'Resolved'}</span>
      {detail && '\n' + detail}
      {!preview && result && <span className="ai-playback-result">{result}</span>}
    </Log>
    {move.cards.length > 0 && <div className="ai-playback-cards" aria-label="Revealed cards"
      key={callsign + ':' + move.kind}>
      {move.cards.map((card, index) => <CardView key={index} card={card} />)}
    </div>}
  </section>;
}
