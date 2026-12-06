function [VrefThigh, refStr, VrefDTH, refErr, refWarn, msgs] = thighRefPosition(AXESday, Vthigh, VrefThigh, itrDay, dayStartIndx, dayEndIndx, opts)
% thighRefPosition  Thigh reference position of one day, with the method in
% Settings.REFPOSTHIGH (auto1, auto2, diary or default) and the fallbacks between them.
%
%   [VrefThigh, refStr, VrefDTH, refErr, refWarn, msgs] = thighRefPosition(AXESday, Vthigh, ...
%       VrefThigh, itrDay, dayStartIndx, dayEndIndx, opts)
%
%   AXESday   : [t x y z] of this day (incl. buffer); dayStartIndx/dayEndIndx are its
%               indices in the full data (for the walking markers of QCFlipRotation)
%   Vthigh    : thigh inclinations of this day (FindAnglesAndVM)
%   VrefThigh : in: the previous day's value (radians); out: this day's value
%   itrDay    : day number (1 = first day)
%   opts      : struct with
%       Settings, ParamsAP, Fs
%       QCData, statusQC : outputs of QCFlipRotation (auto2 uses QCData.WalkMarker)
%       RefTs            : diary reference times (REFPOSTHIGH "diary"), else []
%       diaryRefFile     : file name (without extension) of the diary ref. position
%                          figure (REFPOSTHIGH "diary"), saved as PNG
%
%   refStr    : method and angles as text (e.g. 'a1:[12.30, 4.50]')
%   VrefDTH   : the diary ref. positions found (REFPOSTHIGH "diary"), else []
%   refErr    : true if not found and the defaults were assumed
%   refWarn   : true if outside the expected limits (ParamsAP.VrefThighMin/Max)
%   msgs      : struct array of messages for the caller to show/log, fields
%               warn (console warning text), id (warning identifier or ""),
%               file (line for a warnings file) and log (line for a log file);
%               an empty field means "not for this output"
%
% This function does no logging and shows nothing itself, so it is shared by the
% Actipass GUI/desktop engine (actipass_UI_Process) and the Actipass CLI.

