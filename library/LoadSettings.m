function [Settings,ParamsAP,depMsgs] = LoadSettings(ActiPASSConfig,ParamsConfig)
%LOADSETTINGS Load settings related to ActiPASS-GUI, Workflow and algorithms

% Input:
%   ActiPASSConfig: full file-path of config file containing GUI, workflow, and Stats module settings
%   ParamsConfig: full file-path of config file containing algorithm parameters and cut-offs

% Output:
%   Settings: A structure with loaded UI, workflow, and Stats-gen settings.
%             If empty ActiPASSConfig is given, default settings are returned
%   ParamsAP: A structure with algorithm specific parameters and cut-offs.
%             If empty ParamsConfig is given, default settings are returned
%   depMsgs: messages for lying, time-in-bed, sleep and non-wear-correction settings that were changed
%            because they do not work together (checkProcessSettings); empty when nothing changed

% Copyright (c) 2021, Pasan Hettiarachchi .
% All rights reserved.
%
% Redistribution and use in source and binary forms, with or without
% modification, are permitted provided that the following conditions are met:
% 1. Redistributions of source code must retain the above copyright notice,
%    this list of conditions and the following disclaimer.
% 2. Redistributions in binary form must reproduce the above copyright notice,
%    this list of conditions and the following disclaimer in the documentation
%    and/or other materials provided with the distribution.
% 3. Neither the name of the copyright holder nor the names of its contributors
%    may be used to endorse or promote products derived from this software without
%    specific prior written permission.
%
% THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
% AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
% IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
% ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
% LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
% CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
% SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
% INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
% CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
% ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
% POSSIBILITY OF SUCH DAMAGE.

%% check whether the config folder exists, if not create it
[configDir,~,~] = fileparts(ActiPASSConfig);
if configDir~="" && ~isfolder(configDir)
    mkdir(configDir);
end

%% Define or load default algorithm parameters and thresholds
% intialize parameters structure as an empty structure
ParamsAP = struct;

% define all parameter names
paramNms=["Fs","Fc","VrefThighMin","VrefThighMax","VrefThighDef","VrefTrunkMin","VrefTrunkMax","VrefBackDef",...
    "VrefChestDef","VrefCalfMin","VrefCalfMax","VrefCalfDef","Bout_cycle","Bout_lie","Bout_move","Bout_row",...
    "Bout_run","Bout_sit","Bout_stair","Bout_stand","Bout_walk","Threshold_sitstand","Threshold_staircycle",...
    "Threshold_standmove","Threshold_walkrun","Threshold_slowfastwalk","Threshold_veryfastwalk","Threshold_kneel",...
    "Threshold_HF_energy","Threshold_SDMax_Acc","MET_SI","MET_LieStill","MET_Lie","MET_Sit","MET_Stand",...
    "MET_Move","Wlk_Low_MET","Wlk_Fast_MET","Wlk_VFast_MET","MET_Running","MET_Stairs","MET_Cycle","MET_Other",...
    "MET_INT_Slp","MET_INT_SED","MET_INT_LPA","MET_INT_LPA_Amb","MET_INT_MPA","MET_INT_VPA"];

statVars=["Lie","Sit","SitLie","Stand","Move","StandMove","Walk","Walk_Slow","Walk_Fast",...
    "Run","Stair","Cycle","Upright","Other","INT1","INT2","INT2_Amb","INT3","INT4","INT34"];

% if parametrs config file exists and all parameters are defined load config data
if isfile(ParamsConfig)
    try
        % try loading algorithm parameters if the parameters file exist
        ParamsAP=readstruct(ParamsConfig,FileType="json");
    end
end

