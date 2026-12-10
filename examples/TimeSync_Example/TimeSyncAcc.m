function  [timeX,status,warnings,info] = TimeSyncAcc(AccR,AccX,timeR,SF,OtherFile,syncFigPath)
% TimeSyncAcc  Time-synchronise two accelerometers worn by the same person (linear clock drift model).
%
% WHY IS THIS NEEDED?
% -------------------
% Every accelerometer has its own clock. Two devices that were started at "the same time" disagree by a
% constant OFFSET plus a slowly growing DRIFT (cheap crystal clocks: typically 0.1 - 2 s per day, sometimes more: total delays of 40 - 50 s over one week have been seen). If we
% summarise each device separately (e.g. 1 s epochs from the thigh, 10 s epochs from the wrist) and merge the
% tables by time stamp, the rows no longer describe the same moment. This function measures the clock
% difference from the raw signals so the time stamps can be corrected.
%
% WORKING PRINCIPLE
% -----------------
% We assume the clock difference ("delay") is a straight line in time:
%
%       delay(t) = offset + drift * t           [t = elapsed time since start of the reference data]
%
% and estimate that line from the data themselves:
%   1. Both signals are reduced to a movement-intensity trace: the RMS (root-mean-square) of the acceleration axes.
%      Whole-body movements (walking, standing up ...) show up in both devices at the same real instant.
%   2. The record is cut into 60 s windows (a new window every 30 s, so neighbours overlap by 50 %). In every window
%      the two traces are slid against each other (cross-covariance, xcov). The shift that matches best is the delay
%      of that window; how well they match (0 - 1) is the quality of that window.
%   3. Windows with no movement in the reference, or a poor match (< 0.4), are discarded.
%      Some of the remaining windows are still wrong, e.g. the wrist swung the arm while the thigh stayed still.
%      These are the "outliers".
%   4. A robust regression (robustfit) draws the straight line  delay = A + B*t  through the windows. "Robust"
%      means outliers are automatically given little or no weight, so they do not pull the line.
%      The scatter of the good windows around the line is reported as MAD (robust standard deviation, in seconds).
%      A MAD above 1 s means the sync is not trustworthy ("NotOK").
%   5. The line is evaluated at the time stamps we want to correct -> timeX.
%
% (Alternatives tested on real data: sliding-Pearson matching, high-pass/log movement traces, a two-pass
%  coarse/fine search, Theil-Sen starting line, default robustfit tuning. They gave the same offset/drift to within
%  ~0.1 s and ~0.01 s/day, so the simpler method below was kept. Tuning constant 1 gave tighter fits than the
%  default 4.685.)
%
% SIGN CONVENTION (polarity)
% --------------------------
%   delay > 0 means: an event that the reference sensor records at its clock time T is recorded by the other
%   sensor at its clock time T + delay, i.e. X(n + delay) == R(n)  ("the X clock runs ahead").
%   xcov(R,X) peaks at m = -delay, hence  Lag = -m = delay.
%   timeX = timeR + delay(timeR) is therefore the time on the X clock of the instant that the reference clock
%   calls timeR. Look up X data at timeX to get X values aligned to the reference timeline.
%
% Input:
%   AccR [N,4]: Reference accelerometer (thigh): column 1 = time (Matlab datenum, days), evenly sampled at SF Hz,
%               columns 2:4 = x,y,z in g
%   AccX [M,4]: other sensor (wrist), same layout (need not be evenly sampled, uses its own clock)
%   timeR [K,1]: time stamps (datenum) on the reference clock for which the X-clock time is wanted
%   SF: sample frequency of AccR (Hz)
%   OtherFile [1,1] string: name used in the figure title
%   syncFigPath [1,1] string: folder to export the synchronization figure to (empty = no figure)
%
% Output:
%   timeX [K,1]: time of AccX (datenum, X clock) corresponding to timeR after synchronization
%   status [1,1] string: "OK" or "NotOK"
%   warnings [1,1] string: description of problems
%   info [struct]: offset_s, drift_s_per_day, mad_s, nWindows, nInliers   (fit result)
%                  tDays, lag_s, candidate, inlier                          (every window, for your own plot)
%
% Based on original sensor synchronization Acti4 algorithm
% See original source at:
% https://github.com/motus-nfa/Acti4/blob/main/Version%20July%202020/AutoSynchronization.m

