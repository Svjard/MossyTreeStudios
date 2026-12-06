import { defineConfig } from 'vite';

export default defineConfig({
  base: './',
  build: {
    rollupOptions: {
      input: {
        studio: 'index.html',
        brickcraft: 'games/brickcraft/index.html',
        lastHegemon: 'games/last-hegemon/index.html',
      },
    },
  },
});