% if SettingsAkt is empty or not all expected parameters are found use default settings
if isempty(ParamsAP) || ~all(matches(paramNms,fieldnames(ParamsAP)))

    % resampling and filtering of raw accelerometer data
    ParamsAP.Fs=25; % The resample frequency for raw accelerometer data
    ParamsAP.Fc=2; % the cutoff frequency for angle and vector-magnitude finding (primary filter)

    % Acti4 algorithm related settings
    ParamsAP.Bout_cycle = 15;
    ParamsAP.Bout_lie = 5;
    ParamsAP.Bout_move = 2;
    ParamsAP.Bout_row = 15;
    ParamsAP.Bout_run = 2;
    ParamsAP.Bout_sit = 5;
    ParamsAP.Bout_stair = 5;
    ParamsAP.Bout_stand = 2;
    ParamsAP.Bout_walk = 2;
    ParamsAP.Threshold_sitstand = 45;
    ParamsAP.Threshold_staircycle = 40;
    ParamsAP.Threshold_standmove = 0.1;
    ParamsAP.Threshold_walkrun = 0.72;
    ParamsAP.Threshold_kneel=75;

    % cadance cutoffs for slow/fast and fast/very_fast walking (used both in batch process and stats generation)
    ParamsAP.Threshold_slowfastwalk = 100;
    ParamsAP.Threshold_veryfastwalk = 135;

    % transport algorithm related settings
    ParamsAP.Threshold_HF_energy = 0.1;
    ParamsAP.Threshold_SDMax_Acc = 0.015;

    % stat generation MET cutoffs for behaviours
    ParamsAP.MET_SI=0.90;
    ParamsAP.MET_LieStill=0.95;
    ParamsAP.MET_Lie=1.0;
    ParamsAP.MET_Sit=1.3;
    ParamsAP.MET_Stand=1.55; % 2022-07-05 standing falls into light physical activity class (changed from 1.4)
    ParamsAP.MET_Move=2.0;
    ParamsAP.Wlk_Low_MET=2;
    ParamsAP.Wlk_Fast_MET=4;
    ParamsAP.Wlk_VFast_MET=7;
    ParamsAP.MET_Running=10;
    ParamsAP.MET_Stairs=8;
    ParamsAP.MET_Cycle=7;
    ParamsAP.MET_Other=2; % "Other" with no periodicity falls into light physical activity

    % stat generation MET cutoffs for intensity classes
    ParamsAP.MET_INT_Slp=0.0;
    ParamsAP.MET_INT_SED=0.95; %lieStill belongs to sedentary
    ParamsAP.MET_INT_LPA=1.5;
    ParamsAP.MET_INT_LPA_Amb=1.6; %introduce another called LPA_ambulatory to seperate standing from other LPA activities
    ParamsAP.MET_INT_MPA=3.0;
    ParamsAP.MET_INT_VPA=6.0;

    % individual reference position values for thigh min, max and defaults
    ParamsAP.VrefThighMin = [0,-32,-15];
    ParamsAP.VrefThighMax = [32,0,15];
    ParamsAP.VrefThighDef = [16,-16,0];

    % individual reference position values for trunk min, max and defaults
    ParamsAP.VrefTrunkMin = [0,5,-15];
    ParamsAP.VrefTrunkMax = [53,50,15];
    ParamsAP.VrefBackDef = [27,27,0]; % for back accelerometer
    ParamsAP.VrefChestDef = [10,10,0]; % for chest accelerometer

    % individual reference position values for calf min, max and defaults
    ParamsAP.VrefCalfMin = [0,-15,-15];
    ParamsAP.VrefCalfMax = [15,15,15];
    ParamsAP.VrefCalfDef = [0,0,0];
end

% parameters added after the list above: filled in when missing, so that an existing parameters file
% (which may have changed values) is kept instead of being replaced by all defaults
% MET of kneeling without a cadence: as standing (MET_Stand). In the 2024 Adult Compendium static kneeling
% (20025, 1.3) equals standing quietly (07040, 1.3); kneeling is not a sedentary posture, so like standing
% it is put in light physical activity (kneeling tasks are 2-4.5 MET, e.g. 05131, 06140)
if ~isfield(ParamsAP,'MET_Kneel') || ~isnumeric(ParamsAP.MET_Kneel) || ~isscalar(ParamsAP.MET_Kneel)
    ParamsAP.MET_Kneel=1.55;
end


%% check if the main config file exist and load last settings
% create an empty Settings structure
Settings = struct;

if isfile(ActiPASSConfig)
    try
        Settings=readstruct(ActiPASSConfig,FileType="json");
    end
end


%% %% main Actipass options like file-paths etc

% the flag for Activating ProPASS mode of Actipass_GUI
if ~isfield(Settings,'PROPASS')
    Settings.PROPASS=true;
else
    Settings.PROPASS=logical(Settings.PROPASS);
end

% the flag for showing advanced options dialog
if ~isfield(Settings,'ADVOPTIONS')
    Settings.ADVOPTIONS=true;
else
    Settings.ADVOPTIONS=logical(Settings.ADVOPTIONS);
end

% the flag for enabling experimental features
if ~isfield(Settings,'LAB')
    Settings.LAB=false;
