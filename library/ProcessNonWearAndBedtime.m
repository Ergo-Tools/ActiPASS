function Akt = ProcessNonWearAndBedtime(firstday,V,Acc,SF,Tid,Akt,diaryStrct,Settings)

% ProcessNonWearAndBedtime Estimation of 'NonWear' periods for thigh accelerometers considering bed/night adjustments and 
% flag the diary night/bedtime as lying depending on Settings
%
% Calls the function 'NotWorn' for estimation of not-worn periods. For night/bed periods the not-worn criteria is modified
% so not-worn periods with less than 50% of not-worn are considered worn. Diary defined NW events
% (NW, MNW, FNW, ForcedNW) overrule the automatic procedure, and diary forced-wear events (FW, ForceW, ForcedW, MW)
% overrule any automatically detected non-wear (applied last).
%
% Input:
% firstDay [boolean]: Whether data comes from the first day or not (used to handle diaryStruct data)
% V [N,3]: Inclination, forward/backward angle, sideways angle (rad), (calculated by the function 'Vinkler')
% A [N,3]: Acceleration (G), (calculated by the function 'Vinkler').
% SF: Sample time (N=SF*n).
% Tid [n]: Time array (1 sec. step, datenum values).
% Akt [n]: Activity array (1 sec. step)
% diaryStrct: The diary structure containing manual NW, forced wear and Night time data
% Settings: The Settings structure form main Actipass program
%
% Output:
% Akt [n]: redefined activity array including NW and/or diary defined lying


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

persistent oldEvent;

NightLogic=false(length(Tid),1); % Vector to hold night-time logic either from diary or

NWForce=false(length(Tid),1); % Vector to record forced NW times from diary

WForce=false(length(Tid),1); % Vector to record forced wear times from diary

% also find indices corresponding to the diary transitions if exist
[dTicks,dtickIndices]=matchDiaryTicks(diaryStrct.Ticks,Tid); % matched on whole seconds
% merge diary transitions with activity transitions
eventIndices=unique([1,length(Tid),dtickIndices']);

% the previous Event to be used as the current event if no event is defined
if firstday
    oldEvent="NE";
end

% the lying-based bed periods (used by the "lying" and "extra" corrections with a thigh lying algorithm)
lieBed = ~isempty(Akt) && any(strcmpi(Settings.NWCORRECTION,["lying","extra"])) && ...
    any(strcmpi(Settings.LIEALG,["auto","algA","algB"]));
if lieBed
    lenLieFilt=Settings.BDMINLIET*60; % minimum accepted bedtime
    lenAktFilt=Settings.BDMAXAKTT*60; % maximum active gap within a given bedtime
    bedLgc=~removeShortRuns(Akt~=1,lenAktFilt);
    bedLgc=removeShortRuns(bedLgc,lenLieFilt);
end

% iterate through each diary Event within the day
for itrEvnt=1:length(eventIndices)-1
    %find the current diary marker if exist
    dSection=find(dtickIndices==eventIndices(itrEvnt),1,'last');
    currEvent=diaryStrct.Events(dTicks(dSection));
    
    % if there is no Event flag and there is no diary, mark Event as ND
    % if there is no Event, but a Diary exist, use the last Event flag
    % If it's the first Event (i.e. no last), it's marked NE
    if isempty(currEvent)
        currEvent=oldEvent;
        
    elseif strcmpi(currEvent,'Start')
        currEvent="NE";
    else
        oldEvent=currEvent;
    end
    % trim the NotWorn vector to the diary Event
    % an event ends one second before the next one starts; the last event keeps the last second
    % (as the diary event tables in actipass_UI_Process)
    if itrEvnt < length(eventIndices)-1
        EventIndcs=eventIndices(itrEvnt):eventIndices(itrEvnt+1)-1;
    else
        EventIndcs=eventIndices(itrEvnt):eventIndices(itrEvnt+1);
    end
    
    if strcmpi(currEvent,"Night") || strcmpi(currEvent,"Bed") ||  strcmpi(currEvent,"bedtime")
        NightLogic(EventIndcs)=true;
        % if the flag NIGHTLIE is set
        if strcmpi(Settings.LIEALG,'diary')
            % change all sit periods to lie periods
            Akt(EventIndcs(Akt(EventIndcs)==2)) = 1;
        end
    elseif  any(strcmpi(currEvent,["NW","MNW","FNW","ForcedNW"]),'all') %different types of NW keywords coming from diary
        NWForce(EventIndcs)=true;

    elseif  any(strcmpi(currEvent,["FW","ForceW","ForcedW","MW"]),'all') %different types of forced-wear keywords coming from diary
        WForce(EventIndcs)=true;

    elseif lieBed
        NightLogic(EventIndcs(bedLgc(EventIndcs)))=true;
        
    elseif strcmpi(currEvent,"NE") || contains(currEvent,"leisure",'IgnoreCase',true) 
        T = rem(Tid(EventIndcs),1);
        NightStart = 22/24;
        NightEnd = 8/24;
        Inight = T>NightStart | T<NightEnd;
        NightLogic(EventIndcs(Inight))=true;
    end
    
end


NW = NotWorn(V,Acc,SF); % Estimation of not-worn periods

if all(~NightLogic) %no night time at all
    NW=NW | NWForce;
else
    %Find start and end of night periods (more than 1 is possible)
    runsNL = rle(NightLogic); % run-length-encoding of night logic
    InightS = runsNL{3}(runsNL{1}==1)'; %night period starts
    InightE = runsNL{4}(runsNL{1}==1)'; %night period ends
    lenNight=zeros(length(InightS),1);
    for i=1:length(InightS)
        lenNight(i) = InightE(i)-InightS(i)+1;
        
        if strcmpi(Settings.NWCORRECTION,"extra")
            % if NWCORRECTION is set to "extra" ignore detected NW during night times
            NW(InightS(i):InightE(i)) = false;
        else
            %If Off-time in night periods is < 50%, no Off-time at all:
            if sum(NW(InightS(i):InightE(i))==1)/lenNight(i) < 0.5
                NW(InightS(i):InightE(i)) = false;
            end
        end
    end
    NW=NW | NWForce;
end

% diary forced-wear periods overrule the automatic non-wear (applied last)
NW=NW & ~WForce;

Akt(NW)=0;
