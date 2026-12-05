function [scales, qtab] = ts_wavelet_scan(P, dLo, dHi, nLast)
% TS_WAVELET_SCAN  R and lambda for every scale N needed by the candidate Delta_max values in
% [dLo, dHi], and Q_lambda(Delta_max) = mean of (1 - lambda)^2 over the last nLast (= 10)
% values (Eq. 12); <R> = mean of R over the same values. As wavelet_scan() of ts_wavelet.py.
%   scales: struct with column vectors N, R, lambda (N = dLo-nLast+1 ... dHi)
%   qtab:   struct with column vectors D, Q, R_mean (D = dLo ... dHi); Q = NaN if any lambda
%           of the ten is not finite.
    if nargin < 4, nLast = 10; end
    Ns = (dLo - nLast + 1 : dHi)';
    R = zeros(size(Ns)); lam = zeros(size(Ns));
    for i = 1:numel(Ns)
        [R(i), lam(i)] = ts_wavelet_R_lambda(P, Ns(i));
    end
    scales = struct('N', Ns, 'R', R, 'lambda', lam);
    idx = (nLast:numel(Ns))';
    D = Ns(idx); Q = zeros(size(idx)); Rm = zeros(size(idx));
    for j = 1:numel(idx)
        w = idx(j) - nLast + 1 : idx(j);
        wl = lam(w);
        if all(isfinite(wl))
            Q(j) = mean((1 - wl).^2);
        else
            Q(j) = NaN;
        end
        Rm(j) = mean(R(w));
    end
    qtab = struct('D', D, 'Q', Q, 'R_mean', Rm);
end