else
    Settings.LAB=logical(Settings.LAB);
end

% load file and folder paths (In order to save and load last used files/folders)
if ispc
    if ~isfield(Settings,'thighAccDir') || isnumeric(Settings.thighAccDir),Settings.thighAccDir = getenv('USERPROFILE');end
    if ~isfield(Settings,'trunkAccDir') || isnumeric(Settings.trunkAccDir),Settings.trunkAccDir = getenv('USERPROFILE');end
    if ~isfield(Settings,'calfAccDir') || isnumeric(Settings.calfAccDir),Settings.calfAccDir = getenv('USERPROFILE');end
    if ~isfield(Settings,'diary_file') || isnumeric(Settings.diary_file),Settings.diary_file = getenv('USERPROFILE');end
    if ~isfield(Settings,'cal_file') || isnumeric(Settings.cal_file),Settings.cal_file = fullfile(getenv('USERPROFILE'),'DeviceCal.csv');end
    if ~isfield(Settings,'out_folder') || isnumeric(Settings.out_folder),Settings.out_folder = getenv('USERPROFILE');end
else
    if ~isfield(Settings,'thighAccDir') || isnumeric(Settings.thighAccDir),Settings.thighAccDir = getenv('HOME');end
    if ~isfield(Settings,'trunkAccDir') || isnumeric(Settings.trunkAccDir),Settings.trunkAccDir = getenv('HOME');end
    if ~isfield(Settings,'calfAccDir') || isnumeric(Settings.calfAccDir),Settings.calfAccDir = getenv('HOME');end
    if ~isfield(Settings,'diary_file') || isnumeric(Settings.diary_file),Settings.diary_file = getenv('HOME');end
    if ~isfield(Settings,'cal_file') || isnumeric(Settings.cal_file),Settings.cal_file = fullfile(getenv('HOME'),'DeviceCal.csv');end
    if ~isfield(Settings,'out_folder') || isnumeric(Settings.out_folder),Settings.out_folder = getenv('HOME');end
end


%% Load ID related settings

% The Subject-ID mode:
if ~isfield(Settings,'IDMODE')|| ismissing( Settings.IDMODE) ||...
        ~matches(Settings.IDMODE,["start","end","activpal","full-filename"])
    Settings.IDMODE="full-filename"; % alternatives start, end, activpal, full-filename default: full-filename
end

% number of ID digits
if ~isfield(Settings,'IDLENGTH')
    Settings.IDLENGTH=5; % the number of numerals denoting the subject-ID in fiename
end


%% Device calibration settings

% the flag for autocalibrating data
if ~isfield(Settings,'CALMETHOD')|| ismissing( Settings.CALMETHOD)||...
        ~matches(Settings.CALMETHOD,["off","auto","file"])
    % alternatives (auto,file,off)
    Settings.CALMETHOD="auto";
end

% the flag for appending autocalibrating data to calibration file
if ~isfield(Settings,'ADDAUTOCAL')
    Settings.ADDAUTOCAL=true;
else
    Settings.ADDAUTOCAL=logical(Settings.ADDAUTOCAL);
end

%% settings related to thigh Acc and Flips/Rots/NWTrim module

% automatic orientation correction (QCFlipRotation): 'force' corrects the orientation found per worn
% period, 'warn' keeps the default orientation (Rotated/Flipped) and warns when the found one differs.
% There is no 'off': any other value becomes 'force'.
if ~isfield(Settings,'FLIPROTATIONS')|| ismissing( Settings.FLIPROTATIONS)||...
        ~matches(Settings.FLIPROTATIONS,["warn","force"])
    Settings.FLIPROTATIONS="force";
end

% default orientation of the thigh accelerometer: Rotated = upside-down. Used for the whole file in 'warn'
% mode, and in 'force' mode for non-wear and for periods where the orientation cannot be found
if ~isfield(Settings,'Rotated')
    Settings.Rotated=false;
else
    Settings.Rotated=logical(Settings.Rotated);
end

% default orientation of the thigh accelerometer: Flipped = inside-out (used as Rotated above)
if ~isfield(Settings,'Flipped')
    Settings.Flipped=false;
else
    Settings.Flipped=logical(Settings.Flipped);
end

