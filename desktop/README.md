# Actipass desktop app

The Actipass desktop app is the new user interface of Actipass: a Windows desktop application
(built with [Tauri](https://tauri.app/), a Svelte + TypeScript front end and a small Rust shell)
that guides you through a project: data, diary and calibration, settings, processing, quality
check, statistics and tools. It is released together with the classic Actipass app, with the same
version number, and gives the same results.

- **User manual:** [Actipass desktop app user manual](https://github.com/Ergo-Tools/ActiPASS/wiki/Desktop-App-User-Manual)
- **Installer:** the Windows setup (`Actipass_<version>_x64-setup.exe`) installs the app and the
  Actipass engine (which downloads the MATLAB Runtime during setup). No MATLAB licence is needed.

## How it works

The app does no processing itself. It starts the **Actipass engine**, a separate program, and talks to
it over a local socket with JSON-RPC 2.0 (see [`protocol/`](protocol/)). The engine runs the
Actipass algorithms (the MATLAB code in this repository's `algorithms/`, `library/`, `stats/` and
`utils/` folders) and handles the licence. The engine is distributed in compiled form only, under the
[End-User License Agreement](https://github.com/Ergo-Tools/ActiPASS/wiki/License-agreement#license-and-usage-agreement);
its source is not in this repository.

## Contents

| Folder | Contents |
|---|---|
| `app/src/` | front end: window layout (`routes/+page.svelte`), one file per page (`lib/stages/`), shared components (`lib/components/`), state and logic (`lib/*.ts`), styles (`app.css`) |
| `app/src-tauri/` | Rust shell: starting and connecting to the engine, QC figures, mail; Tauri configuration and installer hooks |
| `protocol/` | the JSON-RPC protocol between the app and the engine |
| `engine-matlab/` | the protocol layer of the engine (see its [README](engine-matlab/README.md)) |
| `tools/` | build scripts and a small engine client (Node.js) |
| `docs/building.md` | how to build and run the app |

## Building

See [docs/building.md](docs/building.md). In short: install Node.js, Rust and the Visual Studio C++
build tools; then, in `app/`, `npm ci` once, and `npx tauri dev` (development mode) or
`npx tauri build --no-bundle` (the executable).

The app needs an installed Actipass engine: install the Actipass desktop app once, then choose
**Installed engine** on the app's Engine page. You can also use your own engine that implements the
[protocol](protocol/README.md). `npm run dev:app` and `npm run build:release` are for release builds:
they need the engine source and the engine installer.

## License

The desktop app is licensed under the GNU General Public License, version 3.0 or later; the Actipass
algorithms are licensed under the BSD 3-Clause License. See [LICENSE.md](LICENSE.md).
