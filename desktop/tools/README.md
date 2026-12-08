# tools

- `engine-client.mjs`: small Node.js client of the [engine protocol](../protocol/README.md), used by
  the scripts below. Env `ACTIPASS_ENGINE_EXE` = compiled engine to use instead of `matlab -batch`.
- `engine-smoke.mjs`: protocol smoke test of the engine without the app
  (`node tools/engine-smoke.mjs [projectDir]`; env `ACTIPASS_MATLAB` = MATLAB executable).
- `engine-batch.mjs`: run one real batch through the engine (to compare with a batch of the classic GUI).
- `build_engine.m` (only with the engine source): compiles the engine and its installer (run in MATLAB
  R2026b).
- `build-release.mjs` (`npm run build:release` in `app/`): builds `Actipass_<version>_x64-setup.exe`,
  which runs the engine installer. Version from `ActiPASS_UI_MATLAB2024.prj` (one source for app,
  engine and both installers); stops if the engine installer in `engine-matlab/build/dist` has
  another version. Builds exactly the committed lockfiles: stops if `app/node_modules` differs from
  `package-lock.json` (run `npm ci`), runs cargo with `--locked`, warns about uncommitted lockfiles;
  never updates packages. A copy of the installer goes to `dist/` (not tracked).
- `clean-build.mjs` (`npm run clean` in `app/`): removes build output after a release build: the
  Rust release build (`target/release`), `app/build` and engine builds of older versions. `--all` also
  removes the whole `target/` (the next `npm run dev:app` rebuilds Rust from scratch), `.svelte-kit`
  and the current engine build; `--dry-run` only lists. Keeps `dist/` and `engine-matlab/build/dist`.