% Copyright (c) 2021-2026, Pasan Hettiarachchi and Peter Johansson
% SPDX-License-Identifier: BSD-3-Clause
% See LICENSES/BSD-3-Clause.txt of the Actipass repository (https://github.com/Ergo-Tools/ActiPASS).

Settings = opts.Settings; ParamsAP = opts.ParamsAP; Fs = opts.Fs; QCData = opts.QCData;
qcOK = strcmpi(opts.statusQC,'OK');
VrefThighMin = (pi/180)*ParamsAP.VrefThighMin;
VrefThighMax = (pi/180)*ParamsAP.VrefThighMax;
VrefThighDef = (pi/180)*ParamsAP.VrefThighDef;
refStr = "";
VrefDTH = [];
refErr = false;
refWarn = false;
msgs = struct('warn',{},'id',{},'file',{},'log',{});

if strcmpi(Settings.REFPOSTHIGH,'auto1')
    % auto1: ActivityDetect with the default/previous ref. position finds walking,
    % the ref. position is taken from walking (fallback: auto2)
    VrefThighA1 = EstimateRefThigh1(AXESday,Vthigh,VrefThigh,VrefThighDef,Fs,ParamsAP);
    if isequal(VrefThighA1,VrefThighDef) && qcOK
        addMsg('Ref.Pos: Not found. Falling back to Auto2 method.', "", ...
            sprintf('Ref.Pos: Day %d. Falling back to Auto2.',itrDay), "");
        VrefThighA2 = EstimateRefThigh2(walkLogical(),Vthigh,VrefThighDef,Fs);
        if ~isequal(VrefThighA2,VrefThighDef)
            VrefThigh=VrefThighA2; % accept auto2 result as ref. position
            refStr=string(sprintf('a2:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
        else
            if itrDay==1, refMode='a1d'; else, refMode='a1p'; end
            refStr=string(sprintf('%s:[%.2f, %.2f]',refMode,VrefThigh(2:3)*180/pi));
        end
    else
        VrefThigh=VrefThighA1; % accept auto1 result as ref. position
        refStr=string(sprintf('a1:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    end

elseif strcmpi(Settings.REFPOSTHIGH,'auto2')
    % auto2: walking found by frequency analysis in QCFlipRotation (fallback: auto1)
    if qcOK
        VrefThighA2 = EstimateRefThigh2(walkLogical(),Vthigh,VrefThigh,Fs);
        if isequal(VrefThighA2,VrefThighDef)
            addMsg('Ref.Pos: Not found. Falling back to Auto1 method.', "", ...
                sprintf('Ref.Pos: Day %d. Falling back to Auto1.',itrDay), "");
            VrefThighA1 = EstimateRefThigh1(AXESday,Vthigh,VrefThigh,VrefThighDef,Fs,ParamsAP);
            if ~isequal(VrefThighA1,VrefThighDef)
                VrefThigh=VrefThighA1; % accept auto1 result as ref. position
                refStr=string(sprintf('a1:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
            else
                if itrDay==1, refMode='a2d'; else, refMode='a2p'; end
                refStr=string(sprintf('%s:[%.2f, %.2f]',refMode,VrefThigh(2:3)*180/pi));
            end
        else
            VrefThigh=VrefThighA2; % accept auto2 result as ref. position
            refStr=string(sprintf('a2:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
        end
    else
        % QCFlipRotation failed: fall back to auto1
        if itrDay==1
            addMsg('Ref.Pos: QCModule failed. Falling back to Auto1 method.', "", ...
                'Ref.Pos: QCModule failed. Falling back to Auto1.', "");
        end
        VrefThigh = EstimateRefThigh1(AXESday,Vthigh,VrefThigh,VrefThighDef,Fs,ParamsAP);
        refStr=string(sprintf('a1:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    end

elseif strcmpi(Settings.REFPOSTHIGH,'diary')
    % diary: a standing period close to the reference time(s) given in the diary
    VrefDTH = EstimateRefThighD(AXESday,Vthigh,VrefThighDef,VrefThigh,opts.RefTs,Fs,ParamsAP,opts.diaryRefFile);
    if length(VrefDTH)>1
        VrefThigh=mean(vertcat(VrefDTH.Vref));
        addMsg(sprintf('Ref.Pos: Day: %d: More than one diary ref. position given. Mean is taken.',itrDay), "", ...
            sprintf('Ref.Pos: Day: %d: More than one diary Ref.Pos.. Mean is taken.',itrDay), ...
            sprintf('Ref.Pos: Day: %d: More than one diary ref. pos. given. Mean is taken.',itrDay));
    else
        VrefThigh=VrefDTH.Vref;
    end
    if strcmpi(VrefDTH(1).Method,"ND-auto1")
        addMsg(sprintf('Ref.Pos: Day: %d: Diary ref.pos. not found. Fallback to auto1.',itrDay), "", ...
            sprintf('Ref.Pos: Day: %d: DRef not found. Fallback to auto1.',itrDay), ...
            sprintf('Ref.Pos: Day: %d: Diary ref.pos. not found. Fallback to auto1.',itrDay));
        refStr=string(sprintf('nda1:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    elseif strcmpi(VrefDTH(1).Method,"D-auto1")
        addMsg(sprintf('Ref.Pos: Day: %d: DRef. found, but no standing segment. Fallback to auto1.',itrDay), "", ...
            sprintf('Ref.Pos: Day: %d: DRef. found, no-standing-segment. Fallback to auto1.',itrDay), ...
            sprintf('Ref.Pos: Day: %d: Diary Ref. found, but no standing segment. Fallback to auto1.',itrDay));
        refStr=string(sprintf('da1:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    elseif strcmpi(VrefDTH(1).Method,"standing")
        refStr=string(sprintf('d:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    elseif strcmpi(VrefDTH(1).Method,"ND-previous")
        refStr=string(sprintf('ndp:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    elseif strcmpi(VrefDTH(1).Method,"D-previous")
        refStr=string(sprintf('dp:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
    end

else
    % default reference position
    VrefThigh=VrefThighDef;
    refStr=string(sprintf('def:[%.2f, %.2f]',VrefThigh(2:3)*180/pi));
end

if ~strcmpi(Settings.REFPOSTHIGH,'default') && isequal(VrefThigh,VrefThighDef)
    m = sprintf('Ref.Pos: Day: %d: Not found. Default assumed.',itrDay);
    addMsg(m, "ActiPASS:proc", m, m);
    refErr = true;
end

% check VrefThigh against the expected limits (at least two angles must be within them)
if sum((VrefThigh<=VrefThighMax) & (VrefThigh>= VrefThighMin))<2
    addMsg(sprintf('Ref.Pos: abnormal? %s on Day: %d',refStr,itrDay), "", ...
        sprintf('Ref.Pos: Day: %d abnormal %s',itrDay,refStr), ...
        sprintf('Ref.Pos: abnormal? %s on Day: %d',refStr,itrDay));
    refWarn = true;
end

    function WlkLgc = walkLogical()
        % walking seconds of this day from the QCFlipRotation walking markers
        dayStartSec=find(QCData.smpls1S>=dayStartIndx,1,'first');
        dayNumSec=(dayEndIndx-dayStartIndx+1)/Fs; % the number of full seconds in the current day
        daySecIndics= dayStartSec:dayStartSec+dayNumSec-1; % the corresponding indices in WalkMarker
        WlkLgc=abs(QCData.WalkMarker(daySecIndics))>0.8;
    end

    function addMsg(warnTxt, id, fileTxt, logTxt)
        msgs(end+1) = struct('warn',string(warnTxt), 'id',string(id), ...
            'file',string(fileTxt), 'log',string(logTxt));
    end
end
