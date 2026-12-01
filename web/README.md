# Mossy Tree Studio Web

A TypeScript and Vite site with standalone browser games. The studio home page is at `/`. Last Hegemon runs on its own page at `/games/last-hegemon/`.

## Run locally

Use Node.js 22.12+.

```sh
npm ci
npm run dev
```

Open the Vite URL in your browser. Select **Play in browser** on the studio homepage or open `/games/last-hegemon/` directly.

```sh
npm test
npm run build
npm run preview
```

Deploy the contents of `dist/` to a static host with directory indexes enabled. Publish the entire directory so the studio, game page, and bundled assets stay together. The browser game runs on Phaser 4 and stores mission progress locally.

## Cloudflare deployment

GitHub Actions runs the tests and builds the site on pushes and pull requests. A successful push to `main` deploys the same build to Cloudflare Workers. To run the workflow manually, select **Web CI and deployment** in GitHub Actions and run it from `main` with **Deploy the web build to production** selected.

| GitHub repository setting | Type | Value |
| --- | --- | --- |
| `CLOUDFLARE_WORKER_NAME` | Variable | Name of the existing Worker |
| `CLOUDFLARE_ACCOUNT_ID` | Variable | Account ID for the Worker |
| `CLOUDFLARE_API_TOKEN` | Secret | Account-scoped token with Workers Scripts Edit permission |

Cloudflare uses `public/_redirects` to send existing `/play/` links to `/games/last-hegemon/`.

## Add a game

1. Create `games/<slug>/index.html` next to the game’s TypeScript, styles, and assets.
2. Add the HTML path to `build.rollupOptions.input` in `vite.config.ts`.
3. Add the game to the studio homepage with a link to `games/<slug>/`.

## Last Hegemon

`games/last-hegemon/rules.ts` contains the mission state and turn logic. The Phaser scene renders the tactical display. Native HTML controls support pointer, touch, and keyboard play. The tutorial uses the same rules with fixed practice scenarios.

The game stores preferences and three manual mission saves in the browser for the current site origin.

**Start Game** on the studio logo screen unlocks browser audio and begins the rain and lightning intro. The storm shader runs in WebGL, with a Canvas 2D fallback. Startup honors reduced motion by showing a still logo. **Skip Intro** opens the menu. Thunder follows the sound effects setting.

On phone portrait layouts, swipe across your hand or use the previous and next arrows. Cards stay selected while you browse. Wider layouts show the full hand and place Sensor Range and Crew beside the enemy.