% flags for reference position finding method
if ~isfield(Settings,'REFPOSTHIGH')|| ismissing( Settings.REFPOSTHIGH)||...
        ~matches(Settings.REFPOSTHIGH,["default","auto1","auto2","diary"])
    Settings.REFPOSTHIGH="auto1";  % alternatives: 'auto1', 'auto2', 'diary', 'default'
end

%% Load NW related settings

% flags for automatic cropping NW at begining or end
if ~isfield(Settings,'TRIMMODE')|| ismissing(Settings.TRIMMODE)||...
        ~matches(Settings.TRIMMODE,["off","force","nodiary"])
    Settings.TRIMMODE="nodiary";  % alternatives: 'force', 'nodiary', 'off'
end

% min length of short NW periods within active periods to ignore in hrs
if ~isfield(Settings,'NWSHORTLIM')
    Settings.NWSHORTLIM=3;
end

% The buffer around NW cropping (used in Flips/Rots/NWTrim module)
if ~isfield(Settings,'NWTRIMBUF')
    Settings.NWTRIMBUF=1;
end

% min length of consecutive wear period to consider for trimming data
if ~isfield(Settings,'NWTRIMACTLIM')
    Settings.NWTRIMACTLIM=24; 
end

% NW correction using bedtime based on lying
if ~isfield(Settings,'NWCORRECTION')|| ismissing(Settings.NWCORRECTION) ||...
        ~matches(Settings.NWCORRECTION,["lying","fixed","extra"])% alternatives (fixed,lying)
    Settings.NWCORRECTION="lying";
end


%% Load cadence, seated-transport lying, bedtime and sleep related settings

% the flag for cadence detection algorithm
if ~isfield(Settings,'CADALG')|| ismissing(Settings.CADALG) ||...
        ~matches(Settings.CADALG,["FFT","Wavelet1","Wavelet2","Motus"])
    Settings.CADALG="FFT";% alternatives ("FFT","Wavelet1","Wavelet2","Motus"; Wavelet1, Wavelet2 and Motus are experimental)
end

% enable or disable seated transport detection'
if ~isfield(Settings,'TRANSPORT')|| ismissing( Settings.TRANSPORT)||...
        ~matches(Settings.TRANSPORT,["on","off"])
    Settings.TRANSPORT="off";   % alternatives 'on', 'off'
end

% different lying algorithms to find lying periods
if ~isfield(Settings,'LIEALG')|| ismissing( Settings.LIEALG)||...
        ~matches(Settings.LIEALG,["off","auto","diary","algA","algB","trunk"])
    Settings.LIEALG="auto"; % alternatives: 'off', 'diary', 'auto','algA', 'algB', 'trunk',
end

% The sleep algorithm: currently only Skotte
if ~isfield(Settings,'SLEEPALG')|| ismissing(Settings.SLEEPALG) ||...
        ~matches(Settings.SLEEPALG,["off","In-Bed","InOut-Bed","diary"])
    Settings.SLEEPALG="In-Bed"; % alternatives: "off","In-Bed","InOut-Bed","diary"
end

% enable or disable considering no-sleep-interval  flag for final QC_Status'
if ~isfield(Settings,'CheckSlpInt')|| ismissing( Settings.CheckSlpInt)||...
        ~matches(Settings.CheckSlpInt,["on","off"])
    Settings.CheckSlpInt="on";   % alternatives 'on', 'off'
end

% the flag for bedtime algorithm
if ~isfield(Settings,'BEDTIME')|| ismissing(Settings.BEDTIME) ||...
        ~matches(Settings.BEDTIME,["off","auto1","auto2","diary"])
    Settings.BEDTIME="auto2";% alternatives ("off","auto1","auto2","diary")
end

% bedtime algorithm max-active-time threshold
if ~isfield(Settings,'BDMAXAKTT') || (Settings.BDMAXAKTT<1 || Settings.BDMAXAKTT>60)
    Settings.BDMAXAKTT=20; % bedtime algorithm max-active-time threshold
end

% bedtime algorithm min-Lie-time threshold
if ~isfield(Settings,'BDMINLIET') || (Settings.BDMINLIET<60|| Settings.BDMINLIET>720)
    Settings.BDMINLIET=180; %bedtime algorithm minimum-lying-time threshold
end

% bedtime algorithm very-long-sit threshold
if ~isfield(Settings,'BDVLONGSIT') || (Settings.BDVLONGSIT<120|| Settings.BDVLONGSIT>720)
    Settings.BDVLONGSIT=240; %bedtime algorithm minimum-lying-time threshold
