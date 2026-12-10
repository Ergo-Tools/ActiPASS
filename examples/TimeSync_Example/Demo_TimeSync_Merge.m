%% DEMO: synchronise two accelerometer clocks (real raw data) and merge two epoch streams (simulated software output)
%
% THE PROBLEM
%   A person wears two accelerometers (thigh + wrist). Each has its own clock, and the clocks disagree:
%       delay(t) = offset + drift * t        (wrist clock minus thigh clock, seconds)
%   Two software packages summarise the raw data into epochs, each on the clock of ITS device:
%       ActiPASS (thigh)  -> 1 s epochs,  categorical variable "Posture"
%       GGIR     (wrist)  -> 10 s epochs, continuous "MET" + categorical "IntensityClass" (SED/LPA/MPA/VPA)
%   To merge the two tables we must know which wrist epoch belongs to each thigh second.
%
% THE SOLUTION (what this script demonstrates)
%   1. The delay is estimated from the RAW signals: body-wide movement (walking, ...) is seen by both sensors
%      at the same real instant, so matching "movement intensity" traces window by window gives a local delay
%      for each window.
%   2. A robust straight-line fit through the local delays (outliers = wrist-only arm movements are ignored)
%      gives offset and drift; the residual spread is reported as MAD (robust sigma).
%   3. The line converts every thigh time stamp into the wrist clock; each wrist epoch is looked up there.
%
% DATA USED
%   * Raw thigh + wrist .cwa files of one participant (folder raw_data) (real data, section 1).
%   * ActiPASS and GGIR output are SIMULATED here with toy rules applied to the raw signals (section 2).
%     Because each toy stream is computed from the raw data of its own device it inherits that device's clock,
%     exactly like the real software output. With real ActiPASS/GGIR files, replace section 2 by reading them
%     (tblAP: DateTime, Posture;  tblGGIR: DateTime, MET, IntensityClass; DateTime = Matlab datenum, start of epoch).
%
% Needs: MATLAB + Statistics and Machine Learning Toolbox (robustfit), CWA_readFile (Axivity reader) on the path,
%        and TimeSyncAcc.m in this folder.

clear; close all;
addpath(fullfile(fileparts(mfilename('fullpath')),"..","..","utils","Axivity"));   % Axivity .cwa reader (CWA_readFile + compiled helpers), shared with the Actipass utils

%% 0. Settings
rawFolder = fullfile(fileparts(mfilename('fullpath')),"raw_data");   % folder with thigh.cwa and wrist.cwa
Fs        = 25;                                     % Hz, resample rate of the raw data
outDir    = fullfile(fileparts(mfilename('fullpath')),"output");   % figures + merged csv are written here

%% 1. Load the RAW data (real) and resample to an even 25 Hz grid
fThigh = dir(fullfile(rawFolder,"thigh.cwa"));  fThigh = fullfile(fThigh.folder,fThigh.name);
fWrist = dir(fullfile(rawFolder,"wrist.cwa"));  fWrist = fullfile(fWrist.folder,fWrist.name);
accThigh = readCwaResampled(fThigh,Fs);     % [N,4]: datenum, x, y, z (g)   -> REFERENCE clock
accWrist = readCwaResampled(fWrist,Fs);     % same layout, but time stamps come from the wrist clock

