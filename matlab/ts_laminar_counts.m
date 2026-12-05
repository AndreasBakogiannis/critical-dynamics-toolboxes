function P = ts_laminar_counts(L)
% TS_LAMINAR_COUNTS  P(i+1) = number of lengths equal to i, for i = 0, 1, ..., max(L);
% P(1) (length 0) = 0. As laminar_counts() of ts_wavelet.py (note the MATLAB offset of 1).
    L = round(L(:));
    P = accumarray(L + 1, 1, [max(L) + 1, 1]);
    P(1) = 0;
end