% Copyright (c) 2020, Jørgen Skotte
% Copyright (c) 2021, Pasan Hettiarachchi.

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

%% ---- Setup ---------------------------------------------------------------------------------------------------
graph = strlength(string(syncFigPath))>0;   % draw/export the figure only if a folder was given ("" or [] = no figure)

warnings="";            % problems are collected here as text
status="NotOK";         % stays "NotOK" unless everything below succeeds
timeX=[];
info=struct('offset_s',NaN,'drift_s_per_day',NaN,'mad_s',NaN,'nWindows',0,'nInliers',0);

% nsek (seconds) sets the window length and step:
%   window = 2*nsek = 60 s long, a new window starts every nsek = 30 s (so windows overlap by half).
%   Longer windows = more movement per window = more reliable match, but fewer windows.
nsek = 30;

try
    %% ---- Step 0: sanity check - do the two recordings cover the same period? ---------------------------------
    % (time stamps are Matlab "datenum": 1 unit = 1 day, so seconds are divided by 86400)
    if ~isbetween(AccR(1,1),AccX(1,1)-nsek/86400,AccX(end,1)+nsek/86400) ||...
            ~isbetween(AccR(end,1),AccX(1,1)-nsek/86400,AccX(end,1)+nsek/86400)
        warnings=warnings+" time range mismatch";
    end

    N=size(AccR,1);   % number of reference samples

    %% ---- Step 1: movement-intensity traces -------------------------------------------------------------------
    % RMS over the axes gives one number per sample describing how strongly the sensor is moving/accelerating.
    % WHY DIFFERENT AXES FOR THE TWO SENSORS?  (the choice comes from the original Acti4 code; reasoning below)
    %   Thigh (reference): only columns 2 and 4 (x and z) are used, the transverse axis (column 3) is left out.
    %     A thigh sensor has a fixed, known orientation, and the movements we want to share with the wrist
    %     (walking, standing up, sitting down) happen in the forward-backward / up-down plane. The sideways
    %     (transverse) axis mostly carries noise and sideways sway that the wrist does not see in the same way.
    %     ASSUMPTION: this requires the sensor to be mounted so that column 3 is the sideways axis - check this
    %     if your sensors are mounted differently, otherwise use all three axes (columns 2:4).
    %   Wrist (other sensor): all three axes are used (see Step 1 below), because the wrist can be rotated in
    %     any direction during the day, so no single axis reliably carries the movement.
    Rrms = rms(AccR(:,[2,4]),2);

    % number of 30 s steps in the record = number of windows
    numSeg = fix(N/(SF*nsek));

    % The other sensor (X) has its own time stamps. Re-sample it onto the reference time stamps, so that sample
    % number n in X and sample number n in R are taken at the same time on the REFERENCE clock. Any remaining
    % shift between the two traces is then purely the clock difference. Where X has no data -> NaN.
    Dintp=zeros(size(AccR));
    Dintp(:,2:4) = interp1(AccX(:,1),AccX(:,2:4),AccR(:,1),'pchip',NaN); % 'pchip' = smooth interpolation, needs double precision
    Dintp(:,1)=AccR(:,1);
    AccX=Dintp;

    % movement-intensity trace of the other sensor: all three axes, because the wrist orientation varies a lot
    % (see the note on axes above)
    Xrms = rms(AccX(:,2:4),2);

    %% ---- Step 2: delay of every window by cross-covariance ---------------------------------------------------
    Corr = zeros(numSeg,1);    % match quality of each window (1 = identical shapes, 0 = unrelated)
    Lag = NaN(numSeg,1);       % delay of each window in samples (NaN = no estimate)

    warning('off','stats:statrobustfit:IterationLimit');   % robustfit may warn about iterations; harmless here
    for j=1:numSeg
        % sample numbers of window j: from 1 step before to 1 step after its centre (= 60 s)
        iisync = nsek*SF*(j-1)+1:min(nsek*SF*(j+1),N);
        if std(Rrms(iisync)) >.05    % skip windows where the reference hardly moves (nothing to match)
            % xcov slides one trace over the other and returns the similarity at every shift (lag) up to
            % +/- 2*nsek = 60 s. 'coeff' scales the result so that a perfect match = 1.
            Kryds = xcov(Rrms(iisync),Xrms(iisync),2*nsek*SF,'coeff');
            [Corr(j),indMax] = max(Kryds);          % best similarity and where it occurs
            % convert the position of the peak into a delay in samples; the minus sign gives the polarity
            % described above (Lag > 0 = X clock ahead of the reference clock)
            Lag(j) = 2*nsek*SF-indMax+1;
        end
    end

    % centre time of every window, in days since the start of the reference record (x-axis of the regression)
    t = (1:numSeg)'*nsek/86400;

    % Do not trust weak matches: windows with similarity below 0.4 are removed
    Lag(Corr<0.4) = NaN;
    ii = ~isnan(Corr) & ~isnan(Lag);    % ii = windows that survived (true/false per window)

    if any(ii)
        %% ---- Step 3: robust straight-line fit through the surviving windows -------------------------------
        % Fit(1) = A (offset, samples), Fit(2) = B (drift, samples per day);  Lag = A + B*t
        % 'bisquare' + tuning constant 1: points far from the line get weight 0 (stat.w), so wrist-only
        % movements (outliers) do not influence the line. stat.mad_s = robust spread of the residuals.
        [Fit,stat] = robustfit(t(ii),Lag(ii),'bisquare',1);
        Lfit = polyval(flip(Fit),t);    % the fitted line evaluated at every window centre

        %% ---- Step 4: apply the line to the time stamps we want to correct --------------------------------
        tR = timeR-AccR(1,1);                         % requested times, days since start of the reference record
        % delay at those times (samples -> days: /SF/86400) added to the reference time = time on the X clock
        timeX= timeR+polyval(flip(Fit),tR)/SF/86400;

        % windows that actually carried weight in the fit (inliers)
        inl = false(numSeg,1);  inl(ii) = stat.w>0;
        % results in seconds (divide samples by SF), plus per-window data so you can draw your own plot
        info = struct('offset_s',Fit(1)/SF,'drift_s_per_day',Fit(2)/SF,'mad_s',stat.mad_s/SF, ...
            'nWindows',nnz(ii),'nInliers',nnz(inl),'tDays',t,'lag_s',Lag/SF,'candidate',ii,'inlier',inl);

        %% ---- Optional: export a figure of the regression --------------------------------------------------
        if graph
            figSync=figure('Units','Normalized','Position',[.55 .05 0.4 0.3],'Visible','off');
            plot(t(ii),Lag(ii)/SF,'k.',t,Lfit/SF,'r')     % black dots = windows, red line = robust fit
            ylim([min(Lfit([1,end]))/SF-2 max(Lfit([1,end]))/SF+2])
            title("Sync Ref. Acc against: "+OtherFile,'Interpreter','None')
            xlabel('Elapsed Time (days)')
            ylabel('Relative Delay (s)')
            text(.75,.075,['MAD = ',num2str(stat.mad_s/SF,'%6.3f')],'Units','Normalized')
            drawnow
            exportgraphics(figSync,fullfile(syncFigPath,"Synchronization_Thigh_vs_Wrist.png"));
            close(figSync);
        end

        %% ---- Step 5: quality control ----------------------------------------------------------------------
        % If the good windows scatter by more than 1 s around the line we cannot trust it.
        if stat.mad_s/SF > 1
            warnings=warnings+" Uncertain synchronization "+OtherFile;
            status="NotOK";
        else
            status="OK";
        end
    else
        % no window had both movement and a good match
        warnings=warnings+" Not enough active data for synchronization";
    end
    warning('on','stats:statrobustfit:IterationLimit');

catch ME
    % any unexpected error (e.g. empty data) is reported instead of stopping the caller's batch loop
    status="NotOK";
    warnings=warnings+ME.message;
    warning('on','stats:statrobustfit:IterationLimit');
end
end
