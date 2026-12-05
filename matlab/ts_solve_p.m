function p = ts_solve_p(Rtarget, N, pLo, pHi)
% TS_SOLVE_P  Exponent p with ts_theoretical_R(p, N) = <R> (paper, step 4), as solve_p() of
% ts_wavelet.py: a bracketing interval is found on a grid with step 0.01 in [pLo, pHi]
% (default [0.3, 3]) and the equation is solved there with fzero (Brent's method).
% NaN when <R> is outside the values a pure power law can give in [pLo, pHi].
    if nargin < 3, pLo = 0.3; end
    if nargin < 4, pHi = 3.0; end
    p = NaN;
    if ~isfinite(Rtarget), return; end
    nStep = round((pHi - pLo) / 0.01);
    grid = pLo + (0:nStep) * 0.01;
    g = arrayfun(@(q) ts_theoretical_R(q, N), grid) - Rtarget;
    k = find(sign(g(1:end-1)) .* sign(g(2:end)) <= 0, 1, 'first');
    if isempty(k), return; end
    if g(k) == 0
        p = grid(k);
        return;
    end
    p = fzero(@(q) ts_theoretical_R(q, N) - Rtarget, [grid(k), grid(k + 1)], optimset('TolX', 1e-12));
end
