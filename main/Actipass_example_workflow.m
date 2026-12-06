%% Actipass example workflow: process one Axivity CWA file (thigh accelerometer)
% A basic, self-contained example of how the Actipass functions in this repository process one
% accelerometer file: loading, resampling, calibration, quality check with automatic flip/rotation
% correction and non-wear trimming, activity classification per day, steps, time-in-bed and sleep,
% and writing the per-second activity time series to a CSV file.
%
% WARNING: this is a basic example. The workflow of the Actipass apps (GUI, CLI, desktop app) is more
% robust: error handling, other file types, diaries, calibration files, visualisations, more quality
% checks and fallbacks for the reference position. Use it to understand how Actipass works or as a
% starting point for your own scripts.
%
% Required toolboxes:
% 'Signal Processing Toolbox'
% 'Statistics and Machine Learning Toolbox' (fitlm in AutoCalibrate)
%
% Required files (add the folders algorithms, library and utils with subfolders to the MATLAB path,
% e.g. addpath(genpath("<repo>/algorithms"), genpath("<repo>/library"), genpath("<repo>/utils")))
%
% "ActivityDetect.m"            algorithms
% "AktFilt.m"                   algorithms
% "calcBedLgc.m"                algorithms
% "calcBedtime.m"               algorithms
% "EstimateRefThigh1.m"         algorithms
% "lyingAlgA.m"                 algorithms
% "lyingAlgB.m"                 algorithms
% "SkottesSlp.m"                algorithms
% "AutoCalibrate.m"             library
% "ChangeAxes.m"                library
% "FindAnglesAndVM.m"           library
% "findCadenceN.m"              library
% "LoadSettings.m"              library
% "NotWorn.m"                   library
% "NotWornQC.m"                 library
% "open_diary.m"                library
% "ProcessNonWearAndBedtime.m"  library
% "QCFlipRotation.m"            library
% "resampleAcc.m"               library
% "toActipassFrame.m"           library
% "WarmNightT.m"                library
% "CWA_readFile.m"              utils/Axivity
% "parseDate.mexw64"            utils/Axivity (optional: speeds up CWA_readFile)
% "parseValueBlock.mexw64"      utils/Axivity (optional: speeds up CWA_readFile)

