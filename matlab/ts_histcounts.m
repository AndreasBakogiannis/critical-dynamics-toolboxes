function c = ts_histcounts(x, edges)
% TS_HISTCOUNTS  Counts of X in the bins defined by EDGES, as numpy.histogram: every bin is
% [e_k, e_k+1) except the last one, which also includes its right edge. Values outside the
% edges are not counted. Row vector of length numel(edges)-1.
    edges = edges(:)';
    c = histc(x(:)', edges); %#ok<HISTC>
    if numel(edges) < 2
        c = [];
        return;
    end
    c(end - 1) = c(end - 1) + c(end);
    c = c(1:end - 1);
end
