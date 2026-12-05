function ts_log_ticks(ax, whichAxes)
% TS_LOG_TICKS  Logarithmic ticks with labels only at the powers of ten (1, 10, 100, ...).
%   whichAxes: 'xy' (default), 'x' or 'y'
    if nargin < 2, whichAxes = 'xy'; end
    vals = []; labs = {};
    for k = 0:6
        for m = 1:9
            vals(end + 1) = m * 10^k; %#ok<AGROW>
            if m == 1, labs{end + 1} = num2str(10^k); else, labs{end + 1} = ''; end %#ok<AGROW>
        end
    end
    if any(whichAxes == 'x')
        set(ax, 'XTick', vals, 'XTickLabel', labs, 'XMinorTick', 'off');
    end
    if any(whichAxes == 'y')
        set(ax, 'YTick', vals, 'YTickLabel', labs, 'YMinorTick', 'off');
    end
end