end

% the flag for saving the 1Hz activity and steps data
if ~isfield(Settings,'EXTERNFUN')
    Settings.EXTERNFUN=false;
else
    Settings.EXTERNFUN=logical(Settings.EXTERNFUN);
end


%% load settings related to trunk accelerometer
% The trunk accelerometer position  and also enable it
if ~isfield(Settings,'TRUNKPOS')|| ismissing( Settings.TRUNKPOS)||...
        ~any(strcmpi(["off","back","front"],Settings.TRUNKPOS))
    % alternatives (off,back,front)
    Settings.TRUNKPOS="off";
end


% The trunk accelerometer filename suffix:
if ~isfield(Settings,'TRUNKSUFFIX') || ismissing(Settings.TRUNKSUFFIX)
    Settings.TRUNKSUFFIX="";
end

% flag for flipped (inside-out) orientation
if ~isfield(Settings,'TRUNKFLIP')
    Settings.TRUNKFLIP=false; %default false
else
    Settings.TRUNKFLIP=logical(Settings.TRUNKFLIP);
end

% flag for rotated (upside-down) orientation
if ~isfield(Settings,'TRUNKROT')
    Settings.TRUNKROT=false; %default false
else
    Settings.TRUNKROT=logical(Settings.TRUNKROT);
end

% flag for force-synchronization with thigh
if ~isfield(Settings,'FORCESYNC')
    Settings.FORCESYNC=true;
else
    Settings.FORCESYNC=logical(Settings.FORCESYNC);
end

% The trunk accelerometer filename prefix:
if ~isfield(Settings,'TRUNKPREFIX')|| ismissing( Settings.TRUNKPREFIX)
    Settings.TRUNKPREFIX="";
end

% Keep the trunk accelerometer NW as NW in the final result:
if ~isfield(Settings,'KEEPTRUNKNW')
    Settings.KEEPTRUNKNW=true;
else
    Settings.KEEPTRUNKNW=logical(Settings.KEEPTRUNKNW);
end

% flags for reference position finding method
if ~isfield(Settings,'REFPOSTRNK')|| ismissing( Settings.REFPOSTRNK)||...
        ~matches(Settings.REFPOSTRNK,["default","auto1","diary"])
    Settings.REFPOSTRNK="auto1";  % alternatives: 'auto1', 'diary', 'default'
end

% save trunk angle data for further processing
if ~isfield(Settings,'SAVETRNKD')
    Settings.SAVETRNKD=false;
else
    Settings.SAVETRNKD=logical(Settings.SAVETRNKD);
end

% attempt trunk orientation correction
if ~isfield(Settings,'FLIPROTTRNK')
    Settings.FLIPROTTRNK=false;
else
    Settings.FLIPROTTRNK=logical(Settings.FLIPROTTRNK);
end

%% load settings related to calf accelerometer
% The calf accelerometer position  and also enable it
if ~isfield(Settings,'CALFPOS')|| ismissing( Settings.CALFPOS)||...
        ~any(strcmpi(["off","on"],Settings.CALFPOS))
    % alternatives (off,on)
    Settings.CALFPOS="off";
end

% The calf accelerometer filename suffix:
if ~isfield(Settings,'CALFSUFFIX') || ismissing(Settings.CALFSUFFIX)
    Settings.CALFSUFFIX="";
end

% flag for flipped (inside-out) orientation
if ~isfield(Settings,'CALFFLIP')
    Settings.CALFFLIP=false; %default false
else
    Settings.CALFFLIP=logical(Settings.CALFFLIP);
end

% flag for rotated (upside-down) orientation
if ~isfield(Settings,'CALFROT')
    Settings.CALFROT=false; %default false
else
    Settings.CALFROT=logical(Settings.CALFROT);
end

% flag for force-synchronization with thigh
if ~isfield(Settings,'FORCESYNCCALF')
    Settings.FORCESYNCCALF=true;
else
    Settings.FORCESYNCCALF=logical(Settings.FORCESYNCCALF);
end

% The calf accelerometer filename prefix:
if ~isfield(Settings,'CALFPREFIX')|| ismissing( Settings.CALFPREFIX)
    Settings.CALFPREFIX="";
end

% Keep the calf accelerometer NW as NW in the final result:
if ~isfield(Settings,'KEEPCALFNW')
    Settings.KEEPCALFNW=true;
else
    Settings.KEEPCALFNW=logical(Settings.KEEPCALFNW);
