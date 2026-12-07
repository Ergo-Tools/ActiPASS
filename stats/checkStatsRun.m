function res = checkStatsRun(statStruct, opts)
%CHECKSTATSRUN Check whether a statistics run can run, and what to warn about
%
% Reads the project's master QC table, selects the IDs of this run (selected batch, QC status filter),
% and checks them against the stats settings, the processing settings of their batches and the files
% in the project. Nothing is changed.
%
% Two parts. The project checks are fast (the master QC table, one settings file per batch, the master
% stats tables): the GUI and the desktop app (stats.check) run them before starting, to show errors and
% warnings and ask whether to continue. The per-ID checks look at the files of every ID (two or three
% per ID; on a network drive about 15 s for 4500 IDs) and load the metadata of every ID when Lie/Sit bout
% variables or stat domains are chosen: only genStats runs them (opts.checkFiles), once, at the start of
% the run, with progress messages.
%
% Errors (the run cannot continue):
%   - no master QC table; the selected batch has no IDs in it; no IDs left after the QC status filter
%   - calf or trunk on in the stats, but the master QC table has no calf or trunk files
%   - trunk event variables of a batch do not match the stats table format (EventsNoBreak)
%   - a master stats table that will be written is open in another program (e.g. Excel)
%   - per-ID checks: no ID left after leaving out those with missing files
% Warnings (the run continues):
%   - batches processed with the trunk or calf accelerometer while it is off in these stats
%   - batches without a settings file (cannot be checked)
%   - batches processed with different settings (version, lying, time-in-bed, sleep, non-wear
%     correction, intensity, cadence algorithm)
%   - an existing master stats table made with other column-changing settings: it is backed up and
%     replaced if its columns differ, and then holds only the IDs of this run
%   - per-ID checks (idWarnings): IDs left out (per-second data or metadata missing, or raw+posture
%     output missing); Lie/Sit bout variables, but some IDs were processed without lying detection;
%     stat domains without matching diary events for some IDs
%
% Input:
%   statStruct [struct]: the stats settings and project paths, as passed to genStats
%   opts [struct, optional]: checkFiles (default false): also run the per-ID checks; progress: an object
%        with Message, Value and CancelRequested (uiprogressdlg, IpcProgress) for the per-ID checks
% Output:
%   res [struct]: errors, warnings, idWarnings (string column vectors), skipIDs (IDs left out),
%                 masterQCTbl (the rows of the IDs to process), numIDs, filesChecked, canceled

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

if nargin<2 || isempty(opts), opts = struct(); end
checkFiles = isfield(opts,'checkFiles') && opts.checkFiles;
pg = [];
if isfield(opts,'progress'), pg = opts.progress; end
res = struct('errors',strings(0,1),'warnings',strings(0,1),'idWarnings',strings(0,1),'skipIDs',strings(0,1),...
    'masterQCTbl',table(),'numIDs',0,'filesChecked',checkFiles,'canceled',false);
S = statStruct;
projectDir = string(S.projectDir);

%% master QC table and the IDs of this run
masterQCTblF = fullfile(projectDir, S.filQCMOut);
if ~isfile(masterQCTblF)
    res.errors(end+1,1) = "Master QC table not found";
    return;
end
opt = detectImportOptions(masterQCTblF,'VariableNamingRule','preserve');
opt.VariableTypes = repmat("string",[1,length(opt.VariableTypes)]);
masterQCTbl = readtable(masterQCTblF,opt);

