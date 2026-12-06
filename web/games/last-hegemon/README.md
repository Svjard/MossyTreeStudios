# Last Hegemon

Last Hegemon is a browser-based sci-fi card game. Command a carrier solo or with up to three AI teammates. Use cards to attack, activate your systems, and defeat all twelve enemy ships.

React renders the menu, tutorial, and mission board. The storm intro and menu starfield use native WebGL shaders.

## Code layout

- `main.tsx` boots React. `App.tsx` owns screen navigation and shared game state.
- `components/` contains reusable UI such as card views, board panels, and dialogs.
- `features/` contains the intro, menu, setup, mission, tutorial, and save-slot UI.
- `logic/` contains game rules, tutorial state, save data, and rules tests.
- `content/` contains copy shared across features, such as specialist descriptions.
- `assets/` contains artwork, audio, and their URL mappings. `styles/` contains the game stylesheet.

## Development

Use Node.js 22.12 or later.

```sh
cd web
npm ci
npm run dev
```

Open the Vite URL to visit the studio home page. Select **Play in browser** to open Last Hegemon at `/games/last-hegemon/`.

Run `npm test` for the game rules tests and `npm run build` to type-check and build the site into `web/dist/`. Use `npm run preview` to serve the production build locally.

See the [studio README](../../../README.md) for the project layout and Cloudflare Workers deployment settings.

**Font attribution** — Sixtyfour by Jens Kutilek, provided by the Google Fonts project under the SIL Open Font License 1.1. [Sixtyfour font source](https://github.com/google/fonts/tree/main/ofl/sixtyfour)
