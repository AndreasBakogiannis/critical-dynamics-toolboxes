function edges = ts_hist_edges(x, mode, value, range)
% TS_HIST_EDGES  Bin edges as numpy.histogram (render_histogram_tab() of ts_common.py).
%   mode 'auto'  : numpy 'auto' rule (smaller bin width of Sturges and Freedman-Diaconis)
%   mode 'number': VALUE equal bins
%   mode 'edges' : VALUE is the vector of edges (may have unequal widths)
%   range        : [] or [min max] of the histogram ('auto' and 'number' only)
    x = x(:);
    if strcmpi(mode, 'edges')
        edges = sort(value(:))';
        return;
    end
    if nargin < 4 || isempty(range)
        lo = min(x); hi = max(x);
    else
        lo = range(1); hi = range(2);
        x = x(x >= lo & x <= hi);
    end
    if lo == hi
        lo = lo - 0.5; hi = hi + 0.5;
    end
    if strcmpi(mode, 'number')
        nb = max(1, round(value));
    else
        n = numel(x);
        wS = (hi - lo) / (log2(n) + 1);                       % Sturges
        wFD = 2 * (pct(x, 75) - pct(x, 25)) * n^(-1/3);       % Freedman-Diaconis
        if wFD > 0, w = min(wFD, wS); else, w = wS; end
        if w > 0, nb = max(1, ceil((hi - lo) / w)); else, nb = 1; end
    end
    edges = linspace(lo, hi, nb + 1);
end

function v = pct(x, q)
% Percentile with linear interpolation (as numpy.percentile)
    s = sort(x);
    n = numel(s);
    pos = 1 + (n - 1) * q / 100;
    k = floor(pos); f = pos - k;
    if k >= n
        v = s(n);
    else
        v = s(k) + f * (s(k + 1) - s(k));
    end
end
