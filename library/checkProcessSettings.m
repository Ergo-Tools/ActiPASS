function [Settings, msgs] = checkProcessSettings(Settings, ctx)
%CHECKPROCESSSETTINGS Make the processing settings consistent with each other (the guard for processing)
%
% Changes settings that do not work together, with one message per change. Called by LoadSettings,
% actipass_UI_Process (before a batch), the options GUI, the desktop engine (settings.set) and the CLI.
% ctx gives what the settings alone do not tell (which sensors are processed). The statistics settings
% are not checked here.
%
% Lying, time-in-bed, sleep and non-wear correction:
% After ActivityDetect, "Sit" holds both sitting and lying; only a lying algorithm tells them apart.
% Time-in-bed, sleep and the lying non-wear correction build on that, so some combinations do not work.
% The rules are applied in this order (each one can change a setting a later rule looks at):
%   1. LIEALG trunk needs a trunk accelerometer                        -> else auto
%   2. LIEALG diary: the diary bed periods are lying, so they are also
%      the time-in-bed: BEDTIME must be diary                          -> diary
%   3. BEDTIME auto1/auto2 filter lying: need a lying algorithm
%      (auto, algA, algB, trunk); with LIEALG off only diary or off    -> off
%   4. SLEEPALG diary needs BEDTIME diary                              -> In-Bed (off without time-in-bed)
%   5. SLEEPALG InOut-Bed needs a lying algorithm and a time-in-bed    -> In-Bed (off without time-in-bed)
%   6. SLEEPALG In-Bed needs a time-in-bed (BEDTIME not off)           -> off
%   7. NWCORRECTION lying filters the thigh lying found before the
%      non-wear step: needs LIEALG auto, algA or algB                  -> fixed
%
% Input:
%   Settings [struct]: settings with fields LIEALG, BEDTIME, SLEEPALG, NWCORRECTION (and TRUNKPOS)
%   ctx [struct, optional] with optional fields:
%       hasTrunk [logical]: trunk data are processed; default: TRUNKPOS is not "off" (the CLI: false)
% Output:
%   Settings [struct]: the settings with the changes applied
%   msgs [string array]: one message for each change (empty when nothing changed)

% Copyright (c) 2026, Pasan Hettiarachchi .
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

if nargin<2 || isempty(ctx), ctx = struct(); end
if isfield(ctx,'hasTrunk')
    hasTrunk = logical(ctx.hasTrunk);
else
    hasTrunk = isfield(Settings,'TRUNKPOS') && ~strcmpi(Settings.TRUNKPOS,"off");
end
msgs = strings(0,1);

% 1. trunk lying only with a trunk accelerometer
if strcmpi(Settings.LIEALG,"trunk") && ~hasTrunk
    msgs(end+1) = setTo("LIEALG","Lying algorithm","auto","'trunk' needs a trunk accelerometer");
end

lieAlgo = matches(Settings.LIEALG,["auto","algA","algB","trunk"],"IgnoreCase",true); % lying from the data
lieDiary = strcmpi(Settings.LIEALG,"diary");

% 2. diary lying: the diary bed periods are also the time-in-bed
if lieDiary && ~strcmpi(Settings.BEDTIME,"diary")
    msgs(end+1) = setTo("BEDTIME","Time-in-bed algorithm","diary","diary lying uses the diary bed periods");
end

% 3. automatic time-in-bed needs lying
if ~lieAlgo && matches(Settings.BEDTIME,["auto1","auto2"],"IgnoreCase",true)
    msgs(end+1) = setTo("BEDTIME","Time-in-bed algorithm","off","'"+Settings.BEDTIME+"' needs a lying algorithm");
end

bedOn = ~strcmpi(Settings.BEDTIME,"off");
if bedOn, sleepFallback = "In-Bed"; else, sleepFallback = "off"; end

% 4. diary sleep only with diary time-in-bed
if strcmpi(Settings.SLEEPALG,"diary") && ~strcmpi(Settings.BEDTIME,"diary")
    msgs(end+1) = setTo("SLEEPALG","Sleep algorithm",sleepFallback,"'diary' needs the diary time-in-bed");
end

% 5. sleep outside bed: only lying from the data (diary lying is all in bed), and only with a time-in-bed
if strcmpi(Settings.SLEEPALG,"InOut-Bed") && (~lieAlgo || ~bedOn)
    if ~lieAlgo
        why = "'InOut-Bed' needs a lying algorithm";
    else
        why = "'InOut-Bed' needs a time-in-bed algorithm";
    end
    msgs(end+1) = setTo("SLEEPALG","Sleep algorithm",sleepFallback,why);
end

% 6. sleep in bed needs a time-in-bed
if strcmpi(Settings.SLEEPALG,"In-Bed") && ~bedOn
    msgs(end+1) = setTo("SLEEPALG","Sleep algorithm","off","'In-Bed' needs a time-in-bed algorithm");
end

% 7. lying non-wear correction uses the thigh lying found before the non-wear step (not trunk or diary lying)
if isfield(Settings,'NWCORRECTION') && strcmpi(Settings.NWCORRECTION,"lying") && ...
        ~matches(Settings.LIEALG,["auto","algA","algB"],"IgnoreCase",true)
    msgs(end+1) = setTo("NWCORRECTION","Non-wear correction","fixed","'lying' needs lying algorithm auto, algA or algB");
end

    function msg = setTo(field, label, newVal, why)
        % change one setting and return the message
        msg = label+" changed from '"+string(Settings.(field))+"' to '"+newVal+"': "+why+".";
        Settings.(field) = newVal;
    end
end
