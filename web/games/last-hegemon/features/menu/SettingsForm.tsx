import { useState } from 'react';
import { Log } from '../../components/Log.tsx';
import type { Settings } from '../../logic/storage.ts';

export function SettingsForm({ initial, onSave }: { initial: Settings; onSave: (settings: Settings) => boolean }) {
  const [settings, setSettings] = useState(initial);
  const [message, setMessage] = useState('');
  return <form id="settings-form" className="stack settings-form" onSubmit={event => {
    event.preventDefault();
    if (!onSave(settings)) setMessage('Settings are active for this session. Browser storage is unavailable.');
  }}>
    {(['music', 'effects'] as const).map(key => <label key={key} className="field">
      {key === 'music' ? 'Music Volume' : 'Sound Effects Volume'}
      <input type="range" min={0} max={100} value={settings[key]} onChange={event => {
        setSettings({ ...settings, [key]: Number(event.currentTarget.value) });
      }} />
      <output>{settings[key]}%</output>
    </label>)}
    <Log>{message}</Log>
  </form>;
}
