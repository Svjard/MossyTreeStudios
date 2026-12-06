import { useState } from 'react';
import { Button } from '../../components/Button.tsx';
import { Log } from '../../components/Log.tsx';
import type { Board } from '../../logic/rules.ts';
import { loadSlot, slots, type Slot } from '../../logic/storage.ts';

export function SlotList({ saving, onChoose }: {
  saving: boolean; onChoose: (slot: Slot, stored: Board | null | undefined) => boolean;
}) {
  const [saved] = useState(() => slots.map(loadSlot));
  const [message, setMessage] = useState('');
  return <div className="stack slot-list">
    {slots.map((slot, index) => {
      const stored = saved[index];
      const label = stored ? stored.crew[0].callsign + ' — ' + stored.difficulty + ' — ' + stored.crew.length + ' crew'
        : stored === undefined ? 'Empty' : 'Unavailable';
      return <Button key={slot} className="slot" disabled={!saving && !stored} onClick={() => {
        if (!onChoose(slot, stored)) setMessage('The mission could not be saved. Browser storage may be full or unavailable.');
      }}>Slot {slot} — {label}</Button>;
    })}
    <Log>{message}</Log>
  </div>;
}
