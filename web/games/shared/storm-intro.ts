import { asset } from '../last-hegemon/assets/art.ts';
import { createStormShader } from './storm-shader.ts';

const logoHold = 700;
const strike = logoHold + 1080;
const duration = 3980;
const trunk = [[.86, 0], [.8, .1], [.83, .17], [.76, .22], [.78, .28], [.7, .36],
  [.73, .43], [.65, .51], [.68, .58], [.59, .66], [.63, .74], [.57, .79], [.6, .89], [.56, 1]];
const branches = [
  [[.83,.17],[.71,.23],[.73,.29],[.62,.33],[.59,.45],[.52,.55]],
  [[.73,.43],[.82,.48],[.79,.55],[.91,.59],[.87,.66],[.97,.75]],
  [[.65,.61],[.52,.67],[.55,.75],[.47,.79],[.43,.9]],
];

export function mountStorm(
  host: HTMLElement, options: { reduceMotion: boolean; effects: number },
  onFinish: () => void,
) {
  let canvas = document.createElement('canvas');
  const shader = options.reduceMotion ? null : createStormShader(canvas, (strike - logoHold) / 1000);
  if (!shader) canvas = document.createElement('canvas');
  canvas.setAttribute('aria-hidden', 'true');
  host.append(canvas);

  const context = shader ? null : canvas.getContext('2d');
  let frame = 0;
  let timer = 0;
  let started = false;
  let finished = false;
  let audio: AudioContext | undefined;
  let width = 0;
  let height = 0;
  const thunderData = options.effects && !options.reduceMotion && 'AudioContext' in window
    ? fetch(asset('lightning_pcm.wav')).then(response => response.arrayBuffer()).catch(() => null)
    : null;
  let drops: { x: number; y: number; speed: number; length: number; alpha: number; weight: number }[] = [];
  const resize = new ResizeObserver(([entry]) => {
    ({ width, height } = entry.contentRect);
    const density = Math.min(window.devicePixelRatio || 1, 1.5);
    canvas.width = Math.round(width * density);
    canvas.height = Math.round(height * density);
    if (shader) {
      if (!started && canvas.width && canvas.height) shader.draw(0);
      return;
    }
    if (options.reduceMotion) return;
    context?.setTransform(density, 0, 0, density, 0, 0);
    drops = Array.from({ length: Math.min(550, Math.round(width * height / 2800) + 85) }, () => {
      const layer = Math.random();
      return {
        x: Math.random(), y: Math.random(),
        speed: .36 + layer * 1.25,
        length: .02 + layer * .09,
        alpha: .14 + layer * .33,
        weight: .5 + layer * 1.5,
      };
    });
  });
  resize.observe(host);

  function dispose(): void {
    if (finished) return;
    finished = true;
    cancelAnimationFrame(frame);
    clearTimeout(timer);
    resize.disconnect();
    shader?.dispose();
    if (audio) void audio.close().catch(() => {});
    canvas.remove();
  }

  function finish(): void {
    if (finished) return;
    dispose();
    onFinish();
  }

  async function scheduleThunder(): Promise<void> {
    if (!thunderData) return;
    try {
      // Resume in the button gesture so the delayed strike can play on mobile.
      const ctx = new AudioContext();
      audio = ctx;
      const at = ctx.currentTime + strike / 1000;
      await ctx.resume();
      const data = await thunderData;
      if (finished || !data) return;
      const buffer = await ctx.decodeAudioData(data);
      if (finished || ctx.currentTime > at + .25) return;
      const source = ctx.createBufferSource();
      const volume = ctx.createGain();
      volume.gain.value = options.effects / 100;
      source.buffer = buffer;
      source.connect(volume).connect(ctx.destination);
      source.start(Math.max(at, ctx.currentTime));
    } catch {
      // Visual timing is independent of browser audio permission.
    }
  }

  function draw(elapsed: number): void {
    if (elapsed < logoHold || !canvas.width || !canvas.height) return;
    const rainTime = (elapsed - logoHold) / 1000;
    if (shader) {
      shader.draw(rainTime);
      return;
    }
    if (!context) return;
    context.clearRect(0, 0, width, height);
    const fade = Math.min(rainTime / .38, 1);
    context.fillStyle = 'rgba(24,53,87,' + fade * .12 + ')';
    context.fillRect(0, 0, width, height);
    context.lineCap = 'round';
    for (const drop of drops) {
      const extent = drop.length * Math.min(height, 760);
      const travel = (drop.y + rainTime * drop.speed) % 1.18;
      const y = (travel - .09) * height;
      const x = drop.x * (width + height * .24) - y * .24;
      context.strokeStyle = 'rgba(188,207,224,' + drop.alpha * fade + ')';
      context.lineWidth = drop.weight;
      context.beginPath();
      context.moveTo(x, y);
      context.lineTo(x + extent * .24, y - extent);
      context.stroke();
    }

    const age = (elapsed - strike) / 1000;
    if (age < 0 || age > .65) return;
    const flash = Math.exp(-age * 8);
    context.fillStyle = 'rgba(142,191,247,' + flash * .32 + ')';
    context.fillRect(0, 0, width, height);
    context.shadowColor = '#729dff';
    context.shadowBlur = 15;
    for (const [index, points] of [trunk, ...branches].entries()) {
      context.lineWidth = index === 0 ? 2.5 : 1.1;
      context.strokeStyle = 'rgba(223,240,255,' + Math.exp(-age * 10) * (index === 0 ? 1 : .7) + ')';
      context.beginPath();
      for (const [point, [x, y]] of points.entries()) {
        if (point === 0) context.moveTo(x * width, y * height);
        else context.lineTo(x * width, y * height);
      }
      context.stroke();
    }
    context.shadowBlur = 0;
  }

  function play(): void {
    if (started || finished) return;
    started = true;
    void scheduleThunder();
    const since = performance.now();
    function animate(timestamp: number): void {
      draw(timestamp - since);
      frame = requestAnimationFrame(animate);
    }
    if (!options.reduceMotion) frame = requestAnimationFrame(animate);
    timer = window.setTimeout(finish, options.reduceMotion ? logoHold : duration);
  }

  return { play, finish, dispose };
}

export function stormIntro(
  host: HTMLElement, options: { reduceMotion: boolean; effects: number },
  onStart: () => void, onFinish: () => void,
): void {
  const logo = document.createElement('img');
  logo.src = asset('mossy_tree_studio.png');
  logo.alt = 'Mossy Tree Studio';
  const start = document.createElement('button');
  start.type = 'button';
  start.className = 'primary start-game';
  start.textContent = 'Start Game';
  const skip = document.createElement('button');
  skip.type = 'button';
  skip.textContent = 'Skip Intro';
  skip.hidden = true;
  host.replaceChildren(logo);
  const { play, finish } = mountStorm(host, options, () => {
    host.removeEventListener('keydown', key);
    host.replaceChildren();
    onFinish();
  });
  host.append(start, skip);

  function key(event: KeyboardEvent): void {
    if (start.hidden && event.key === 'Escape') finish();
  }

  start.addEventListener('click', () => {
    start.hidden = true;
    skip.hidden = false;
    skip.focus({ preventScroll: true });
    onStart();
    play();
  }, { once: true });
  skip.addEventListener('click', finish);
  host.addEventListener('keydown', key);
  start.focus({ preventScroll: true });
}