if ~isempty(S.Batch) && string(S.Batch)~=""
    masterQCTbl = masterQCTbl(strcmpi(masterQCTbl.Batch,S.Batch),:);
    if height(masterQCTbl)==0
        res.errors(end+1,1) = "Batch """+S.Batch+""" has no IDs in the master QC table: its IDs were processed "+...
            "again in a later batch, or the batch did not finish.";
        return;
    end
end

% QC status filter (statsIgnoreQC: which QC status is left out)
if S.statsIgnoreQC=="NotOK"
    masterQCTbl = masterQCTbl(masterQCTbl.QC_Status=="OK" | masterQCTbl.QC_Status=="Check",:);
elseif S.statsIgnoreQC=="NotOK+Check"
    masterQCTbl = masterQCTbl(masterQCTbl.QC_Status=="OK",:);
else
    masterQCTbl = masterQCTbl(~ismissing(masterQCTbl.QC_Status),:);
end
if height(masterQCTbl)==0
    res.errors(end+1,1) = "No valid data found for stats generation";
    return;
end

if strcmpi(S.CALFPOS,"on") && ~ismember("Calf_File",masterQCTbl.Properties.VariableNames)
    res.errors(end+1,1) = "No valid data for calf accelerometer found. Disable Calf accelerometer under Kneeling Detection";
end
if ~strcmpi(S.TRUNKPOS,"off") && ~ismember("Trunk_File",masterQCTbl.Properties.VariableNames)
    res.errors(end+1,1) = "No valid data for trunk accelerometer found. Set ""Trunk Acc"" to off under Trunk Acc. Options";
end

%% processing settings of the batches
batches = unique(masterQCTbl.Batch(~ismissing(masterQCTbl.Batch) & masterQCTbl.Batch~=""));
btchSett = cell(size(batches));
noSett = false(size(batches));
for itrB=1:numel(batches)
    settF = fullfile(projectDir,"BatchOut",batches(itrB),"Actipass_BatchSettings.txt");
    if isfile(settF)
        btchSett{itrB} = readBatchSettings(settF);
    else
        noSett(itrB) = true;
    end
end
if any(noSett)
    res.warnings(end+1,1) = "No settings file (BatchOut/<batch>/Actipass_BatchSettings.txt) for batch(es) "+...
        quoteList(batches(noSett))+": their processing settings cannot be checked.";
end
withSett = find(~noSett);

confMsg = trunkEventConflicts(masterQCTbl, S, batches(withSett), btchSett(withSett));
if confMsg~=""
    res.errors(end+1,1) = confMsg;
end
% raw+posture intensity in the stats: batches processed with "posture" have no raw+posture output
if intensityAlg(S.INT_ALG)~="posture"
    postureB = false(size(batches));
    for itrB = withSett(:)'
        postureB(itrB) = isKey(btchSett{itrB},"INT_ALG") && intensityAlg(btchSett{itrB}("INT_ALG"))=="posture";
    end
    if any(postureB)
        numPost = sum(ismember(masterQCTbl.Batch, batches(postureB)));
        if numPost==height(masterQCTbl)
            res.errors(end+1,1) = sprintf(['None of the %d selected ID(s) has output of the intensity algorithm "%s": ' ...
                'their batches were processed with the "posture" intensity algorithm. Set the intensity algorithm ' ...
                '(Settings) back to "posture" for these statistics, or process the batches again with "%s".'], ...
                numPost, S.INT_ALG, S.INT_ALG);
        else
            res.warnings(end+1,1) = sprintf(['Batch(es) %s were processed with the "posture" intensity algorithm: ' ...
                'their %d ID(s) have no output of "%s" and are left out (process them again with "%s" to include them).'], ...
                quoteList(batches(postureB)), numPost, S.INT_ALG, S.INT_ALG);
        end
    end
end
res.warnings = [res.warnings; sensorWarnings(S, batches(withSett), btchSett(withSett))];
res.warnings = [res.warnings; mixedSettings(batches(withSett), btchSett(withSett))];

%% the master stats tables that will be written
for f = masterTableFiles(S)
    fp = fullfile(projectDir,f);
    if isfile(fp)
        [fid,~] = fopen(fp,'a');
        if fid<0
            res.errors(end+1,1) = """"+f+""" cannot be written: close it in other programs (e.g. Excel) and try again.";
        else
            fclose(fid);
        end
    end
end
res.warnings = [res.warnings; statsTablesInfo("compare", statStruct)];

res.masterQCTbl = masterQCTbl;
res.numIDs = height(masterQCTbl);
if ~checkFiles || ~isempty(res.errors)
    return;
end

