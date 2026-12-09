// Page changes asked for by a page (e.g. Statistics -> Settings, Statistics options): the main page
// switches to the page and scrolls to the settings section (SettingsSections ids "settings-<id>").
// The Settings page shows its sections in tabs (settingsTabs): goTo selects the tab of the section
// first, so the section exists when the main page scrolls to it. The last tab is remembered.
// SPDX-License-Identifier: GPL-3.0-or-later
import type { StageId } from "./stages";
import { loadPref, savePref } from "./prefs";

export const nav = $state<{ request: { page: StageId; section?: string } | null }>({ request: null });

/** Tabs of the Settings page: schema sections (settings.schema.json) of each tab; "params" holds
 *  the algorithm parameters. */
export const settingsTabs = [
  { id: "processing", label: "Processing", sections: ["processing", "nonwear", "bedtime"] },
  { id: "devices", label: "Trunk & calf", sections: ["trunk", "calf"] },
  { id: "quality", label: "Quality & figures", sections: ["qc", "output"] },
  { id: "stats", label: "Statistics", sections: ["stats", "bouts"] },
  { id: "params", label: "Parameters", sections: [] as string[] },
] as const;
export type SettingsTabId = (typeof settingsTabs)[number]["id"];

const savedTab = loadPref<string>("settingsTab", "processing");
export const settingsTab = $state<{ id: SettingsTabId }>({
  id: settingsTabs.some((t) => t.id === savedTab) ? (savedTab as SettingsTabId) : "processing",
});

export function selectSettingsTab(id: SettingsTabId) {
  settingsTab.id = id;
  savePref("settingsTab", id);
}

export function goTo(page: StageId, section?: string) {
  if (page === "settings" && section) {
    const t = settingsTabs.find((x) => (x.sections as readonly string[]).includes(section));
    if (t) selectSettingsTab(t.id);
  }
  nav.request = { page, section };
}
