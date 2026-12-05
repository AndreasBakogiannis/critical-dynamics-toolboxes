function ts_set_limits(~, ~, axesToSet)
% TS_SET_LIMITS  Dialog to set the x and y limits of one or more axes (empty = unchanged).
    ax1 = axesToSet(1);
    cx = xlim(ax1); cy = ylim(ax1);
    answer = inputdlg({'X Min:', 'X Max:', 'Y Min:', 'Y Max:'}, 'Set Axis Limits', [1 35], ...
                      {num2str(cx(1)), num2str(cx(2)), num2str(cy(1)), num2str(cy(2))});
    if isempty(answer), return; end
    v = str2double(answer);
    for ax = axesToSet(:)'
        if all(~isnan(v(1:2))) && v(1) < v(2), xlim(ax, v(1:2)'); end
        if all(~isnan(v(3:4))) && v(3) < v(4), ylim(ax, v(3:4)'); end
    end
end
