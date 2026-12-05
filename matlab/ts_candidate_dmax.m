function idx = ts_candidate_dmax(Q, n)
% TS_CANDIDATE_DMAX  Indices of the n local minima of Q(Delta_max) with the smallest Q values
% (candidate_dmax() of ts_wavelet.py), sorted by increasing Q.
    if nargin < 2, n = 5; end
    Q = Q(:);
    m = numel(Q);
    isMin = false(m, 1);
    for i = 1:m
        if ~isfinite(Q(i)), continue; end
        if i > 1 && isfinite(Q(i - 1)), left = Q(i - 1); else, left = Inf; end
        if i < m && isfinite(Q(i + 1)), right = Q(i + 1); else, right = Inf; end
        isMin(i) = Q(i) <= left && Q(i) <= right;
    end
    cand = find(isMin);
    [~, order] = sort(Q(cand), 'ascend');
    idx = cand(order(1:min(n, numel(order))));
end
