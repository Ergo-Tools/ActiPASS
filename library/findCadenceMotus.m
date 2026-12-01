function Fstep = findCadenceMotus(Acc,Akt,SF)
% findCadenceMotus Step frequency (steps/s, 1 s scale) from the thigh swing (Motus algorithm). EXPERIMENTAL.
% Setting CADALG = "Motus". Experimental: in free-living tests it gave lower cadence than FFT in short,
% irregular walking (sometimes half the cadence); check its results before you use them.
% MATLAB port of the step-rate estimator of ActiMotus (src/actimotus/cadence.py,
% https://github.com/actimotus/actimotus).
%
% The thigh swings once per stride, so its angle from vertical (acos(x/|a|), as Inc in
% ActivityDetect) carries the stride rate and its harmonics. For each second, a 4 s window
% centred on the start of the second is band-passed; every candidate stride rate is scored by the
% sum of its first 4 harmonics; the best interior peak is refined with a parabola, tested for an
% octave error on its odd harmonics and doubled (one stride = two steps).
% Walk, stairs and other use the walking band (stride 0.4-1.8 Hz = 48-216 steps/min), run uses the
% running band (stride 1.0-2.2 Hz = 120-264 steps/min), as Motus' walk_feature/run_feature.
% "Other" gets a cadence only when periodic: the same spectral test as findCadenceN.
% A 3 s median filter is applied, as findCadenceN (Motus also uses one for walking pace).
%
% Input:
%   Acc [N x 3]: thigh acceleration in the Actipass frame (x along the thigh), N = n*SF
%   Akt [n]: activity from ActivityDetect (1 s)
%   SF: sample frequency
% Output:
%   Fstep [n]: step frequency (steps/s)
%
% Copyright (c) 2025, Motus (original Python, BSD 3-Clause License)
% Copyright (c) 2026, Pasan Hettiarachchi (MATLAB port)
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

WALK_STRIDE = [0.40 1.80]; WALK_SEARCH = [0.30 7.50];
RUN_STRIDE  = [1.00 2.20]; RUN_SEARCH  = [0.80 9.00];
SP_other = 0.1; % periodicity threshold for "Other" (as findCadenceN)

szAkt = size(Akt);
Akt = Akt(:);
n = length(Akt);
Fstep = zeros(n,1);

% thigh angle from vertical, degrees, every sample
Lng = sqrt(sum(Acc.^2,2));
c = Acc(:,1)./Lng;
c(Lng==0) = 1;
ang = acosd(min(max(c,-1),1));

walkRows = find(Akt==5 | Akt==7 | (Akt==9 & isPeriodic(Acc(:,1),Akt,SF,SP_other)));
runRows = find(Akt==6);
if ~isempty(walkRows), Fstep(walkRows) = stepRate(ang,SF,walkRows,WALK_STRIDE,WALK_SEARCH); end
if ~isempty(runRows),  Fstep(runRows)  = stepRate(ang,SF,runRows,RUN_STRIDE,RUN_SEARCH);   end
Fstep = reshape(medfilt1(Fstep,3), szAkt); % same shape as Akt (as findCadenceN)
end

function f = stepRate(x, fs, rows, strideBand, searchBand)
% steps/s for the seconds 'rows' (1-based); window of second k centred on its first sample
H = 4; OCT = 0.5; blk = 3600;
w = 4*fs; nfft = 4*w; binHz = fs/nfft;
[z,p,k] = butter(4, searchBand/(fs/2), 'bandpass');
[sos,g] = zp2sos(z,p,k);
xf = filtfilt(sos, g, x(:));
N = numel(xf);
nb = nfft/2 + 1; % one-sided spectrum length (bins 0..nfft/2)

cand = (ceil(strideBand(1)/binHz):floor(strideBand(2)/binHz))'; % 0-based bins
hb = min(cand*(1:H), nb-1) + 1; % [nCand x H] 1-based spectrum columns
offs = (0:w-1) - w/2;            % window around the centre sample
f = zeros(numel(rows),1);
for s = 1:blk:numel(rows)
    r = rows(s:min(s+blk-1,numel(rows)));
    ctr = (r(:)-1)*fs + 1;
    idx = min(max(ctr + offs, 1), N); % edge padding
    X = reshape(xf(idx), size(idx));
    X = X - mean(X,2);
    M = abs(fft(X, nfft, 2));
    M = M(:,1:nb);
    sc = zeros(size(M,1), numel(cand));
    for h = 1:H, sc = sc + M(:, hb(:,h)); end
    pk = interiorPeak(sc);
    sb = cand(pk) + parabolicOffset(sc, pk);
    sb = sb .* octaveMoves(M, sb, binHz, strideBand, OCT);
    f(s:s+numel(r)-1) = sb*binHz*2;
end
end

function pk = interiorPeak(sc)
[~, best] = max(sc, [], 2);
pkm = false(size(sc));
pkm(:,2:end-1) = sc(:,2:end-1) >= sc(:,1:end-2) & sc(:,2:end-1) >= sc(:,3:end);
t = sc; t(~pkm) = -inf;
[~, inter] = max(t, [], 2);
pk = best;
has = any(pkm,2);
pk(has) = inter(has);
end

function off = parabolicOffset(sc, pk)
nr = size(sc,1); off = zeros(nr,1);
in = pk > 1 & pk < size(sc,2);
if ~any(in), return; end
rr = find(in);
L = sc(sub2ind(size(sc), rr, pk(in)-1));
Mi = sc(sub2ind(size(sc), rr, pk(in)));
R = sc(sub2ind(size(sc), rr, pk(in)+1));
cv = L - 2*Mi + R;
fit = 0.5*(L - R)./cv;
fit(~(cv < 0) | ~isfinite(fit)) = 0;
off(in) = min(max(fit,-0.5),0.5);
end

function a = magAt(M, sb, m)
last = size(M,2) - 1; % 0-based
rr = (1:numel(sb))';
lo = min(max(floor(sb*m),0),last);
hi = min(max(lo+1,0),last);
a = max(M(sub2ind(size(M),rr,lo+1)), M(sub2ind(size(M),rr,hi+1)));
end

function mv = octaveMoves(M, sb, binHz, band, OCT)
a05 = magAt(M,sb,0.5); a1 = magAt(M,sb,1); a15 = magAt(M,sb,1.5);
a2 = magAt(M,sb,2); a3 = magAt(M,sb,3); a4 = magAt(M,sb,4);
odd = (a1 + a3)./(a2 + a4);
below = (a05 + a15)./(a1 + a2);
hz = sb*binHz;
up = (odd < OCT) & (hz*2 <= band(2));
down = ~up & (below > OCT) & (hz/2 >= band(1));
mv = ones(size(sb)); mv(up) = 2; mv(down) = 0.5;
end

function per = isPeriodic(x, Akt, SF, thr)
% findCadenceN's periodicity test for "Other": peak of the 1.5-2.5 Hz spectrum of x above thr
per = false(size(Akt));
oth = find(Akt==9);
if isempty(oth), return; end
[Bc,Ac] = butter(6,2.5/(SF/2)); Xc = filter(Bc,Ac,x);
[Bw,Aw] = butter(6,1.5/(SF/2),'high'); Xw = filter(Bw,Aw,Xc);
N = numel(x); fftWin = 128;
for i = oth'
    ii = max(1,i*SF-(fftWin/2-1)):min(i*SF+fftWin/2,N);
    v = Xw(ii) - mean(Xw(ii));
    P1 = 2*abs(fft(v,fftWin)/fftWin);
    per(i) = max(P1(1:fftWin/2)) > thr;
end
end