%% per-ID checks (genStats only): the files of each ID, and its metadata when needed
numIDs = height(masterQCTbl);
ids = masterQCTbl.SubjectID;
indvDir = fullfile(projectDir, S.indvDirOut, ids, ids);
usePAEE = intensityAlg(S.INT_ALG)~="posture";
boutLieSit = strcmpi(S.genBouts,"on") && any(matches(string(S.varsBout),["Lie","Sit"]));
domains = strings(0,1);
if ~ismissing(S.StatDomains) && strtrim(string(S.StatDomains))~=""
    domains = split(strtrim(string(S.StatDomains)));
end
loadMeta = boutLieSit || ~isempty(domains);
if loadMeta
    what = 'Checking the files and metadata of the %d IDs: %d of %d..';
else
    what = 'Checking the files of the %d IDs: %d of %d..';
end
noData = false(numIDs,1);
noPAEE = false(numIDs,1);
noLying = false(numIDs,1);
noDomain = false(numIDs,numel(domains));
warnState = warning('off','MATLAB:load:variableNotFound');
restoreWarn = onCleanup(@() warning(warnState));
for itrF=1:numIDs
    if ~isempty(pg) && (itrF==1 || mod(itrF,100)==0)
        if pg.CancelRequested
            res.canceled = true;
            return;
        end
        pg.Message = sprintf(what, numIDs, itrF, numIDs);
        pg.Value = itrF/numIDs; % the whole progress bar (the run starts again from 0)
    end
    noData(itrF) = ~isfile(indvDir(itrF)+" - Activity_per_s.mat") || ~isfile(indvDir(itrF)+" - Metadata.mat");
    if noData(itrF)
        continue;
    end
    if usePAEE
        noPAEE(itrF) = ~(isfile(indvDir(itrF)+" - PAEE.bin") || isfile(indvDir(itrF)+" - PAEE.csv"));
    end
    if loadMeta && ~noPAEE(itrF)
        m = load(indvDir(itrF)+" - Metadata.mat",'evntMeta','detected');
        noLying(itrF) = boutLieSit && isfield(m,'detected') && isfield(m.detected,'Lying') && ~m.detected.Lying;
        evNames = strings(0,1);
        if isfield(m,'evntMeta') && isfield(m.evntMeta,'Names')
            evNames = string(m.evntMeta.Names);
        end
        for itrD=1:numel(domains)
            if strcmpi(S.StatMtchMode,"Strict")
                noDomain(itrF,itrD) = ~any(strcmpi(evNames,domains(itrD)));
            else
                noDomain(itrF,itrD) = ~any(contains(evNames,domains(itrD),'IgnoreCase',true));
            end
        end
    end
end
skip = noData | noPAEE;
if all(skip)
    % every ID is left out: say why, and what to do (the warnings are not shown with an error)
    if ~any(noData)
        res.errors(end+1,1) = sprintf(['None of the %d selected ID(s) has output of the intensity algorithm "%s": ' ...
            'their batches were processed with the "posture" intensity algorithm. Set the intensity algorithm ' ...
            '(Settings) back to "posture" for these statistics, or process the batches again with "%s".'], ...
            numIDs, S.INT_ALG, S.INT_ALG);
    elseif ~any(noPAEE)
        res.errors(end+1,1) = sprintf(['The processed files of all %d selected ID(s) are missing (per-second ' ...
            'data or metadata in the folder %s): the output was deleted or moved. Process the batches again, ' ...
            'or open the project folder that holds this output.'], numIDs, S.indvDirOut);
    else
        res.errors(end+1,1) = sprintf(['No ID can be used for these statistics: %d ID(s) have no output of the ' ...
            'intensity algorithm "%s" (processed with "posture"; set the intensity algorithm back to "posture" or ' ...
            'process them again), and the processed files of %d ID(s) are missing (deleted or moved).'], ...
            sum(noPAEE), S.INT_ALG, sum(noData));
    end
    return;
