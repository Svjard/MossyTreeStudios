import { InstallBanner } from '../shared/InstallBanner';
import { useState } from 'react';
import { createRoot } from 'react-dom/client';
import { Intro } from '../last-hegemon/features/intro/Intro.tsx';
import { loadSettings } from './storage.ts';

import { FirstLevel } from './FirstLevel';
import { MenuActions } from './MenuActions';
import titleImage from './assets/brickcraft-title.png';

function Brickcraft() {
  const [showMenu, setShowMenu] = useState(false);
  const [settings] = useState(loadSettings);
  const [playing, setPlaying] = useState(false);
  if (playing) return <FirstLevel volume={settings.effects} onMenu={() => setPlaying(false)} />;
  return showMenu
    ? <main className="brickcraft-menu">
        <h1><img src={titleImage} alt="Brickcraft" /></h1>
        <InstallBanner name="Brickcraft" />
        <MenuActions volume={settings.effects} onNewGame={() => setPlaying(true)} />
      </main>
    : <Intro effects={settings.effects} start={() => {}} finish={() => setShowMenu(true)} />;
}

createRoot(document.getElementById('root')!).render(<Brickcraft />);



