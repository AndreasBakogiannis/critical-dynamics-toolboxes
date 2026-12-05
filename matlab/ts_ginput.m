function [x, y] = ts_ginput(ax, n)
% TS_GINPUT  N mouse clicks on the axes AX. Returns empty x and y when the selection is cancelled
% (Esc or Enter before N clicks, or the figure is closed).
    x = []; y = [];
    try
        fig = ancestor(ax, 'figure');
        figure(fig);
        axes(ax); %#ok<MAXES>
        set(fig, 'Pointer', 'crosshair');
        [x, y] = ginput(n);
    catch
        x = []; y = [];
    end
    if numel(x) < n
        x = []; y = [];
    end
end
