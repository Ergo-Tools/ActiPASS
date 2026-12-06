function status = genStats(statStruct,uiFig)
% genStats generate Actipass stats tables (variables) from processed per-second data
%
% Reads the project's master QC table, keeps the IDs selected for stats (batch and QC-status
% filters), and checks that the batch processing settings of those IDs are compatible with the
% stats settings. For each ID it loads the per-second activity data and metadata (plus PAEE and
% trunk tables when enabled) and generates the variables for the chosen table format: Daily
% (long-format and wide-format ProPASS tables), Events, EventsNoBreak, Daily+Events or Hourly.
% Optionally saves per-second epoch data as CSV. The new rows are merged into the master stats
% tables in the project folder (rows of the same IDs are replaced; an incompatible existing
% table is backed up). Progress is shown in a cancelable progress dialog on uiFig.
%
% INPUT:
% statStruct: structure with the stats settings and project paths (from the Actipass GUI)
% uiFig: the UI figure that hosts the progress dialog and alerts, or a progress object with
%        Value, Message and CancelRequested (e.g. IpcProgress); its warn(msg) method, if any,
%        receives the warnings otherwise shown as alerts
%
% OUTPUT:
% status: "OK", "Canceled", or a message describing why stats generation stopped or failed
%         (on errors a 2x1 string: message and full error report)

% Copyright (c) 2023, Pasan Hettiarachchi .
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


%% Loading settings, parameters
status="OK";
allMsgs=strings(3,1);

Settings.PrPASS_MFile_Wide=statStruct.PrPASS_MFile_Wide; % the name of the wide-format daily master file
Settings.ActiPASS_MFile_Long=statStruct.ActiPASS_MFile_Long; % the name of the long-format daily master file
Settings.evntMasterFile=statStruct.evntMasterFile; % the name of the long-formats events master file
Settings.masterQCTblF=fullfile(statStruct.projectDir,statStruct.filQCMOut); % the master QC file of this project
Settings.statNumDays=statStruct.statNumDays; % the number of days to report. Missing days will be reported as empty columns
Settings.validDayHrs=statStruct.minValidDur; % minimum duration in hrs for a valid day
Settings.StatsVldD=statStruct.StatsVldD; %daily validity criteria (only wear time or ProPASS mode)
Settings.projectDir=statStruct.projectDir; % analysis directory
Settings.backupDir=statStruct.backupDir; % the backup directory for creating table backups
Settings.save_CSV_epoch=statStruct.save_CSV_epoch; % flag for saving 1s epoch level data as CSV

Settings.Batch=statStruct.Batch; % the selected batch
Settings.indvDirOut=statStruct.indvDirOut; % the directory name of individual output
Settings.TblFormat=statStruct.TblFormat; % the output table format(s)

Settings.prec_dig_min=2; % precision of results for variables in minutes
Settings.prec_dig_hrs=4; % precision of results for variables in hrs

% Settings.genAllBouts=true; not used anymore
Settings.wlkHeight=170;  % the default height for curvilinear MET calculation based on cadence
Settings.WalkMET=statStruct.WalkMET; % how to calculate MET values for walking- fixed cutoffs or cadence based regression? default - 'fixed'
Settings.CADPMIN=statStruct.CADPMIN; % flag to calculate cadence per minute instead of per second (before slow/fast walking detection and INT classes)
Settings.FilterTAI=statStruct.FilterTAI; % apply exponential smoothing on TAI options 'off' 'TC2' 'TC5', 'TC10' - default off
Settings.genBouts=statStruct.genBouts; % enable/disable bouts generation
Settings.varsBout=statStruct.varsBout; % behaviours/int-classes for which bouts/percentiles are generated
Settings.boutThresh=statStruct.boutThresh; % bout threshold value
Settings.boutBreak=statStruct.boutBreak; % bout break for all bouts except 1 min bout in seconds
Settings.SAVETRNKD=statStruct.SAVETRNKD; % flag for saving trunk variables
Settings.TRUNKPOS=statStruct.TRUNKPOS; % indicate whether trunk acc is used
Settings.CALFPOS=statStruct.CALFPOS; % indicate whether calf acc is used
Settings.INT_ALG=statStruct.INT_ALG; % intensity algorithm selection posture or posture+raw-data
% personal data (optional): height for the cadence based MET regression, individual RMR for the
% raw+posture PAEE cut-offs; statStruct.persDataFile is the table (see readPersonalData)
Settings.PERSDATA=isfield(statStruct,'PERSDATA') && logical(statStruct.PERSDATA);
Settings.PERSRMR=isfield(statStruct,'PERSRMR') && logical(statStruct.PERSRMR);
Settings.paeeScale=1; % 1 MET as individual RMR relative to 1 kcal/kg/h (1 = the fixed cut-offs)


% activity to MET translation
Settings.MET_SI = statStruct.ParamsAP.MET_SI; %  0.90;
Settings.MET_LieStill = statStruct.ParamsAP.MET_LieStill; % 0.95;
Settings.MET_Lie = statStruct.ParamsAP.MET_Lie; % 1.0;
Settings.MET_Sit = statStruct.ParamsAP.MET_Sit; % 1.3;
Settings.MET_Stand = statStruct.ParamsAP.MET_Stand; % 1.55; % 2022-07-05 standing falls into light physical activity class (changed from 1.4)
Settings.MET_Move = statStruct.ParamsAP.MET_Move; % 2.0;
Settings.Wlk_Low_MET = statStruct.ParamsAP.Wlk_Low_MET; % 2;
Settings.Wlk_Fast_MET = statStruct.ParamsAP.Wlk_Fast_MET; % 4;
Settings.Wlk_VFast_MET = statStruct.ParamsAP.Wlk_VFast_MET; % 7;
Settings.MET_Running = statStruct.ParamsAP.MET_Running; % 10;
Settings.MET_Stairs = statStruct.ParamsAP.MET_Stairs; % 8;
Settings.MET_Cycle = statStruct.ParamsAP.MET_Cycle; % 7;
Settings.MET_Other = statStruct.ParamsAP.MET_Other; % 2; % "Other" with no periodicity falls into light physical activity
% kneeling without a cadence (as "Other": the activity kneeling replaced is not known); 1.55 as standing
Settings.MET_Kneel = 1.55;
if isfield(statStruct.ParamsAP,'MET_Kneel'), Settings.MET_Kneel = statStruct.ParamsAP.MET_Kneel; end

