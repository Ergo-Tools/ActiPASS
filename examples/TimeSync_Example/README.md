# Time-syncing two accelerometers and merging their epoch data

A short, runnable example of how to line up the clocks of two accelerometers (thigh + wrist) worn by the
same person, and then merge the epoch data that was computed from each of them.

## The problem in one picture

Each sensor has its own clock. The clocks differ by a starting **offset** and then slowly **drift** apart:

```
delay(t) = offset + drift * t        (wrist clock minus thigh clock, in seconds)
```

In this example (a pair with slightly above-average drift; total delays of 40-50 s over one week have been seen in other pairs) the wrist clock is 1 s behind at the start and about 20 s behind after 10 days.
Software such as **ActiPASS** (thigh, 1 s epochs, e.g. `Posture`) and **GGIR** (wrist, 10 s epochs,
e.g. `MET`, `IntensityClass`) writes its epochs on the clock of *its own* device, so merging the tables
without a correction mixes up moments that are up to ~20 s apart.

## How the sync works (4 steps)

1. **Movement trace.** Each raw signal is reduced to its RMS "how much is it moving" trace.
   Walking, standing up, etc. appear in both sensors at the same real moment.
2. **Window matching.** The record is cut into 60 s windows. In each window the two traces are cross-covariance
   matched (`xcov`). The lag at the best match = how far the clocks differ in that window.
   Windows with no movement or a weak match (correlation < 0.4) are dropped.
3. **Robust line fit.** A straight line `delay = offset + drift * t` is fitted through all window delays with
   `robustfit` (bisquare). Windows where the wrist only moved its arm give wrong delays; the robust fit gives
   them zero weight. The remaining scatter is reported as **MAD** (robust sigma); above 1 s the sync is flagged `NotOK`.
4. **Convert and merge.** The fitted line converts every thigh time stamp to the wrist clock, and each
   thigh second is given the wrist epoch that contains that moment.

Sign convention: a **positive delay** means the wrist clock is ahead of the thigh clock.
`timeX = timeR + delay` is the wrist-clock time of the instant the thigh clock calls `timeR`.

## Folder content

| File | What it is |
|---|---|
| `Demo_TimeSync_Merge.m` | **Start here.** The whole example, step by step, with comments. |
| `TimeSyncAcc.m` | The sync function (steps 1-3 above). Used by the demo. |
| `../../utils/Axivity/` | Axivity .cwa reader (`CWA_readFile.m` + compiled helpers, Windows 64-bit) from this repository; added to the path by the demo. |
| `raw_data/` | Put `thigh.cwa` and `wrist.cwa` (one raw-data pair, Axivity AX3, ~10 days) here. The raw data is not included in the repository; the figures below come from one such pair. |
| `output/demo_sync_regression.png` | Example result: the regression (below). |
| `output/demo_merge_zoom.png` | Example result: the merge before/after sync (below). |

> Axivity file headers can contain a device/session number that cannot be removed without altering the files.

## Run it

Requirements: MATLAB and the Statistics and Machine Learning Toolbox (`robustfit`). The Axivity reader
`CWA_readFile` is taken from `utils/Axivity` of this repository (keep the folder structure).

```matlab
cd <this folder>
Demo_TimeSync_Merge
```

The script:

1. loads the raw files and resamples them to 25 Hz,
2. **simulates** the ActiPASS-like (1 s, `Posture`) and GGIR-like (10 s, `MET`, `IntensityClass`) tables from the raw
   signals with toy rules, each on its own device clock (to use real software output, replace this section by reading your files:
   a table with `DateTime` (MATLAB datenum, start of epoch) plus your variables),
3. calls `TimeSyncAcc` to estimate the delay line,
4. plots the regression, merges the two tables on the thigh 1 s timeline and writes `output/demo_merged_1s_epoch.csv`,
5. checks the merge against the movement shared by both sensors.

Calling the sync function yourself:

```matlab
[timeOnWristClock, status, warnings, info] = TimeSyncAcc(accThigh, accWrist, thighEpochTimes, 25, "thigh", "");
% accThigh / accWrist : [N,4] = datenum, x, y, z (g) ; thighEpochTimes : datenum of the epochs you want to map
% info.offset_s, info.drift_s_per_day, info.mad_s : the fit ; status = "OK" or "NotOK"
```

## Example result

![regression](output/demo_sync_regression.png)

Each dot is one 60 s window. Black = windows the robust fit trusted, grey = down-weighted outliers,
red = the fitted line. Here: **delay = -0.96 - 2.00 s/day x t, MAD = 0.735 s** (96 of 184 usable windows; the negative sign = wrist clock behind the thigh clock). This pair has fewer clean windows than most, hence the larger MAD, but the line is still well defined and below the 1 s limit.

![merge](output/demo_merge_zoom.png)

End of the recording (where the accumulated delay is largest): the black line is thigh movement, the steps are the wrist
MET merged onto the thigh timeline. Without sync (blue) the wrist epochs are about 20 s away from the right moment; with sync (orange) the
bursts line up with the thigh movement.

Quantitative check (correlation of thigh movement with merged wrist MET, last 20 % of worn time):

| Merge | Correlation |
|---|---|
| no sync | 0.32 |
| **synced** | **0.48** |
| wrong sign (sanity check) | 0.24 |

## Tips for your own data

* GGIR/ActiPASS time stamps mark the **start** of an epoch. The merge therefore looks up the epoch that
  *contains* the mid-point of each 1 s epoch (`discretize` on `timeOnWristClock + 0.5 s`), not the nearest time stamp.
* The sync needs both sensors worn and moving at the same time. If a recording has too little shared
  movement the function returns `status = "NotOK"` with a warning.
* Check the regression figure: black dots tightly on the red line and a small MAD mean a trustworthy sync.
