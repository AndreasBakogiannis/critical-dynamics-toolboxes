function Wavelet()
% WAVELET  Wavelet-based detection of scaling behavior (MATLAB version of wavelet.py).
%
%   (a) MCF as in MCF.m on a LONG critical window (> ~100,000 values); the phi_l with the
%       smallest |p3| is proposed automatically, and the user confirms it or chooses another
%       one (by picking a point on the p2/p3 plot or by typing it);
%   (b) the laminar-length distribution for that phi_l is used at ALL scales (no Lmax cut);
%   (c) the wavelet-based algorithm of Contoyiannis et al., Front. Complex Syst. (2025),
%       Sect. 2.2.2 (introduced in Contoyiannis et al., Phys. Rev. E 101, 052104 (2020)):
%       lambda and Q_lambda -> Delta_max, <R>, exponent p;
%   (d) a figure like Figure 4 of the paper and the results files.
%
% All functions ts_*.m must be in the same folder (or on the MATLAB path).
    ts_mcf_app(true);
end
