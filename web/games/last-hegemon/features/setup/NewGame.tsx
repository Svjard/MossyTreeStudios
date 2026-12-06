import { useEffect, useRef, useState } from 'react';
import { asset } from '../../assets/art.ts';
import { Button } from '../../components/Button.tsx';
import { roleDescriptions } from '../../content/role-descriptions.ts';
import { difficulties, roles, type Difficulty, type Role } from '../../logic/rules.ts';

export function NewGame({ back, launch }: {
  back: () => void; launch: (name: string, difficulty: Difficulty, role: Role, ai: number) => void;
}) {
  const title = useRef<HTMLHeadingElement>(null);
  const [difficulty, setDifficulty] = useState<Difficulty>('Veteran');
  useEffect(() => { title.current?.focus({ preventScroll: true }); }, []);
  return <section className="panel stack setup-panel">
    <h2 ref={title} tabIndex={-1}>New Game</h2>
    <form className="stack" onSubmit={event => {
      event.preventDefault();
      const data = new FormData(event.currentTarget);
      launch(String(data.get('callsign')).trim() || 'Pilot', difficulty, data.get('specialist') as Role, Number(data.get('ai')));
    }}>
      <label className="field">Call Sign<input name="callsign" type="text" maxLength={24} placeholder="Pilot" /></label>
      <fieldset>
        <legend>Specialist Role</legend>
        <div className="role-grid">
          {roles.map(role => <label key={role} className="role-option">
            <input type="radio" name="specialist" value={role} defaultChecked={role === 'Pilot'} />
            <img src={asset(role.toLowerCase() + '.png')} alt="" />
            <strong>{role}</strong><small>{roleDescriptions[role]}</small>
          </label>)}
        </div>
      </fieldset>
      <div className="form-grid">
        <label className="field">Autopilot Crew
          <select name="ai">{[0, 1, 2, 3].map(count => <option key={count}>{count}</option>)}</select>
        </label>
        <label className="field">Difficulty
          <span className="difficulty-controls">
            <select value={difficulty} onChange={event => setDifficulty(event.currentTarget.value as Difficulty)}>
              {difficulties.map(level => <option key={level}>{level}</option>)}
            </select>
            <img className="difficulty-badge" src={asset(difficulty.toLowerCase() + '.png')} alt="" />
          </span>
        </label>
      </div>
      <div className="row"><Button onClick={back}>Back to Main Menu</Button><Button primary type="submit">Launch Mission</Button></div>
    </form>
  </section>;
}
