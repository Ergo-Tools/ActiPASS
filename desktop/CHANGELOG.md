# Actipass desktop app: change log

## 2026.12.8-beta (not released yet)

Released together with the classic Actipass app 2026.12.8.

Changes:
1. The engine is built with **MATLAB R2026b**: the engine setup installs the MATLAB Runtime R2026b (a new
   download, also where the classic app's R2024b Runtime is installed; each app uses its own). This Runtime has
   no Java, so the engine starts and stops a little faster.
2. The licence check no longer needs Java; existing licences stay valid.
3. Faster visualisation: same figures, about half the time.
4. The QC figure takes the size of the screen, but at least 1920x1080 px and at most 16:9 wide, so it is not
   too small on small or scaled screens and not stretched on ultra-wide screens.
5. QC figure warnings: "_" in file names no longer makes a subscript, and a long list is cut to fit the text box.
6. Weekly figures show "No data" for days without data (no empty legend and colour bar); no empty band in the
   pie chart figure.
7. Fixed: after a batch run, the Quality check page showed the QC table and figures from before the run
   (until the project was opened again).
8. `Actipass_StatsTables.json` (the settings that made the statistics tables) is kept in the project's
   `ProjectSettings` folder (shared with the classic app; an existing file is moved at the next statistics run).

## 2026.12.7-beta (2026-12-08)

Released together with the classic Actipass app 2026.12.7.

Changes:
1. The desktop app is now **beta** (it was alpha): versions end in `-beta` (setup
   `Actipass_2026.12.7-beta_x64-setup.exe`), as the classic Actipass app, which is released as beta too.
   The title bar shows the version as the classic app does: "Actipass 2026.12.7 Beta".
2. Diary: forced-wear events `FW`, `ForceW`, `ForcedW` and `MW` overrule the automatic non-wear (also the
   non-wear trimming at the start and end of the data) in the diary period (engine, shared with the classic
   app; see its ChangeLog.txt).
3. Fixed (engine, shared with the classic app): in non-wear detection a diary event no longer also covers
   the first second of the next event.

## 2026.12.6-alpha (2026-12-07)

Released together with the classic Actipass app 2026.12.6.

Changes:
1. Statistics: the check after "Generate statistics" (`stats.check`) no longer looks at the files of
   every ID, so the question comes after a few seconds even for large projects on a network drive. The
   files of every ID are checked once when the run starts, with the whole progress bar ("Checking the
   files of the n IDs: k of n"; Cancel works), then the progress starts again for the statistics. With
   the raw+posture intensity algorithm, batches processed with "posture" are reported by `stats.check`
   (see ChangeLog.txt).

## 2026.12.5-alpha (2026-12-07)

Released together with the classic Actipass app 2026.12.5.

Changes:
1. Settings: lying, time-in-bed, sleep and non-wear-correction choices that do not work together are greyed
   out with what they need (schema: `enableIf` and `needs` per choice), and when a setting changes the engine
   changes the others to match, with a message in the log (as the classic app; see ChangeLog.txt). The
   time-in-bed algorithm is now shown before the sleep algorithm.
2. Without a lying algorithm, Sit and Lie are empty (NaN) in the daily QC table and the statistics (engine,
   shared with the classic app).
3. Fixed (engine, shared with the classic app): the non-wear correction "lying" now also uses lying-based
   night periods with the default lying algorithm "auto"; "extra" with algA or algB no longer stops with an error.
4. SvelteKit 3.4.1 and adapter-static 4.0.1 (from 2.70.4 and 3.0.11): npm audit reported a high-severity
   advisory for SvelteKit 2 (server-side features the app does not use) with no fix within version 2.
   The SvelteKit configuration moved from svelte.config.js to vite.config.js, `$lib` imports are now
   `#lib` (package.json "imports"), and tsconfig.json extends `$app/tsconfig`. npm audit: 0 vulnerabilities.
5. Statistics: "Generate statistics" first checks the run (new request `stats.check`, the checks of
   stats/genStats.m: stats/checkStatsRun.m): errors (e.g. no master QC table, a master table open in Excel) are shown
   without starting, warnings (e.g. IDs left out because their files are missing, batches processed with
   different settings, stat domains without diary events) are listed with a question whether to continue.
   Statistics settings that do not work together (individual RMR, bouts without variables) are changed
   with a message in the log when a setting changes.
6. Process: the "can take a long time" question is asked only from 50 files (was 11).

## 2026.12.4-alpha (2026-12-06)

Released together with the classic Actipass app 2026.12.4.

Changes:
1. Fixed (engine, shared with the classic app): with bedtime detection or the sleep algorithm off, the
   statistics marked all days after the first valid day NotOK (no sleep interval). See ChangeLog.txt.
2. Values that were not detected (bedtime, sleep interval, sleep, LieStill, kneeling without calf data) are
   empty (NaN) instead of 0 in the daily QC table and the statistics.

## 2026.12.3-alpha (2026-12-06)

Released together with the classic Actipass app 2026.12.3.

Changes:
1. No change in the app or its results. The engine uses the classic app's code, in which the thigh reference
   position moved to its own file (algorithms/thighRefPosition.m, shared with Actipass CLI); see ChangeLog.txt.

## 2026.12.2-alpha (2026-12-03)

Released together with the classic Actipass app 2026.12.2.

Changes:
1. One batch selection for the whole app, as the classic GUI's batch dropdown: the batch chosen in the top bar,
   in the Project page's Batches card, for "Selected batch only" on Statistics or as a batch table on Quality
   check is the same everywhere (Quality check keeps the master QC table until a batch is chosen there).
2. Project page: the Batches card shows the QC counts of the selected batch from its batch QC table (files,
   manual QC suggested, flags, processing time) next to the project's counts. New engine method
   `project.batchSummary`.
3. Settings help: Lying algorithm describes algA/algB and cites the validation paper; Stat domains says that
   diary time in bed (Bed, bedtime, Night) can be a domain.

## 2026.12.1-alpha (2026-12-01)

Released together with the classic Actipass app 2026.12.1.

Changes:
1. New experimental cadence algorithm "Motus (experimental)" (Settings > Processing > Cadence algorithm), ported
   from ActiMotus: cadence from the thigh swing. FFT stays the default. The checks show a warning when it is
   chosen. See the classic app's ChangeLog.txt for a comparison with FFT.
2. The cadence algorithms Wavelet1 and Wavelet2 are shown as "(experimental)" and the checks warn when one is
   chosen (they miss the cadence in about a quarter of the walking; see the classic app's ChangeLog.txt).

## 2026.11.7-alpha (2026-11-27)

Released together with the classic Actipass app 2026.11.7.

Changes:
1. Intensity algorithm (raw+posture is still experimental: check its results before you use them):
   "raw+posture (M)" (new, computed by the engine, no R needed) and "raw+posture (R)" (the R module as before,
   needs R; projects with "raw+posture" use it). Both give the same PAEE. The R check before processing runs
   only for "raw+posture (R)"; the "experimental" warning shows for both.
2. "raw+posture (R)" about 2x faster; its large temporary files go to the local temp folder, not the project.
   PAEE is saved as "<ID> - PAEE.bin"; statistics also read the PAEE.csv of earlier projects. See the classic
   app's ChangeLog.txt for details, including a fix of how the 10 s PAEE is applied to seconds.
3. raw+posture: kneeling (calf accelerometer) gets a fixed PAEE in "<ID> - PAEE.bin", and in the statistics
   short stand, move or walk periods in a window that is mostly sitting or lying get the MET of the posture
   algorithm; before, they had no intensity class (see the classic app's ChangeLog.txt).

## 2026.11.6-alpha (2026-11-26)

Released together with the classic Actipass app 2026.11.6.

Changes:
1. Fixed: after the computer slept (for example a laptop on battery), the log showed "Engine failed: Engine
   exited (exit code: 0) before the engine connected" and the app had to be restarted. The engine stops itself
   when it has not heard from the app for 60 s, which happens on wake-up. The app now says so ("The engine
   stopped after a long time without contact with the app (the computer probably slept)") and starts the
   engine again (when "start automatically" is on; not in attach mode). The open project stays open.
2. An engine that connected and later exits is reported as "stopped" (exit code 0) or "exited (code)", not as
   "exited before the engine connected".
3. ActiGraph .gt3x files are read in memory, without temporary files (about 0.5 GB for a week at 100 Hz),
   about twice as fast and with about 40% less memory. The licence text of miniz (MIT), now part of the .gt3x
   reader, is in NOTICE-readGT3xMex.txt in the app's `licenses` folder and next to the engine.
4. Warnings during processing no longer add an empty line to the log.

## 2026.11.5-alpha (2026-11-25)

Released together with the classic Actipass app 2026.11.5.

Changes:
1. ActiGraph .gt3x files are read directly (no ActiLife CSV export needed): they can be chosen in the file
   dialog ("ActiGraph GT3X" filter) and in Excel file lists, and are processed as ActiGraph CSV files are.
2. The .gt3x reader (readGT3xMex, ported from the R package read.gt3x) is licensed under the EUPL v1.2: its
   licence, notice and source are installed in the app's `licenses` folder and next to the engine.

## 2026.11.4-alpha (2026-11-25)

Released together with the classic Actipass app 2026.11.4.

Changes:
1. The name is written "Actipass" in the app, its messages and the user manual links.
2. App and installer icon: the Actipass logo mark (transparent background) instead of the splash image; the
   engine exe and its installer use it too. New Actipass logo on the About page.
3. The raw+posture intensity algorithm is marked as experimental (Settings help, and a warning on the Process
   page and in the Start dialog).
4. Statistics page: a "Statistics options…" link opens the Settings page at its Statistics options section.
5. Settings help for the Automatic time-in-bed settings and the Quality check thresholds.
6. The engine installer shows the Actipass splash image (as the classic app's installer).
7. Fixed: generating statistics stopped with "Unrecognized function or variable 'finlTrnkDT'" when the trunk
   accelerometer was off but "Save trunk angle data" was on (for example after turning the trunk off in a
   project processed with it). The setting is hidden while the trunk is off, so this could not be undone in the
   app.
8. Kneeling gets an intensity: the algorithm parameter MET_Kneel (default 1.55, as standing), or the walking MET
   when there is a cadence. Before, kneeling time was in none of the intensity classes.
9. Statistics of projects with batches processed with and without the trunk or calf accelerometer: empty
   (NaN) kneeling or trunk variables for the participants without those data, with a warning; a warning also
   names batches processed with the trunk or calf accelerometer when it is off in the statistics.

## 2026.11.3-alpha (2026-11-23)

First release of the Actipass desktop app, a new user interface for Actipass, released together with the classic
Actipass app 2026.11.3 (same processing, same results). The app is licensed under GPL-3.0-or-later; the processing
engine is a separate, compiled program under the Actipass End-User License Agreement.

Features:
1. Workflow pages in a sidebar: Project, Data, Diary & calibration, Settings, Process, Quality check, Statistics,
   plus Tools, Engine and About. Each page shows checks (errors block Start, warnings are confirmed) and the
   sidebar marks pages as done, needing attention, running or locked while a job runs.
2. Settings per project, stored in <project>/ProjectSettings (the classic app keeps one global setting set).
   ProPASS mode keeps the project's own settings and restores them when it is switched off.
3. Project page: recent projects, project summary, batches, cleaning unfinished batch folders, closing a project
   (clears all inputs, the quality check and the log of the previous project).
4. Process page: one place to review the batch before Start; per-subject progress and the batch log in the log
   strip; cancel.
5. Quality check: master or batch QC table and QC figures side by side, table only or figure only, for projects
   with thousands of files; keyboard browsing; QC_Status editing saved to the master QC table with a backup.
6. Statistics and all tools of the classic app (long-format ProPASS table, 1 s CSV export, diary quality check,
   merge sleep data, sit-to-stand tools, WBV prediction), with per-subject progress and a tool log file.
7. Licence dialog: licence status and expiry, licence request or renewal by mail (Host-Details.txt attached in the
   default mail program, or sent by hand), installing the licence files; a banner in evaluation mode and during
   the last 60 days of a licence. The licence files are shared with the classic app.
8. Help: "?" buttons on every page, section and tool open the new desktop app user manual in the wiki.
9. Windows installer that also installs the Actipass engine (MATLAB Runtime downloaded during setup; no MATLAB
   licence needed). Title bar and About page show the version; the About page shows this change log.
10. Statistics with personal data (optional): a table with SubjectID, Age, Sex, Height and Weight; each person's
    height in the cadence-MET equation and, for raw+posture, the person's resting metabolic rate (Mifflin-St Jeor)
    as 1 MET of the PAEE intensity cut-offs (Settings > Statistics options; the file on the Statistics page).

Fixes:
1. Every engine build has its own version (Actipass version plus a build number, e.g. 2026.11.3.32718): the
   installer now installs a newer engine of the same Actipass version (before, a computer with an earlier
   2026.11.3 engine kept it, and the licence request failed with "Method not found: licence.request"). The app
   warns when the installed engine is not the one it came with, and explains a "Method not found" error.
2. Licence request: when the request cannot be made, the licence folder (%APPDATA%\Actipass) is shown.
