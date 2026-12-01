import Phaser from 'phaser';
import { asset, cardFrame, cardSheets } from './art.ts';
import type { Enemy } from './rules.ts';

interface DisplayState {
  target: Enemy | null;
  showCarrier: boolean;
  reducedMotion: boolean;
  damage: number;
}

export class TacticalScene extends Phaser.Scene {
  private display: DisplayState = {
    target: null, showCarrier: false, reducedMotion: false, damage: 0,
  };
  private background!: Phaser.GameObjects.Graphics;
  private craft!: Phaser.GameObjects.Image;
  private originY = 0;
  private stars = Array.from({ length: 130 }, (_, index) => ({
    x: (index * 137.3 + index * index * 13.1) % 997 / 997,
    y: (index * 71.7 + index * index * 2.5) % 991 / 991,
    radius: index % 9 === 0 ? 1.3 : .65,
    opacity: .26 + (index % 11) / 22,
  }));

  constructor() {
    super('tactical-display');
  }

  preload(): void {
    this.load.image('carrier-dark', asset('ship_dark.png'));
    for (const rank of ['J', 'Q', 'K'] as const) this.load.image(rank, asset(cardSheets[rank] + '.png'));
  }

  create(): void {
    this.background = this.add.graphics();
    this.craft = this.add.image(0, 0, 'carrier-dark');
    for (const rank of ['J', 'Q', 'K']) {
      if (!this.textures.exists(rank)) continue;
      const texture = this.textures.get(rank);
      const image = texture.getSourceImage() as HTMLImageElement;
      const halfWidth = Math.ceil(image.width / 2);
      const halfHeight = Math.ceil(image.height / 2);
      for (let slot = 0; slot < 4; slot++) {
        const x = (slot % 2) * halfWidth;
        const y = Math.floor(slot / 2) * halfHeight;
        texture.add(String(slot), 0, x, y, Math.min(halfWidth, image.width - x), Math.min(halfHeight, image.height - y));
      }
    }
    this.scale.on(Phaser.Scale.Events.RESIZE, this.draw, this);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => this.scale.off(Phaser.Scale.Events.RESIZE, this.draw, this));
    this.draw();
    document.querySelector('#stage')?.classList.add('renderer-ready');
  }

  setDisplay(display: DisplayState): void {
    const hit = display.target === this.display.target && display.damage > this.display.damage;
    this.display = display;
    if (!this.craft) return;
    this.draw();
    if (hit && !display.reducedMotion) this.cameras.main.flash(210, 24, 65, 92);
  }

  update(time: number): void {
    if (!this.craft || !this.display.showCarrier || this.display.reducedMotion) return;
    this.craft.setY(this.originY + Math.sin(time / 1176) * 6);
    this.craft.setAngle(Math.sin(time / 1754) * .65);
  }

  private draw(): void {
    const { width, height } = this.scale.gameSize;
    const { target, showCarrier } = this.display;
    this.background.clear();
    this.craft.setVisible(Boolean(target || showCarrier));
    if (!target && !showCarrier) return;
    if (showCarrier) {
      for (const star of this.stars) {
        this.background.fillStyle(0xb6e1ff, star.opacity);
        this.background.fillCircle(star.x * width, star.y * height, star.radius);
      }
      this.craft.setTexture('carrier-dark');
    } else if (target) {
      this.craft.setTexture(target.rank, String(cardFrame(target)));
    }
    this.originY = height / 2;
    this.craft.setAngle(0).setPosition(width / 2, this.originY);
    const fitWidth = showCarrier ? Math.min(width * .94, 850) : width - 4;
    const fitHeight = showCarrier ? height * .97 : height - 4;
    this.craft.setScale(Math.max(0, Math.min(fitWidth / this.craft.width, fitHeight / this.craft.height)));
  }
}

export function startTacticalDisplay(scene: TacticalScene): Phaser.Game {
  const parent = document.querySelector<HTMLElement>('#stage')!;
  const game = new Phaser.Game({
    type: Phaser.AUTO,
    parent,
    width: Math.max(parent.clientWidth, 1),
    height: Math.max(parent.clientHeight, 1),
    transparent: true,
    banner: false,
    audio: { noAudio: true },
    scale: { mode: Phaser.Scale.NONE, expandParent: false },
    scene: [scene],
  });
  const observer = new ResizeObserver(() => {
    const { clientWidth: width, clientHeight: height } = parent;
    if (game.isBooted && width && height &&
        (game.scale.gameSize.width !== width || game.scale.gameSize.height !== height)) {
      game.scale.resize(width, height);
    }
  });
  observer.observe(parent);
  game.events.once(Phaser.Core.Events.DESTROY, () => observer.disconnect());
  return game;
}
