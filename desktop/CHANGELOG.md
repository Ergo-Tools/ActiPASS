# Actipass desktop app: change log

## 2026.12.9-beta (2026-12-09)

Released together with the classic Actipass app 2026.12.9.

Changes:
1. New licences are tied to the computer's system ID as well as a network adapter, so they keep working after
   a Windows reinstall or when network adapters change. Such licences need Actipass 2026.12.9 or later.
   Existing licences stay valid.
2. Licence requests mark virtual and USB network adapters, so the licence is made for a built-in adapter.
3. About page: the licence details are shown in a smaller font.

## 2026.12.8-beta (2026-12-08)

Released together with the classic Actipass app 2026.12.8.

Changes:
1. The engine uses the MATLAB Runtime R2026b, which the engine setup installs (a new download; the classic app
   keeps its R2024b Runtime). The engine starts and stops a little faster.
2. The licence check no longer needs Java and is faster; existing licences stay valid.
3. Faster visualisation: the same figures in about half the time.
4. The QC figure takes the size of the screen, but at least 1920x1080 px and at most 16:9 wide. Warnings with
   "_" are shown as written, and a long list of warnings is cut to fit the text box.
5. Weekly figures show "No data" for days without data. The pie chart figure has no empty band under its title.
6. Fixed: after a batch run, the Quality check page showed the QC table and figures from before the run (until
   the project was opened again).
7. `Actipass_StatsTables.json` (the settings that made the statistics tables) is kept in the project's
   `ProjectSettings` folder; an existing file is moved there at the next statistics run.
8. Fixed: a chosen diary or calibration file that does not exist (for example the last used file of a project
   copied from another PC) ran the batch without it. It is now shown as an error that blocks Start, and the
   "Last used" button is only offered when the file exists.
9. Quality check page: the toolbar fits in one row at the default window size, and in the Figure and Table views
   the figure or table fills the window without scrolling the page. The Figure view gives the figure as much
   height as possible: subject controls, flags, batch and figure pages on one compact row, and no frame
   around the figure.
10. ProPASS mode: all choices of the Statistics page can be changed (before: only File exclusion). The table
    format moved from the Settings page to the Statistics page and can be changed in ProPASS mode too.
11. Settings, Data and Statistics pages: shorter help texts (one line), and every setting has its own "?" that
    opens its description in the manual.
