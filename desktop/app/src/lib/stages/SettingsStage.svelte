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
  import { batch, settingsUi, setSettings, saveSettingsAsDefault, settingsProjectDir, type ParamValue } from "../batch.svelte";
  import SettingsSections from "../components/SettingsSections.svelte";
  import { licenceLabel, propassModeName } from "../licence";
  import { settingsTabs, settingsTab, selectSettingsTab, type SettingsTabId } from "../nav.svelte";

  let info = $derived(batch.info);

  // ---- tabs
  function changedCount(id: SettingsTabId): number {
    if (id === "params") return changedParams.length;
    const secs = settingsTabs.find((t) => t.id === id)!.sections as readonly string[];
    return (settingsUi.schema?.fields ?? []).filter((f) => secs.includes(f.section) &&
      JSON.stringify(info?.settings[f.key]) !== JSON.stringify(info?.defaults.settings[f.key])).length;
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

<h1>Settings<HelpLink doc={manual("settings")} /></h1>
<p class="muted">How the data are processed. Settings belong to the project: each project keeps its own, and every batch uses the settings of its project.</p>

{#if !connected || !info}
  <div class="card"><p class="warn">Waiting for the engine (see Engine).</p></div>
{:else}
  <div class="card">
    <h2>{noProject ? "No project open" : `Project ${projectName()}`}<HelpLink doc={manual("settings", "project-settings")} label="Project settings" /></h2>
    {#if noProject}
      <p class="warn">Open a project to change settings. Shown: your default settings for new projects (read only).</p>
    {:else if info.source === "global"}
      <p>This project has no settings of its own yet; it starts with your defaults. The first change (or the first batch) saves them to the project.</p>
    {:else}
      <p class="muted">Saved in <span class="mono">{info.configFile}</span></p>
    {/if}
    {#if running}<p class="warn">A batch is running: settings are read only until it has finished.</p>{/if}
    <div class="row">
      <button onclick={saveDefault} disabled={noProject || running} title="Use this project's settings for new projects">Save as defaults for new projects</button>
    </div>
  </div>

  <div class="card">
    <h2>Mode<HelpLink doc={manual("settings", "mode")} label="Mode" /></h2>
    <p>{licenceLabel(info.licence)} <span class="muted small">(details on the About page)</span></p>
    {#key settingsUi.rev}
      <label class="check">
        <input type="checkbox" checked={propass} disabled={info.licence.propass || running || noProject}
          onchange={(e) => setProPASS(e.currentTarget.checked)} />
        {propassModeName(info.licence)}
      </label>
    {/key}
    <p class="muted small">
      {info.licence.evaluation ? "Always on in evaluation mode (no valid licence, see About)." : info.licence.propass ? "Always on with a ProPASS licence." :
        "ProPASS default settings and parameters; only ID format, orientation, visualizations, intensity algorithm and the Statistics page choices can be changed."}
    </p>
    {#if settingsUi.errors.PROPASS}<p class="error">{settingsUi.errors.PROPASS}</p>{/if}
  </div>

  <div class="tabs" role="tablist" aria-label="Settings groups">
    {#each settingsTabs as t (t.id)}
      {@const n = changedCount(t.id)}
      <button type="button" role="tab" id={"settings-tab-" + t.id} aria-controls={"settings-panel-" + t.id}
        aria-selected={settingsTab.id === t.id} tabindex={settingsTab.id === t.id ? 0 : -1}
        class:on={settingsTab.id === t.id} onclick={() => selectSettingsTab(t.id)} onkeydown={tabKey}
        title={n ? `${n} setting${n === 1 ? "" : "s"} changed from the defaults` : undefined}>
        {t.label}{#if n}<span class="badge">{n}</span>{/if}
      </button>
    {/each}
  </div>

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
  /* tab bar: stays at the top while a long tab scrolls (main is the scroll container) */
  .tabs {
    position: sticky; top: 0; z-index: 2;
    display: flex; flex-wrap: wrap; gap: 0.25rem;
    margin: 1.25rem 0 1rem; padding-top: 0.25rem;
    background: var(--bg);
    border-bottom: 1px solid var(--border);
  }
  .tabs button {
    display: inline-flex; align-items: center; gap: 0.45rem;
    padding: 0.5rem 0.9rem; margin-bottom: -1px;
    background: transparent; color: var(--muted);
    border: none; border-bottom: 2px solid transparent; border-radius: 0;
    font-weight: 500;
  }
  .tabs button:hover { color: var(--text); background: var(--surface-2); }
  .tabs button.on { color: var(--accent); border-bottom-color: var(--accent); font-weight: 600; }
  .tabs button:focus-visible { outline: 2px solid var(--accent); outline-offset: -2px; }
  .badge {
    min-width: 1.25rem; padding: 0 0.35rem; border-radius: 999px;
    font-size: 0.75rem; line-height: 1.25rem; text-align: center;
    background: var(--accent-soft); color: var(--accent);
  }
  .intro { margin-top: 0; }
  h3 { font-size: 0.98rem; margin: 1rem 0 0.4rem; }
  .params { display: grid; grid-template-columns: repeat(auto-fill, minmax(20rem, 1fr)); gap: 0.3rem 1.5rem; }
  .param { display: flex; align-items: center; justify-content: space-between; gap: 0.6rem; padding: 0.15rem 0.4rem; border-left: 3px solid transparent; flex-wrap: wrap; }
  .param.changed { border-left-color: var(--accent); }
  .vals { display: flex; gap: 0.3rem; }
  .vals input { width: 5.5em; }
</style>
