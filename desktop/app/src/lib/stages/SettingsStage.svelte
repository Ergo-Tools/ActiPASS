<script lang="ts">
  // Settings of the open project: project and mode (licence, ProPASS mode) above, then tabs
  // (nav.svelte.ts settingsTabs): processing, trunk & calf, quality & figures, statistics
  // options (settings.schema.json sections) and the algorithm parameters. Each tab shows how many
  // of its settings differ from the defaults.
  // SPDX-License-Identifier: GPL-3.0-or-later
  import HelpLink from "../components/HelpLink.svelte";
  import { manual } from "../help";
  import { ask } from "@tauri-apps/plugin-dialog";
  import { engine } from "../engine.svelte";
  import { projectName } from "../project.svelte";
  import { batch, settingsUi, setSettings, saveSettingsAsDefault, settingsProjectDir, fieldVisible, type ParamValue, type SettingValue } from "../batch.svelte";
  import SettingsSections from "../components/SettingsSections.svelte";
  import { licenceLabel, propassModeName } from "../licence";
  import { settingsTabs, settingsTab, selectSettingsTab, type SettingsTabId } from "../nav.svelte";
  import { revealItemInDir } from "@tauri-apps/plugin-opener";

  let info = $derived(batch.info);

  // ---- tabs
  // settings of a tab that differ from the defaults: "used" counts those in use (section and field
  // shown), "unused" those of hidden sections or fields (e.g. trunk settings with the trunk
  // accelerometer off): kept in the project, they apply again when they are used
  function changedCount(id: SettingsTabId): { used: number; unused: number } {
    if (id === "params") return { used: changedParams.length, unused: 0 };
    const secs = settingsTabs.find((t) => t.id === id)!.sections as readonly string[];
    const schema = settingsUi.schema;
    const st = info?.settings as Record<string, SettingValue> | undefined;
    let used = 0, unused = 0;
    for (const f of schema?.fields ?? []) {
      if (!secs.includes(f.section) || JSON.stringify(st?.[f.key]) === JSON.stringify(info?.defaults.settings[f.key])) continue;
      const sec = schema!.sections.find((x) => x.id === f.section);
      if (fieldVisible(sec ?? {}, st) && fieldVisible(f, st)) used++; else unused++;
    }
    return { used, unused };
  }
  function countTitle(c: { used: number; unused: number }): string | undefined {
    const pl = (n: number) => `${n} setting${n === 1 ? "" : "s"}`;
    const parts = [];
    if (c.used) parts.push(`${pl(c.used)} changed from the defaults`);
    if (c.unused) parts.push(`${c.used ? c.unused + " more" : pl(c.unused) + " changed from the defaults"} in settings not used now (kept for when they are used)`);
    return parts.length ? parts.join("; ") : undefined;
  }
  // arrow keys move between the tabs (WAI-ARIA tabs pattern, automatic activation)
  function tabKey(e: KeyboardEvent) {
    const i = settingsTabs.findIndex((t) => t.id === settingsTab.id);
    const n = settingsTabs.length;
    const j = e.key === "ArrowRight" ? (i + 1) % n : e.key === "ArrowLeft" ? (i + n - 1) % n :
      e.key === "Home" ? 0 : e.key === "End" ? n - 1 : -1;
    if (j < 0) return;
    e.preventDefault();
    selectSettingsTab(settingsTabs[j].id);
    document.getElementById("settings-tab-" + settingsTabs[j].id)?.focus();
  }
  let connected = $derived(engine.status.state === "connected");
  let running = $derived(batch.running || engine.busy === "batch.run");
  let noProject = $derived(!settingsProjectDir());
  let propass = $derived(!!info?.settings.PROPASS);
  // what ProPASS mode means here (tooltip of the check box; shown under the header while it is on)
  let propassHint = $derived(
    (info?.licence.evaluation ? "Always on in evaluation mode (no valid licence, see About). " :
      info?.licence.propass ? "Always on with a ProPASS licence. " : "") +
    "ProPASS default settings and parameters; only ID format, orientation, visualizations, intensity algorithm " +
    "and the Statistics page choices can be changed.");

  async function setProPASS(on: boolean) {
    if (on && !(await ask("ProPASS mode sets all settings and algorithm parameters of this project back to the defaults " +
      "(except ID format, orientation, visualizations, intensity algorithm and the Statistics page choices) and locks them. " +
      "The project's own settings are kept and come back when ProPASS mode is turned off. Continue?",
      { title: "ProPASS mode", kind: "warning" }))) {
      settingsUi.rev++;
      return;
    }
    await setSettings({ PROPASS: on });
  }

  async function saveDefault() {
    if (await ask("Use this project's settings for new projects? They also become the settings of the App Designer GUI.",
      { title: "Save as defaults" })) await saveSettingsAsDefault();
  }

  // ---- algorithm parameters, grouped by name
  const groups: [string, (k: string) => boolean, string][] = [
    ["Resampling and filter", (k) => k === "Fs" || k === "Fc", "Fs: Hz, Fc: Hz"],
    ["Reference positions", (k) => k.startsWith("Vref"), "degrees: min, max or default angles"],
    ["Minimum bout lengths", (k) => k.startsWith("Bout_"), "s"],
    ["Thresholds", (k) => k.startsWith("Threshold_"), ""],
    ["MET values", (k) => k.startsWith("MET_") || k.startsWith("Wlk_"), "MET"],
  ];
  let paramKeys = $derived(Object.keys(info?.params ?? {}));
  function groupKeys(test: (k: string) => boolean) { return paramKeys.filter(test); }
  let otherKeys = $derived(paramKeys.filter((k) => !groups.some(([, t]) => t(k))));
  function pChanged(k: string) { return JSON.stringify(info?.params[k]) !== JSON.stringify(info?.defaults.params[k]); }
  let changedParams = $derived(paramKeys.filter(pChanged));
  function setParam(k: string, i: number, v: number) {
    const cur = info!.params[k];
    const next: ParamValue = Array.isArray(cur) ? cur.map((x, j) => (j === i ? v : x)) : v;
    setSettings({}, { [k]: next });
  }
  function restoreParams() {
    const p: Record<string, ParamValue> = {};
    for (const k of changedParams) p[k] = info!.defaults.params[k];
    setSettings({}, p);
  }
  let paramsDisabled = $derived(running || noProject || propass);