% Copyright (c) 2024-2026, Pasan Hettiarachchi
% SPDX-License-Identifier: BSD-3-Clause
% See LICENSES/BSD-3-Clause.txt of the Actipass repository (https://github.com/Ergo-Tools/ActiPASS).

%% Initialize
clear variables;
acc_file="C:\Users\xxxxx\Downloads\testdata.cwa"; % Axivity AX3/AX6 CWA file, worn on the front of the thigh
out_file="C:\Users\xxxxx\Downloads\Actipass_output.csv";

tic; % start a timer
fprintf('%s Initialized.\n',string(datetime,"HH:mm:ss.SSS"));

% default settings and algorithm parameters (no config files)
[Settings,ParamsAP] = LoadSettings("","");
ParamsAP.ftype=1; % file type 1: Axivity CWA (see open_accfiles.m)
devType="Axivity"; % device type, used for orientation corrections (ChangeAxes)
subjectID="S001"; % a dummy subject ID

Fs=ParamsAP.Fs; % resample frequency for the raw data (25 Hz)
Fc=ParamsAP.Fc; % cutoff frequency for angle and vector-magnitude finding (primary filter)

% thigh reference position (radians): min, max and default
VrefThighMin = (pi/180)*ParamsAP.VrefThighMin;
VrefThighMax = (pi/180)*ParamsAP.VrefThighMax;
VrefThighDef = (pi/180)*ParamsAP.VrefThighDef;

%% no diary: an empty diary structure (see open_diary.m for loading a diary file)
[d_status,diaryStrct] = open_diary("",subjectID,0);
diaryEntry=diaryStrct(1);
fprintf('%s %s\n',string(datetime,"HH:mm:ss.SSS"),d_status);

%% load the CWA file
fprintf('%s Axivity CWA file loading....\n',string(datetime,"HH:mm:ss.SSS"));
info=CWA_readFile(acc_file,'info',1,'useC',1);
data=CWA_readFile(acc_file,'packetInfo',info.packetInfo,'useC',1);
% keep only increasing timestamps (interpolation needs strictly increasing sample times)
data.AXES=data.AXES([true;diff(data.AXES(:,1))>0],:);
data.TEMP=data.TEMP([true;diff(data.TEMP(:,1))>0],:);

%% map the axes to the Actipass frame and resample at Fs
fprintf('%s Data interpolating at %d Hz....\n',string(datetime,"HH:mm:ss.SSS"),Fs);
xyz=toActipassFrame(double(data.AXES(:,2:4)),"Axivity","Front-thigh");
% evenly spaced [t x y z] at Fs, starting and ending on whole seconds (-Inf/Inf: the whole file)
dataTH.AXES=resampleAcc(double(data.AXES(:,1)),xyz,-Inf,Inf,Fs);
dataTH.TEMP=data.TEMP; % [t T]: used by the quality check to find non-wear
clear data xyz % free memory

%% auto-calibration
fprintf('%s Automatic device calibration....\n',string(datetime,"HH:mm:ss.SSS"));
[AXES,scale,offset,cal_status]=AutoCalibrate(dataTH.AXES);
if isempty(cal_status)
    dataTH.AXES=AXES;
    fprintf('\t scale=[%.3f %.3f %.3f], offset=[%.3f %.3f %.3f]\n',scale,offset);
else
    warning("Calibration problems: %s. Continuing without calibration.",cal_status);
end
clear AXES

%% quality check, auto flip/rotation correction and non-wear trimming
fprintf('%s Auto orientation correction and auto-trimming....\n',string(datetime,"HH:mm:ss.SSS"));
nwTrimMode=[true,true]; % trim non-wear at the start and at the end
[QCData,AXES,~,statusQC] = QCFlipRotation(dataTH.AXES,dataTH.TEMP,diaryEntry,devType,Settings,nwTrimMode);
if strcmpi(statusQC,"OK")
    dataTH.AXES=AXES;
    fprintf('\t Total=%.2fh, Worn=%.2fh, Trim start/end=%.2fh/%.2fh, Flip=%.2fh, Rot=%.2fh\n',...
        QCData.TotTime/3600,QCData.WornTime/3600,QCData.cropStart,QCData.cropEnd,QCData.FlipTime/3600,QCData.RotTime/3600);
else
    warning("Automatic orientation correction and auto-trimming failed: %s. Continuing with no fixes.",statusQC);
end
clear AXES

%% divide the data into calendar days (each with a +-3 h buffer) and analyse day by day
% a day with less than 30 s of data at either end of the recording is not counted
startTime=dataTH.AXES(1,1);
endTime=dataTH.AXES(end,1);
MesDays=floor(startTime+30/86400):floor(endTime-30/86400);
dayStartTimes=max(MesDays-0.125,startTime);
dayEndTimes=min(MesDays+1.125,endTime);

actFull=[]; timeFull=[]; stepsFull=[]; % per-second activity, time (datenum) and cadence
VrefThigh=VrefThighDef; % the reference position starts from the default and is carried over between days

for itrDay=1:length(MesDays)

    fprintf('%s Reference position & PA/SB classification, day %d of %d....\n',string(datetime,"HH:mm:ss.SSS"),itrDay,length(MesDays));

    % raw data indices of this day incl. the buffer: whole seconds (the activity detection expects them)
    dayStartIndx=floor(find(dataTH.AXES(:,1)>= dayStartTimes(itrDay),1,'first')/Fs)*Fs+1;
    dayEndIndx=floor(find(dataTH.AXES(:,1)<= dayEndTimes(itrDay),1,'last')/Fs)*Fs;
    dayIdx=dayStartIndx:dayEndIndx;

    % thigh inclinations, filtered acceleration and vector magnitude
    [Vthigh,AccFilt] = FindAnglesAndVM(dataTH.AXES(dayIdx,2:4),Fs,Fc);

    % thigh reference position of this day (from walking periods), else the previous one
    VrefThigh = EstimateRefThigh1(dataTH.AXES(dayIdx,:),Vthigh,VrefThigh,VrefThighDef,Fs,ParamsAP);
    if isequal(VrefThigh,VrefThighDef)
        warning('Ref.Pos: Day %d: not found. Default assumed.',itrDay);
    elseif sum((VrefThigh<=VrefThighMax) & (VrefThigh>=VrefThighMin))<2 % at least two angles within limits
        warning('Ref.Pos: Day %d: abnormal? [%s]',itrDay,sprintf('%.2f ',VrefThigh*180/pi));
    end

    % main activity detection (per second)
    [Akt,Tid,~,Std2Sec] = ActivityDetect(dataTH.AXES(dayIdx,2:4),Fs,dataTH.AXES(dayIdx,1),VrefThigh,ParamsAP);

    % lying detection (LIEALG "auto": AlgB for Axivity, AlgA for ActivPAL and ActiGraph)
    if strcmpi(Settings.LIEALG,"algA")
        Akt=lyingAlgA(AccFilt,VrefThigh,Akt,Fs);
    else
        Akt=lyingAlgB(AccFilt,max(Std2Sec,[],2),VrefThigh,Akt,Fs);
    end
    % after separating sit and lie, median filter these two activities again
    Akt = AktFilt(Akt,'sit',ParamsAP);
    Akt = AktFilt(Akt,'lie',ParamsAP);

    % non-wear and night/bed times
    Akt = ProcessNonWearAndBedtime(itrDay==1,Vthigh,dataTH.AXES(dayIdx,2:4),Fs,Tid,Akt,diaryEntry,Settings);

    % cut back to the calendar day (remove the +-3 h buffer)
    indsAktDay=find(floor(Tid)==MesDays(itrDay));
    Akt=Akt(indsAktDay);
    Tid=Tid(indsAktDay);

    % steps/cadence on the raw data of the calendar day (exactly Fs samples per second of Tid)
    dayStrtIndx00h=dayStartIndx+(indsAktDay(1)-1)*Fs;
    dayEndIndx00h=dayStrtIndx00h+Fs*length(Tid)-1;
    Fstep = findCadenceN(dataTH.AXES(dayStrtIndx00h:dayEndIndx00h,2:4),Akt,Fs);

    % slow/quiet running could be misclassified as walking
    Akt(Akt==5 & Fstep>2.5) = 6;
    Akt = AktFilt(Akt,'run',ParamsAP);
    Akt = AktFilt(Akt,'walk',ParamsAP);

    % aggregate the per-second vectors
    actFull=[actFull,Akt]; %#ok<AGROW>
    timeFull=[timeFull,Tid]; %#ok<AGROW>
    stepsFull=[stepsFull,Fstep]; %#ok<AGROW>
end

%% time in bed and sleep intervals
fprintf('%s Now calculating times-of-bed and running sleep-algorithm....\n',string(datetime,"HH:mm:ss.SSS"));
[statusBdTime,~,~,actFull]=calcBedtime(Settings,subjectID,diaryEntry,timeFull,actFull,dataTH.AXES,Fs,1280,720);
if ~strcmpi(statusBdTime,"OK")
    warning("Error calculating times-of-bed and sleep: %s",statusBdTime);
end

%% write the per-second activity time series to a CSV file
% activity codes: 0 non-wear, 1 lie, 2 sit, 3 stand, 4 move, 5 walk, 6 run, 7 stair, 8 cycle, 9 other,
% 10 sleep in bed, 11 lie still (sleep outside bed); 10 and 11 are set by calcBedtime
fprintf('%s Now exporting output to a CSV file....\n',string(datetime,"HH:mm:ss.SSS"));
Time=datetime(timeFull',"ConvertFrom","datenum","Format","yyyy-MM-dd HH:mm:ss");
writetable(table(Time,actFull',stepsFull','VariableNames',["Time","Activity","Cadence"]),out_file);
toc; % elapsed time
