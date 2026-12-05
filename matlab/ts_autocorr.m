function corr = ts_autocorr(y, maxLag)
% TS_AUTOCORR  Autocorrelation function for lags 0..maxLag, as the reference Fortran program
% (and calculate_autocorrelation() of ts_common.py):
%   corr(m) = sum_{i=1}^{n-m} (y_i - ybar)(y_{i+m} - ybar) / sum_{i=1}^{n} (y_i - ybar)^2
% corr(1) is lag 0. The largest lag is limited to n-1.
    y = y(:);
    n = numel(y);
    if n == 0
        corr = zeros(maxLag + 1, 1);
        return;
    end
    yc = y - mean(y);
    v = sum(yc.^2);
    if v == 0
        corr = zeros(maxLag + 1, 1);
        return;
    end
    L = min(maxLag, n - 1);
    corr = zeros(L + 1, 1);
    for m = 0:L
        corr(m + 1) = sum(yc(1:n-m) .* yc(1+m:n));
    end
    corr = corr / v;
end