</script>

<!-- header (as the Quality check toolbar): title, tabs and ProPASS mode in one row, the project's
     settings file and licence in a status line; it stays at the top while a tab scrolls -->
<div class="head">
  <div class="bar">
    <h1>Settings<HelpLink doc={manual("settings")} /></h1>
    {#if connected && info}
      <div class="tabs" role="tablist" aria-label="Settings groups">
        {#each settingsTabs as t (t.id)}
          {@const c = changedCount(t.id)}
          <button type="button" role="tab" id={"settings-tab-" + t.id} aria-controls={"settings-panel-" + t.id}
            aria-selected={settingsTab.id === t.id} tabindex={settingsTab.id === t.id ? 0 : -1}
            class:on={settingsTab.id === t.id} onclick={() => selectSettingsTab(t.id)} onkeydown={tabKey}
            title={countTitle(c)}>
            {t.label}{#if c.used}<span class="badge">{c.used}</span>{:else if c.unused}<span class="dot" aria-label="changed settings not used now"></span>{/if}
          </button>
        {/each}
      </div>
      <span class="spacer"></span>
      <span class="licence" title="Licence (details on the About page)">{licenceLabel(info.licence)}</span>
      {#key settingsUi.rev}
        <label class="check mode" title={propassHint}>
          <input type="checkbox" checked={propass} disabled={info.licence.propass || running || noProject}
            onchange={(e) => setProPASS(e.currentTarget.checked)} />
          {propassModeName(info.licence)}
        </label>
      {/key}
      <HelpLink doc={manual("settings", "mode")} label="Mode" />
    {/if}
  </div>
  {#if connected && info}
    <div class="status">
      {#if noProject}
        <span class="warn">No project open: your default settings for new projects (read only).</span>
      {:else if info.source === "global"}
        <span>Project <strong class="proj">{projectName()}</strong>: no settings of its own yet (starts with your defaults; saved at the first change or batch).</span>
      {:else}
        <span>Project <strong class="proj">{projectName()}</strong></span>
        <span class="sep">·</span>
        <button class="link" title={info.configFile} onclick={() => revealItemInDir(info.configFile)}>settings file</button>
      {/if}
      <span class="sep">·</span>
      <button class="link" onclick={saveDefault} disabled={noProject || running} title="Use this project's settings for new projects">Save as defaults for new projects</button>
      <HelpLink doc={manual("settings", "project-settings")} label="Project settings" />
    </div>
    {#if running}<p class="warn note">A batch is running: settings are read only until it has finished.</p>{/if}
    {#if propass && !noProject}<p class="note pro">{propassHint}</p>{/if}
    {#if settingsUi.errors.PROPASS}<p class="error note">{settingsUi.errors.PROPASS}</p>{/if}
  {/if}
</div>

{#if !connected || !info}
  <div class="card"><p class="warn">Waiting for the engine (see Engine).</p></div>
{:else}

  <div class="panel" role="tabpanel" id={"settings-panel-" + settingsTab.id} aria-labelledby={"settings-tab-" + settingsTab.id}>
  {#if settingsTab.id === "processing"}
    <SettingsSections ids={["processing", "nonwear", "bedtime"]} />
  {:else if settingsTab.id === "devices"}
    <SettingsSections ids={["trunk", "calf"]} />
  {:else if settingsTab.id === "quality"}
    <SettingsSections ids={["qc", "output"]} />
  {:else if settingsTab.id === "stats"}
    <p class="muted intro">Options used whenever statistics are generated. The choices made for each statistics run
      (table format, days, day selection, domains, diary matching, file exclusion, valid days) are on the Statistics page.
      <HelpLink doc={manual("settings", "statistics-options")} label="Statistics options" /></p>
    <SettingsSections ids={["stats", "bouts"]} />
  {:else}
  <div class="card">
    <h2>Algorithm parameters<HelpLink doc={manual("settings", "algorithm-parameters")} label="Algorithm parameters" /></h2>
    <p class="muted">Expert settings of the activity detection and statistics. Change only if you know what they do.</p>
    {#if propass}<p class="warn">Locked in {propassModeName(info?.licence)}.</p>{/if}
    {#if changedParams.length}
      <button class="link" onclick={restoreParams} disabled={paramsDisabled}>Restore defaults ({changedParams.length})</button>
    {/if}
    {#key settingsUi.rev}
      {#each [...groups.map(([t, test, u]) => [t, groupKeys(test), u] as const), ["Other", otherKeys, ""] as const] as [title, keys, unit]}
        {#if keys.length}
          <h3>{title} {#if unit}<span class="muted small">({unit})</span>{/if}</h3>
          <div class="params">
            {#each keys as k}
              {@const v = info.params[k]}
              <div class="param" class:changed={pChanged(k)} title={pChanged(k) ? `Default: ${JSON.stringify(info.defaults.params[k])}` : undefined}>
                <span class="mono">{k}</span>
                <span class="vals">
                  {#each Array.isArray(v) ? v : [v] as x, i}
                    <input type="number" step="any" value={x} disabled={paramsDisabled}
                      onchange={(e) => setParam(k, i, Number(e.currentTarget.value))} />
                  {/each}
                </span>
                {#if settingsUi.errors[k]}<span class="error">{settingsUi.errors[k]}</span>{/if}
              </div>
            {/each}
          </div>
        {/if}
      {/each}
    {/key}
  </div>
  {/if}
  </div>
{/if}

<style>
  .check { display: inline-flex; align-items: center; gap: 0.4rem; }
  .small { font-size: 0.88em; }
  .error { color: var(--err); }
  /* header as the Quality check toolbar: title, tabs (segmented) and ProPASS mode in one row, a status
     line under it; sticky at the top of the scrolling page (main is the scroll container) */
  .head {
    position: sticky; top: 0; z-index: 2;
    margin: -0.5rem 0 1rem; padding: 0.5rem 0 0.6rem;
    background: var(--bg); border-bottom: 1px solid var(--border);
  }
  .bar { display: flex; align-items: center; gap: 0.6rem; flex-wrap: wrap; }
  .bar h1 { margin: 0 0.6rem 0 0; }
  .bar .spacer { flex: 1; }
  .tabs { display: inline-flex; flex-wrap: wrap; }
  .tabs button {
    display: inline-flex; align-items: center; gap: 0.4rem;
    border-radius: 0; margin-left: -1px;
  }
  .tabs button:first-child { border-radius: var(--radius) 0 0 var(--radius); margin-left: 0; }
  .tabs button:last-child { border-radius: 0 var(--radius) var(--radius) 0; }
  .tabs button.on { background: var(--accent); color: var(--accent-text); border-color: var(--accent); position: relative; }
  .tabs button:focus-visible { outline: 2px solid var(--accent); outline-offset: 2px; position: relative; z-index: 1; }
  .badge {
    min-width: 1.15rem; padding: 0 0.3rem; border-radius: 999px;
    font-size: 0.72rem; line-height: 1.15rem; text-align: center;
    background: var(--accent-soft); color: var(--accent);
  }
  .dot { width: 0.45rem; height: 0.45rem; border-radius: 50%; background: var(--accent); opacity: 0.6; }
  .tabs button.on .dot { background: var(--accent-text); }
  .tabs button.on .badge { background: var(--accent-text); color: var(--accent); }
  .mode { font-weight: 500; }
  .licence { padding: 0.15rem 0.6rem; border: 1px solid var(--border); border-radius: 999px; font-size: 0.86rem; color: var(--muted); background: var(--surface); }
  .proj { color: var(--text); font-size: 1rem; font-weight: 600; }
  .status { display: flex; align-items: baseline; flex-wrap: wrap; gap: 0.4rem; margin-top: 0.5rem; font-size: 0.9rem; color: var(--muted); }
  .status .sep { opacity: 0.6; }
  .note { margin: 0.4rem 0 0; font-size: 0.86rem; }
  .pro { display: inline-block; padding: 0.2rem 0.6rem; border-radius: var(--radius); background: var(--accent-soft); color: var(--text); }
  /* sections scrolled to from other pages (goTo) are not hidden under the sticky header */
  :global(section[id^="settings-"]) { scroll-margin-top: 7rem; }
  .intro { margin-top: 0; }
  h3 { font-size: 0.98rem; margin: 1rem 0 0.4rem; }
  .params { display: grid; grid-template-columns: repeat(auto-fill, minmax(20rem, 1fr)); gap: 0.3rem 1.5rem; }
  .param { display: flex; align-items: center; justify-content: space-between; gap: 0.6rem; padding: 0.15rem 0.4rem; border-left: 3px solid transparent; flex-wrap: wrap; }
  .param.changed { border-left-color: var(--accent); }
  .vals { display: flex; gap: 0.3rem; }
  .vals input { width: 5.5em; }
</style>
