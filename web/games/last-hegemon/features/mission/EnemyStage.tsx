import { useLayoutEffect, useRef } from 'react';
import { createWebGLSurface } from '../../../shared/webgl-surface.ts';
import { asset, cardFrame, cardLabel, cardSheets } from '../../assets/art.ts';
import type { DamageImpact } from '../../logic/mission.ts';
import type { Enemy } from '../../logic/rules.ts';
import fragmentSource from './damage-impact.frag?raw';

export function EnemyStage({ target, impact }: { target: Enemy; impact?: DamageImpact }) {
  const canvas = useRef<HTMLCanvasElement>(null);
  const frame = cardFrame(target);

  useLayoutEffect(() => {
    const element = canvas.current;
    if (!element || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const { width, height } = element.getBoundingClientRect();
    element.width = Math.max(1, Math.round(width));
    element.height = Math.max(1, Math.round(height));
    const surface = createWebGLSurface(element, fragmentSource);
    if (!surface) return;

    const setTime = surface.floatUniform('elapsed');
    const start = performance.now();
    let animation = 0;
    function draw(now: number) {
      setTime((now - start) / 1000);
      surface!.draw();
      animation = requestAnimationFrame(draw);
    }
    draw(start);
    return () => {
      cancelAnimationFrame(animation);
      surface.dispose();
    };
  }, [impact]);

  return <div id="stage" aria-hidden="true">
    <div className="stage-art">
      <div className="enemy-sprite">
        <img src={asset(cardSheets[target.rank] + '.png')} alt=""
          style={{ left: (frame % 2) * -100 + '%', top: Math.floor(frame / 2) * -100 + '%' }} />
        {impact && <>
          <canvas ref={canvas} className="stage-impact" />
          <span className="stage-impact-amount">−{impact.hullLost} Hull</span>
        </>}
      </div>
    </div>
  </div>;
}
