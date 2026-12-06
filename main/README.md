## Example workflow

[`Actipass_example_workflow.m`](Actipass_example_workflow.m) shows, step by step, how the Actipass functions in this
repository process one Axivity CWA file (thigh accelerometer): loading and resampling the data, calibration, the
quality check with automatic flip/rotation correction and non-wear trimming, activity classification per day, steps,
time-in-bed and sleep, and writing the per-second activity and cadence to a CSV file. It is a basic, self-contained
example: the workflow of the apps is more robust (error handling, other file types, diaries, calibration files,
visualisations, quality checks and fallbacks for the reference positions). Use it to understand how Actipass works or
as a starting point for your own scripts. It needs the folders `algorithms`, `library` and `utils` (with subfolders)
on the MATLAB path; the files it uses are listed at the top of the script.

Licensed under the BSD 3-Clause License (see `../LICENSES/BSD-3-Clause.txt`).
