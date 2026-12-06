import { useEffect, useState } from 'react';
import './install-banner.css';

type InstallEvent = Event & {
  prompt(): Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
};

const ios = /iPad|iPhone|iPod/.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
const mobile = ios || /Android|Mobile/i.test(navigator.userAgent);
const key = 'install-banner:' + location.pathname.replace(/index\.html$/, '').replace(/\/$/, '');
let hidden = false;
try { hidden = sessionStorage.getItem(key) === 'hidden'; } catch {}
let pending: InstallEvent | undefined;
function hide() {
  hidden = true;
  try { sessionStorage.setItem(key, 'hidden'); } catch {}
  window.dispatchEvent(new Event('install-banner-hidden'));
}
window.addEventListener('beforeinstallprompt', event => {
  if (mobile && !hidden) {
    event.preventDefault();
    pending = event as InstallEvent;
  }
});
window.addEventListener('appinstalled', () => { pending = undefined; hide(); });

export function InstallBanner({ name }: { name: string }) {
  const [dismissed, setDismissed] = useState(hidden);
  const [instructions, setInstructions] = useState(false);
  useEffect(() => {
    const dismiss = () => setDismissed(true);
    window.addEventListener('install-banner-hidden', dismiss);
    return () => window.removeEventListener('install-banner-hidden', dismiss);
  }, []);
  if (!mobile || dismissed || matchMedia('(display-mode: standalone)').matches ||
      (navigator as Navigator & { standalone?: boolean }).standalone) return null;

  async function install() {
    const prompt = pending;
    if (!prompt) { setInstructions(true); return; }
    pending = undefined;
    try {
      await prompt.prompt();
      if ((await prompt.userChoice).outcome === 'accepted') hide();
    } catch { setInstructions(true); }
  }
  return <aside className="game-install" aria-label={`Install ${name}`}>
    <div>
      <strong>{name}</strong>
      {instructions
        ? <p role="status">{ios ? 'In Safari, tap Share, then Add to Home Screen.' :
          'Open your browser menu and choose Install app or Add to Home screen.'}</p>
        : <button type="button" onClick={install}>Add to Home Screen</button>}
    </div>
    <button type="button" aria-label="Dismiss install banner" onClick={hide}>×</button>
  </aside>;
}
