Actipass CLI version 2026.12.9

WARNING:
Use the CLI version only to quickly preview accelerometer files or to give participant feedback.
For physical activity and sedentary behaviour variables in studies use only the full version of Actipass
(desktop app or classic app).

See the wiki page for more information:
https://github.com/Ergo-Tools/ActiPASS/wiki/Actipass-CLI-%E2%80%90-for-CLI-workflows-and-quick%E2%80%90previewing-accelerometer-files

Installation:
* Compile from source (MATLAB R2024b with MATLAB Compiler) or contact the developers to obtain the binary files.
* Install the MATLAB Runtime R2024b (64-bit, Windows) if the binary does not come with an installer.
* Extract the ActiPASS_CLI folder (which contains "actipass_cli.exe") and add it to the system path.
* Running actipass_cli.exe without arguments shows the usage and adds it to the Windows "Send to" menu.

Licensing:
* Binary executables are licensed according to the agreement at
  https://github.com/Ergo-Tools/ActiPASS/wiki/License-agreement#license-and-usage-agreement
* The binary executables distributed by the developers need a valid Actipass licence on the computer
  (ActiPASS.lic and ActiPASS.key, or ActiPASS_CLI.lic and ActiPASS_CLI.key, in %APPDATA%\ActiPASS; request one
  with the Actipass app). Without one the CLI does not run (exit status 6). A PROPASS licence allows ProPASS
  mode only (mode "ADVANCED" then uses the default settings). Builds made from the public source with your
  own MATLAB do not check a licence.
* The source of Actipass CLI is licensed under GPL-3.0-or-later (see LICENSE.md); the Actipass algorithms it uses
  are licensed under BSD-3-Clause.
* The ActiGraph .gt3x reader readGT3xMex (ported from the R package read.gt3x) is licensed under the EUPL v1.2
  (see LICENSE-EUPL-1.2.txt and NOTICE-readGT3xMex.txt; its source readGT3xMex.cpp is included).

Supported accelerometer files:
* Axivity CWA (.cwa) and WAV exported by OmGui (.wav)
* ActivPAL (.datx, .dat and CSV)
* ActiGraph .gt3x and CSV exported by ActiLife (.csv)
* SENS motion (.bin, .hex)
* Movisens (.xml with its binary data)
* Acti4 (.act4)
* Generic CSV with ISO 8601 time stamps (.csv)

Execution settings:
* mode "PROPASS" (default) uses the Actipass default settings and algorithm parameters.
* mode "ADVANCED" or "CLI" uses the settings and parameters of the Actipass config files
  (%APPDATA%\Actipass\Actipass_UI.conf and AktDetect_UI.conf); change them with the Actipass app.
* Figures are always the quality-check figures (the Visualizations setting is not used).
* Settings used as in the Actipass app: thigh reference position (auto1, auto2, diary or default, with the
  same fallbacks), lying algorithm, non-wear trimming, flips/rotations, cadence algorithm (FFT or Motus;
  Wavelet1/Wavelet2 are not part of the CLI and FFT is used instead), time-in-bed and sleep algorithms
  (lying, time-in-bed, sleep and non-wear-correction choices that do not work together are changed as in
  the app, with a warning; trunk lying becomes auto as the CLI has no trunk accelerometer),
  calibration method (auto, file or off) and the outlier limits (minimum valid wear time, walking, other
  activity, stair climbing).
* Calibration: the option cal gives a calibration file (CSV or Excel as written by the Actipass app) and
  always selects the method "file"; devices not in the file are auto-calibrated. WAV files are assumed to be
  calibrated already (no auto-calibration), as in the Actipass app.
* Not supported: trunk and calf accelerometers, statistics, intensity, ID format/length settings.

Usage via Windows File Explorer:
In this situation
 a) the daily activity table (<ID>_dailyact.xlsx),
 b) the quality-check figures (<ID>_QC-1.png, ...) and
 c) the QC file (<ID>_actipass_QC.csv)
are created in the same folder as the source file (<ID> is the file name).
* Drag and drop a supported accelerometer raw data file onto "actipass_cli.exe"
* Right click an accelerometer file and "Send to" Actipass CLI
* Associate supported accelerometer files with "actipass_cli.exe" (right click an accelerometer file and select "Open with")

