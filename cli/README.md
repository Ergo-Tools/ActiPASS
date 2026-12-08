## Actipass CLI

A command-line version of Actipass for quick activity classification, previews and participant feedback. For study
results, it is recommended to use the full Actipass (desktop or classic app). See [ReadMe_CLI.txt](ReadMe_CLI.txt), [Usage_CLI.txt](Usage_CLI.txt) and the
[Actipass CLI wiki page](https://github.com/Ergo-Tools/ActiPASS/wiki/Actipass-CLI-%E2%80%90-for-CLI-workflows-and-quick%E2%80%90previewing-accelerometer-files).

### Contents

| File | What it does |
|---|---|
| [`actipass_cli.m`](actipass_cli.m) | Main program: classifies the activities of accelerometer files |
| [`cli_diary_events.m`](cli_diary_events.m) | Diary events for the figures and the interval based statistics |
| [`cli_diary_tick_warnings.m`](cli_diary_tick_warnings.m) | Warnings about diary times that are not used as given |
| [`cli_visualize.m`](cli_visualize.m) | Figures of activities, times-in-bed, sleep and diary events |
| [`cli_weekly_plots.m`](cli_weekly_plots.m) | Weekly activity preview figures |
| [`cli_add_to_sendto.m`](cli_add_to_sendto.m) | Adds actipass_cli.exe to the Windows Send To menu |
| [`getInstalledExePath.m`](getInstalledExePath.m) | Path of the running (compiled) program |
| [`cli_licence.m`](cli_licence.m) | Licence check: none in builds from this source (the binaries distributed by the developers check an Actipass licence) |

The CLI uses the functions in `../algorithms`, `../library` and `../utils`.

### Run and build from source

You need MATLAB R2024b with the Signal Processing Toolbox and the Statistics and Machine Learning Toolbox; to
build `actipass_cli.exe`, also MATLAB Compiler. Builds from this source do not check a licence.

Run it in MATLAB, from the root folder of the repository:

```matlab
addpath(genpath("algorithms"), genpath("library"), genpath("utils"), "cli")
actipass_cli("D:\data\1001.cwa")                       % daily table, figures and QC file next to the file
actipass_cli("D:\data\1001.cwa", out="D:\results")     % also the 1 s data, all outputs in D:\results
```

The options are the same as for the program (see [Usage_CLI.txt](Usage_CLI.txt)), given as name-value
arguments, for example `diary="D:\data\diary.xlsx"`.

Build the program (same folder, with the path set as above):

```matlab
mkdir build_cli
mcc -m cli/actipass_cli.m -d build_cli -a cli/ReadMe_CLI.txt -a cli/Usage_CLI.txt -a utils/Axivity -a utils/ActiGraph
```

The result is `build_cli\actipass_cli.exe`. On a computer without MATLAB it needs the free MATLAB Runtime R2024b.

### License

The CLI code in this folder is licensed under the GNU General Public License, version 3.0 or later. See [LICENSE.md](LICENSE.md).
