function [exitcode, status] = actipass_cli(acc_file,options)
% actipass_cli simple CLI version of Actipass for quick activity classification
%
%   [exitcode, status] = actipass_cli(acc_file, Name=Value, ...)
%
%   status   : exit status, also the process exit code of the deployed EXE
%              0 done, no warnings
%              1 done, with QC warnings (results written, see <ID>_actipass_QC.csv)
%              2 invalid arguments or output path
%              3 accelerometer file missing, unsupported or unreadable
%              4 no data to analyse (e.g. less than a day after trimming)
%              5 unhandled exception
%              6 no valid licence (cli_licence)
%   exitcode : the legacy decimal return code (deprecated, see ReadMe_CLI.txt)
%
% SPDX-License-Identifier: GPL-3.0-or-later
% Copyright (c) 2021-2026 Pasan Hettiarachchi and Peter Johansson

% This program is distributed in the hope that it will be useful,
% but WITHOUT ANY WARRANTY; without even the implied warranty of
% MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
%
% This **ActiPASS_CLI** in `/cli/` is licensed under the
% GNU General Public License, version 3.0 or (at your option) any later version.
% See `../LICENSES/GPL-3.0-or-later.txt` for more details.


% Required toolboxes:
% 'Signal Processing Toolbox'
% 'Statistics and Machine Learning Toolbox'

% Required files (make sure these are in Matlab path; ./library holds copies, see dependencies.txt)

% "actipass_cli.m"
% "ActivityDetect.m"
% "AktFilt.m"
% "AutoCalibrate.m"
% "brewermap.m"
% "calcBedLgc.m"
% "calcBedtime.m"
% "ChangeAxes.m"
% "checkActivPALFile.m"
% "checkProcessSettings.m"
% "cli_add_to_sendto.m"
% "cli_diary_events.m"
% "cli_diary_tick_warnings.m"
% "cli_visualize.m"
% "cli_weekly_plots.m"
% "CWA_readFile.m"
% "EstimateRefThigh1.m"
% "EstimateRefThigh2.m"
% "EstimateRefThighD.m"
% "FindAnglesAndVM.m"
% "findCadenceMotus.m"
% "findCadenceN.m"
% "getInstalledExePath.m"
% "LoadSettings.m"
% "lyingAlgA.m"
% "lyingAlgB.m"
% "matchDiaryTicks.m"
% "movingMode.m"
% "NotWorn.m"
% "NotWornQC.m"
% "open_diary.m"
% "parseDate.mexw64"
% "parseValueBlock.mexw64"
% "ProcessNonWearAndBedtime.m"
% "QCFlipRotation.m"
% "readActGT3x.m"
% "readActGT3xcsv.m"
% "readActi4.m"
% "readActivPAL.m"
% "readActivPALcsv.m"
% "readCalFile.m"
% "readGenericCSV.m"
% "readMovisensBin.m"
% "readSENSBin.m"
% "readGT3xMex.mexw64"
% "readWAVtoACC.m"
% "removeShortRuns.m"
% "resampleAcc.m"
% "rgb.m"
% "rle.m"
% "SkottesSlp.m"
% "thighRefPosition.m"
% "timeToSec.m"
% "toActipassFrame.m"
% "WarmNightT.m"


% define arguments types and default values
arguments
    acc_file (1,1) string = ""
    options.out (1,1) string = ""
    options.ID (1,1) string = ""
    options.diary (1,1) string = ""
    options.cal (1,1) string = ""
    options.daily (1,1) string = "on"
    options.vis (1,1) string = "on"
    options.qc (1,1) string = "on"
    options.mode (1,1) string = "PROPASS"
    options.loc (1,1) string = "front"
end

%% intialize actipass_cli
version="2026.12.7"; % actipass_cli version string
exitcode=0; % legacy decimal return code (deprecated)
status=0;   % exit status (process exit code when deployed)

% the operation mode: PROPASS (default settings) or ADVANCED/CLI (settings from the Actipass config files)
opmode=options.mode;

% asign the optional arguments
out_file=options.out;
diary_file=options.diary;

% print Version to console
fprintf("Actipass CLI version: "+version+newline);

% find executable path when deployed
if isdeployed
    exe_path = getInstalledExePath;
end

%find script path
script_path=fileparts(mfilename('fullpath'));

if acc_file=="" % no arguments: display Usage.txt
    usageTxt=fileread(fullfile(script_path,"Usage_CLI.txt"));
    disp(usageTxt);
    if isdeployed
        cli_add_to_sendto(exe_path);
        pause(10);
    end
    return;
elseif acc_file=="--help" % display ReadMe.txt
    readmeTxt=fileread(fullfile(script_path,"ReadMe_CLI.txt"));
    disp(readmeTxt);
    return;
elseif acc_file=="--add-to-sendto" % add actipass_cli to Windows SendTo folder as shortcut
    if isdeployed
        cli_add_to_sendto(exe_path);
    else
        warning("Works only if deployed as an EXE.");
    end
    return;
end

% check the option values (the EXE cannot report argument-block errors with an exit status)
locNames=dictionary(["front","right","left"],["Front-thigh","Right-thigh-side","Left-thigh-side"]);
if ~isKey(locNames,lower(options.loc))
    warning("Invalid loc: "+options.loc+" (use front, right or left)");
    [exitcode,status]=cliExit(exitcode,2,5);
    return;
end
sensLoc=locNames(lower(options.loc));
if ~matches(opmode,["PROPASS","ADVANCED","CLI"],"IgnoreCase",true)
    warning("Invalid mode: "+opmode+" (use PROPASS or ADVANCED)");
    [exitcode,status]=cliExit(exitcode,2,5);
    return;
end

if ~isfile(acc_file)
    warning("Accelerometer file does not exist: "+acc_file);
    [exitcode,status]=cliExit(exitcode+300,3,5);
    return;
end

% find filename and extension of given input file
[fpath,fname,fext]=fileparts(acc_file);

% give the subject-ID same as filename
if options.ID==""
    subjectID=string(fname);
else
    subjectID=options.ID;
end

% find file extension of output file
[outDir,outName,outext]=fileparts(out_file);
%check and do corrections to out_file
if outext~="" && ~matches(outext,[".csv",".mat",".xlsx"]) && isfolder(outDir)
    warning("Unsupported output file-format. 1s data will be saved in MATLAB format");
    out_file=fullfile(outDir,outName+"_actipass_1s.mat");
    outext=".mat";
