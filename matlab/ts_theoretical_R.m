function R = ts_theoretical_R(p, N)
% TS_THEORETICAL_R  R of Eq. 11 for the pure power law f(i) = i^-p, as the reference Fortran
% program 'exponent p' and theoretical_R() of ts_wavelet.py (sums over the open intervals
% (0, u1), (u1, N), (0, q1), (q1, N/2), integer division of the limits).
    u1 = floor(N / 2); u3 = N; q1 = floor(N / 4); q3 = floor(N / 2);
    f = (1:N) .^ (-p);
    S = @(a, b) sum(f(a + 1 : b - 1));                   % sum of f(i) for a < i < b
    R = (S(0, u1) - S(u1, u3)) / (S(0, q1) - S(q1, q3)) / sqrt(2);
end
