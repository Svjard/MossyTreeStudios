
import fragmentSource from './intro-storm.frag?raw';
import { createWebGLSurface } from './webgl-surface.ts';

export function createStormShader(canvas: HTMLCanvasElement, strikeTime: number) {
  const surface = createWebGLSurface(canvas, fragmentSource);
  if (!surface) return null;
  surface.floatUniform('strike_time')(strikeTime);
  const setElapsed = surface.floatUniform('elapsed');

  return {
    draw(elapsed: number) {
      setElapsed(elapsed);
      surface.draw();
    },
    dispose: surface.dispose,
  };
}