elseif outext~="" && matches(outext,[".csv",".mat",".xlsx"]) && ~isfolder(outDir)
    warning("Invalid output file-path: "+out_file);
    [exitcode,status]=cliExit(exitcode+400,2,0);
    return;
elseif outext~="" && matches(outext,[".csv",".mat",".xlsx"]) && isfolder(outDir)
elseif outext=="" && out_file~="" && isfolder(out_file)
    outDir=out_file; % set the output directory for other files
    out_file=fullfile(outDir,subjectID+"_actipass_1s.mat");
    outext=".mat";
elseif outext=="" && out_file~="" && ~isfolder(out_file)
    warning("Invalid output file-path: "+out_file);
    [exitcode,status]=cliExit(exitcode+500,2,0);
    return;
elseif outext=="" && out_file==""
    outDir=fpath; % set the output directory for other files to the acc-file directory
end

tmrStart=tic; % start a timer
fprintf('%s Intializing ....\n',string(datetime,"HH:mm:ss.SSS"));

actvtTxts=["NW","Lie","Sit","Stand", "Move", "Walk", "Run","Stair", "Cycle","Other","SlpIBD","LieStill"];
% variable names of per/sec output table
varn_1S=["DateTime","Activity","Steps","SVM","Event","TimeInBed","SleepInterval"];

%define location of configuration files
appDDir=fullfile(getenv('APPDATA'),'ActiPASS');
ParamsConfig=fullfile(appDDir,'AktDetect_UI.conf');
ActiPASSConfig=fullfile(appDDir,'Actipass_UI.conf');

% licence (cli_licence): the binaries distributed by the developers need a valid Actipass licence; the
% public source has a cli_licence.m without a licence check (own builds with your own MATLAB)
lic=cli_licence(appDDir);
if ~lic.valid
    warning("Actipass CLI does not run without a valid licence. %s",lic.text);
    [exitcode,status]=cliExit(exitcode,6,10);
    return;
end
fprintf('%s %s\n',string(datetime,"HH:mm:ss.SSS"),lic.text);
% a ProPASS licence allows the default settings only
if lic.mode=="PROPASS" && matches(opmode,["ADVANCED","CLI"],"IgnoreCase",true)
    warning("Mode %s needs a CLI or ADVANCED licence: ProPASS mode (default settings) is used.",opmode);
    opmode="PROPASS";
end

% the QC table (one row, the same column names as the QC table of the Actipass GUI)
QC=newQCRow(subjectID,acc_file,version);
qcFile=fullfile(outDir,subjectID+"_actipass_QC.csv");

% empty vectors to hold the activity classification of each second
actFull=[];
timeFull=[];
stepsFull=[];
svmFull=[];