end

% flags for reference position finding method
if ~isfield(Settings,'REFPOSCALF')|| ismissing( Settings.REFPOSCALF)||...
        ~matches(Settings.REFPOSCALF,["default","diary"])
    Settings.REFPOSCALF="default";  % alternatives: 'diary', 'default'
end

% attempt calf orientation correction
if ~isfield(Settings,'FLIPROTCALF')
    Settings.FLIPROTCALF=false;
else
    Settings.FLIPROTCALF=logical(Settings.FLIPROTCALF);
end

% max kneeling minutes per day before flagging
if ~isfield(Settings,'maxKneelDur')
    Settings.maxKneelDur=60;
end
%% load settings related to stage1 outputs and visualizations

% the flag for saving the 1Hz activity and steps data
if ~isfield(Settings,'SAVE1SDATA')
    Settings.SAVE1SDATA=true;
else
    Settings.SAVE1SDATA=logical(Settings.SAVE1SDATA);
end

% flag for visualization option
if ~isfield(Settings,'VISUALIZE')|| ismissing(Settings.VISUALIZE)||...
        ~matches(Settings.VISUALIZE,["off","full","QC","extra"])
    Settings.VISUALIZE="QC";
end

% the histogram bin size
if ~isfield(Settings,'histgStep')
    Settings.histgStep=60; % bin size for activity histogram in minutes
end

% minimum valid duration to consider day for histogram inclusion
if ~isfield(Settings,'histgMinDur')
    Settings.histgMinDur=22; % minimum duration of day to be included in histograms given in hrs
end

% flag for Pie Charts
if ~isfield(Settings,'PIECHARTS')
    Settings.PIECHARTS=true;
else
    Settings.PIECHARTS=logical(Settings.PIECHARTS);
end

% flag for Diary comments
if ~isfield(Settings,'PRINTCOMMNTS')
    Settings.PRINTCOMMNTS=true;
else
    Settings.PRINTCOMMNTS=logical(Settings.PRINTCOMMNTS);
end

% flag for thigh based intensity-class detection based on raw-data: "posture", or raw+posture
% computed in MATLAB ("raw+posture (M)") or R ("raw+posture (R)"; "raw+posture" before 2026-11-27)
if isfield(Settings,'INT_ALG') && ~ismissing(Settings.INT_ALG) && matches(Settings.INT_ALG,"raw+posture")
    Settings.INT_ALG="raw+posture (R)";
end
if ~isfield(Settings,'INT_ALG')|| ismissing(Settings.INT_ALG)||...
        ~matches(Settings.INT_ALG,["posture","raw+posture (M)","raw+posture (R)"])
    Settings.INT_ALG="posture";
end

%% Settings related to outlier detection and stage3 stats generation


% ignoring bad or problematic files in stats gen module
if ~isfield(Settings,'statsIgnoreQC') || ismissing(Settings.statsIgnoreQC) || isnumeric(Settings.statsIgnoreQC) || ...
        ~matches(Settings.statsIgnoreQC,["NotOK","NotOK+Check","None"])
    Settings.statsIgnoreQC="NotOK";
end

% The domains for stat generation (compared against diary events):
if ~isfield(Settings,'STATDOMAINS') || ismissing(Settings.STATDOMAINS)
    Settings.STATDOMAINS=""; % default: "", examples: 'Work Leisure'
end


% how stat domains are compared with diary events
if ~isfield(Settings,'StatMtchMode')|| ismissing( Settings.StatMtchMode)||...
        ~matches(Settings.StatMtchMode,["Inclusive","Strict"])
    Settings.StatMtchMode="Inclusive";   % alternatives ('inclusive' or 'strict')
end

% for stat-domain calculations, treat diary bedtime as leisure
if ~isfield(Settings,'DBedAsLeis')
    Settings.DBedAsLeis=true;
else
    Settings.DBedAsLeis=logical(Settings.DBedAsLeis);
end

% valid-day threshold
if ~isfield(Settings,'minValidDur')
    Settings.minValidDur=20;
end
% number of days to generate stats
if ~isfield(Settings,'statNumDays')
    Settings.statNumDays=7;
end
% how valid days are found when more measurement days than statNumDays present
if ~isfield(Settings,'statSlctDays') || ismissing( Settings.statSlctDays) || ...
        ~matches(Settings.statSlctDays,["first valid days", "pick window: optimal work/leisure",...
        "pick days: optimal work/leisure"])
    % alternatives: 'first valid days', 'pick valid work/leisure days, no gaps','pick valid work/leisure days, allow gaps'
    Settings.statSlctDays="first valid days";