Syntax for usage via command line:
actipass_cli.exe "file_in" out "file_or_folder_out" ID "ID" diary "file_diary" cal "file_cal" daily "on" vis "on" qc "on" loc "front" mode "PROPASS"
  - arguments:
   file_in: first argument is always the full file path of the accelerometer raw data file
   out:     optional. Output file or folder for the 1 s data:
            - a file ending .csv or .xlsx: the 1 s table is written as a CSV or Excel table
            - a file ending .mat: the 1 s table (T_1s) is saved as a MATLAB file
            - a file with another extension: saved as "<name>_actipass_1s.mat" in that folder
            - a folder: saved as "<ID>_actipass_1s.mat" in that folder
            Without "out", no 1 s data are saved and the daily table and figures go to the folder of file_in;
            with "out", they go to the output folder.
            The 1 s table has the columns DateTime, Activity, Steps, SVM, Event, TimeInBed and SleepInterval.
   ID:      optional participant ID. Default: the file name of file_in
   diary:   optional Actipass formatted diary (Excel, .xlsx or .xls)
   cal:     optional calibration file (CSV or Excel, see Execution settings)
   daily:   optional. Default "on". "off" disables the daily table (activities, steps, sleep, daily QC flags)
   vis:     optional. Default "on". "off" disables the quality-check figures
   qc:      optional. Default "on". "off" disables the QC file (<ID>_actipass_QC.csv)
   loc:     optional device location on the thigh, for every device brand: "front" (default), "right"
            (outside of the right thigh) or "left" (outside of the left thigh)
   mode:    optional operation mode: "PROPASS" (default), "ADVANCED" or "CLI" (see Execution settings)

actipass_cli.exe --help
    - display this help/readme text in the console
actipass_cli.exe --add-to-sendto
    - add actipass_cli.exe to the Windows SendTo folder as a shortcut

Examples:
* actipass_cli.exe "testdata.cwa"
  - daily activity table is saved as "testdata_dailyact.xlsx" in the same folder as testdata.cwa
  - QC file is saved as "testdata_actipass_QC.csv" in the same folder as testdata.cwa
  - quality-check figure is saved as "testdata_QC-1.png" in the same folder as testdata.cwa

* actipass_cli.exe "C:\Users\UNAME\Desktop\testdata.csv" out "C:\Users\UNAME\Downloads" mode "ADVANCED"
  - settings and algorithm parameters are loaded from the Actipass json config files
  - 1 s output is saved to "C:\Users\UNAME\Downloads\testdata_actipass_1s.mat"
  - daily activity table is saved to "C:\Users\UNAME\Downloads\testdata_dailyact.xlsx"
  - quality-check figure is saved as "C:\Users\UNAME\Downloads\testdata_QC-1.png"

* actipass_cli.exe "C:\Users\UNAME\Desktop\testdata.csv" out "C:\Users\UNAME\Downloads\test_out.csv"
  - 1 s output is saved as a CSV table to "C:\Users\UNAME\Downloads\test_out.csv"
  - daily activity table is saved to "C:\Users\UNAME\Downloads\testdata_dailyact.xlsx"
  - quality-check figure is saved as "C:\Users\UNAME\Downloads\testdata_QC-1.png"

* actipass_cli.exe "C:\Users\UNAME\Desktop\testdata.csv" out "C:\Users\UNAME\Downloads" ID "S0001"
  - 1 s output is saved to "C:\Users\UNAME\Downloads\S0001_actipass_1s.mat"
  - daily activity table is saved to "C:\Users\UNAME\Downloads\S0001_dailyact.xlsx"
  - quality-check figure is saved as "C:\Users\UNAME\Downloads\S0001_QC-1.png"

* actipass_cli.exe "C:\Users\UNAME\Desktop\testdata.csv" out "C:\Users\UNAME\Downloads" ID "S0001" diary "C:\Users\UNAME\Desktop\diary.xlsx"
  - diary is used to trim data, define manual lying, bed, sleep or non-wear periods or divide data into intervals
  - outputs as in the previous example

* actipass_cli.exe "C:\Users\UNAME\Desktop\testdata.csv" out "C:\Users\UNAME\Downloads" daily "off" vis "off"
  - only the 1 s output is saved (to "C:\Users\UNAME\Downloads\testdata_actipass_1s.mat")


