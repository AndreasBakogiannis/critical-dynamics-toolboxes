function [R, lam] = ts_wavelet_R_lambda(P, N)
% TS_WAVELET_R_LAMBDA  R (Eq. 11) and lambda (Eq. 10) of the distribution P for the scale
% Delta = N, as the reference Fortran program and wavelet_R_lambda() of ts_wavelet.py:
%   u1 = [N/2], q1 = [N/4], r1 = [N/8]  (integer division)
%   d00 ~ sum_0^u1 P - sum_u1^N P,  d10 ~ sum_0^q1 P - sum_q1^(N/2) P,
%   d20 ~ sum_0^r1 P - sum_r1^(N/4) P           (both limits included, P at length 0 = 0)
%   R = d00/d10/sqrt(2), R2 = d10/d20/sqrt(2), lambda = R/R2;  NaN for a zero denominator.
% P(i+1) is the number of lengths equal to i (see ts_laminar_counts).
    P = P(:);
    if numel(P) < N + 1
        P = [P; zeros(N + 1 - numel(P), 1)];
    end
    C = cumsum(P);
    S = @(a, b) C(b + 1) - (a > 0) * C(max(a, 1));      % inclusive sum of P over lengths a..b
    u1 = floor(N / 2); u3 = N;
    q1 = floor(N / 4); q3 = floor(N / 2);
    r1 = floor(N / 8); r3 = floor(N / 4);
    d00 = S(0, u1) - S(u1, u3);
    d10 = S(0, q1) - S(q1, q3);
    d20 = S(0, r1) - S(r1, r3);
    if d10 ~= 0, R = d00 / d10 / sqrt(2); else, R = NaN; end
    if d20 ~= 0, R2 = d10 / d20 / sqrt(2); else, R2 = NaN; end
    if isfinite(R) && isfinite(R2) && R2 ~= 0
        lam = R / R2;
    else
        lam = NaN;
    end
end