end

% criteria for daily validity
if ~isfield(Settings,"StatsVldD") || ismissing( Settings.StatsVldD) || ~matches(Settings.StatsVldD,["ProPASS", "only wear-time"])
    % alternatives: 'ProPASS', 'only wear-time'
    Settings.StatsVldD="ProPASS";
end

% minimum walking seconds before flagging as no-walking
if ~isfield(Settings,'minWlkDur')
    Settings.minWlkDur=30;
end
% maximum 'other' minutes allowed before flagging
if ~isfield(Settings,'maxOtherDur')
    Settings.maxOtherDur=30;
end

% max stair walking minutes per day before flagging
if ~isfield(Settings,'maxStairDur')
    Settings.maxStairDur=120;
end

% enable or disable bouts generation'
if ~isfield(Settings,'genBouts')|| ismissing( Settings.genBouts)||...
        ~matches(Settings.genBouts,["on","off"])
    Settings.genBouts="off";   % alternatives 'on', 'off'
end

% select variables for bouts generation'
if ~isfield(Settings,'varsBout')|| any(ismissing( Settings.varsBout))||...
        ~all(ismember(Settings.varsBout, statVars))
    Settings.varsBout=["SitLie","Upright","INT34"];
end

% bout threshold value
if ~isfield(Settings,'boutThresh')
    Settings.boutThresh=0; % default is 0 which disables the bout-threshold.
end
% bout break for all bouts except 1 min bout in seconds
if ~isfield(Settings,'boutBreak')
    Settings.boutBreak=20;
end

% how to calculate MET values for walking- fixed cutoffs or cadence based regression? default - 'fixed'
if ~isfield(Settings,'WalkMET')|| ismissing( Settings.WalkMET)||...
        ~matches(Settings.WalkMET,["fixed","regression"])
    Settings.WalkMET="fixed";   % alternatives 'fixed', 'regression', default - 'fixed'
end


% flag to calculate cadence per minute instead of per second (before slow/fast walking detection and INT classes)
if ~isfield(Settings,'CADPMIN')
    Settings.CADPMIN=false;
else
    Settings.CADPMIN=logical(Settings.CADPMIN);
end

% load exponential smoothing on TAI options
if ~isfield(Settings,'FilterTAI')|| ismissing( Settings.FilterTAI)||...
        ~matches(Settings.FilterTAI,["off","TC10","TC20","TC30","TC60","TC90","TC120"])
    Settings.FilterTAI="off";  % apply exponential smoothing on TAI options 'off', 'TC10',"TC20","TC30","TC60","TC90","TC120" - default off
end

% use personal data (SubjectID, Age, Sex, Height, Weight table, chosen at stats generation):
% the height replaces the default 170 cm in the cadence based MET regression (WalkMET "regression")
if ~isfield(Settings,'PERSDATA')
    Settings.PERSDATA=false;
else
    Settings.PERSDATA=logical(Settings.PERSDATA);
end
% with personal data and the raw+posture intensity algorithm: individual resting metabolic rate
% (Mifflin-St Jeor) as 1 MET for the PAEE intensity cut-offs (fixed cut-offs when data are missing)
if ~isfield(Settings,'PERSRMR')
    Settings.PERSRMR=false;
else
    Settings.PERSRMR=logical(Settings.PERSRMR);
end
% the last personal data file
if ~isfield(Settings,'pers_file') || isempty(Settings.pers_file) || any(ismissing(Settings.pers_file))
    Settings.pers_file="";
else
    Settings.pers_file=string(Settings.pers_file);
end

% load stat-generation table format options
if ~isfield(Settings,'TblFormat')|| ismissing( Settings.TblFormat) || ...
        ~matches(Settings.TblFormat,["Daily","Events","EventsNoBreak","Daily+Events","Hourly"])
    % output table format of stat generation - default- Horizontal
    Settings.TblFormat="Daily";
end

% processing settings that do not work together (lying, time-in-bed, sleep, non-wear correction)
[Settings,depMsgs] = checkProcessSettings(Settings);
for itrMsg=1:numel(depMsgs)
    warning('ActiPASS:LoadSettings:settingChanged','%s',depMsgs(itrMsg));
end

end

