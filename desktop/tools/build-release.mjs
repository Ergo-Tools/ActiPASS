// build-release.mjs  Build the Actipass installer with the Actipass version.
//
//   npm run build:release        (in app/; extra arguments are passed to `tauri build`)
//   npm run dev:app              (in app/: `tauri dev` with the same version, no engine check)
//
// The version has one source: <param.version> in ActiPASSV2/ActiPASS_UI_MATLAB2024.prj
// (the project the MATLAB GUI is built from). tools/build_engine.m reads the same file for
// the engine exe and its installer. This script
//   1. reads that version (ActiPASSV2 folder from engine-matlab/paths.local.json),
//   2. checks that the engine installer in engine-matlab/build/dist has the same version
//      (otherwise run tools/build_engine.m in MATLAB R2024b first),
//   3. runs `tauri build` with tauri.release.conf.json and {"version": <version>-<PRERELEASE>}, so the
//      app, its Windows file version and the setup name (Actipass_<version>_x64-setup.exe)
//      all carry it. tauri.conf.json keeps a placeholder version for development builds.
//
// A release builds exactly the committed lockfiles (docs/building.md, Dependencies): it stops if
// app/node_modules differs from app/package-lock.json (run `npm ci`), runs cargo with --locked (stops
// if Cargo.lock would change), and warns if a lockfile has uncommitted changes. It never updates packages.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, "..");
const engineDir = path.join(repo, "engine-matlab");
const appDir = path.join(repo, "app");
/** pre-release suffix of the desktop app ("" for a final release); "beta", as the classic Actipass app */
export const PRERELEASE = "beta";

export function actipassVersion() {
  let cfgFile = path.join(engineDir, "paths.local.json");
  if (!fs.existsSync(cfgFile)) cfgFile = path.join(engineDir, "paths.example.json");
  const cfg = JSON.parse(fs.readFileSync(cfgFile, "utf8"));
  const prj = path.resolve(engineDir, cfg.actipass, "ActiPASS_UI_MATLAB2024.prj");
  const m = fs.readFileSync(prj, "utf8").match(/<param\.version>\s*([^<\s]+)\s*<\/param\.version>/);
  if (!m) throw new Error(`no <param.version> in ${prj}`);
  // Tauri needs semver (x.y.z); the MATLAB GUI uses the same three-part form
  if (!/^\d+\.\d+\.\d+$/.test(m[1])) throw new Error(`version ${m[1]} in ${prj} is not x.y.z`);
  return { version: m[1], prj };
}

function fail(msg) {
  console.error(`build-release: ${msg}`);
  process.exit(1);
}