12. Settings page in tabs: Processing, Trunk & calf, Quality & figures, Statistics and Parameters, in a header
    (as on the Quality check page) with the licence and the ProPASS mode check box; the project, its settings
    file and "Save as defaults for new projects" are in a line under it. Each tab shows how many of its settings
    differ from the defaults and are in use (settings that are not used now, such as trunk settings with the trunk
    accelerometer off, are mentioned in the tab's tooltip), and the app opens the tab used last.

## 2026.12.7-beta (2026-12-08)

Released together with the classic Actipass app 2026.12.7.

Changes:
1. The desktop app is now **beta** (it was alpha), as the classic Actipass app: versions end in `-beta`, and the
   title bar shows "Actipass 2026.12.7 Beta".
2. Diary: forced-wear events `FW`, `ForceW`, `ForcedW` and `MW` overrule the automatic non-wear in their period
   (see the classic app's change log).
3. Fixed: in the non-wear detection a diary event also covered the first second of the next event.

## 2026.12.6-alpha (2026-12-07)

Released together with the classic Actipass app 2026.12.6.

Changes:
1. Statistics: the check after "Generate statistics" takes a few seconds, also for large projects on a network
   drive. The files of every ID are checked once when the run starts, with progress (Cancel works).

## 2026.12.5-alpha (2026-12-07)

Released together with the classic Actipass app 2026.12.5.

Changes:
1. Settings: lying, time-in-bed, sleep and non-wear-correction choices that do not work together are greyed out
   with what they need, and when a setting changes the others are changed to match, with a message in the log.
   The time-in-bed algorithm is shown before the sleep algorithm.
2. Without a lying algorithm, Sit and Lie are empty in the daily QC table and the statistics.
3. Fixed: the non-wear correction "lying" now also uses lying-based nights with the default lying algorithm
   "auto"; "extra" with algA or algB no longer stops with an error.
4. Statistics: "Generate statistics" first checks the run. Errors (for example no master QC table, or a master
   table open in Excel) are shown without starting; warnings (for example IDs left out because their files are
   missing, batches processed with different settings) are listed with a question whether to continue.
5. Process: the "can take a long time" question is asked only from 50 files (was 11).

## 2026.12.4-alpha (2026-12-06)

Released together with the classic Actipass app 2026.12.4.

Changes:
1. Fixed: with bedtime detection or the sleep algorithm off, the statistics marked all days after the first
   valid day NotOK (no sleep interval).
2. Values that were not detected (bedtime, sleep interval, sleep, LieStill, kneeling without calf data) are
   empty instead of 0 in the daily QC table and the statistics.

## 2026.12.3-alpha (2026-12-06)

Released together with the classic Actipass app 2026.12.3.

Changes:
1. No change in the app or its results.

## 2026.12.2-alpha (2026-12-03)

Released together with the classic Actipass app 2026.12.2.

Changes:
1. One batch selection for the whole app: the batch chosen in the top bar, on the Project page, for "Selected
   batch only" on Statistics or as a batch table on Quality check is the same everywhere (Quality check keeps the
   master QC table until a batch is chosen there).
2. Project page: the Batches card shows the QC counts of the selected batch next to the project's counts.
3. Settings help: the lying algorithm describes algA and algB and cites their validation paper; stat domains
   says that diary time in bed (Bed, bedtime, Night) can be a domain.

## 2026.12.1-alpha (2026-12-01)

Released together with the classic Actipass app 2026.12.1.

Changes:
1. New experimental cadence algorithm "Motus (experimental)" (Settings > Processing > Cadence algorithm), ported
   from ActiMotus. FFT stays the default. The checks show a warning when it is chosen.
2. The cadence algorithms Wavelet1 and Wavelet2 are shown as "(experimental)", and the checks warn when one is
   chosen (they miss the cadence in about a quarter of the walking).

## 2026.11.7-alpha (2026-11-27)

Released together with the classic Actipass app 2026.11.7.

Changes:
1. Intensity algorithm (raw+posture is still experimental: check its results before you use them):
   "raw+posture (M)" (new, computed by the engine, no R needed) and "raw+posture (R)" (the R module as before,
   needs R; projects with "raw+posture" use it). Both give the same PAEE.
2. "raw+posture (R)" is about 2x faster; its large temporary files go to the local temp folder, not the project.
3. raw+posture: kneeling gets a fixed PAEE, and short stand, move or walk periods in a window that is mostly
   sitting or lying get the MET of the posture algorithm (before, they had no intensity class).

## 2026.11.6-alpha (2026-11-26)

Released together with the classic Actipass app 2026.11.6.

Changes:
1. Fixed: after the computer slept, the engine had stopped and the app had to be restarted. The app now says so
   and starts the engine again (when "start automatically" is on). The open project stays open.
2. ActiGraph .gt3x files are read about twice as fast and with about 40% less memory, without temporary files.
3. Warnings during processing no longer add an empty line to the log.

## 2026.11.5-alpha (2026-11-25)

Released together with the classic Actipass app 2026.11.5.

Changes:
1. ActiGraph .gt3x files are read directly (no ActiLife CSV export needed): they can be chosen in the file dialog
   and in Excel file lists, and are processed as ActiGraph CSV files are.
2. The .gt3x reader is licensed under the EUPL v1.2: its licence, notice and source are installed in the app's
   `licenses` folder and next to the engine.

## 2026.11.4-alpha (2026-11-25)

Released together with the classic Actipass app 2026.11.4.

Changes:
1. The name is written "Actipass" in the app, its messages and the user manual links. New app icon and logo.
2. The raw+posture intensity algorithm is marked as experimental (Settings help, and a warning on the Process
   page and in the Start dialog).
3. Statistics page: a "Statistics options…" link opens the Settings page at its Statistics options section.
4. Settings help for the automatic time-in-bed settings and the quality check thresholds.
5. Fixed: generating statistics stopped with an error when the trunk accelerometer was off but "Save trunk angle
   data" was on.
6. Kneeling gets an intensity: the algorithm parameter MET_Kneel (default 1.55, as standing), or the walking MET
   when there is a cadence. Before, kneeling time was in none of the intensity classes.
7. Statistics of projects with batches processed with and without the trunk or calf accelerometer: empty
   kneeling or trunk variables for the participants without those data, with a warning.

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
3. Project page: recent projects, project summary, batches, cleaning unfinished batch folders, closing a project.
4. Process page: one place to review the batch before Start; per-subject progress and the batch log; cancel.
5. Quality check: master or batch QC table and QC figures side by side, table only or figure only, for projects
   with thousands of files; keyboard browsing; QC_Status editing saved to the master QC table with a backup.
6. Statistics and all tools of the classic app (long-format ProPASS table, 1 s CSV export, diary quality check,
   merge sleep data, sit-to-stand tools, WBV prediction), with per-subject progress and a tool log file.
7. Licence dialog: licence status and expiry, licence request or renewal by mail, installing the licence files;
   a banner in evaluation mode and during the last 60 days of a licence. The licence files are shared with the
   classic app.
8. Help: "?" buttons on every page, section and tool open the desktop app user manual in the wiki.
9. Windows installer that also installs the Actipass engine (MATLAB Runtime downloaded during setup; no MATLAB
   licence needed). Title bar and About page show the version; the About page shows this change log.
10. Statistics with personal data (optional): a table with SubjectID, Age, Sex, Height and Weight; each person's
    height in the cadence-MET equation and, for raw+posture, the person's resting metabolic rate as 1 MET of the
    PAEE intensity cut-offs.

Fixes:
1. The installer installs a newer engine of the same Actipass version (before, an earlier engine was kept and the
   licence request failed). The app warns when the installed engine is not the one it came with.
2. Licence request: when the request cannot be made, the licence folder (%APPDATA%\Actipass) is shown.
