import { useEffect, useRef, type MouseEvent } from 'react';
import { createWebGLSurface } from '../shared/webgl-surface';
import shader from './forge-sparks.frag?raw';

async function strikeMetal(context: AudioContext, volume: number) {
  await context.resume();
  const start = context.currentTime;
  // Inharmonic partials give the hammer a sharp attack and the anvil a ringing tail.
  for (const [frequency, level, duration] of [
    [96, .31, .23], [207, .24, .48], [491, .16, .68],
    [827, .09, .51], [1640, .06, .29], [3190, .04, .07],
  ]) {
    const tone = context.createOscillator();
    const gain = context.createGain();
    tone.frequency.value = frequency;
    gain.gain.setValueAtTime(.00001, start);
    gain.gain.exponentialRampToValueAtTime(level * volume, start + .002);
    gain.gain.exponentialRampToValueAtTime(.00001, start + duration);
    tone.connect(gain).connect(context.destination);
    tone.onended = () => { tone.disconnect(); gain.disconnect(); };
    tone.start(start);
    tone.stop(start + duration);
  }
}

export function MenuActions({ volume, onNewGame }: { volume: number; onNewGame: () => void }) {
  const launchTimer = useRef<number>();
  const canvas = useRef<HTMLCanvasElement>(null);
  const sparks = useRef<(() => void) | null>(null);
  const audio = useRef<AudioContext | null>(null);

  useEffect(() => {
    const surface = createWebGLSurface(canvas.current!, shader);
    let frame = 0;
    if (surface) {
      const setAge = surface.floatUniform('age');
      const setSeed = surface.floatUniform('seed');
      sparks.current = () => {
        cancelAnimationFrame(frame);
        const start = performance.now();
        setSeed(Math.random() * 80);
        function draw(now: number) {
          const age = (now - start) / 1000;
          setAge(age);
          surface!.draw();
          if (age < .95) frame = requestAnimationFrame(draw);
          else if (canvas.current) canvas.current.hidden = true;
        }
        draw(start);
      };
    }
    return () => {
      cancelAnimationFrame(frame);
      clearTimeout(launchTimer.current);
      sparks.current = null;
      surface?.dispose();
      void audio.current?.close();
      audio.current = null;
    };
  }, []);

  function strike(event: MouseEvent<HTMLButtonElement>) {
    if (volume && window.AudioContext) {
      audio.current ??= new AudioContext();
      void strikeMetal(audio.current, volume / 100).catch(() => {});
    }
    const layer = canvas.current;
    if (!layer || !sparks.current || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const bounds = event.currentTarget.getBoundingClientRect();
    layer.width = Math.ceil(bounds.width) + 448;
    layer.style.left = (bounds.left - 224) + 'px';
    layer.style.top = (bounds.bottom - 16) + 'px';
    layer.hidden = false;
    sparks.current();
  }

  return <div className="brickcraft-actions">
    <button type="button" className="primary" onClick={event => {
      if (launchTimer.current !== undefined) return;
      strike(event);
      launchTimer.current = window.setTimeout(onNewGame, 320);
    }}>New Game</button>
    <button type="button" onClick={strike}>Workshop</button>
    <button type="button" onClick={strike}>High Scores</button>
    <button type="button" onClick={strike}>Settings</button>
    <canvas ref={canvas} className="forge-sparks" height={96} hidden aria-hidden="true" />
  </div>;
}