/** differences between app/node_modules and app/package-lock.json (empty if they match) */
export function nodeModulesDiff() {
  const lockFile = path.join(appDir, "package-lock.json");
  // npm writes node_modules/.package-lock.json with what it installed
  const hiddenFile = path.join(appDir, "node_modules", ".package-lock.json");
  if (!fs.existsSync(hiddenFile)) return ["node_modules is missing or was not installed by npm"];
  const lock = JSON.parse(fs.readFileSync(lockFile, "utf8")).packages ?? {};
  const inst = JSON.parse(fs.readFileSync(hiddenFile, "utf8")).packages ?? {};
  const diff = [];
  for (const [k, v] of Object.entries(inst)) {
    const name = k.replace(/^.*node_modules\//, "");
    if (!lock[k]) diff.push(`${name}@${v.version} is installed but not in package-lock.json`);
    else if (lock[k].version !== v.version) diff.push(`${name}: installed ${v.version}, locked ${lock[k].version}`);
  }
  for (const [k, v] of Object.entries(lock)) {
    // optional packages for other platforms are not installed
    if (k && !inst[k] && !v.optional && !v.devOptional) {
      diff.push(`${k.replace(/^.*node_modules\//, "")}@${v.version} is locked but not installed`);
    }
  }
  return diff;
}

/** lockfiles with uncommitted changes (empty if clean or git is not available) */
function dirtyLockfiles() {
  const r = spawnSync("git", ["status", "--porcelain", "--", "app/package-lock.json", "app/src-tauri/Cargo.lock"],
    { cwd: repo, encoding: "utf8" });
  return r.status === 0 ? r.stdout.split("\n").filter(Boolean).map((l) => l.slice(3)) : [];
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  let v;
  try {
    v = actipassVersion();
  } catch (e) {
    fail(e.message);
  }
  console.log(`build-release: version ${v.version} (${v.prj})`);

  // --dev: `tauri dev` with the same version (title bar, About), no engine installer needed
  const dev = process.argv.includes("--dev");
  const distVer = path.join(engineDir, "build", "dist", "version.txt");
  const engineVersion = fs.existsSync(distVer) ? fs.readFileSync(distVer, "utf8").trim() : "";
  if (!dev && engineVersion !== v.version) {
    fail(`engine installer is ${engineVersion || "missing"} (engine-matlab/build/dist), expected ${v.version}.\n` +
      "  Build it first in MATLAB R2024b: cd tools; build_engine");
  }

  const outDir = path.join(appDir, "src-tauri", "target");
  fs.mkdirSync(outDir, { recursive: true });
  const versionConf = path.join(outDir, "version.conf.json");
  // the app carries a pre-release suffix (beta, as the classic app); the engine and the
  // Actipass version stay plain, so both GUIs keep one version number
  const appVersion = PRERELEASE ? `${v.version}-${PRERELEASE}` : v.version;
  console.log(`build-release: app version ${appVersion}`);
  fs.writeFileSync(versionConf, JSON.stringify({ version: appVersion }) + "\n");

  // the engine build the app is released with (engine file version, e.g. 2026.11.3.32718):
  // the app warns when the installed engine is another build (VITE_ENGINE_BUILD)
  const distBuild = path.join(engineDir, "build", "dist", "build.txt");
  const engineBuild = !dev && fs.existsSync(distBuild) ? fs.readFileSync(distBuild, "utf8").trim() : "";
  if (!dev && !engineBuild) fail("engine-matlab/build/dist/build.txt is missing: rebuild the engine (cd tools; build_engine)");
  if (engineBuild) console.log(`build-release: engine build ${engineBuild}`);
  // licence texts and source bundled as licenses/ (tauri.release.conf.json): readGT3xMex in the
  // engine is EUPL-1.2, which requires its source with every binary distribution
  for (const f of ["LICENSE-EUPL-1.2.txt", "NOTICE-readGT3xMex.txt", "readGT3xMex.cpp"]) {
    if (!dev && !fs.existsSync(path.join(engineDir, "build", "dist", f))) {
      fail(`engine-matlab/build/dist/${f} is missing: rebuild the engine (cd tools; build_engine)`);
    }
  }

  // build exactly the committed lockfiles; never update packages here
  if (!dev) {
    const diff = nodeModulesDiff();
    if (diff.length) {
      fail(`app/node_modules differs from package-lock.json:\n  ${diff.slice(0, 10).join("\n  ")}` +
        (diff.length > 10 ? `\n  ... and ${diff.length - 10} more` : "") +
        "\n  Run `npm ci` in app/ (close the development app first), then build again.");
    }
    console.log("build-release: node_modules matches package-lock.json");
    const dirty = dirtyLockfiles();
    if (dirty.length) {
      console.warn(`build-release: WARNING: uncommitted changes in ${dirty.join(", ")}; ` +
        "the installer is not built from committed package versions");
    }
  }

  const extra = process.argv.slice(2).filter((a) => a !== "--dev");
  // arguments after `--` go to cargo: --locked stops if Cargo.lock would have to change
  const cargoArgs = dev || extra.includes("--") ? [] : ["--", "--locked"];
  if (!dev && extra.includes("--")) extra.splice(extra.indexOf("--") + 1, 0, "--locked");
  const args = dev ? ["tauri", "dev", "--config", versionConf, ...extra]
    : ["tauri", "build", "--config", "src-tauri/tauri.release.conf.json", "--config", versionConf, ...extra, ...cargoArgs];
  const r = spawnSync("npx", args, { cwd: appDir, stdio: "inherit", shell: process.platform === "win32",
    env: { ...process.env, VITE_ENGINE_BUILD: engineBuild } });
  if (!dev && r.status === 0) {
    // keep a copy of the installer in dist/ (not tracked), so tools/clean-build.mjs can remove target/
    const setup = `Actipass_${appVersion}_x64-setup.exe`;
    const src = path.join(outDir, "release", "bundle", "nsis", setup);
    if (fs.existsSync(src)) {
      const distDir = path.join(repo, "dist");
      fs.mkdirSync(distDir, { recursive: true });
      fs.copyFileSync(src, path.join(distDir, setup));
      console.log(`build-release: copied the installer to dist/${setup}`);
    } else {
      console.warn(`build-release: ${path.relative(repo, src)} not found; nothing copied to dist/`);
    }
  }
  process.exit(r.status ?? 1);
}
