import { useEffect, useRef, useState } from 'react';
import levelPassedUrl from './assets/level-passed.mp3';
import woodCrackUrl from './assets/wood-crack.mp3';
import stoneUrl from './assets/sprites/bricks/stone/stone_128x128_0_intact.png';

import referenceWood from './assets/sprites/bricks/wood/wood_96x32_0_intact@4x.png';
import alternateWood from './assets/sprites/bricks/wood/wood_192x64_0_intact@2x.png';

const woodUrls = [referenceWood, alternateWood];
const faceWidth = 40, faceHeight = faceWidth / 3;
const depthX = 4, depthY = 6;
const brickWidth = faceWidth + depthX, brickHeight = faceHeight + depthY;
const width = 400, height = 530;
const paddleWidth = 82, paddleY = 484, radius = 8;
const clamp = (n: number, low: number, high: number) => Math.max(low, Math.min(n, high));

export function FirstLevel({ onMenu, volume }: { onMenu: () => void; volume: number }) {
  const board = useRef<HTMLCanvasElement>(null);
  const [result, setResult] = useState('');
  const [balls, setBalls] = useState(3);
  const [round, setRound] = useState(0);
  const [ready, setReady] = useState(true);

  useEffect(() => {
    const canvas = board.current!;
    const ctx = canvas.getContext('2d')!;
    const woods = woodUrls.map(url => {
      const image = new Image();
      image.src = url;
      return image;
    });
    const stone = new Image();
    stone.src = stoneUrl;
    const bricks = Array.from({ length: 16 }, (_, i) => ({
      x: 10 + (i % 8) * 48, y: 60 + Math.floor(i / 8) * (brickHeight + 4), alive: true,
      wood: woods[i === 0 ? 0 : Math.floor(Math.random() * woods.length)],
    }));
    const splinters: {
      x: number; y: number; vx: number; vy: number; angle: number; spin: number;
      length: number; thickness: number; life: number; age: number;
      roll: number; rollSpeed: number; liftSpeed: number; wood: HTMLImageElement; grain: number;
    }[] = [];
    const reduceMotion = matchMedia('(prefers-reduced-motion: reduce)').matches;
    let paddle = width / 2, x = paddle, y = paddleY - radius;
    let vx = 0, vy = 0, lives = 3, running = false, ended = false;
    let frame = 0, last = 0;
    const keys = new Set<string>();
    const clearKeys = () => keys.clear();
    let audio: AudioContext | undefined;
    let crack: AudioBuffer | undefined;
    let victory: AudioBuffer | undefined;
    let gain: GainNode | undefined;
    function launch() {
      if (running || ended) return;
      if (volume && window.AudioContext) {
        if (!audio) {
          audio = new AudioContext();
          const context = audio;
          const loadSound = (url: string) => fetch(url)
            .then(response => response.arrayBuffer())
            .then(bytes => context.decodeAudioData(bytes));
          void loadSound(levelPassedUrl).then(buffer => { victory = buffer; }).catch(() => {});
          void loadSound(woodCrackUrl)
            .then(buffer => { crack = buffer; })
            .catch(() => {});
          gain = audio.createGain();
          gain.gain.value = volume / 100;
          gain.connect(audio.destination);
        }
        void audio.resume().catch(() => {});
      }
      vx = 95;
      vy = -263;
      running = true;
      setReady(false);
    }
    function key(event: KeyboardEvent) {
      if (ended || !['ArrowLeft', 'ArrowRight', 'Space'].includes(event.code)) return;
      if (event.code === 'Space' && document.activeElement instanceof HTMLButtonElement) return;
      event.preventDefault();
      if (event.type === 'keyup') keys.delete(event.code);
      else {
        keys.add(event.code);
        if (event.code === 'Space' && !event.repeat) launch();
      }
    }
    let drag: { id: number; start: number; paddle: number; time: number; moved: boolean } | null = null;
    function pointer(event: PointerEvent) {
      if (ended) return;
      if (event.type === 'pointerdown' && !drag) {
        canvas.focus();
        canvas.setPointerCapture(event.pointerId);
        drag = { id: event.pointerId, start: event.clientX, paddle, time: performance.now(), moved: false };
      }
      if (drag?.id !== event.pointerId) return;
      const dx = event.clientX - drag.start;
      if (Math.abs(dx) >= 8) drag.moved = true;
      if (event.type === 'pointermove') {
        paddle = clamp(drag.paddle + dx * width / canvas.clientWidth * 1.25, paddleWidth / 2, width - paddleWidth / 2);
      } else if (event.type === 'pointerup' || event.type === 'pointercancel') {
        if (event.type === 'pointerup' && !drag.moved && performance.now() - drag.time < 350) launch();
        drag = null;
      }
    }

    function step(dt: number) {
      const direction = Number(keys.has('ArrowRight')) - Number(keys.has('ArrowLeft'));
      paddle = clamp(paddle + direction * 340 * dt, paddleWidth / 2, width - paddleWidth / 2);
      if (!running) { x = paddle; y = paddleY - radius; return; }
      const prevX = x, prevY = y;
      x += vx * dt;
      y += vy * dt;
      if (x < radius || x > width - radius) { vx = -vx; x = clamp(x, radius, width - radius); }
      if (y < radius) { vy = Math.abs(vy); y = radius; }
      if (vy > 0 && prevY + radius <= paddleY && y + radius >= paddleY &&
          Math.abs(x - paddle) < paddleWidth / 2 + radius) {
        const angle = clamp((x - paddle) / (paddleWidth / 2), -1, 1) * 1.12;
        vx = 280 * Math.sin(angle);
        vy = -280 * Math.cos(angle);
        y = paddleY - radius;
      }
      for (const brick of bricks) {
        if (!brick.alive || x + radius <= brick.x || x - radius >= brick.x + brickWidth ||
            y + radius <= brick.y || y - radius >= brick.y + brickHeight) continue;
        brick.alive = false;
        if (audio?.state === 'running' && crack && gain) {
          const sound = audio.createBufferSource();
          sound.buffer = crack;
          sound.connect(gain);
          sound.onended = () => sound.disconnect();
          sound.start(0, 0, Math.min(.5, crack.duration));
        }
        if (!reduceMotion) {
          for (let n = 0; n < 10; n++) {
            const sx = brick.x + Math.random() * brickWidth;
            const sy = brick.y + Math.random() * brickHeight;
            splinters.push({
              x: sx, y: sy, vx: (sx - x) * 2.6, vy: (sy - y) * 2 - 35,
              angle: Math.random() * .5 - .25, spin: Math.random() * 12 - 6,
              length: 6 + Math.random() * 9, thickness: 2 + Math.random() * 3,
              life: .48 + Math.random() * .2, age: 0,
              roll: Math.random() * Math.PI, rollSpeed: 5 + Math.random() * 8,
              liftSpeed: 80 + Math.random() * 60, wood: brick.wood, grain: Math.random() * .48,
            });
          }
        }
        if (prevX + radius <= brick.x || prevX - radius >= brick.x + brickWidth) vx = -vx;
        else vy = -vy;
        if (bricks.every(b => !b.alive)) {
          ended = true;
          setResult('Level complete');
          if (audio && victory && gain) {
            const cue = audio.createBufferSource();
            cue.buffer = victory;
            cue.connect(gain);
            cue.onended = () => cue.disconnect();
            cue.start();
          }
        }
        break;
      }
      if (y > height + radius) {
        running = false;
        setBalls(--lives);
        if (lives === 0) { ended = true; setResult('Game over'); }
        else setReady(true);
      }
    }

    function draw(now: number) {
      const dt = Math.min((now - (last || now)) / 1000, .04);
      last = now;
      // Small physics steps keep the ball from passing through a thin brick.
      for (let i = 0; i < 4 && !ended; i++) step(dt / 4);
      ctx.setTransform(canvas.width / width, 0, 0, canvas.height / height, 0, 0);
      ctx.clearRect(0, 0, width, height);
      for (const b of bricks) {
        if (b.alive && b.wood.naturalWidth) {
          ctx.save();
          ctx.translate(b.x, b.y);
          ctx.fillStyle = 'rgba(0, 0, 0, .52)';
          ctx.beginPath();
          ctx.roundRect(3, depthY + 3, faceWidth + 1, faceHeight + 1, 2);
          ctx.fill();

          // Project the grain onto a lit top plane and a shaded right end.
          ctx.save();
          ctx.transform(1, 0, -depthX / depthY, 1, depthX, 0);
          ctx.drawImage(b.wood, 0, 0, faceWidth, depthY);
          ctx.fillStyle = 'rgba(255, 217, 153, .32)';
          ctx.fillRect(1, .5, faceWidth - 2, depthY - 1);
          ctx.restore();

          ctx.save();
          ctx.transform(1, -depthY / depthX, 0, 1, faceWidth, depthY);
          ctx.drawImage(b.wood, 0, 0, depthX, faceHeight);
          ctx.fillStyle = 'rgba(33, 15, 5, .62)';
          ctx.fillRect(0, 0, depthX, faceHeight);
          ctx.restore();

          ctx.drawImage(b.wood, 0, depthY, faceWidth, faceHeight);
          ctx.restore();
        }
      }
      for (let i = splinters.length - 1; i >= 0; i--) {
        const chip = splinters[i];
        chip.life -= dt;
        if (chip.life <= 0) { splinters.splice(i, 1); continue; }
        chip.x += chip.vx * dt;
        chip.y += chip.vy * dt;
        chip.vy += 265 * dt;
        chip.angle += chip.spin * dt;
        chip.roll += chip.rollSpeed * dt;
        chip.age += dt;
        const lift = Math.max(0, chip.liftSpeed * chip.age - 200 * chip.age ** 2);
        ctx.save();
        ctx.globalAlpha = Math.min(1, chip.life / .18);
        ctx.fillStyle = 'rgba(0, 0, 0, .32)';
        ctx.beginPath();
        ctx.ellipse(chip.x + lift * .22, chip.y + 2, chip.length * .5, chip.thickness * .55, chip.angle, 0, Math.PI * 2);
        ctx.fill();
        ctx.translate(chip.x, chip.y - lift * .46);
        ctx.rotate(chip.angle);
        ctx.scale(1 + lift / 75, 1 + lift / 75);
        // Project the four longitudinal faces of a rotating, splinter-ended prism.
        for (let face = 0; face < 4; face++) {
          const a = chip.roll + face * Math.PI / 2;
          const b = a + Math.PI / 2;
          const top = Math.sin(a) * chip.thickness;
          const bottom = Math.sin(b) * chip.thickness;
          if (bottom <= top) continue;
          const left = -chip.length / 2 + Math.cos(a) * 1.5;
          const inset = (Math.cos(b) - Math.cos(a)) * 1.5;
          ctx.save();
          ctx.transform(1, 0, inset / (bottom - top), 1, left, top);
          const h = bottom - top;
          ctx.fillStyle = '#c58a52';
          ctx.fillRect(0, 0, chip.length, h);
          if (chip.wood.naturalWidth) {
            const w = chip.wood.naturalWidth, sh = chip.wood.naturalHeight;
            ctx.drawImage(chip.wood, (.1 + chip.grain) * w, .2 * sh, .3 * w, .55 * sh, 0, 0, chip.length, h);
          }
          const shade = .27 + .25 * Math.sin(a + Math.PI / 4);
          ctx.fillStyle = `rgba(46, 22, 10, ${shade})`;
          ctx.fillRect(0, 0, chip.length, h);
          ctx.restore();
        }
        ctx.restore();
      }
      const paddleWood = bricks[0].wood;
      if (paddleWood.naturalWidth) {
        ctx.drawImage(paddleWood, paddle - paddleWidth / 2, paddleY, paddleWidth, 12);
      }
      ctx.save();
      ctx.translate(x, y);
      ctx.fillStyle = '#07070980';
      ctx.beginPath();
      ctx.ellipse(3, 4, radius, radius * .87, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.beginPath();
      ctx.arc(0, 0, radius, 0, Math.PI * 2);
      ctx.clip();
      ctx.fillStyle = '#a6a6b2';
      ctx.fill();
      if (stone.naturalWidth) {
        // Sample the stone face inside its rectangular sprite bevel.
        ctx.drawImage(stone, 16, 16, 96, 96, -radius, -radius, radius * 2, radius * 2);
      }
      const sphere = ctx.createRadialGradient(-3, -3, 0, 0, 0, radius);
      sphere.addColorStop(0, '#fff7dfdc');
      sphere.addColorStop(.28, '#fff4d954');
      sphere.addColorStop(.55, '#23273908');
      sphere.addColorStop(.93, '#141723b5');
      sphere.addColorStop(1, '#555d70aa');
      ctx.fillStyle = sphere;
      ctx.fill();
      ctx.restore();
      if (!ended || splinters.length) frame = requestAnimationFrame(draw);
    }
    canvas.focus();
    window.addEventListener('keydown', key);
    window.addEventListener('keyup', key);
    window.addEventListener('blur', clearKeys);
    const events = ['pointerdown', 'pointermove', 'pointerup', 'pointercancel'] as const;
    for (const name of events) canvas.addEventListener(name, pointer);
    frame = requestAnimationFrame(draw);
    return () => {
      cancelAnimationFrame(frame);
      void audio?.close().catch(() => {});
      window.removeEventListener('keydown', key);
      window.removeEventListener('keyup', key);
      window.removeEventListener('blur', clearKeys);
      for (const name of events) canvas.removeEventListener(name, pointer);
    };
  }, [round, volume]);

  return <main className="brickcraft-level">
    <header><strong>Level 1</strong><span>Balls: {balls}</span><button onClick={onMenu}>Menu</button></header>
    <div className="brickcraft-board">
      <canvas ref={board} width={800} height={1060} tabIndex={0} aria-label="Brickcraft playfield" />
      {ready && !result && <p className="serve-hint">Arrow keys or drag to move<br />Space or tap to launch</p>}
      {result && <div className="level-result"><strong>{result}</strong><button onClick={() => {
        setResult(''); setBalls(3); setReady(true); setRound(r => r + 1);
      }}>Play again</button></div>}
    </div>
  </main>;
}
