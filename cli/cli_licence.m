function lic = cli_licence(appDDir) %#ok<INUSD>
% cli_licence  Licence of the Actipass CLI: no licence check in builds from this public source.
%
%   lic = cli_licence(appDDir)
%
% The compiled binaries distributed by the developers check an Actipass licence (a different
% cli_licence.m, not part of the public source). Builds made from this source with your own copy of
% MATLAB do not: this version always returns a valid ADVANCED "licence", so all modes can be used.
%
% lic: valid (true), mode ("ADVANCED"), text, daysLeft (-1), licFile ("")
%
% SPDX-License-Identifier: GPL-3.0-or-later
% Copyright (c) 2021-2026 Pasan Hettiarachchi and Peter Johansson

lic = struct('valid', true, 'mode', "ADVANCED", ...
    'text', "Built from the public source: no licence check.", 'daysLeft', -1, 'licFile', "");
end