end
if any(noData)
    res.idWarnings(end+1,1) = sprintf(['%d ID(s) left out: per-second data or metadata not found in %s ' ...
        '(output deleted or moved?): %s'], sum(noData), S.indvDirOut, idList(ids(noData)));
end
if any(noPAEE)
    res.idWarnings(end+1,1) = sprintf(['%d ID(s) left out: no output of the intensity algorithm "%s" (their ' ...
        'batches were processed with "posture"; process them again with "%s" to include them): %s'], ...
        sum(noPAEE), S.INT_ALG, S.INT_ALG, idList(ids(noPAEE)));
end
if any(noLying)
    res.idWarnings(end+1,1) = sprintf(['Bout variables of Lie/Sit are selected, but %d ID(s) were processed without ' ...
        'lying detection: their Lie and Sit variables are empty: %s'], sum(noLying), idList(ids(noLying)));
end
for itrD=1:numel(domains)
    if any(noDomain(:,itrD))
        res.idWarnings(end+1,1) = sprintf(['Stat domain "%s": no matching diary events for %d of %d ID(s) (no diary ' ...
            'or no such events): their domain variables are empty: %s'], domains(itrD), sum(noDomain(:,itrD)), ...
            sum(~skip), idList(ids(noDomain(:,itrD))));
    end
end
res.skipIDs = ids(skip);
res.masterQCTbl = masterQCTbl(~skip,:);
res.numIDs = height(res.masterQCTbl);
end


function files = masterTableFiles(S)
% the master stats tables written for the table format
files = strings(1,0);
if matches(S.TblFormat,["Daily","Daily+Events"],'IgnoreCase',true)
    files = [files, string(S.PrPASS_MFile_Wide), string(S.ActiPASS_MFile_Long)];
end
if matches(S.TblFormat,["Events","EventsNoBreak","Daily+Events","Hourly"],'IgnoreCase',true)
    files = [files, string(S.evntMasterFile)];
end
end


function msg = trunkEventConflicts(masterQCTbl,S,batches,btchSett)
% Trunk event variables (Event_TrunkData.csv) are generated during processing, and their events are merged across
% midnight only when the batch is processed with table format "EventsNoBreak". When the stats merge trunk event
% variables (trunk on, SAVETRNKD, an events table format other than "Hourly"), every batch processed with trunk
% variables must use "EventsNoBreak" exactly when the stats do; otherwise thigh and trunk event rows do not match.
msg = "";
useTrnkEvnts = ~strcmpi(S.TRUNKPOS,'off') && logical(S.SAVETRNKD) && ...
    matches(S.TblFormat,["Events","EventsNoBreak","Daily+Events"],'IgnoreCase',true);
if ~useTrnkEvnts || isempty(batches)
    return;
end
statsNoBreak = strcmpi(S.TblFormat,"EventsNoBreak");
conflicts = strings(0,1);
for itrB=1:numel(batches)
    bs = btchSett{itrB};
    if ~all(isKey(bs,["TRUNKPOS","SAVETRNKD"]))
        continue;
    end
    % only batches processed with trunk data and saved trunk variables have trunk event tables
    btchTrnkEvnts = ~strcmpi(bs("TRUNKPOS"),"off") && matches(bs("SAVETRNKD"),["1","true"],'IgnoreCase',true);
    btchFormat = "";
    if isKey(bs,"TblFormat"), btchFormat = bs("TblFormat"); end
    if btchTrnkEvnts && strcmpi(btchFormat,"EventsNoBreak")~=statsNoBreak
        numIDs = sum(masterQCTbl.Batch==batches(itrB));
        conflicts(end+1,1) = """"+batches(itrB)+""" ("+numIDs+" IDs, table format """+btchFormat+""")"; %#ok<AGROW>
    end
