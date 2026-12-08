// Current project (result of the engine's project.open).
// SPDX-License-Identifier: GPL-3.0-or-later

import { engine, request, addLog, errorText } from "./engine.svelte";
import { loadPref, savePref } from "./prefs";
import { invalidateQc } from "./qc.svelte";

export interface ProjectSummary {
  totalFiles: number;
  checkQC: number;
  noWalking: number;
  tooMuchStair: number;
  tooMuchOther: number;
  notEnoughWear: number;
  notEnoughSI: number;
  fileErrors: number;
}

export interface ProjectInfo {
  dir: string;
  exists: boolean;
  empty: boolean;
  hasMasterQC: boolean;
  masterQCFile: string;
  summary: ProjectSummary;
  batches: string[];
  batchFolders: string[];
  lastBatch: string;
  warnings: string[];
  /** the master QC table has trunk / calf columns (false without a master QC table) */
  masterTrunk: boolean;
  masterCalf: boolean;
  /** the master QC table has the raw files' full paths (FilePath; not in older projects) */
  masterFilePaths: boolean;
}

export interface BatchSummary {
  batch: string;
  file: string;
  /** false: the batch has no batch QC table (counts are 0) */
  exists: boolean;
  summary: ProjectSummary;
  /** sum of ProcessTime(s) of the batch QC table */
  processSec: number;
  warning: string;
}

export const project = $state({
  info: null as ProjectInfo | null,
  batch: "",
  /** QC counts of the selected batch (project.batchSummary), for project + batch in batchKey */
  batchSummary: null as BatchSummary | null,
  batchKey: "",
  batchError: "",
  loading: false,
  error: "",
  recent: loadPref<string[]>("recentProjects", []),
});

/** true while a job (batch, statistics) runs: the project must not change meanwhile */
export function projectLocked(): boolean {
  return !!engine.busy;
}

export async function openProject(dir: string) {
  if (projectLocked()) {
    addLog("warning", `A job is running (${engine.busy}): the project cannot be changed until it has finished or is canceled.`);
    return;
  }
  project.loading = true;
  project.error = "";
  try {
    const info = await request<ProjectInfo>("project.open", { dir });
    // a project just opened selects its last batch; a refresh of the same project keeps the
    // selection (a finished batch run selects its own batch, see runBatch)
    const same = project.info?.dir === info.dir;
    project.info = info;
    clearBatchSummary(); // opened or reloaded: read the batch counts again
    if (same) invalidateQc(); // reloaded (e.g. after a batch run): the QC page reads its table again
    if (!same || !info.batches.includes(project.batch)) project.batch = info.lastBatch;
    project.recent = [dir, ...project.recent.filter((d) => d !== dir)].slice(0, 8);
    savePref("recentProjects", project.recent);
  } catch (e) {
    project.error = errorText(e);
    addLog("error", `project.open: ${project.error}`);
  } finally {
    project.loading = false;
  }
}

export function projectName(): string {
  const d = project.info?.dir ?? "";
  return d.split(/[\\/]/).filter(Boolean).pop() ?? "";
}

/** Close the project (not while a job runs): the page shows the recent projects again;
 *  +page.svelte clears everything that belonged to it (batch inputs, QC, log, settings). */
export function closeProject() {
  if (projectLocked()) {
    addLog("warning", "A job is running: the project cannot be closed until it has finished or is canceled.");
    return;
  }
  project.info = null;
  project.batch = "";
  project.error = "";
  clearBatchSummary();
}

function clearBatchSummary() {
  project.batchSummary = null;
  project.batchKey = "";
  project.batchError = "";
}

/** project + batch the batch counts belong to */
export function batchSummaryKey(): string {
  return project.info && project.batch ? `${project.info.dir}|${project.batch}` : "";
}

/** read the QC counts of the selected batch (its batch QC table), as the GUI's batch dropdown;
 *  once per project + batch (Reload reads them again) */
export async function loadBatchSummary() {
  const key = batchSummaryKey();
  if (!key || key === project.batchKey) return;
  project.batchKey = key;
  project.batchSummary = null;
  project.batchError = "";
  try {
    const r = await request<BatchSummary>("project.batchSummary", { dir: project.info!.dir, batch: project.batch });
    if (project.batchKey === key) project.batchSummary = r;
  } catch (e) {
    if (project.batchKey === key) project.batchError = errorText(e);
  }
}