try

    %% load settings
    % use the Actipass GUI to change settings
    if matches(opmode,["CLI","ADVANCED"],"IgnoreCase",true)
        % ADVANCED or CLI mode: settings and parameters from the Actipass config files
        [Settings,ParamsAP] = LoadSettings(ActiPASSConfig,ParamsConfig);
        fprintf('%s %s mode. Settings and parameters are loaded from config files.\n',string(datetime,"HH:mm:ss.SSS"),opmode);
    else
        % ProPASS mode: default settings and parameters
        [Settings,ParamsAP] = LoadSettings("","");
        fprintf('%s ProPASS mode. Default settings and parameters loaded.\n',string(datetime,"HH:mm:ss.SSS"));
    end
    % force visualization level to QC only (no bedtime figures)
    Settings.VISUALIZE="QC";
    % a calibration file given as option is always used
    if options.cal~=""
        Settings.CALMETHOD="file";
    end
    % the Wavelet cadence algorithms are not part of the CLI
    if matches(Settings.CADALG,["Wavelet1","Wavelet2"])
        warning("Cadence algorithm %s is not available in the CLI. FFT is used.",Settings.CADALG);
        Settings.CADALG="FFT";
    end
    % lying, time-in-bed, sleep and non-wear-correction settings that do not work together (as the
    % Actipass GUI); the CLI has no trunk accelerometer, so trunk lying becomes auto
    [Settings,depMsgs] = checkProcessSettings(Settings,struct("hasTrunk",false));
    for itrMsg=1:numel(depMsgs)
        warning('%s',depMsgs(itrMsg));
    end

    % define important parameters not loaded from config files
    Fs=ParamsAP.Fs; % The resample frequency for raw accelerometer data
    Fc=ParamsAP.Fc; % the cutoff frequency for angle and vector-magnitude finding (primary filter)
    VrefThighDef = (pi/180)*ParamsAP.VrefThighDef; % default thigh reference position

    fprintf('%s Loaded settings ....\n',string(datetime,"HH:mm:ss.SSS"));

    %% depending on the extension define 'ftype' and the axes frame (toActipassFrame)
    [ftype,devType,frame,typeErr]=fileTypeOf(acc_file,fext);
    if typeErr~=""
        warning(typeErr+": "+acc_file);
        QC.DataFile_Errs="Yes";
        if contains(typeErr,"CSV"), legacy=200; else, legacy=100; end
        [exitcode,status]=finishWithQC(exitcode+legacy,3,5);
        return;
    end
    % also add ftype to ParamsAP struct
    ParamsAP.ftype=ftype;

    %% load or skip optional diary data
    if diary_file==""
        [d_status,diaryStrct] = open_diary(diary_file,subjectID,0); % no-diary option
        fprintf('%s %s ...\n',string(datetime,"HH:mm:ss.SSS"),d_status);
    elseif ~isfile(diary_file)
        warning("Diary file not found: "+diary_file);
        exitcode=exitcode+10000000;
        QC.Diary_Warnings="Yes";
        [d_status,diaryStrct] = open_diary(diary_file,subjectID,0); % no-diary option
        fprintf('%s %s ...\n',string(datetime,"HH:mm:ss.SSS"),d_status);
    else
        [d_status,diaryStrct] = open_diary(diary_file,subjectID,2); % predefined diary file
        fprintf('%s %s ...\n',string(datetime,"HH:mm:ss.SSS"),d_status);
        if ~startsWith(d_status,"Diary:")
            exitcode=exitcode+20000000;
            QC.Diary_Warnings="Yes";
        end
    end
    diaryEntry=diaryStrct(1);

    %% load accelerometer data
    try
        [time,xyz,TEMP,Fs_Orig,deviceID,devTypeF]=readAccFile(acc_file,ftype,fext);
    catch ME
        warning("Error reading file: %s. %s",acc_file,ME.message);
        QC.DataFile_Errs="Yes";
        [exitcode,status]=finishWithQC(exitcode+1,3,5);
        return;
    end
    if devTypeF~="", devType=devTypeF; end % Generic CSV: device type from the file
    QC.DeviceID=deviceID;
    QC.("S.Freq")=string(Fs_Orig);

    % the time window: diary Start/Stop if given (and within the data), else the whole file
    [mtStart,mtEnd,startFound,stopFound]=diaryWindow(diaryEntry,time);
    QC.dataStart=string(datestr(time(1),31));
    QC.dataEnd=string(datestr(time(end),31));

    % map axes to the Actipass frame and resample at Fs
    fprintf('%s Data interpolating at %d Hz ....\n',string(datetime,"HH:mm:ss.SSS"),Fs);
    xyz=toActipassFrame(xyz,frame,sensLoc);
    [dataTH.AXES,mtStart,mtEnd]=resampleAcc(time,xyz,mtStart,mtEnd,Fs);
    dataTH.TEMP=TEMP;
    time=[]; xyz=[]; TEMP=[]; %#ok<NASGU> free memory

    %% calibration (CALMETHOD: auto, file or off; WAV files are assumed to be calibrated)
    fprintf('%s Device calibration ....\n',string(datetime,"HH:mm:ss.SSS"));
    [dataTH.AXES,cal]=calibrateAcc(dataTH.AXES,deviceID,options.cal,Settings.CALMETHOD,ftype==2);
    QC.Calibration=cal.info;
    if cal.applied~="none"
        QC.CalScale=string(sprintf('%.2f, %.2f, %.2f',cal.scale));
        QC.CalOffst=string(sprintf('%.2f, %.2f, %.2f',cal.offset));
    end
    if cal.warn~=""
        warning("Calibration: "+cal.warn);
        QC.Cal_Warnings="Yes";
    end
    if cal.autoErr
        warning("Calibration problems: "+cal.autoStatus);
        exitcode=exitcode+1000;
        QC.AutoCal_Errs="Yes";
        QC.CalScale="cal-error";
        QC.CalOffst="cal-error";
        if cal.sensErr, QC.Sensor_Errs="Yes"; end
    end

    %% Quality Check & Auto flip/rotation correction
    fprintf('%s Auto orientation correction and auto-trimming ....\n',string(datetime,"HH:mm:ss.SSS"));
    % non-wear trimming at [start, end]: "force" always, "off" never, "nodiary" where no diary Start/Stop
    if strcmpi(Settings.TRIMMODE,"force")
        nwTrimMode=[true,true];
    elseif strcmpi(Settings.TRIMMODE,"nodiary")
        nwTrimMode=[~startFound,~stopFound];
    else
        nwTrimMode=[false,false];
    end
    [QCData,AXES,~,statusQC,warnQC] = QCFlipRotation(dataTH.AXES,dataTH.TEMP,diaryEntry,devType,Settings,nwTrimMode);
    if strcmpi(statusQC,"OK")
        dataTH.AXES=AXES;
        QC.("TotalTime(h)")=string(round(QCData.TotTime/3600,2));
        QC.("TimeTrim(h,h)")=QCData.cropStart+", "+QCData.cropEnd;
        QC.trimStart=string(datestr(dataTH.AXES(1,1),31));
        QC.trimEnd=string(datestr(dataTH.AXES(end,1),31));
        if matches(Settings.FLIPROTATIONS,["force","warn"],"IgnoreCase",true)
            QC.("TimeWorn(h,%)")=round(QCData.WornTime/3600,2)+", "+round(QCData.WornTime/QCData.TotTime*100);
            QC.("TimeRot(h,%)")=round(QCData.RotTime/3600,2)+", "+round(QCData.RotTime/QCData.WornTime*100);
            QC.("TimeFlip(h,%)")=round(QCData.FlipTime/3600,2)+", "+round(QCData.FlipTime/QCData.WornTime*100);
            QC.("TimeRot90(h,%)")=round(QCData.Rot90Time/3600,2)+", "+round(QCData.Rot90Time/QCData.WornTime*100);
        end
        % display QC data in console
        fprintf('\t Total_T=%.2fh, Worn_T=%.2fh \n\t Trim_start=%.2fh, Trim_end=%.2fh \n\t Rot_T=%.2fh, Flip_T=%.2fh, Rot90_T=%.2fh\n\n',...
            QCData.TotTime/3600,QCData.WornTime/3600,QCData.cropStart,QCData.cropEnd,QCData.RotTime/3600,QCData.FlipTime/3600,QCData.Rot90Time/3600);
    else
        % as the Actipass GUI: continue without orientation fixes and trimming
        warning("Automatic orientation correction and auto-trimming failed: %s. Continuing with no fixes.",statusQC);
        exitcode=exitcode+10000;
        QC.AutoFlipRotTrimErrs="Yes";
    end
    AXES=[]; %#ok<NASGU> free memory
    if ~isempty(warnQC)
        QC.QC_Warnings="Yes";
        for itrWarn=1:length(warnQC)
            warning('QualityCheck: %s',warnQC(itrWarn));
        end
    end

    %% divide data into days and analyse
    % calendar days with a +-3 h buffer (the algorithms get enough data around midnight)
    [dataDays,dayStartTimes,dayEndTimes]=dayIntervals(dataTH.AXES);
    numDays=length(dataDays);
    if numDays==0
        warning("No data to analyse after trimming.");
        [exitcode,status]=finishWithQC(exitcode,4,5);
        return;
    end

    % the thigh ref. position starts from the defaults and is carried over from day to day
    VrefThigh=VrefThighDef;
    % reference position and method as a string per day
    refPosStr=strings(numDays,1);
    % daily values: durations (h) for the outlier flags, steps etc. (as the daily table of the Actipass GUI)
    dlyN=["validDur","timeWalk","timeOther","timeStair","timeSI","timeBed","awakeMin","nSec", ...
        "Steps","avgCadence","nRises","timeSlowWalk","timeFastWalk"];
    dly=table('Size',[numDays,numel(dlyN)],'VariableTypes',repmat("double",size(dlyN)),'VariableNames',dlyN);
    thighRefStr=strings(numDays,1); % thigh reference position per day (degrees)
    % options of thighRefPosition (diaryRefFile is set per day)
    refOpts=struct('Settings',Settings,'ParamsAP',ParamsAP,'Fs',Fs,'QCData',QCData, ...
        'statusQC',statusQC,'RefTs',diaryEntry.RefTs,'diaryRefFile',"");

    for itrDay=1:numDays

        fprintf('%s Reference position & PA/SB classification, day %d of %d ....\n',string(datetime,"HH:mm:ss.SSS"),itrDay,numDays);

        % indices of the raw data of this day (incl. the +-3 h buffer), whole seconds
        dayStartIndx=floor(find(dataTH.AXES(:,1)>= dayStartTimes(itrDay),1,'first')/Fs)*Fs+1;
        dayEndIndx=floor(find(dataTH.AXES(:,1)<= dayEndTimes(itrDay),1,'last')/Fs)*Fs;
        dayIdx=dayStartIndx:dayEndIndx;

        % thigh inclinations and VM
        [Vthigh,AccFilt,SVM] = FindAnglesAndVM(dataTH.AXES(dayIdx,2:4),Fs,Fc);

        % thigh reference position (Settings.REFPOSTHIGH with fallbacks, shared with the Actipass GUI)
        refOpts.diaryRefFile=fullfile(outDir,sprintf('%s-ThighDRef_Day-%d',subjectID,itrDay));
        [VrefThigh,refPosStr(itrDay),~,refErr,refWarn,msgs] = thighRefPosition(dataTH.AXES(dayIdx,:), ...
            Vthigh,VrefThigh,itrDay,dayStartIndx,dayEndIndx,refOpts);
        for m=msgs
            if m.warn~="", warning('%s',m.warn); end
        end
        if refErr, QC.RefPos_Errs="Yes"; end
        if refWarn, QC.RefPos_Warnings="Yes"; end
        thighRefStr(itrDay)=string(sprintf('%.2f %.2f %.2f',VrefThigh*180/pi));

        % activity detection
        [Akt,Tid,~,Std2Sec] = ActivityDetect(dataTH.AXES(dayIdx,2:4),Fs,dataTH.AXES(dayIdx,1),VrefThigh,ParamsAP);

        % lying detection with the lying algorithm AlgA or AlgB (auto: AlgA for ActivPAL and ActiGraph)
        if matches(Settings.LIEALG,["auto","algB","algA"],'IgnoreCase',true)
            if strcmpi(Settings.LIEALG,'algA') || (strcmpi(Settings.LIEALG,'auto') && any(ftype==[3,4,5]))
                Akt=lyingAlgA(AccFilt,VrefThigh,Akt,Fs);
            else
                Akt=lyingAlgB(AccFilt,max(Std2Sec,[],2),VrefThigh,Akt,Fs);
            end
            % after differentiating 'Sit' and 'Lie' we need to median filter once again these two activities
            Akt = AktFilt(Akt,'sit',ParamsAP);
            Akt = AktFilt(Akt,'lie',ParamsAP);
        end
        % non-wear and night/bed times
        Akt = ProcessNonWearAndBedtime(itrDay==1,Vthigh,dataTH.AXES(dayIdx,2:4),Fs,Tid,Akt,diaryEntry,Settings);

        % cut to the calendar day
        indsAktDay=find(floor(Tid)==dataDays(itrDay));
        Akt=Akt(indsAktDay);
        Tid=Tid(indsAktDay);
        % raw data indices of the calendar day (exactly Fs samples per second of Tid)
        dayStrtIndx00h=floor(find(dataTH.AXES(:,1)>= Tid(1),1,'first')/Fs)*Fs+1;
        dayEndIndx00h=dayStrtIndx00h+(Fs*length(Tid)-1);

        % steps/cadence (Settings.CADALG) and the run/walk corrections
        if strcmp(Settings.CADALG,"Motus") % experimental
            Fstep = findCadenceMotus(dataTH.AXES(dayStrtIndx00h:dayEndIndx00h,2:4),Akt,Fs);
        else
            Fstep = findCadenceN(dataTH.AXES(dayStrtIndx00h:dayEndIndx00h,2:4),Akt,Fs);
        end
        Akt(Akt==5 & Fstep>2.5) = 6; % slow/quiet running could be misclassified as walk
        Akt = AktFilt(Akt,'run',ParamsAP);
        Akt = AktFilt(Akt,'walk',ParamsAP);

        % daily durations for the outlier flags
        dly.nSec(itrDay)=length(Tid);
        dly.validDur(itrDay)=round(length(Tid)/3600,2)-round(sum(Akt==0)/3600,2);
        dly.timeWalk(itrDay)=round(sum(Akt==5)/3600,4);
        dly.timeOther(itrDay)=round(sum(Akt==9)/3600,4);
        dly.timeStair(itrDay)=round(sum(Akt==7)/3600,4);
        % steps, cadence, slow/fast walking and rises (as daySummary of the Actipass GUI)
        dly.Steps(itrDay)=round(sum(Fstep(Akt==4|Akt==5|Akt==6|Akt==7)));
        dly.avgCadence(itrDay)=fillmissing(round(mean(Fstep(Akt==5|Akt==6|Akt==7))*60),'constant',0);
        dly.timeSlowWalk(itrDay)=round(sum(Fstep<ParamsAP.Threshold_slowfastwalk/60 & Akt==5)/3600,4);
        dly.timeFastWalk(itrDay)=round(sum(Fstep>=ParamsAP.Threshold_slowfastwalk/60 & Akt==5)/3600,4);
        dly.nRises(itrDay)=sum(diff(Akt==1 | Akt==2)==-1);

        % aggregate the per-second vectors
        actFull=[actFull,Akt]; %#ok<AGROW>
        timeFull=[timeFull,Tid]; %#ok<AGROW>
        stepsFull=[stepsFull,Fstep]; %#ok<AGROW>
        % filtered vector magnitude (moving mean at 2s)
        SVM=movmean(SVM,2*Fs);
        svmFull=[svmFull;SVM(dayStrtIndx00h-dayStartIndx+(1:Fs:Fs*length(Tid)))]; %#ok<AGROW>
    end
    QC.RefPosInfo=join(refPosStr,"; ");

    % repeated seconds should not occur (each day is cut to its calendar day): cheap safety check
    [~,iUnq]=unique(timeFull);
    if length(iUnq)<length(timeFull)
        timeFull=timeFull(iUnq); actFull=actFull(iUnq); stepsFull=stepsFull(iUnq); svmFull=svmFull(iUnq);
    end

    %% calculate bedtime and sleep-intervals
    statusBdTime="off";
    BD_full=false(size(timeFull));
    SI_full=false(size(timeFull));
    if matches(Settings.BEDTIME,["diary","auto1","auto2"],"IgnoreCase",true)
        fprintf('%s Now calculating times-of-bed and running sleep-algorithm ....\n',string(datetime,"HH:mm:ss.SSS"));
        [statusBdTime,~,~,actFull,BD_full,SI_full]=calcBedtime(Settings,subjectID,diaryEntry,timeFull,actFull,dataTH.AXES,Fs,1280,720);
        if ~strcmpi(statusBdTime,"OK")
            warning("Error calculating times-of-bed and sleep:"+newline+statusBdTime);
            exitcode=exitcode+1000000;
            QC.BedAlg_Errs="Yes";
            BD_full=false(size(timeFull));
            SI_full=false(size(timeFull));
        end
    end

    %% diary events and outlier/misclassification flags
    fprintf('%s Preparing for exports and outlier/misclassification detection ....\n',string(datetime,"HH:mm:ss.SSS"));
    eventsVis=struct('start',{},'stop',{},'Event',{},'Comment',{},'Ref',{});
    evntMeta=struct('Names',[],'StartTs',[],'EndTs',[],'Comments',[],'Indices',[]);
    for itrDay=1:numDays
        indsAktDay=find(floor(timeFull)==dataDays(itrDay));
        [evntMeta,eventsVis] = cli_diary_events(itrDay==1,diaryEntry,refPosStr(itrDay),evntMeta,eventsVis,indsAktDay,timeFull);
        dly.timeSI(itrDay)=round(sum(SI_full(indsAktDay))/3600,4);
        dly.timeBed(itrDay)=round(sum(BD_full(indsAktDay))/3600,4);
        % worn time outside sleep intervals (minutes; "Awake" of the Actipass stats)
        dly.awakeMin(itrDay)=round(sum(actFull(indsAktDay)~=0 & ~SI_full(indsAktDay))/60,2);
    end
    % warn about diary times that are not used as given (not on a whole second, or no processed data)
    if cli_diary_tick_warnings(diaryEntry,timeFull,[mtStart,mtEnd])
        QC.Diary_Warnings="Yes";
    end

    % daily outlier flags (as the Actipass GUI)
    validDays=dly.validDur>=Settings.minValidDur;
    NoWlk=validDays & dly.timeWalk < Settings.minWlkDur/3600;
    TooMuchOther=validDays & dly.timeOther > Settings.maxOtherDur/60;
    TooMuchStair=validDays & dly.timeStair > Settings.maxStairDur/60;
    NotEnoughWear=~validDays;
    % what bedtime/sleep detection found at all (as the Actipass app): values of what was not detected are
    % NaN in the daily table, not 0
    bedOK=strcmpi(statusBdTime,"OK");
    det=struct('Bedtime',bedOK, ...
        'Sleep',bedOK && (matches(Settings.SLEEPALG,["In-Bed","InOut-Bed"],"IgnoreCase",true) || ...
        (strcmpi(Settings.SLEEPALG,"diary") && strcmpi(Settings.BEDTIME,"diary"))), ...
        'LieStill',bedOK && strcmpi(Settings.SLEEPALG,"InOut-Bed"));
    % no sleep interval: only when sleep was detected at all
    NoSleepInt=false(numDays,1);
    if det.Sleep
        NoSleepInt=validDays & dly.timeSI==0;
    end
    if any(NoWlk), QC.NoWalking="Yes"; end
    if any(TooMuchOther), QC.TooMuchOther="Yes"; end
    if any(TooMuchStair), QC.TooMuchStair="Yes"; end
    if all(NotEnoughWear), QC.NotEnoughWear="Yes"; end
    rle_Si=rle(NoSleepInt); % run length encoding of the daily no-sleep-interval flag
    if any(rle_Si{1}==1 & rle_Si{2}>=2) % two or more days in a row
        QC.NotEnoughSI="Yes";
    end
    if QC.NoWalking=="Yes" || QC.TooMuchOther=="Yes"
        warning('Possible misclassification (no walking or too much other activity)');
        exitcode=exitcode+100000000;
    end
    if QC.NotEnoughSI=="Yes"
        warning('No sleep found for two consecutive days');
        exitcode=exitcode+200000000;
    end
    if QC.NotEnoughWear=="Yes"
        warning('Not enough wear time on any day (less than %g h)',Settings.minValidDur);
    end
    if QC.RefPos_Errs=="Yes" || QC.RefPos_Warnings=="Yes"
        exitcode=exitcode+100000; % once per file (not per day)
    end

    %% calculating additional data for exports
    % daily activity times (minutes per activity and calendar day)
    histEdgesT=dataDays(1):dataDays(end)+1;
    histEdgesAkt=-0.5:1:11.5; % since the activities range from 0 to 11
    histMatrix = round(histcounts2(timeFull,actFull,histEdgesT,histEdgesAkt)/60,2);
    Date=string(datetime(histEdgesT(1:end-1)','ConvertFrom','datenum'),'yyyy-MM-dd');
    histMatT=[table(Date),array2table(histMatrix,'VariableNames',actvtTxts)];

    % daily table: date and day info, activity minutes, then steps, sleep, reference position and daily QC flags
    % (durations in minutes; the rest as in the daily QC table of the Actipass GUI)
    Start=strings(numDays,1); End=strings(numDays,1);
    for itrDay=1:numDays
        tDay=timeFull(floor(timeFull)==dataDays(itrDay));
        Start(itrDay)=string(datestr(tDay(1),31));
        End(itrDay)=string(datestr(tDay(end),31));
    end
    toMin=@(h) round(h*60,2);
    ValidDur=toMin(dly.nSec/3600)-histMatrix(:,1); % minutes without non-wear

    % daily QC status as Day_QC of the Actipass stats (genDlyTable; no calf in the CLI)
    consecNoSlp=movsum(NoSleepInt,2); % no sleep interval on this day and the day before
    if numDays>1, consecNoSlp(1)=consecNoSlp(2); end
    Day_QC=repmat("OK",numDays,1);
    Day_QC(TooMuchOther | TooMuchStair | NoWlk | QC.Sensor_Errs=="Yes")="Check";
    Day_QC(ValidDur < Settings.minValidDur*60 | (NoWlk & TooMuchOther) | consecNoSlp>1 | dly.awakeMin==0)="NotOK";

    dailyT=[histMatT, table(Start,End, toMin(dly.nSec/3600), ValidDur, Day_QC, dly.Steps, dly.avgCadence, ...
        dly.nRises, toMin(dly.timeSlowWalk), toMin(dly.timeFastWalk), ...
        sum(histMatrix(:,matches(actvtTxts,["Lie","Sit","SlpIBD","LieStill"])),2), ...
        toMin(dly.timeSI), toMin(dly.timeBed), thighRefStr, refPosStr, ...
        NoWlk, TooMuchOther, TooMuchStair, NotEnoughWear, NoSleepInt, ...
        'VariableNames',["Start","End","TotalDur","ValidDur","Day_QC","Steps","avgCadence","nRises","SlowWalk", ...
        "FastWalk","SitLie","SleepInt","TimeInBed","thighRef","refPosInfo", ...
        "NoWlk","TooMuchOther","TooMuchStair","NotEnoughWear","NoSleepInt"])];
    dailyT=movevars(dailyT,["Start","End","TotalDur","ValidDur","Day_QC"],'After',"Date"); % day info first
    % not detected: NaN (bedtime off or failed, sleep algorithm off; LieStill only with InOut-Bed)
    if ~det.Bedtime, dailyT.TimeInBed(:)=NaN; end
    if ~det.Sleep, dailyT{:,["SleepInt","SlpIBD"]}=NaN; end
    if ~det.LieStill, dailyT.LieStill(:)=NaN; end
    % no lying algorithm: sitting and lying are not told apart (only SitLie)
    if strcmpi(Settings.LIEALG,"off"), dailyT{:,["Lie","Sit"]}=NaN; end

    % per-second events vector from evntMeta.StartTs
    if length(evntMeta.StartTs)>=2
        evntsFull=interp1(evntMeta.StartTs,1:length(evntMeta.StartTs),timeFull,'previous','extrap');
        evntsFull=evntMeta.Names(evntsFull); % event names in strings
    else
        evntsFull=repmat(evntMeta.Names,[length(timeFull),1]); % event names in strings
    end

    %% export data and figures
    % 1s activity table (when an output file or folder is given)
    if out_file~=""
        fprintf('%s Now exporting output to files: %s ....\n',string(datetime,"HH:mm:ss.SSS"),out_file);
        T_1s=table(timeFull',actFull',stepsFull',svmFull,evntsFull,BD_full',SI_full','VariableNames',varn_1S);
        if matches(outext,[".csv",".xlsx",".txt",],'IgnoreCase',true)
            writetable(T_1s,out_file); % save as CSV or Excel table
        elseif strcmpi(outext,".mat")
            save(out_file,'T_1s'); % save as matlab binary
        end
    end

    % daily activity times
    if strcmpi(options.daily,"on")
        out_file2=fullfile(outDir,subjectID+"_dailyact.xlsx");
        fprintf('%s Now exporting daily activity times to file: %s ....\n',string(datetime,"HH:mm:ss.SSS"),out_file2);
        writetable(dailyT,out_file2);
    end

    % weekly activity figures
    if strcmpi(options.vis,"on")
        fprintf('%s Now exporting weekly activity figures to: %s ....\n',string(datetime,"HH:mm:ss.SSS"),outDir);
        visStatus = cli_visualize(subjectID,timeFull,actFull,svmFull,BD_full,SI_full,eventsVis,histMatT,Settings,statusBdTime,outDir);
        if visStatus~=""
            warning("Visualization error"+newline+visStatus);
            QC.Vis_Errs="Yes";
        end
    end

    [exitcode,status]=finishWithQC(exitcode,0,0);

catch ME
    warning("Unhandled exception: \n%s",getReport(ME,'extended','hyperlinks','off'));
    QC.Other_Exceptions="Yes";
    [exitcode,status]=finishWithQC(exitcode+1,5,10);
end

    function [code,st]=finishWithQC(code,st,pauseSec)
        % final QC status, QC file, exit status (0 becomes 1 when there are QC warnings)
        QC.QC_Status=qcStatus(QC,exist('Settings','var') && strcmpi(Settings.CheckSlpInt,"on"));
        if st==0 && (code~=0 || any(QC{1,qcWarnFlags()}=="Yes"))
            st=1;
        end
        QC.("ProcessTime(s)")=string(round(toc(tmrStart)));
        QC.ExitCode=string(st);
        QC.LegacyCode=string(code);
        if strcmpi(options.qc,"on")
            try
                writetable(QC,qcFile);
                fprintf('%s QC file saved: %s\n',string(datetime,"HH:mm:ss.SSS"),qcFile);
            catch MEqc
                warning("QC file could not be saved: %s. %s",qcFile,MEqc.message);
            end
        end
        fprintf('%s QC status: %s\n',string(datetime,"HH:mm:ss.SSS"),QC.QC_Status);
        toc(tmrStart);
        [code,st]=cliExit(code,st,pauseSec);
    end
end

%% ===== local functions ================================================

function [code,st]=cliExit(code,st,pauseSec)
% print the exit status (and the deprecated legacy return code); the deployed EXE exits with st
fprintf("Exit status: %d (legacy return code: %d)\n",st,code);
if pauseSec>0, pause(pauseSec); end % time to read the console when started from File Explorer
if isdeployed
    exit(st);
end
end

function QC=newQCRow(subjectID,acc_file,version)
% one-row QC table: the columns of the QC table of the Actipass GUI (thigh only) and CLI extras
errFlags=qcErrFlagNames();
varN=["SubjectID","QC_Status","TotalTime(h)","TimeWorn(h,%)","TimeRot(h,%)","TimeFlip(h,%)","TimeRot90(h,%)", errFlags, ...
    "Filename","FilePath","DeviceID","S.Freq","CalScale","CalOffst","TimeTrim(h,h)","trimStart","trimEnd","dataStart","dataEnd", ...
    "ProcessTime(s)","Batch", ...
    "Cal_Warnings","Calibration","RefPosInfo","ExitCode","LegacyCode"];
QC=table('Size',[1,length(varN)],'VariableTypes',repmat("string",size(varN)),'VariableNames',varN);
QC{1,:}="";
QC{1,[errFlags,"Cal_Warnings"]}="No";
[~,fn,fe]=fileparts(acc_file);
QC.SubjectID=subjectID;
QC.Filename=fn+fe;
QC.FilePath=acc_file;
QC.Batch="CLI "+version;
end

function n=qcErrFlagNames()
% the status flag columns of the QC table of the Actipass GUI (without trunk/calf)
n=["AutoFlipRotTrimErrs","NoWalking","TooMuchOther","TooMuchStair","NotEnoughWear",...
    "NotEnoughSI","RefPos_Errs","DataFile_Errs","AutoCal_Errs","Sensor_Errs","Vis_Errs","BedAlg_Errs",...
    "Diary_Warnings","RefPos_Warnings","QC_Warnings","Other_Exceptions"];
end

function n=qcWarnFlags()
% flags that give exit status 1 (results written, but check the QC file)
n=[qcErrFlagNames(),"Cal_Warnings"];
end

function s=qcStatus(QC,checkSlpInt)
% final QC status as the Actipass GUI: NotOK if an error flag is set, Check if a QC flag is set
errFlags=["DataFile_Errs","NotEnoughWear","Other_Exceptions"];
qcFlags=["Sensor_Errs","NoWalking","TooMuchOther","TooMuchStair","AutoFlipRotTrimErrs","BedAlg_Errs"];
if checkSlpInt
    qcFlags=[qcFlags,"NotEnoughSI"];
end
if any(QC{1,errFlags}=="Yes")
    s="NotOK";
elseif any(QC{1,qcFlags}=="Yes")
    s="Check";
else
    s="OK";
end
end

function [ftype,devType,frame,err]=fileTypeOf(acc_file,fext)
% file type (ftype as in the Actipass GUI), device type and axes frame (toActipassFrame) from the extension
ftype=0; devType=""; frame=""; err="";
switch lower(fext)
    case ".cwa",            ftype=1; devType="Axivity";  frame="Axivity";
    case ".wav",            ftype=2; devType="Axivity";  frame="Axivity";
    case {".dat",".datx"},  ftype=3; devType="ActivPAL"; frame="ActivPAL";
    case ".gt3x",           ftype=5; devType="ActiGraph"; frame="ActiGraph";
    case {".bin",".hex"},   ftype=6; devType="SENS";     frame="SENS";
    case ".act4",           ftype=8; devType="Acti4";    frame="ActivPAL"; % Acti4 files are already in the Actipass frame
    case ".xml",            ftype=9; devType="Movisens"; frame="Movisens";
    case ".csv"
        fidTmp=fopen(acc_file,'r');
        headLines=fgetl(fidTmp);
        fclose(fidTmp);
        if ~ischar(headLines), headLines=''; end
        if contains(headLines,"ActiGraph",'IgnoreCase',true)
            ftype=5; devType="ActiGraph"; frame="ActiGraph";
        elseif startsWith(headLines,"sep=;",'IgnoreCase',true)
            ftype=4; devType="ActivPAL"; frame="ActivPAL";
        elseif startsWith(headLines,"ID=",'IgnoreCase',true)
            ftype=7; devType="Generic"; frame="GenericCSV";
        else
            err="Unknown CSV file-type";
        end
    case ".npy"
        err="ActivPAL .npy files are not supported yet";
    otherwise
        err="Unknown accelerometer file-type";
end
end

function [time,xyz,TEMP,Fs_Orig,deviceID,devType]=readAccFile(acc_file,ftype,fext)
% read the whole file: time (datenum), raw xyz (device axes), temperature [t T] (Axivity only),
% original sample rate, device ID (string, missing if unknown) and device type (Generic CSV only)
TEMP=[]; devType=""; deviceID=missing;
switch ftype
    case 1 % Axivity CWA
        fprintf('%s Axivity CWA file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
        info=CWA_readFile(acc_file,'info',1,'useC',1);
        if info.stop.mtime<=info.start.mtime
            error('ActiPASS:readCWA','Invalid stop time. Low-battery?');
        end
        deviceID=info.deviceId;
        data=CWA_readFile(acc_file,'packetInfo',info.packetInfo,'useC',1);
        % remove decreasing timestamps (acc. and temperature timestamps should be increasing)
        data.AXES=data.AXES(diff(data.AXES(:,1))>0,:);
        data.TEMP=data.TEMP(diff(data.TEMP(:,1))>0,:);
        TEMP=data.TEMP;
        Fs_Orig=round(1/(86400*mean(diff(data.AXES(1:min(1000,size(data.AXES,1)),1)))));
        time=data.AXES(:,1); xyz=data.AXES(:,2:4);
    case 2 % Axivity WAV
        fprintf('%s Axivity WAV file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
        [data,info,st]=readWAVtoACC(acc_file,'data');
        if ~strcmpi(st,'OK')
            error('ActiPASS:readWAV','%s',st);
        end
        data.AXES=data.AXES(diff(data.AXES(:,1))>0,:);
        if isfield(data,'TEMP'), TEMP=data.TEMP; end
        deviceID=info.deviceId;
        Fs_Orig=info.sampleRate;
        time=data.AXES(:,1); xyz=data.AXES(:,2:4);
    case 3 % ActivPAL datx
        fprintf('%s ActivPAL 3 DATX file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
        d=readActivPAL(char(acc_file));
        deviceID=d.meta.deviceID;
        Fs_Orig=d.meta.hz;
        time=datenum(d.signals.dateTime); xyz=d.signals{:,2:4};
    otherwise % file types read into [time x y z]
        switch ftype
            case 4
                fprintf('%s ActivPAL CSV file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                [data,Fs_Orig,deviceID]=readActivPALcsv(acc_file);
            case 5
                if strcmpi(fext,".gt3x")
                    fprintf('%s ActiGraph GT3X file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                    [data,Fs_Orig,deviceID]=readActGT3x(acc_file);
                else
                    fprintf('%s ActiGraph CSV file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                    [data,Fs_Orig,deviceID]=readActGT3xcsv(acc_file);
                end
            case 6
                fprintf('%s SENS Motion bin/hex file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                [data,Fs_Orig,deviceID]=readSENSBin(acc_file);
            case 7
                fprintf('%s Generic CSV file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                [data,Fs_Orig,deviceID,devType]=readGenericCSV(acc_file);
            case 8
                fprintf('%s Acti4 binary file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                [data,Fs_Orig,deviceID]=readActi4(acc_file);
            case 9
                fprintf('%s Movisens binary file loading ....\n',string(datetime,"HH:mm:ss.SSS"));
                [data,Fs_Orig,deviceID]=readMovisensBin(acc_file);
        end
        time=data(:,1); xyz=data(:,2:4);
end
deviceID=deviceIdString(deviceID);
devType=string(devType);
if ismissing(devType), devType=""; end
end

function [mtStart,mtEnd,startFound,stopFound]=diaryWindow(diaryEntry,time)
% processing window: the first diary Start (and the first Stop after it) within the data, else the
% data start/end; whole seconds (the activity detection expects them)
dStart=datenum(diaryEntry.StartT);
dEnd=datenum(diaryEntry.StopT);
okStarts=dStart < time(end) & dStart > time(1);
okStops=dEnd < time(end) & dEnd > time(1);
dStart=dStart(find(okStarts,1,'first'));
if ~isempty(dStart)
    dEnd=dEnd(find(okStops & dEnd>dStart,1,'first'));
else
    dEnd=dEnd(find(okStops,1,'first'));
end
startFound=~isempty(dStart);
stopFound=~isempty(dEnd);
if startFound, mtStart=round(dStart*86400)/86400; else, mtStart=round(time(1)*86400)/86400; end
if stopFound, mtEnd=round(dEnd*86400)/86400; else, mtEnd=round(time(end)*86400)/86400; end
end

function [AXES,cal]=calibrateAcc(AXES,deviceID,calFile,method,isWAV)
% calibration as the Actipass GUI (simplified):
%   method "file": values of this device from the calibration file (readCalFile), else auto-calibration
%   method "auto": auto-calibration (AutoCalibrate); not for WAV files (assumed to be calibrated)
%   method "off" : none
% cal: applied ("file","auto","none"), scale, offset, info (text for the QC file), warn (calibration
% file problems), autoErr/autoStatus/sensErr (auto-calibration failed)
cal=struct('applied',"none",'scale',[],'offset',[],'info',"none",'warn',"",'autoErr',false,'autoStatus',"",'sensErr',false);
method=lower(string(method));
if method=="file"
    if calFile==""
        cal.warn="CALMETHOD is 'file' but no calibration file is given (option cal). Auto-calibration is used.";
    elseif ~isfile(calFile)
        cal.warn="Calibration file not found: "+calFile+". Auto-calibration is used.";
    else
        try
            calStruct=readCalFile(calFile);
            if ismissing(deviceID)
                cal.warn="Device ID not found in the accelerometer file. Auto-calibration is used.";
            else
                calRow=find(deviceKey([calStruct.DeviceID])==deviceKey(deviceID));
                if isempty(calRow)
                    cal.warn="No calibration data for device "+deviceID+". Auto-calibration is used.";
                else
                    cal.offset=[mean([calStruct(calRow).X_offst]),mean([calStruct(calRow).Y_offst]),mean([calStruct(calRow).Z_offst])];
                    cal.scale=[mean([calStruct(calRow).X_scale]),mean([calStruct(calRow).Y_scale]),mean([calStruct(calRow).Z_scale])];
                    AXES(:,2:4)=AXES(:,2:4).*cal.scale+cal.offset;
                    cal.applied="file";
                    cal.info="file";
                    fprintf('\t Calibration data for device %s applied from file.\n',deviceID);
                end
            end
        catch ME
            cal.warn="Error reading calibration file "+calFile+": "+ME.message+". Auto-calibration is used.";
        end
    end
end
if method=="auto" || (method=="file" && cal.applied=="none")
    if isWAV
        cal.info="none (WAV: assumed calibrated)";
        fprintf('\t Auto-calibration skipped: WAV files are assumed to be already calibrated.\n');
    else
        [AXES,scale,offset,st,wn,sensErr]=AutoCalibrate(AXES);
        if isempty(st)
            cal.applied="auto"; cal.info="auto"; cal.scale=scale; cal.offset=offset;
            if ~isempty(wn), fprintf('\t AutoCal: %s\n',wn); end
        else
            cal.autoErr=true; cal.autoStatus=string(st); cal.sensErr=sensErr; cal.info="auto (failed)";
        end
    end
end
end

function [dataDays,dayStartTimes,dayEndTimes]=dayIntervals(AXES)
% calendar days of the data and, per day, the processing window (the day +-3 h, within the data);
% a day with less than 30 s of data at either end of the recording is not counted (as the Actipass GUI)
startTime=AXES(1,1);
flrStartTime=floor(startTime+30/86400);
if floor(startTime) < flrStartTime
    startTime=flrStartTime;
end
endTime=AXES(end,1);
flrEndTime=floor(endTime-30/86400);
if floor(endTime)>flrEndTime
    endTime=flrEndTime+1;
end
dataDays=flrStartTime:flrEndTime;
dayStartTimes=max(dataDays-0.125,startTime);
dayEndTimes=min(dataDays+1.125,endTime);
end

function id=deviceIdString(raw)
% device ID as a string scalar, whatever type a file reader returns (as the Actipass GUI)
if isempty(raw)
    id=string(missing);
elseif isnumeric(raw)
    x=double(raw(1));
    if isnan(x)
        id=string(missing);
    elseif x==round(x)
        id=string(sprintf('%.0f',x));
    else
        id=string(x);
    end
else
    id=strtrim(string(raw));
    id=id(1);
    if ~ismissing(id) && id==""
        id=string(missing);
    end
end
end

function k=deviceKey(ids)
% key for matching device IDs with calibration rows: upper case, no leading zeros in all-digit IDs
k=upper(string(ids));
ok=~ismissing(k);
k(ok)=regexprep(k(ok),'^0+(?=\d+$)','');
end