end
if ~isempty(conflicts)
    msg = "Stats aborted: trunk event variables of batch(es) "+join(conflicts,", ")+" do not match the stats "+...
        "table format """+S.TblFormat+""". Trunk events are merged across midnight only when a batch "+...
        "is processed with ""EventsNoBreak"". Reprocess these batches with a matching table format, choose "+...
        "another stats table format, or disable trunk variables (SAVETRNKD).";
end
end


function msgs = sensorWarnings(S,batches,btchSett)
% batches processed with the trunk or calf accelerometer while it is off in these stats: their trunk variables
% or kneeling time are then not reported. (The other direction is reported per ID by genStats.)
msgs = strings(0,1);
trnkOn = strings(0,1);
calfOn = strings(0,1);
for itrB=1:numel(batches)
    bs = btchSett{itrB};
    if isKey(bs,"TRUNKPOS") && ~strcmpi(bs("TRUNKPOS"),"off") && strcmpi(S.TRUNKPOS,"off")
        trnkOn(end+1,1) = batches(itrB); %#ok<AGROW>
    end
    if isKey(bs,"CALFPOS") && strcmpi(bs("CALFPOS"),"on") && ~strcmpi(S.CALFPOS,"on")
        calfOn(end+1,1) = batches(itrB); %#ok<AGROW>
    end
end
if ~isempty(trnkOn)
    msgs(end+1,1) = "Batch(es) "+quoteList(trnkOn)+" were processed with the trunk accelerometer, but it is off in "+...
        "these stats: no trunk variables are made.";
end
if ~isempty(calfOn)
    msgs(end+1,1) = "Batch(es) "+quoteList(calfOn)+" were processed with the calf accelerometer, but it is off in "+...
        "these stats: kneeling time is not reported as a variable (it is still counted in Awake and the "+...
        "intensity classes).";
end
end


function msgs = mixedSettings(batches,btchSett)
% processing settings that differ between the batches of this run
msgs = strings(0,1);
if numel(batches)<2
    return;
end
keys = ["Version","LIEALG","BEDTIME","SLEEPALG","NWCORRECTION","INT_ALG","CADALG"];
labels = ["Actipass version","lying algorithm","time-in-bed algorithm","sleep algorithm",...
    "non-wear correction","intensity algorithm","cadence algorithm"];
parts = strings(0,1);
for itrK=1:numel(keys)
    vals = strings(numel(batches),1);
    for itrB=1:numel(batches)
        if isKey(btchSett{itrB},keys(itrK))
            vals(itrB) = btchSett{itrB}(keys(itrK));
        end
    end
    known = vals~="";
    u = unique(vals(known));
    if numel(u)>1
        desc = strings(numel(u),1);
        for itrU=1:numel(u)
            desc(itrU) = """"+u(itrU)+""" ("+quoteList(batches(known & vals==u(itrU)))+")";
        end
        parts(end+1,1) = labels(itrK)+": "+join(desc,", "); %#ok<AGROW>
    end
end
if ~isempty(parts)
    msgs(end+1,1) = "The batches of this run were processed with different settings. "+join(parts,"; ")+".";
end
end


function txt = idList(ids)
% IDs as a short list (at most 20)
ids = string(ids(:));
if numel(ids)>20
    txt = join(ids(1:20),", ")+sprintf(" and %d more",numel(ids)-20);
else
    txt = join(ids,", ");
end
end


function txt = quoteList(names)
% quoted names as a short list (at most 5)
names = """"+string(names(:))+"""";
if numel(names)>5
    txt = join(names(1:5),", ")+sprintf(" and %d more",numel(names)-5);
else
    txt = join(names,", ");
end
end


function btchSett = readBatchSettings(settF)
% readBatchSettings read a batch settings file (struct display text "Name: value" per line) into a dictionary of
% strings. Quotes around values are removed; values spanning several lines keep only their first line.
btchSett = dictionary(string.empty,string.empty);
lines = readlines(settF);
for itrL=1:length(lines)
    tok = regexp(lines(itrL),'^\s*(\w+):\s*(.*?)\s*$','tokens','once');
    if isempty(tok)
        continue;
    end
    val = tok(2);
    if strlength(val)>=2 && any(startsWith(val,["'",""""])) && extractAfter(val,strlength(val)-1)==extractBefore(val,2)
        val = extractBetween(val,2,strlength(val)-1);
    end
    btchSett(tok(1)) = val;
end
end
