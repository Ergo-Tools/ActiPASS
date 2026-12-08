function out = statsTablesInfo(action, statStruct, written)
%STATSTABLESINFO Remember the settings that made the master stats tables, and compare with a new run
%
% The master stats tables of a project grow over stats runs: rows of the IDs of a run replace their old
% rows. When the columns of a run differ from those of the existing table, genStats backs the old table up
% and the new table holds only the IDs of this run. Which columns a table has depends on a few settings,
% so these are saved in <project>/ProjectSettings/Actipass_StatsTables.json after each run, and compared
% before the next one (checkStatsRun). Tables without saved settings (made before 2026.12.5) are not compared.
% Before 2026.12.8 the file was in the project folder itself: it is read from there and moved on the next write.
%
% out = statsTablesInfo("compare", statStruct): warnings (string array) for the existing master tables of
%       this table format whose saved settings differ from statStruct
% statsTablesInfo("write", statStruct, written): save the settings of statStruct for the table files in
%       written (string array of file names, e.g. "ProPASS_WideFormat_MasterFile.csv")
%
% Settings compared: table format, number of days, stat domains, bout generation and bout variables,
% trunk variables (trunk on and "save trunk data"), calf accelerometer.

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

infoF = fullfile(string(statStruct.projectDir), "ProjectSettings", "Actipass_StatsTables.json");
oldF = fullfile(string(statStruct.projectDir), "Actipass_StatsTables.json"); % before 2026.12.8: project root
readF = infoF;
if ~isfile(infoF) && isfile(oldF), readF = oldF; end
sig = signature(statStruct);
info = struct();
if isfile(readF)
    try
        info = jsondecode(fileread(readF));
    catch
        info = struct(); % unreadable: start again
    end
end

switch action
    case "compare"
        out = strings(0,1);
        for f = tableFiles(statStruct)
            fld = matlab.lang.makeValidName(f);
            if ~isfile(fullfile(string(statStruct.projectDir), f)) || ~isfield(info, fld) || ~isfield(info.(fld),'settings')
                continue;
            end
            old = info.(fld).settings;
            diffs = strings(0,1);
            for k = string(fieldnames(sig))'
                if ~isfield(old,k) || ~isequal(string(old.(k)), string(sig.(k)))
                    oldV = "(not saved)";
                    if isfield(old,k), oldV = join(string(old.(k)),","); end
                    diffs(end+1,1) = k+": "+oldV+" -> "+join(string(sig.(k)),","); %#ok<AGROW>
                end
            end
            if ~isempty(diffs)
                out(end+1,1) = """"+f+""" was made with other settings ("+join(diffs,"; ")+"). If its columns "+...
                    "differ, it is backed up (Backups folder) and replaced: it then holds only the IDs of this run."; %#ok<AGROW>
            end
        end
    case "write"
        for f = string(written(:))'
            info.(matlab.lang.makeValidName(f)) = struct('file', f, 'settings', sig, ...
                'written', string(datetime('now'),"yyyy-MM-dd HH:mm:ss"));
        end
        if ~isfolder(fileparts(infoF)), mkdir(fileparts(infoF)); end
        writelines(string(jsonencode(info, PrettyPrint=true)), infoF);
        if isfile(oldF), delete(oldF); end % moved to ProjectSettings
        out = [];
    otherwise
        error('ActiPASS:statsTablesInfo', 'Unknown action %s', action);
end
end


function sig = signature(S)
% the settings that change the columns of the master stats tables
sig = struct();
sig.TblFormat = string(S.TblFormat);
sig.statNumDays = double(S.statNumDays);
dom = "";
if ~ismissing(S.StatDomains), dom = strtrim(string(S.StatDomains)); end
sig.StatDomains = dom;
sig.genBouts = string(S.genBouts);
vb = "";
if strcmpi(S.genBouts,"on"), vb = join(sort(string(S.varsBout(:)')),","); end
sig.varsBout = vb;
sig.trunkVariables = ~strcmpi(S.TRUNKPOS,"off") && logical(S.SAVETRNKD);
sig.calf = strcmpi(S.CALFPOS,"on");
end


function files = tableFiles(S)
% the master stats tables written for the table format
files = strings(1,0);
if matches(S.TblFormat,["Daily","Daily+Events"],'IgnoreCase',true)
    files = [files, string(S.PrPASS_MFile_Wide), string(S.ActiPASS_MFile_Long)];
end
if matches(S.TblFormat,["Events","EventsNoBreak","Daily+Events","Hourly"],'IgnoreCase',true)
    files = [files, string(S.evntMasterFile)];
end
end