% MET cutoffs for intensity classes
Settings.MET_INT_Slp= statStruct.ParamsAP.MET_INT_Slp; % 0.0;
Settings.MET_INT_SED = statStruct.ParamsAP.MET_INT_SED; % 0.95; %lieStill belongs to sedentary
Settings.MET_INT_LPA = statStruct.ParamsAP.MET_INT_LPA; % 1.5;
Settings.MET_INT_LPA_Amb = statStruct.ParamsAP.MET_INT_LPA_Amb; % 1.6; %introduce LPA_ambulatory to seperate standing from other LPA activities
Settings.MET_INT_MPA = statStruct.ParamsAP.MET_INT_MPA; % 3.0;
Settings.MET_INT_VPA = statStruct.ParamsAP.MET_INT_VPA; % 6.0;

%cadence cutoffs for walk-slow, walk-fast and walk-very-fast
Settings.Wlk_Slow_Cad = statStruct.ParamsAP.Threshold_slowfastwalk; %100;
%2022-08-26 From Actipass version 1.42 Wlk_VFast_Cad=135, previously it was 130 (Myles O'Brien <Myles.OBrien@dal.ca>)
Settings.Wlk_VFast_Cad = statStruct.ParamsAP.Threshold_veryfastwalk; % 135; %prior versions: Wlk_VFast_Cad=130

% the domains to calculate seperate decriptive stats
Settings.StatDomains=statStruct.StatDomains; % domain string is splitted into a vector
Settings.statSlctDays=statStruct.statSlctDays; % how days are selected for stat generation
Settings.statsIgnoreQC=statStruct.statsIgnoreQC; % the QC_Status ignore flag
Settings.StatMtchMode=statStruct.StatMtchMode; % how stat domains are compared with diary events ('inclusive' or 'exclusive')
Settings.DBedAsLeis=statStruct.DBedAsLeis; % treat bedtime as leisure during stat generation when bedtime is not explicitely a stat-domain

%% defining variables for common all tables
% the variables names of the per-sec-table saved by Actipass
% perSecVarNms=["DateTime","Activity","Steps","Temperature","SVM","Event","Bedtime","SleepInterval"];

%variables specific to all days of a specific ID
varN_Sbjct=["SubjectID","QC_Status","Batch","Sensor_Errs"];

%variables specific to all events of a specific ID
varN_Sbjct_evnt=["SubjectID","QC_Status","Batch"];

varN_Comm=["Duration","NonWear","AwakeNW","SlpIntNW","ValidDuration","Awake","SleepInterval","Bedtime",...
    "Sleep","SleepInBed","LieStill","NumSteps","NumStepsWalk","NumStepsRun","TotalTransitions"];

% check whether Calf Acc. is enabled and if so add the behaviour Kneel
if strcmpi(Settings.CALFPOS,"on")
    varN_Kneel="Kneel";
    varN_QCKneel=["TooMuchKneel","AngleCalfWalk"];
    varT_QCKneel=["double","double"]; % TooMuchKneel as 0/1 (written as before), NaN when not measured
    varN_Sbjct=[varN_Sbjct,"Calf_Errs"];
else

    varN_Kneel=[];
    varN_QCKneel=[];
    varT_QCKneel=[];
end

% define variable names of each behaviour and intensity classes
% NonWear=0, Lie=1, Sit=2, Stand=3, Move=4, Walk=5, Run=6, Stair=7, Cycle=8, Other=9, Sleep=10, LieStill=11, Kneel=12
varN_Behvs_Classes=["Lie","Sit","SitLie","Stand","Move","StandMove","Walk","Walk_Slow","Walk_Fast","Run","Stair","Cycle",varN_Kneel,"Upright","Other","INT1","INT2","INT2_Amb","INT3","INT4","INT34"];

% save the behaviour and intensity class names to Settings for later use
Settings.statVars=varN_Behvs_Classes;

% check whether bout-generation is turned on and create variables oly if necessary
if strcmpi(Settings.genBouts,"on")
    % durations for which bout variables are derived
    bout_durs=["1min","2min","3min","4min","5min","10min","30min","60min"];
    % suffixes for representing total-times and frequencies above or below above time-thresholds
    varN_Bouts_TH=[bout_durs+"_bouts_TH",bout_durs+"_freq_H"];
    varN_Bouts_TL=[bout_durs+"_bouts_TL",bout_durs+"_freq_L"];
    % define all bouts related sufffixes by combining above
    varN_Bouts=[varN_Bouts_TH,varN_Bouts_TL];
    % define all time-percentile variable suffixes (continuous segment percentiles)
    varN_Akt=["P50","T50","P10","P90","T30min","N30min","Tmax","NBreaks"];
else
    varN_Bouts=[];
    varN_Akt=[];
end

% bouts and time-percentile variables for behavours/int-classes enabled for bout generation
for itrVar=1:length(varN_Behvs_Classes)
    if matches(varN_Behvs_Classes(itrVar),Settings.varsBout)
        varN_Behvs_Classes=[varN_Behvs_Classes,varN_Behvs_Classes(itrVar)+"_"+[varN_Akt,varN_Bouts]];
    end
end

%% define variable names specific to daily tables (both long and wide)

% variables specific for each day in daily tables

% daily QC variables to be loaded from QC meta object (from binary mat file)
varN_DlyQC=["refPosInfo","NotEnoughWear","NoWlk","TooMuchOther","TooMuchStair","NoSleepInt",...
    "NumPrimaryBDs","NumExtraBDs",varN_QCKneel];
varT_DlyQC=["string","logical","logical","logical","logical","logical","double","double",varT_QCKneel];

varN_Dly1=["Date","Day","Weekend","DayType","DayStart","DayStop","Day_QC","Excluded"];
varT_Dly1=["string","string","logical","string","string","string","string","double"];

varN_Smry=["NumDays","NumValidDays","NumWorkDays","NumLeisureDays"];

% aggregate all variable names in the horizontal tables
dlyVarNames = [varN_Dly1,varN_DlyQC,varN_Comm,varN_Behvs_Classes];
% define variable types of the horizontal table
dlyVarTypes=[varT_Dly1,varT_DlyQC,repmat("double",[1,length(dlyVarNames)-(length(varN_Dly1)+length(varN_DlyQC))])];

%% define variable names specific to events table

% variables specific for each day in horizontal table
varN_Evnt1=["EventStart","EventStop","Event","Comment"];

% aggregate all variable names in the horizontal tables
evntVarNames = [varN_Sbjct_evnt,varN_Evnt1,varN_Comm,varN_Behvs_Classes];
% define variable types of the horizontal table
NumStringVars=length(varN_Sbjct_evnt)+length(varN_Evnt1);
evntVarTypes=[repmat("string",[1,NumStringVars]),repmat("double",[1,length(evntVarNames)-NumStringVars])];

%% loading master QC table
try

    if isobject(uiFig) && isprop(uiFig, 'CancelRequested')
        uiPgDlg = uiFig; % a progress object (e.g. the desktop engine's IpcProgress)
        uiPgDlg.Message = "Loading Master QC Table...";
    else
        uiPgDlg = uiprogressdlg(uiFig,'Title','Generating Stats. Please wait.',...
            'Message','Loading Master QC Table...','Cancelable','on');
    end
    closeDlg = onCleanup(@() closeProgressDlg(uiPgDlg)); % close the progress dialog on every exit (return, cancel, error)
    %fPrgBar = waitbar(0,'Finding per_sec activity files...');
    %     perSecFs=dir(fullfile(Settings.projectDir,"*","*-Activity_per_s.csv"));

    if ~isfile(Settings.masterQCTblF)
        status="Master QC table not found";
        return;
    end
    opt = detectImportOptions(Settings.masterQCTblF,'VariableNamingRule','preserve');
    opt.VariableTypes=repmat("string",[1,length(opt.VariableTypes)]);
    opt.PreserveVariableNames=true;
    masterQCTbl=readtable(Settings.masterQCTblF,opt);

    % select files only from given batch if Settings.Batch is not empty
    if ~isempty(Settings.Batch)
        masterQCTbl=masterQCTbl(strcmpi(masterQCTbl.Batch,Settings.Batch),:);
    end

    % if QC status is not ignored and QC_Status is not "OK" skip this file from stat generation
    if Settings.statsIgnoreQC=="NotOK"
        masterQCTbl=masterQCTbl(masterQCTbl.QC_Status=="OK" | masterQCTbl.QC_Status=="Check",:);
    elseif Settings.statsIgnoreQC=="NotOK+Check"
        masterQCTbl=masterQCTbl(masterQCTbl.QC_Status=="OK",:);
    elseif Settings.statsIgnoreQC=="None"
        masterQCTbl=masterQCTbl(~ismissing(masterQCTbl.QC_Status),:);
    end

    % after deselecting invalid cases check whether there is any valid cases left
    if height(masterQCTbl)==0
        status="No valid data found for stats generation";
        return;
    end

    % check calf acc data available in the project
    if strcmpi(Settings.CALFPOS,"on") && ~ismember("Calf_File",masterQCTbl.Properties.VariableNames)
        status="No valid data for calf accelerometer found. Disable Calf accelerometer under Kneeling Detection";
        return;
    end
    % check trunk acc data available in the project
    if ~strcmpi(Settings.TRUNKPOS,"off") && ~ismember("Trunk_File",masterQCTbl.Properties.VariableNames)
        status="No valid data for trunk accelerometer found. Set ""Trunk Acc"" to off under Trunk Acc. Options";
        return;
    end
    if intensityAlg(Settings.INT_ALG)~="posture"
        % check intensity-algorithm setting is consistent
        % (PAEE.bin; PAEE.csv in projects processed before 2026-11-27)
        allpaeeFs=fullfile(statStruct.projectDir,statStruct.indvDirOut,masterQCTbl.SubjectID,masterQCTbl.SubjectID+" - PAEE");

        if ~all(isfile(allpaeeFs+".bin") | isfile(allpaeeFs+".csv"))
            status="raw+posture intensity algorithm output not found for some (or all) files. "+...
                "Inconsistent intensity algorithm settings during batch processing. "+...
                "Make sure all batches are processed with ""raw+posture"" setting.";
            return;

        end
    end

    % check that the processing settings of the selected batches do not conflict with these stats settings
    confMsg=checkBatchSettings(masterQCTbl,Settings,statStruct.projectDir);
    if confMsg~=""
        close(uiPgDlg);
        status=confMsg;
        return;
    end
    % batches processed with the trunk or calf accelerometer while it is off in these stats: warn
    btchMsgs=batchSettingsWarnings(masterQCTbl,Settings,statStruct.projectDir);
    for itrM=1:length(btchMsgs)
        statsWarning(uiFig,btchMsgs(itrM));
    end

    % personal data table (optional): height and individual RMR per ID
    persT=[];
    persUsed=strings(0,1); % IDs that used personal data
    persMissing=strings(0,1); % IDs without (usable) personal data: defaults
    noCalfIDs=strings(0,1); % IDs without calf data (calf on in the stats): calf variables NaN
    noTrunkIDs=strings(0,1); % IDs without trunk variables (trunk on in the stats): trunk variables empty
    if Settings.PERSDATA
        persFile="";
        if isfield(statStruct,'persDataFile'), persFile=string(statStruct.persDataFile); end
        [persT,pStatus]=readPersonalData(persFile);
        if ~startsWith(pStatus,"OK")
            status=pStatus;
            return;
        elseif pStatus~="OK"
            statsWarning(uiFig,extractAfter(pStatus,"OK: "));
        end
    end

    %% Daily and interval based tables generation

    % create dlyGenStruct with parameters needed for horizontal table generation
    dlyGenStruct.dlyVarNames=dlyVarNames;
    dlyGenStruct.dlyVarTypes=dlyVarTypes;
    dlyGenStruct.varN_DlyQC=varN_DlyQC; %QC variables names for which data loaded from QC meta object
    dlyGenStruct.varN_Smry=varN_Smry;
    dlyGenStruct.NumVarDly=length(varN_Dly1)+length(varN_DlyQC);
    dlyGenStruct.sbjctVarNames=varN_Sbjct;
    dlyGenStruct.uiPgDlg=uiPgDlg;
    dlyGenStruct.Settings=Settings;
    dlyGenStruct.totFiles=height(masterQCTbl);

    % create empty tables to hold data from daily stat generation process
    fnlPrPSTbl=[]; % empty variable to hold the final horizontal table
    fnlDlyTbl=[]; % empty variable to hold the final long format daily table

    % create evntGenStruct with parameters needed for vertical table generation
    evntGenStruct.evntVarNames=evntVarNames;
    evntGenStruct.evntVarTypes=evntVarTypes;
    evntGenStruct.uiPgDlg=uiPgDlg;
    evntGenStruct.Settings=Settings;
    evntGenStruct.totFiles=height(masterQCTbl);

    % create empty table to hold data from stat generation process for events
    finalEvntTbl=[]; % empty variable to hold the final vertical table
    % empty variables to hold final trunk data
    if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD
        finlTrnkET=[];
        finlTrnkDT=[];
    end

    for itrFil=1:height(masterQCTbl)

        if uiPgDlg.CancelRequested
            status="Canceled";
            return;
        end
        subjctID=masterQCTbl.SubjectID(itrFil);
        % define locations of 1s data file and events metadata file
        perSecF=fullfile(statStruct.projectDir,statStruct.indvDirOut,subjctID,subjctID+" - Activity_per_s.mat");
        % define a new file for saving 1s time series data 
        persecF_CSV=fullfile(statStruct.projectDir,"epoch_data",subjctID+" - epoch_data.csv");

        metaF=fullfile(statStruct.projectDir,statStruct.indvDirOut,subjctID,subjctID+" - Metadata.mat");
        paeeF=fullfile(statStruct.projectDir,statStruct.indvDirOut,subjctID,subjctID+" - PAEE");
        % define trunk daily and event data files if trunk data is saved
        trunkDF=fullfile(statStruct.projectDir,statStruct.indvDirOut,subjctID,subjctID+" - Daily_TrunkData.csv");
        trunkEF=fullfile(statStruct.projectDir,statStruct.indvDirOut,subjctID,subjctID+" - Event_TrunkData.csv");


        uiPgDlg.Value=(itrFil-1)/height(masterQCTbl)+(1/height(masterQCTbl))*0.1;
        uiPgDlg.Message="Loading data: ID: "+subjctID+". File "+itrFil+" of "+height(masterQCTbl)+"..";

        % find batch,  QC_Status and  Sensor_Errs of current file
        % Sensor_Errs is per file flag, but will be propagated into daily tables
        qcBatch=masterQCTbl.Batch(itrFil);
        QC_Status=masterQCTbl.QC_Status(itrFil);
        Sensor_Errs=masterQCTbl.Sensor_Errs(itrFil);


        % now load real per-ssec data from binary mat file
        perSOBJ = load(perSecF,'-mat');
        perSecT=perSOBJ.aktTbl;

        % now load metadata from binary mat file
        metaOBJ = load(metaF,'-mat'); %load meta data directly
        
        % load the raw+posture intensity algorithm output (R or MATLAB) if it's enabled
        if intensityAlg(Settings.INT_ALG)~="posture"
            if isfile(paeeF+".bin")
                % PAEE per 10 s window (since 2026-11-27; time is a datenum)
                paeeT=readAPBin(paeeF+".bin");
                tPAEE=paeeT.time;
            else
                % projects processed earlier: PAEE.csv (time is in POSIX)
                paeeT=readtable(paeeF+".csv","FileType","text","Delimiter",",","VariableNamingRule","preserve");
                % convert POSIX time to a datenumber (consider no timezone)
                tPAEE=datenum(datetime(paeeT.time,"ConvertFrom","posixtime","TimeZone",''));
            end
            % 10 s PAEE back to 1 s: each second takes the PAEE of the window it lies in (the
            % window starting at or before its midpoint; before 2026-11-27 the nearest window
            % start, so the seconds +6..+9 took the next window and +5 was a tie); seconds
            % before the first / after the last window take the first / last window
            if isscalar(tPAEE)
                iWin=ones(height(perSecT),1);
            else
                iWin=interp1(tPAEE,(1:numel(tPAEE))',perSecT.DateTime+0.5/86400,"previous");
            end
            iWin(isnan(iWin) & perSecT.DateTime<tPAEE(1))=1;
            iWin(isnan(iWin))=numel(tPAEE);
            paee=paeeT.paee(iWin);
            % add 'paee' column to perSecT 
            perSecT=horzcat(perSecT,table(paee));
        end

        % personal data of this ID (height, individual RMR); the defaults when there are none
        [SettingsID,hasPers]=personalSettings(Settings,persT,subjctID);
        % what bedtime/sleep detection found at all for this ID (metadata since 2026.12.4): variables of what
        % was not detected are NaN instead of 0 (genVariables)
        if isfield(metaOBJ,'detected')
            SettingsID.detected=metaOBJ.detected;
        end
        % calf on in the stats, but this ID has no calf data (processed without the calf accelerometer, no
        % calf file found, or calf errors): its kneeling variables are NaN (not measured) instead of 0
        SettingsID.noCalfData=false;
        if strcmpi(Settings.CALFPOS,"on")
            calfF=masterQCTbl.Calf_File(itrFil);
            calfErr=ismember("Calf_Errs",masterQCTbl.Properties.VariableNames) && ...
                strcmpi(masterQCTbl.Calf_Errs(itrFil),"Yes");
            if ismissing(calfF) || strtrim(calfF)=="" || calfErr
                SettingsID.noCalfData=true;
                noCalfIDs(end+1)=subjctID; %#ok<AGROW>
            end
        end
        % trunk on in the stats, but this ID was last processed without trunk data (no trunk file in the master
        % QC table) or no trunk variables were saved: its trunk variables stay empty. The master QC table
        % decides, not the trunk data files: files of an earlier batch with the trunk can still be there.
        noTrunkData=false;
        if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD
            trnkF=masterQCTbl.Trunk_File(itrFil);
            if ismissing(trnkF) || strtrim(trnkF)=="" || (~isfile(trunkDF) && ~isfile(trunkEF))
                noTrunkData=true;
                noTrunkIDs(end+1)=subjctID; %#ok<AGROW>
            end
        end
        dlyGenStruct.Settings=SettingsID;
        evntGenStruct.Settings=SettingsID;
        if Settings.PERSDATA
            if hasPers
                persUsed(end+1)=subjctID; %#ok<AGROW>
            else
                persMissing(end+1)=subjctID; %#ok<AGROW>
            end
        end

        % generating daily tables
        if matches(Settings.TblFormat,["Daily","Daily+Events"],'IgnoreCase',true)

            % append data to dlyGenStruct relevant to this iteration of stat generation
            dlyGenStruct.itrFil=itrFil;
            dlyGenStruct.subjctID=subjctID;
            dlyGenStruct.QC_Status=QC_Status;
            dlyGenStruct.qcBatch=qcBatch;
            dlyGenStruct.qcMeta=metaOBJ.dlyQCT_meta;
            dlyGenStruct.Sensor_Errs=Sensor_Errs;
            if strcmpi(Settings.CALFPOS,"on")
                dlyGenStruct.Calf_Errs=masterQCTbl.Calf_Errs(itrFil);
            end

            % call genDlyTable function for this ID
            [status,fnlPrPSTbl,fnlDlyTbl,perSecT] = genDlyTable(perSecT,fnlPrPSTbl,fnlDlyTbl,dlyGenStruct);

            %save epoch level data as CSV if enabled
          
            if strcmp(Settings.save_CSV_epoch, "1s")
                writetable(perSecT,persecF_CSV,"WriteMode","overwrite");
            elseif strcmp(Settings.save_CSV_epoch, "10s")
                writetable(downsampleTable(perSecT,10),persecF_CSV,"WriteMode","overwrite");
            elseif strcmp(Settings.save_CSV_epoch, "60s")
                writetable(downsampleTable(perSecT,60),persecF_CSV,"WriteMode","overwrite");
            end

            % give the user chance to cancel before next iteration
            if status=="Canceled"
                return;
            end

            % if additional trunk variables are enabled merge with seperately saved daily-trunk-data
            if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD
                % if a trunk-daily-data file exist reat it
                if isfile(trunkDF) && ~noTrunkData
                    opt_trnk=detectImportOptions(trunkDF,'VariableNamingRule','preserve');
                    opt_trnk=setvartype(opt_trnk,"string");
                    tmpTrnkT=readtable(trunkDF,opt_trnk);
                    % otherwise create an empty table with correct number of rows
                else
                    tmpTrnkT=genEmptyTrunkT(length(metaOBJ.dlyQCT_meta.Start)); % create an empty table with correct height
                end
                % concatenate table for each ID
                if isempty(finlTrnkDT)
                    finlTrnkDT=tmpTrnkT(:,4:end);
                else
                    finlTrnkDT=vertcat(finlTrnkDT,tmpTrnkT(:,4:end));
                end
            end

        end

        % generating interval(events) based tables
        if matches(Settings.TblFormat,["Events","EventsNoBreak","Daily+Events","Hourly"],'IgnoreCase',true)

            % get event information from binary metaOBJ
            evntMeta=metaOBJ.evntMeta;
            % remove midnight breaks in events
            if strcmpi(Settings.TblFormat,"EventsNoBreak") && length(evntMeta.Names)>=2
                runsEvnt = rle(evntMeta.Names); % run-length-encoding of consecutive events
                indsRLE = runsEvnt{4}'; % last index of each run of the same event
                runL = runsEvnt{2}'; % run length of those events
                indsDel=setdiff(1:length(evntMeta.Names),indsRLE); % the indices of events to delete
                % if any events should be deleted
                if ~isempty(indsDel)
                    evntMeta.StartTs(indsRLE,:)=evntMeta.StartTs(indsRLE-(runL-1),:); %adjust start time of the events if necessary
                    evntMeta.Indices(indsRLE,1)=evntMeta.Indices(indsRLE-(runL-1),1); % adjust index of main 1S vector for each event if necessary
                    % delete repeating events
                    evntMeta.Names(indsDel,:)=[];
                    evntMeta.StartTs(indsDel,:)=[];
                    evntMeta.EndTs(indsDel,:)=[];
                    evntMeta.Comments(indsDel,:)=[];
                    evntMeta.Indices(indsDel,:)=[];
                end
            end
            % append data to evntGenStruct relevant to this iteration of stat generation
            evntGenStruct.itrFil=itrFil;
            evntGenStruct.subjctID=subjctID;
            evntGenStruct.QC_Status=QC_Status;
            evntGenStruct.qcBatch=qcBatch;

            % call genHorzTable function for this ID
            [status,finalEvntTbl] = genEventTable(perSecT,evntMeta,finalEvntTbl,evntGenStruct);

            % give the user chance to cancel before next iteration
            if status=="Canceled"
                return;
            end
            % if additional trunk variables are enabled merge with seperately saved interval-trunk-data
            if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD && ~strcmpi(Settings.TblFormat,"Hourly")
                % if a trunk-daily-data file exist reat it
                if isfile(trunkEF) && ~noTrunkData
                    opt_trnk2=detectImportOptions(trunkEF,'VariableNamingRule','preserve');
                    opt_trnk2=setvartype(opt_trnk2,"string");
                    tmpTrnkT=readtable(trunkEF,opt_trnk2);
                    % the trunk event rows must match the events of this ID (see checkBatchSettings)
                    if height(tmpTrnkT)~=length(evntMeta.Names)
                        close(uiPgDlg);
                        status="Stats aborted: the trunk event table of "+subjctID+" has "+height(tmpTrnkT)+...
                            " events but the stats found "+length(evntMeta.Names)+" events. The ID was probably "+...
                            "processed with a different table format (""EventsNoBreak"" or not). Reprocess it with "+...
                            "table format """+Settings.TblFormat+""", or disable trunk variables (SAVETRNKD).";
                        return;
                    end
                    % otherwise create an empty table with correct number of rows
                else
                    tmpTrnkT=genEmptyTrunkT(length(evntMeta.StartTs)); % create an empty table with correct height
                end
                % concatenate table for each ID
                if isempty(finlTrnkET)
                    finlTrnkET=tmpTrnkT(:,4:end);
                else
                    finlTrnkET=vertcat(finlTrnkET,tmpTrnkT(:,4:end));
                end
            end
        end

    end

    %% Saving daily and events table
    % saving long format daily table and ProPASS table
    if matches(Settings.TblFormat,["Daily","Daily+Events"],'IgnoreCase',true)
        % merge finalHozTbl with existing master horizontal table in the disk
        % %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
        fnlPrPSTblF=fullfile(Settings.projectDir,Settings.PrPASS_MFile_Wide);
        fnlDlyTblF=fullfile(Settings.projectDir,Settings.ActiPASS_MFile_Long);

        uiPgDlg.Value=(itrFil-1)/height(masterQCTbl)+(0.8/height(masterQCTbl));
        uiPgDlg.Message="Saving the final daily tables to disk..";
        %waitbar(0.85,fPrgBar,"Saving the final horizontal table to file..");
        % save wide-format ProPASS daily table to disk
        if ~isempty(fnlPrPSTbl)
            %writetable(finalHozTbl,finalHorzTblF,'WriteMode','overwritesheet');
            % find the rows masterQCTbl with the same subjectIDs as current batch (only with non-missimng QC_status)
            if isfile(fnlPrPSTblF)
                impOptPrPST=detectImportOptions(fnlPrPSTblF,'VariableNamingRule',"preserve");
                if isequal(impOptPrPST.VariableNames,fnlPrPSTbl.Properties.VariableNames)
                    impOptPrPST.VariableTypes=varfun(@class,fnlPrPSTbl(1,:),'OutputFormat','cell');
                    oldPrPSTbl=readtable(fnlPrPSTblF,impOptPrPST);
                    indOverlap= ismember(oldPrPSTbl.SubjectID,fnlPrPSTbl.SubjectID);
                    oldPrPSTbl(indOverlap,:)=[]; % delete those overlapping rows from old horizontal table

                    fnlPrPSTbl=vertcat(oldPrPSTbl,fnlPrPSTbl); % concatenate master QC table with current batch  QC table
                    fnlPrPSTbl=sortrows(fnlPrPSTbl,"SubjectID"); % sort the table first by ID
                else
                    %save the existing incompatiable horizontal table
                    [~,oldPrPSTFName,oldPrPSTExt]=fileparts(fnlPrPSTblF);
                    oldPrPSTblF=oldPrPSTFName+"_Renamed_Old_"+datestr(now,'yyyymmdd HHMMSS')+oldPrPSTExt;

                    statsWarning(uiFig,"Incompatiable ProPASS table found. Old table is saved as: "+oldPrPSTblF);
                    copyfile(fnlPrPSTblF,fullfile(Settings.backupDir,oldPrPSTblF));
                end
            end
            % write final wide-format daily table to disk
            writetable(fnlPrPSTbl,fnlPrPSTblF,'WriteMode','overwrite');
        else
            allMsgs(1)="No valid data for ProPASS table.";
        end

        % save long format daily table to disk
        if ~isempty(fnlDlyTbl)
            %writetable(finalHozTbl,finalHorzTblF,'WriteMode','overwritesheet');
            % find the rows masterQCTbl with the same subjectIDs as current batch (only with non-missimng QC_status)
            fnlDlyTbl=movevars(fnlDlyTbl,4:length(varN_Sbjct),'After',"Day_QC"); %move Sensor_Errs next to other daily QC flags (table looks nice this way)
            % merge trunk-variables with thigh-variables (finlTrnkDT exists only with the trunk on)
            if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD
                fnlDlyTbl=horzcat(fnlDlyTbl,finlTrnkDT);
            end
            if isfile(fnlDlyTblF)
                impOptDlyT=detectImportOptions(fnlDlyTblF,'VariableNamingRule',"preserve");
                if isequal(impOptDlyT.VariableNames,fnlDlyTbl.Properties.VariableNames)
                    impOptDlyT.VariableTypes=varfun(@class,fnlDlyTbl(1,:),'OutputFormat','cell');
                    oldDlyTbl=readtable(fnlDlyTblF,impOptDlyT);
                    indOverlap= ismember(oldDlyTbl.SubjectID,fnlDlyTbl.SubjectID);
                    oldDlyTbl(indOverlap,:)=[]; % delete those overlapping rows from old horizontal table

                    fnlDlyTbl=vertcat(oldDlyTbl,fnlDlyTbl); % concatenate master QC table with current batch  QC table
                    fnlDlyTbl=sortrows(fnlDlyTbl,["SubjectID","Date"]); % sort the table first by ID and then by date
                else
                    %save the existing incompatiable horizontal table
                    [~,oldDlyTFName,oldDlyTExt]=fileparts(fnlDlyTblF);
                    oldDlyTblF=oldDlyTFName+"_Renamed_Old_"+datestr(now,'yyyymmdd HHMMSS')+oldDlyTExt;

                    statsWarning(uiFig,"Incompatiable long format daily table found. Old table is saved as: "+oldDlyTblF);
                    copyfile(fnlDlyTblF,fullfile(Settings.backupDir,oldDlyTblF));
                end
            end
            % write final long-format daily table to disk
            writetable(fnlDlyTbl,fnlDlyTblF,'WriteMode','overwrite');
        else
            allMsgs(2)="No valid data for long format daily table.";
        end
    end

    % Saving events table to disk
    if matches(Settings.TblFormat,["Events","EventsNoBreak","Daily+Events","Hourly"],'IgnoreCase',true)
        % merge finalHozTbl with existing master horizontal table in the disk
        % %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
        fnlEvntTblF=fullfile(Settings.projectDir,Settings.evntMasterFile);
        uiPgDlg.Value=(itrFil-1)/height(masterQCTbl)+(0.9/height(masterQCTbl));
        uiPgDlg.Message="Saving the final events table to file..";

        % merge trunk-variables with thigh-variables (finlTrnkET exists only with the trunk on)
        if ~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD
            finalEvntTbl=horzcat(finalEvntTbl,finlTrnkET);
        end

        if ~isempty(finalEvntTbl)
            %writetable(finalVerTbl,finalVertTblF,'WriteMode','overwritesheet');
            % find the rows masterQCTbl with the same subjectIDs as current batch (only with non-missimng QC_status)
            if isfile(fnlEvntTblF)
                impOptVertT=detectImportOptions(fnlEvntTblF,'VariableNamingRule',"preserve");
                if isequal(impOptVertT.VariableNames,finalEvntTbl.Properties.VariableNames)
                    impOptVertT.VariableTypes=varfun(@class,finalEvntTbl(1,:),'OutputFormat','cell');
                    oldEvntTbl=readtable(fnlEvntTblF,impOptVertT);
                    indOverlap = ismember(oldEvntTbl.SubjectID,finalEvntTbl.SubjectID);
                    oldEvntTbl(indOverlap,:)=[]; % delete those overlapping rows from old event table

                    finalEvntTbl=vertcat(oldEvntTbl,finalEvntTbl); % concatenate master QC table with current batch  QC table
                    finalEvntTbl=sortrows(finalEvntTbl,1); % sort the table first by ID
                else
                    %save the existing incompatiable horizontal table
                    [~,oldVertFName,oldVertTExt]=fileparts(fnlEvntTblF);
                    oldVertTblF=oldVertFName+"_Renamed_Old_"+datestr(now,'yyyymmdd HHMMSS')+oldVertTExt;

                    statsWarning(uiFig,"Incompatiable Events table found. Old table is saved as: "+oldVertTblF);
                    copyfile(fnlEvntTblF,fullfile(Settings.backupDir,oldVertTblF));
                end
            end
            % write final interval based table to disk
            writetable(finalEvntTbl,fnlEvntTblF,'WriteMode','overwrite');
        else
            allMsgs(3)="No valid data for Events table.";
        end
    end

    if Settings.PERSDATA && ~isempty(persMissing)
        statsWarning(uiFig,sprintf(['Personal data used for %d ID(s). No usable personal data for %d ID(s) ' ...
            '(default height 170 cm and fixed PAEE cut-offs used): %s'],numel(persUsed),numel(persMissing),...
            join(persMissing,", ")));
    end
    if ~isempty(noCalfIDs)
        statsWarning(uiFig,sprintf(['No calf data for %d ID(s) (processed without the calf accelerometer, no calf ' ...
            'file, or calf errors): their kneeling variables are empty: %s'],numel(noCalfIDs),join(noCalfIDs,", ")));
    end
    if ~isempty(noTrunkIDs)
        statsWarning(uiFig,sprintf(['No trunk variables for %d ID(s) (processed without the trunk accelerometer ' ...
            'or without "Save trunk angle data"): their trunk variables are empty: %s'],numel(noTrunkIDs),...
            join(noTrunkIDs,", ")));
    end
    if any(allMsgs~="")
        status=join(allMsgs(allMsgs~=""));
    end
    %close(fPrgBar);
    close(uiPgDlg);
catch ME
    if exist('uiPgDlg','var')
        closeProgressDlg(uiPgDlg); % the dialog does not exist if creating it failed
    end
    status=[string(ME.message);string(getReport(ME,'extended','hyperlinks','off'))];

end

end


function [S,has]=personalSettings(S,persT,subjctID)
% personalSettings the stats settings of one ID with its personal data (readPersonalData)
% Height replaces the default height of the cadence based MET regression (O'Brien et al. 2020).
% With PERSRMR and the raw+posture algorithm, the resting metabolic rate (Mifflin-St Jeor, from
% age, sex, height and weight) is 1 MET of the PAEE cut-offs: paeeScale = RMR (kcal/day)/(24*weight),
% i.e. the individual MET relative to 1 kcal/kg/h. has: personal data were used for this ID.
has=false;
if ~S.PERSDATA || isempty(persT)
    return;
end
r=find(persT.SubjectID==string(subjctID),1);
if isempty(r)
    return;
end
p=persT(r,:);
if ~isnan(p.Height)
    S.wlkHeight=p.Height;
    has=true;
end
if S.PERSRMR && intensityAlg(S.INT_ALG)~="posture" &&~any(isnan([p.Age,p.Height,p.Weight])) && ~ismissing(p.Sex)
    if p.Sex=="M", s=5; else, s=-161; end
    rmr=10*p.Weight+6.25*p.Height-5*p.Age+s; % kcal/day (Mifflin-St Jeor)
    S.paeeScale=rmr/(24*p.Weight);
    has=true;
end
end


function closeProgressDlg(uiPgDlg)
% closeProgressDlg close the progress dialog if it is still open
if isvalid(uiPgDlg)
    close(uiPgDlg);
end
end


function statsWarning(uiFig,msg)
% statsWarning show a warning: an alert on the GUI figure, or the progress object's warn method
if isobject(uiFig) && isprop(uiFig,'CancelRequested')
    if ismethod(uiFig,'warn')
        uiFig.warn(msg);
    else
        warning('genStats:warning','%s',msg);
    end
else
    uialert(uiFig,msg,"Stats Warning","Icon","warning");
end
end


function msg = checkBatchSettings(masterQCTbl,Settings,projectDir)
% checkBatchSettings check the processing settings of the selected batches against the stats settings.
%
% The settings of each batch are read from BatchOut/<Batch>/Actipass_BatchSettings.txt in the project directory.
% Batches without that file (or without a setting needed by a rule) cannot be checked and are skipped.
%
% INPUTS:
% masterQCTbl: master QC table rows selected for stats generation (column Batch gives each ID's batch)
% Settings: stats settings
% projectDir: project (output) directory
%
% OUTPUT:
% msg: "" when no conflict is found, otherwise a message naming the conflicting batches
%
% Conflicts checked:
% 1. Trunk event variables (Event_TrunkData.csv) are generated during processing, and their events are merged across
%    midnight only when the batch is processed with table format "EventsNoBreak". When the stats merge trunk event
%    variables (trunk on, SAVETRNKD, an events table format other than "Hourly"), every batch processed with trunk
%    variables must use "EventsNoBreak" exactly when the stats do; otherwise thigh and trunk event rows do not match.

msg="";
batches=unique(masterQCTbl.Batch(~ismissing(masterQCTbl.Batch) & masterQCTbl.Batch~=""));
useTrnkEvnts=~strcmpi(Settings.TRUNKPOS,'off') && Settings.SAVETRNKD && ...
    matches(Settings.TblFormat,["Events","EventsNoBreak","Daily+Events"],'IgnoreCase',true);
if ~useTrnkEvnts || isempty(batches)
    return;
end
statsNoBreak=strcmpi(Settings.TblFormat,"EventsNoBreak");

conflicts=strings(0,1);
for itrB=1:length(batches)
    settF=fullfile(projectDir,"BatchOut",batches(itrB),"Actipass_BatchSettings.txt");
    if ~isfile(settF)
        continue; % settings of this batch are unknown
    end
    btchSett=readBatchSettings(settF);
    if ~all(isKey(btchSett,["TRUNKPOS","SAVETRNKD"]))
        continue;
    end
    % only batches processed with trunk data and saved trunk variables have trunk event tables
    btchTrnkEvnts=~strcmpi(btchSett("TRUNKPOS"),"off") && matches(btchSett("SAVETRNKD"),["1","true"],'IgnoreCase',true);
    btchFormat="";
    if isKey(btchSett,"TblFormat")
        btchFormat=btchSett("TblFormat");
    end
    if btchTrnkEvnts && strcmpi(btchFormat,"EventsNoBreak")~=statsNoBreak
        numIDs=sum(masterQCTbl.Batch==batches(itrB));
        conflicts(end+1)=""""+batches(itrB)+""" ("+numIDs+" IDs, table format """+btchFormat+""")"; %#ok<AGROW>
    end
end

if ~isempty(conflicts)
    msg="Stats aborted: trunk event variables of batch(es) "+join(conflicts,", ")+" do not match the stats "+...
        "table format """+Settings.TblFormat+""". Trunk events are merged across midnight only when a batch "+...
        "is processed with ""EventsNoBreak"". Reprocess these batches with a matching table format, choose "+...
        "another stats table format, or disable trunk variables (SAVETRNKD).";
end
end


function msgs = batchSettingsWarnings(masterQCTbl,Settings,projectDir)
% batchSettingsWarnings warnings (not errors) about batches processed with the trunk or calf accelerometer
% while it is off in these stats: their trunk variables or kneeling time are then not reported. (The other
% direction, the accelerometer on in the stats but not used for some IDs, is reported per ID by genStats.)
%
% INPUT: masterQCTbl (master QC table with a Batch column), Settings (stats settings), projectDir
% OUTPUT: msgs: string array of warnings (empty when the batches agree with the stats settings)
msgs=strings(0,1);
batches=unique(masterQCTbl.Batch(~ismissing(masterQCTbl.Batch) & masterQCTbl.Batch~=""));
trnkOn=strings(0,1);
calfOn=strings(0,1);
for itrB=1:length(batches)
    settF=fullfile(projectDir,"BatchOut",batches(itrB),"Actipass_BatchSettings.txt");
    if ~isfile(settF)
        continue; % settings of this batch are unknown
    end
    btchSett=readBatchSettings(settF);
    if isKey(btchSett,"TRUNKPOS") && ~strcmpi(btchSett("TRUNKPOS"),"off") && strcmpi(Settings.TRUNKPOS,"off")
        trnkOn(end+1)=""""+batches(itrB)+""""; %#ok<AGROW>
    end
    if isKey(btchSett,"CALFPOS") && strcmpi(btchSett("CALFPOS"),"on") && ~strcmpi(Settings.CALFPOS,"on")
        calfOn(end+1)=""""+batches(itrB)+""""; %#ok<AGROW>
    end
end
if ~isempty(trnkOn)
    msgs(end+1)="Batch(es) "+join(trnkOn,", ")+" were processed with the trunk accelerometer, but it is off in "+...
        "these stats: no trunk variables are made.";
end
if ~isempty(calfOn)
    msgs(end+1)="Batch(es) "+join(calfOn,", ")+" were processed with the calf accelerometer, but it is off in "+...
        "these stats: kneeling time is not reported as a variable (it is still counted in Awake and the "+...
        "intensity classes).";
end
end


function btchSett = readBatchSettings(settF)
% readBatchSettings read a batch settings file (struct display text "Name: value" per line) into a dictionary of
% strings. Quotes around values are removed; values spanning several lines keep only their first line.
btchSett=dictionary(string.empty,string.empty);
lines=readlines(settF);
for itrL=1:length(lines)
    tok=regexp(lines(itrL),'^\s*(\w+):\s*(.*?)\s*$','tokens','once');
    if isempty(tok)
        continue;
    end
    val=tok(2);
    if strlength(val)>=2 && any(startsWith(val,["'",""""])) && extractAfter(val,strlength(val)-1)==extractBefore(val,2)
        val=extractBetween(val,2,strlength(val)-1);
    end
    btchSett(tok(1))=val;
end
end

