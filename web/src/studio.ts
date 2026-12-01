function required<T extends Element>(selector: string): T {
  const element = document.querySelector<T>(selector);
  if (!element) throw new Error('Missing studio element ' + selector);
  return element;
}
const motionButton = required<HTMLButtonElement>('#motion-toggle');
let paused = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const icons = {
  pause: '<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M9 5v14m6-14v14"/></svg>',
  play: '<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="m8 5 11 7-11 7Z"/></svg>',
  arrow: '<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M6 18 18 6M6 6h12v12"/></svg>',
  close: '<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14"/></svg>'
};
function updateMotion() {
  required('.logo-stage').classList.toggle('paused', paused);
  motionButton.innerHTML = paused ? icons.play : icons.pause;
  motionButton.setAttribute('aria-pressed', String(paused));
  motionButton.setAttribute('aria-label', paused ? 'Play logo animation' : 'Pause logo animation');
}
motionButton.addEventListener('click', () => { paused = !paused; updateMotion(); });
updateMotion();
const detailsButton = required<HTMLButtonElement>('#details-toggle');
const details = required<HTMLElement>('#game-details');
detailsButton.addEventListener('click', () => {
  const expanded = detailsButton.getAttribute('aria-expanded') === 'true';
  details.hidden = expanded;
  detailsButton.setAttribute('aria-expanded', String(!expanded));
  detailsButton.innerHTML = expanded ? 'Inside the game ' + icons.arrow : 'Close game details ' + icons.close;
  if (!expanded) details.scrollIntoView({behavior: paused ? 'instant' : 'smooth', block: 'nearest'});
});
required('#year').textContent = String(new Date().getFullYear());

// Rain and a single lightning strike share the transparent hero canvas.
const weather = required<HTMLCanvasElement>('.storm-weather');
const context = weather.getContext('2d')!;
const rain = Array.from({length: 115}, () => ({
  x: Math.random(), y: Math.random(),
  speed: 0.38 + Math.random() * 0.42,
  length: 0.02 + Math.random() * 0.035,
  alpha: 0.16 + Math.random() * 0.28
}));
let stormWidth = 1;
let stormHeight = 1;
let stormTime = 0;
let lastFrame = 0;
function resizeStorm() {
  const bounds = weather.getBoundingClientRect();
  stormWidth = bounds.width;
  stormHeight = bounds.height;
  const ratio = Math.min(window.devicePixelRatio || 1, 2);
  weather.width = Math.round(stormWidth * ratio);
  weather.height = Math.round(stormHeight * ratio);
  context.setTransform(ratio, 0, 0, ratio, 0, 0);
}
new ResizeObserver(resizeStorm).observe(weather);
const bolt = [
  [0.54,0.02],[0.52,0.08],[0.53,0.11],[0.49,0.17],
  [0.50,0.19],[0.47,0.25],[0.49,0.24],[0.46,0.31],
  [0.47,0.33],[0.43,0.40]
];
function drawStrike(strength: number) {
  context.save();
  context.strokeStyle = 'rgba(203,233,255,' + strength + ')';
  context.lineWidth = 1.35;
  context.lineJoin = 'round';
  context.shadowColor = '#8bbfff';
  context.shadowBlur = 16;
  context.beginPath();
  bolt.forEach(([x,y], index) => {
    if (index === 0) context.moveTo(x * stormWidth, y * stormHeight);
    else context.lineTo(x * stormWidth, y * stormHeight);
  });
  context.stroke();
  context.restore();
}
function animateStorm(timestamp: number) {
  const delta = lastFrame ? Math.min((timestamp - lastFrame) / 1000, 0.05) : 0;
  lastFrame = timestamp;
  context.clearRect(0, 0, stormWidth, stormHeight);
  if (!paused) {
    stormTime += delta;
    for (const drop of rain) {
      drop.y += drop.speed * delta;
      drop.x -= drop.speed * delta * 0.11;
      if (drop.y > 1.08) { drop.y = -0.08; drop.x = Math.random(); }
      if (drop.x < 0) drop.x += 1;
      context.strokeStyle = 'rgba(179,207,221,' + drop.alpha + ')';
      context.lineWidth = 0.8;
      context.beginPath();
      context.moveTo(drop.x * stormWidth, drop.y * stormHeight);
      context.lineTo((drop.x - drop.length * 0.11) * stormWidth, (drop.y + drop.length) * stormHeight);
      context.stroke();
    }
    const strikeTime = stormTime % 9;
    if (strikeTime >= 2 && strikeTime < 2.24) {
      const strength = Math.pow(1 - (strikeTime - 2) / 0.24, 2);
      const flash = context.createRadialGradient(stormWidth * 0.5, stormHeight * 0.17, 0, stormWidth * 0.5, stormHeight * 0.17, stormWidth * 0.5);
      flash.addColorStop(0, 'rgba(176,214,255,' + strength * 0.15 + ')');
      flash.addColorStop(1, 'rgba(176,214,255,0)');
      context.fillStyle = flash;
      context.fillRect(0, 0, stormWidth, stormHeight);
      drawStrike(strength);
    }
  }
  requestAnimationFrame(animateStorm);
}
requestAnimationFrame(animateStorm);

const legalDialog = required<HTMLDialogElement>('#legal-dialog');
const legalContent = required<HTMLElement>('.legal-content');
let legalOpener: HTMLElement | null = null;
let returnHash = '';
function syncLegalDialog() {
  const policy = ['#privacy-policy', '#terms-of-service'].includes(location.hash)
    ? document.querySelector<HTMLTemplateElement>('template' + location.hash) : null;
  if (policy) {
    if (!legalDialog.open) {
      legalOpener = document.activeElement instanceof HTMLElement ? document.activeElement : null;
      legalDialog.showModal();
    }
    legalContent.replaceChildren(policy.content.cloneNode(true));
    legalContent.scrollTop = 0;
    legalDialog.scrollTop = 0;
    legalContent.focus({preventScroll: true});
  } else if (legalDialog.open) {
    legalDialog.close();
  }
}
document.addEventListener('click', event => {
  const link = (event.target as Element | null)?.closest<HTMLAnchorElement>('a[href="#privacy-policy"], a[href="#terms-of-service"]');
  if (link) {
    if (!legalDialog.open) returnHash = location.hash;
    event.preventDefault();
    if (location.hash === link.hash) syncLegalDialog();
    else location.hash = link.hash;
  }
});
legalDialog.addEventListener('close', () => {
  if (['#privacy-policy', '#terms-of-service'].includes(location.hash)) {
    history.replaceState(null, '', location.pathname + location.search + returnHash);
  }
  if (legalOpener && legalOpener.isConnected) legalOpener.focus({preventScroll: true});
});
window.addEventListener('hashchange', syncLegalDialog);
syncLegalDialog();

