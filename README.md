# Mossy Tree Studio Web

A TypeScript and Vite site with standalone browser games. The studio home page is at `/`.

## Run locally

Use Node.js 22.12+.

```sh
cd web
npm ci
npm run dev
```

Open the Vite URL in your browser. Select **Play in browser** on the studio homepage.

```sh
npm test
npm run build
npm run preview
```

Deploy the contents of `dist/` to a static host with directory indexes enabled. Publish the entire directory so the studio, game page, and bundled assets stay together. Last Hegemon uses React and native WebGL and stores mission progress locally.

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
