function [Settings, msgs] = checkStatsSettings(Settings)
%CHECKSTATSSETTINGS Make the statistics settings consistent with each other (the guard for statistics settings)
%
% Changes statistics settings that do not work together, with one message per change. Called by
% genStats and the desktop engine (settings.set); not by LoadSettings, which the CLI (no statistics)
% shares. The checks against the processed batches and the project files are done by checkStatsRun
% before each statistics run.
%   1. PERSRMR (individual RMR) needs PERSDATA (personal data)               -> PERSRMR off
%   2. PERSRMR is used only by the raw+posture intensity algorithm           -> PERSRMR off
%   3. genBouts on needs at least one bout variable (varsBout)               -> genBouts off
%
% Input:
%   Settings [struct]: settings with (some of) the fields PERSDATA, PERSRMR, INT_ALG, genBouts, varsBout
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

msgs = strings(0,1);
has = @(f) isfield(Settings,f);

% 1. individual RMR needs the personal data
if has('PERSRMR') && logical(Settings.PERSRMR) && has('PERSDATA') && ~logical(Settings.PERSDATA)
    Settings.PERSRMR = false;
    msgs(end+1,1) = "Individual RMR turned off: it needs ""Use personal data"".";
end

% 2. individual RMR scales the PAEE cut-offs of the raw+posture intensity algorithm only
if has('PERSRMR') && logical(Settings.PERSRMR) && has('INT_ALG') && intensityAlg(Settings.INT_ALG)=="posture"
    Settings.PERSRMR = false;
    msgs(end+1,1) = "Individual RMR turned off: it is used only with the raw+posture intensity algorithm.";
end

% 3. bouts need at least one variable
if has('genBouts') && strcmpi(Settings.genBouts,"on") && has('varsBout') && ...
        (isempty(Settings.varsBout) || all(ismissing(Settings.varsBout)) || all(string(Settings.varsBout)==""))
    Settings.genBouts = "off";
    msgs(end+1,1) = "Bout generation turned off: no bout variables are selected.";
end
end