%% 2. SIMULATE the software output (ActiPASS-like 1 s on thigh, GGIR-like 10 s on wrist)
% --- ActiPASS-like: 1 s epochs, categorical Posture (toy classifier: movement + thigh tilt) -----------------
nS    = floor(size(accThigh,1)/Fs);                          % number of whole seconds
sec   = @(v) reshape(v(1:nS*Fs),Fs,nS);                      % one column per second
dynT  = std(sec(vecnorm(accThigh(:,2:4),2,2)),0,1)';         % movement within each second (g), kept for the check
dynS  = movmean(dynT,5);                                     % 5 s smoothed, used for the toy posture rules
meanV = [mean(sec(accThigh(:,2)))' mean(sec(accThigh(:,3)))' mean(sec(accThigh(:,4)))'];   % mean gravity vector
vert  = mean(meanV(dynS>0.15,:),1);  vert = vert/norm(vert);  % "vertical" thigh axis = mean orientation while walking
tilt  = acosd(min(1,max(-1,(meanV*vert')./vecnorm(meanV,2,2))));   % angle between thigh and vertical (deg)
code  = 2 - (tilt<30);                                       % 1 = Stand, 2 = Sit/Lie
code(dynS>0.15) = 3;                                          % 3 = Walk
tblAP = table(accThigh(1,1) + (0:nS-1)'/86400, categorical(code,1:3,["Stand","SitLie","Walk"]), ...
              VariableNames=["DateTime","Posture"]);          % DateTime = start of the 1 s epoch, thigh clock

% --- GGIR-like: 10 s epochs on the WRIST clock, continuous MET (toy: 1 + 20*ENMO) + intensity class ---------
nE    = floor(size(accWrist,1)/(10*Fs));
blk   = @(v) reshape(v(1:nE*10*Fs),10*Fs,nE);
enmo  = mean(max(blk(vecnorm(accWrist(:,2:4),2,2))-1,0),1)';  % ENMO (g) per 10 s epoch
tblGGIR = table(accWrist(1:10*Fs:nE*10*Fs,1), 1+20*enmo, VariableNames=["DateTime","MET"]);   % start of epoch, WRIST clock
classNames = ["SED","LPA","MPA","VPA"];  classEdges = [0 1.5 3 6 inf];
tblGGIR.IntensityClass = categorical(discretize(tblGGIR.MET,classEdges),1:4,classNames);
fprintf('Thigh 1 s epochs: %d   Wrist 10 s epochs: %d\n',height(tblAP),height(tblGGIR));

%% 3. ESTIMATE the clock delay from the raw signals (the actual time sync)
% timeOnWristClock(k) = time on the WRIST clock that corresponds to thigh time stamp tblAP.DateTime(k)
[timeOnWristClock,status,warnings,info] = TimeSyncAcc(accThigh,accWrist,tblAP.DateTime,Fs,"thigh reference","");
fprintf('Sync status: %s %s\n',status,warnings);
fprintf('  offset %.3f s   drift %.3f s/day   MAD %.3f s   windows used %d of %d\n', ...
    info.offset_s,info.drift_s_per_day,info.mad_s,info.nInliers,info.nWindows);
clear accThigh accWrist      % raw data no longer needed

%% 4. PLOT the robust regression
figure('Position',[100 100 950 480]);
rej = info.candidate & ~info.inlier;
plot(info.tDays(rej),info.lag_s(rej),'.','Color',[.7 .7 .7],'DisplayName','windows rejected by the robust fit'); hold on
plot(info.tDays(info.inlier),info.lag_s(info.inlier),'k.',"MarkerSize",8,'DisplayName','windows used (inliers)');
tt = [0 info.tDays(end)];
plot(tt,info.offset_s+info.drift_s_per_day*tt,'r-','LineWidth',2,'DisplayName','robust fit (robustfit, bisquare)');
xlabel('Elapsed time since start of recording (days)'); ylabel('Delay of wrist clock relative to thigh clock (s)');
title("Relative clock delay of each 60 s window and robust linear fit"); legend("Location","best"); grid on
yl = info.offset_s + info.drift_s_per_day*tt;  ylim([min(yl)-3 max(yl)+3]);   % zoom on the fit; gross outliers lie outside the view
text(0.98,0.08,sprintf('delay = %.2f + %.2f * t[days]\nMAD = %.3f s   (n = %d windows)', ...
    info.offset_s,info.drift_s_per_day,info.mad_s,info.nInliers),'Units','normalized','HorizontalAlignment','right','BackgroundColor','w');
exportgraphics(gcf,fullfile(outDir,'demo_sync_regression.png'));

%% 5. MERGE the two epoch streams on the thigh (ActiPASS) 1 s timeline
% For every 1 s thigh epoch take its mid-point (+0.5 s), convert it to the wrist clock (timeOnWristClock) and
% find the 10 s wrist epoch that contains it. discretize() returns the row number of that epoch (NaN if the instant
% lies outside the wrist recording); it works for continuous AND categorical variables.
epochRow = @(tq) discretize(tq, [tblGGIR.DateTime; tblGGIR.DateTime(end)+10/86400]);
row = epochRow(timeOnWristClock + 0.5/86400);
ok  = ~isnan(row);
merged = tblAP;
merged.DateTime       = datetime(merged.DateTime,'ConvertFrom','datenum');
merged.MET            = nan(height(merged),1);
merged.MET(ok)        = tblGGIR.MET(row(ok));
merged.IntensityClass = categorical(nan(height(merged),1),1:4,classNames);          % <undefined> where no wrist data
merged.IntensityClass(ok) = categorical(discretize(merged.MET(ok),classEdges),1:4,classNames);
writetable(merged,fullfile(outDir,'demo_merged_1s_epoch.csv'));
disp(head(merged,5));

%% 6. CHECK: does the merge line up the two sensors?
% We have no ground truth for real data, but movement is shared: the thigh movement per second (dynT) and the
% merged wrist MET should correlate better when the clocks are aligned. Three variants are compared;
% the effect is largest at the END of the recording where the accumulated drift is biggest (last 20 % shown).
variants = {'no sync (delay ignored)', tblAP.DateTime; ...
            'synced (this script)',     timeOnWristClock; ...
            'WRONG polarity',           2*tblAP.DateTime - timeOnWristClock};
awake = movmean(dynT,300) > 0.02;                  % worn and moving (excludes sleep / non-wear)
ia = find(awake); last = false(nS,1); last(ia(round(0.8*end):end)) = true;   % last 20 % of the worn time
fprintf('\n%-26s %22s %22s\n','merge variant','corr (all awake)','... last 20 % only');
for v = 1:3
    r = epochRow(variants{v,2}+0.5/86400);  g = ~isnan(r);
    met = nan(nS,1);  met(g) = tblGGIR.MET(r(g));
    c = @(m) corr(log(dynT(m)+0.01),met(m)-1,'Rows','complete','Type','Spearman');
    fprintf('%-26s %22.3f %22.3f\n',variants{v,1},c(awake),c(last));
end

%% 7. ZOOM: what the correction does at the end of the recording (largest accumulated delay)
i1  = find(last & code==3 & movmean(dynT,60)>0.1,1) - 120;   % a walking bout in the last 20 % of worn time
  i1 = min(i1,nS-1000);  idx = (i1:i1+900)';
figure('Position',[100 100 950 520]);
subplot(2,1,1); hold on
for v = [1 2]
    r = epochRow(variants{v,2}(idx)+0.5/86400);  stairs((idx-idx(1))/60,tblGGIR.MET(r)-1,'LineWidth',1.3);
end
plot((idx-idx(1))/60,10*movmean(dynT(idx),5),'k','LineWidth',1);
legend('wrist MET-1, merged without sync','wrist MET-1, merged with sync','thigh movement (scaled)','Location','best'); grid on
title('Wrist (GGIR-like, 10 s) merged onto the thigh (ActiPASS-like, 1 s) timeline - end of recording');
subplot(2,1,2); stairs((idx-idx(1))/60,double(code(idx)),'b','LineWidth',1.5);
yticks(1:3); yticklabels(["Stand","SitLie","Walk"]); ylim([0.5 3.5]); grid on
xlabel("minutes (thigh clock) from "+string(datetime(tblAP.DateTime(idx(1)),"ConvertFrom","datenum"))); ylabel('Posture');
exportgraphics(gcf,fullfile(outDir,'demo_merge_zoom.png'));

%% ------------------------------------------------------------------------------------------------------------
function acc = readCwaResampled(file,Fs)
% readCwaResampled  Read an Axivity .cwa file and resample to an evenly spaced grid of Fs Hz.
%   Returns [N,4] = datenum, x, y, z (g). Duplicate / unsorted time stamps are removed first; gaps are
%   bridged by interpolation (pchip). The time stamps are the device's OWN clock.
info = CWA_readFile(file,'info',1,'useC',1);
d    = CWA_readFile(file,'packetInfo',info.packetInfo,'startTime',info.start.mtime,'stopTime',info.stop.mtime,'useC',1);
d.ACC = d.ACC(diff(d.ACC(:,1))>0,:);
t    = linspace(d.ACC(1,1),d.ACC(end,1),(d.ACC(end,1)-d.ACC(1,1))*86400*Fs+1)';
acc  = [t, interp1(d.ACC(:,1),d.ACC(:,2:4),t,'pchip',0)];
end
