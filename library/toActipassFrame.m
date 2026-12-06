function xyz = toActipassFrame(xyz, srcFormat, loc)
% toActipassFrame  Map raw accelerometer axes of a device to the Actipass frame.
%
%   xyz = toActipassFrame(xyz, srcFormat, loc)
%
%   xyz       : [n,3] raw x, y, z samples as returned by the file reader
%   srcFormat : data format/brand the axes come from: "Axivity" (CWA, WAV),
%               "GenericCSV", "ActivPAL", "ActiGraph", "SENS" or "Movisens"
%   loc       : sensor placement on the thigh: "Front-thigh", "Right-thigh-side"
%               or "Left-thigh-side". "" (or omitted) means no placement rotation;
%               this is allowed for every format except SENS and Movisens, whose
%               placement must always be given.
%
% This is the single place where brand-specific axis changes are made. It is
% done in two steps, each a signed column order ([1 -3 2]: x stays x, new y = -z,
% new z = y):
%   1. brand map: the device axes as if worn on the front of the thigh
%   2. placement: a device worn on the outside of the right or left thigh is
%      rotated about its x axis to the front-of-thigh frame (the same for every
%      brand)
% Orientation corrections (flips/rotations found from the data, see ChangeAxes
% and QCFlipRotation) are applied later and are not part of this.
%
% The Actipass GUI (actipass_UI_Process) passes a placement for SENS and Movisens
% files only; the Actipass CLI passes its loc option for every brand.
%
% An unknown format or placement raises an error ('ActiPASS:axisMap') instead
% of guessing, e.g. a SENS sensor at an unknown location.
%
% Note: ActiGraph [-1 -2 -3] flips the sign of every axis. That is a sign
% convention change (not a rotation); all other entries are proper rotations.

% Copyright (c) 2026, Pasan Hettiarachchi and Peter Johansson
% SPDX-License-Identifier: BSD-3-Clause
% See LICENSES/BSD-3-Clause.txt of the Actipass repository (https://github.com/Ergo-Tools/ActiPASS).

if nargin < 3 || ismissing(string(loc))
    loc = "";
end
fmt = lower(string(srcFormat));
loc = lower(string(loc));

% 1. brand map (front of thigh)
switch fmt
    case {"axivity", "genericcsv"}  % Generic CSV follows the Axivity axes convention
        p = [1 -2 -3];
    case "activpal"
        p = [1 2 3];
    case "actigraph"
        p = [-1 -2 -3];
    case "sens"
        p = [1 2 3];
    case "movisens"
        p = [2 -1 3];
    otherwise
        p = [];
end

% 2. placement on the thigh
switch loc
    case "front-thigh",      q = [1 2 3];
    case "right-thigh-side", q = [1 -3 2];  % -z becomes y, y becomes z
    case "left-thigh-side",  q = [1 3 -2];  % z becomes y, -y becomes z
    case ""
        if matches(fmt, ["sens","movisens"])
            q = [];  % placement required
        else
            q = [1 2 3];
        end
    otherwise
        q = [];
end

if isempty(p) || isempty(q)
    error('ActiPASS:axisMap', 'No axis mapping for device format "%s" at location "%s"', ...
        string(srcFormat), loc);
end

% combined signed column order: new column k = sign(q(k)) * (brand column |q(k)|)
r = sign(q) .* p(abs(q));
xyz = xyz(:, abs(r));
neg = r < 0;
xyz(:, neg) = -xyz(:, neg);
end
