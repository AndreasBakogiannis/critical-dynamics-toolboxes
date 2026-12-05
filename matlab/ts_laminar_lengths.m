function L = ts_laminar_lengths(data, phi0, phil)
% TS_LAMINAR_LENGTHS  Laminar lengths: numbers of successive values with phi0 < phi <= phil
% (as the reference Fortran program and get_laminar_lengths() of ts_common.py).
% A laminar length is recorded only when the series LEAVES the laminar region, so a run
% still open at the end of the window is discarded (its true length is unknown).
    cond = (data(:) > phi0) & (data(:) <= phil);
    d = diff([0; cond; 0]);
    starts = find(d == 1);
    ends = find(d == -1);
    L = ends - starts;
    if ~isempty(L) && cond(end)
        L = L(1:end-1);
    end
    L = L(L > 0);
end
