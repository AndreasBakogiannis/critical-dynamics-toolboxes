function MCF()
% MCF  Method of Critical Fluctuations toolbox (MATLAB version of mcf.py).
%
%   1. Data & Selection : data file, column, critical window (sample numbers from 1)
%   2. Statistics       : cumulative mean / standard deviation, autocorrelation function
%   3. Histogram & Phi_0: optional normalisation + uniform noise, histogram, phi_0
%   4. MCF Analysis     : laminar lengths phi_0 < phi <= phi_l, fit of
%                         f(L) = p1 L^-p2 exp(-p3 L) for 1 <= L <= Lmax, exponents vs phi_l,
%                         results files (TXT with all settings, CSV)
%
% Potirakis et al. (2021); the numerical definitions follow the supervisor's reference
% Fortran program. All functions ts_*.m must be in the same folder (or on the MATLAB path).
    ts_mcf_app(false);
end
