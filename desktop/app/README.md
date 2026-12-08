# app

The Actipass desktop app: a Tauri v2 app with a Svelte 5 + TypeScript front end (SvelteKit, static
adapter, `src/`) and a Rust shell (`src-tauri/`). Identifier: `se.uu.medsci.actipass`.

## Requirements

- Node.js LTS, Rust stable (rustup)
- Windows: Visual Studio Build Tools with "Desktop development with C++", WebView2 (built into Windows 11)
- macOS / Linux: see https://tauri.app/start/prerequisites/

## Commands (run in this folder)

```
npm ci                                  # install the packages of package-lock.json
npx tauri dev                           # run with hot reload
npm run check                           # svelte-check / TypeScript
npx tauri build --no-bundle             # executable only (src-tauri/target/release)
npm run dev:app                         # as tauri dev, with the Actipass version (needs the engine source)
npm run build:release                   # release installer with the engine installer (see ../tools/README.md)
```

See [../docs/building.md](../docs/building.md) for the details.

Icons in `src-tauri/icons` were made from the Actipass logo with `npx tauri icon <png>` (Android/iOS
icons removed).
