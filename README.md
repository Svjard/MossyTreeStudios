# Last Hegemon

Last Hegemon is a browser-based sci-fi card game. Command a carrier solo or with up to three AI teammates. Use cards to attack, activate your systems, and defeat all twelve enemy ships.

## Development

Use Node.js 22.12 or later.

```sh
cd web
npm ci
npm run dev
```

Open the Vite URL to visit the studio home page. Select **Play in browser** to open Last Hegemon at `/games/last-hegemon/`.

Run `npm test` for the game rules tests and `npm run build` to type-check and build the site into `web/dist/`. Use `npm run preview` to serve the production build locally.

See [web/README.md](web/README.md) for the project layout and Cloudflare Workers deployment settings.

**Font attribution** — Sixtyfour by Jens Kutilek, provided by the Google Fonts project under the SIL Open Font License 1.1. [Sixtyfour font source](https://github.com/google/fonts/tree/main/ofl/sixtyfour)
