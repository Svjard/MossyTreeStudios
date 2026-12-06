import { useEffect, useRef } from 'react';
import { createWebGLSurface } from '../../../shared/webgl-surface.ts';
import { asset } from '../../assets/art.ts';
import fragmentSource from './starfield.frag?raw';

function Starfield() {
  const canvas = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const element = canvas.current!;
    const motion = matchMedia('(prefers-reduced-motion: reduce)');
    function createRenderer() {
      const surface = createWebGLSurface(element, fragmentSource);
      if (!surface) return null;
      return { surface, density: 0, setDensity: surface.floatUniform('density'), setTime: surface.floatUniform('elapsed') };
    }
    let renderer = createRenderer();
    let frame = 0;
    let previous = 0;
    let elapsed = 0;

    function draw() {
      if (!renderer || !element.width || !element.height) return;
      renderer.setTime(motion.matches ? 0 : elapsed / 1000);
      renderer.surface.draw();
    }

    function resize() {
      if (!renderer) return;
      const { width, height } = element.getBoundingClientRect();
      if (!width || !height) return;
      const density = Math.min(devicePixelRatio || 1, 1.5, 1920 / width, 1080 / height);
      const pixelWidth = Math.round(width * density);
      const pixelHeight = Math.round(height * density);
      if (element.width === pixelWidth && element.height === pixelHeight && renderer.density === density) return;
      if (element.width !== pixelWidth) element.width = pixelWidth;
      if (element.height !== pixelHeight) element.height = pixelHeight;
      renderer.density = density;
      renderer.setDensity(density);
      draw();
    }

    function animate(timestamp: number) {
      if (!renderer || document.hidden) return;
      if (motion.matches) {
        draw();
        return;
      }
      if (timestamp - previous >= 32) {
        if (previous) elapsed += Math.min(timestamp - previous, 100);
        previous = timestamp;
        draw();
      }
      frame = requestAnimationFrame(animate);
    }

    function syncAnimation() {
      cancelAnimationFrame(frame);
      previous = 0;
      draw();
      if (renderer && !motion.matches && !document.hidden) frame = requestAnimationFrame(animate);
    }

    function restore() {
      renderer = createRenderer();
      element.style.visibility = renderer ? '' : 'hidden';
      resize();
      syncAnimation();
    }

    function lost(event: Event) {
      event.preventDefault();
      renderer = null;
      element.style.visibility = 'hidden';
      syncAnimation();
    }

    resize();
    syncAnimation();
    const observer = new ResizeObserver(resize);
    observer.observe(element);
    motion.addEventListener('change', syncAnimation);
    document.addEventListener('visibilitychange', syncAnimation);
    element.addEventListener('webglcontextlost', lost);
    element.addEventListener('webglcontextrestored', restore);
    return () => {
      cancelAnimationFrame(frame);
      observer.disconnect();
      renderer?.surface.dispose();
      motion.removeEventListener('change', syncAnimation);
      document.removeEventListener('visibilitychange', syncAnimation);
      element.removeEventListener('webglcontextlost', lost);
      element.removeEventListener('webglcontextrestored', restore);
    };
  }, []);

  return <canvas ref={canvas} className="starfield" aria-hidden="true" />;
}

export function CarrierStage() {
  return <>
    <Starfield />
    <div id="stage" aria-hidden="true">
      <div className="stage-art"><img className="stage-carrier" src={asset('ship_dark.png')} alt="" /></div>
    </div>
  </>;
}