Exit status (the process exit code of actipass_cli.exe, e.g. %ERRORLEVEL% or $LASTEXITCODE):
0  done, no warnings (it is still necessary to check for outliers)
1  done, with QC warnings: results are written, check the QC file
2  invalid arguments or output path
3  accelerometer file missing, unsupported or unreadable
4  no data to analyse (e.g. less than a day of data after trimming)
5  unhandled exception
6  no valid licence (binaries distributed by the developers)
Exit status 0 and 1 mean that results were written; 2 and higher mean no results.

Daily table (<ID>_dailyact.xlsx, one row per calendar day):
Date, then (durations in minutes, names as in the daily QC table of the Actipass app):
Start, End     first and last second of the day
TotalDur       data time of the day; ValidDur: TotalDur without non-wear (NW)
Day_QC         daily QC status as in the Actipass stats: NotOK (ValidDur below the minimum valid wear
               time, no walking together with too much other activity, no sleep interval on this and the
               previous day, or no awake time), Check (no walking, too much other activity or stairs, or a
               sensor error) or OK
the minutes of each activity (NW, Lie, Sit, Stand, Move, Walk, Run, Stair, Cycle, Other, SlpIBD, LieStill);
               Lie and Sit are empty when the lying algorithm is off (sitting and lying not told apart: see SitLie)
Steps          number of steps; avgCadence: mean cadence (steps/min) of walking, running and stairs
nRises         number of rises from sitting or lying
SlowWalk, FastWalk  walking below / at or above the slow/fast walking threshold (Threshold_slowfastwalk)
SitLie         all sitting and lying (Lie, Sit, SlpIBD and LieStill)
SleepInt, TimeInBed  sleep interval and time in bed (empty when not detected: time-in-bed detection off or
               failed, or sleep algorithm off; then SlpIBD and LieStill are empty too, and LieStill is empty
               unless the sleep algorithm is InOut-Bed)
thighRef       thigh reference position (degrees); refPosInfo: its method and angles
NoWlk, TooMuchOther, TooMuchStair, NotEnoughWear, NoSleepInt  the daily QC flags behind the QC file's
               NoWalking, TooMuchOther, TooMuchStair, NotEnoughWear and NotEnoughSI (TRUE = flagged)

QC file (<ID>_actipass_QC.csv, one row):
The same columns as the QC table of the Actipass app (thigh accelerometer only), e.g. QC_Status
(OK, Check or NotOK), TotalTime(h), TimeWorn(h,%), the flags AutoFlipRotTrimErrs, NoWalking,
TooMuchOther, TooMuchStair, NotEnoughWear, NotEnoughSI, RefPos_Errs, DataFile_Errs, AutoCal_Errs,
Sensor_Errs, Vis_Errs, BedAlg_Errs, Diary_Warnings, RefPos_Warnings, QC_Warnings and Other_Exceptions
("Yes" or "No"), DeviceID, S.Freq, CalScale, CalOffst and the trimming times, followed by the CLI columns
Cal_Warnings (calibration file problems), Calibration (method used), RefPosInfo (reference position
method and angles of each day), ExitCode (the exit status) and LegacyCode (see below).

Legacy return code (deprecated, will be removed in a later version):
Printed in the console ("legacy return code"), in the QC file (LegacyCode) and returned as the first output
when actipass_cli is called in MATLAB (the exit status is the second output). It is the sum of:
1          unhandled exception or file reading error
100        unknown or unsupported accelerometer file type
200        unknown CSV file type
300        accelerometer file not found
400, 500   invalid output file or folder
1000       automatic device calibration problems
10000      automatic orientation and trimming correction error
100000     reference position errors or warnings (once per file)
1000000    times-in-bed and sleep detection error
10000000   diary file not found
20000000   invalid diary
100000000  possible misclassification (no walking or too much other activity)
200000000  no sleep found for two consecutive days
Changed in 2026.12.3: reference position problems on several days now count once (100000), not once per day.


Copyright notice:
Actipass CLI is developed by: Pasan Hettiarachchi pasan.hettiarachchi@medsci.uu.se
at Occupational and Environmental Medicine, Department of Medical Sciences, Uppsala University

See full license agreement:
https://github.com/Ergo-Tools/ActiPASS/wiki/License-agreement#license-and-usage-agreement
