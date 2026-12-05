function [centers, counts] = ts_laminar_distribution(L)
% TS_LAMINAR_DISTRIBUTION  Histogram of the laminar lengths with unit bins centred on
% L = 1, 2, ..., max(L) (laminar_distribution() of ts_common.py). Column vectors.
    Lmax = max(L);
    centers = (1:Lmax)';
    counts = accumarray(L(:), 1, [Lmax 1]);
end
