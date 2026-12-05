function c = ts_classify_p(p)
% TS_CLASSIFY_P  p in [1, 2): critical; p in [0.66, 1): close to the tricritical point.
    if ~isfinite(p)
        c = 'undefined';
    elseif p >= 1 && p < 2
        c = 'critical (1 <= p < 2)';
    elseif p >= 0.66 && p < 1
        c = 'tricritical (0.66 <= p < 1)';
    else
        c = 'outside the critical / tricritical ranges';
    end
end
