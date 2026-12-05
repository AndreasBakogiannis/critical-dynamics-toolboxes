function h = ts_vline(ax, x, style, color, width)
% TS_VLINE  Vertical line at x across the current y limits of the axes.
    if nargin < 3, style = '--'; end
    if nargin < 4, color = 'k'; end
    if nargin < 5, width = 1.5; end
    yl = ylim(ax);
    h = line(ax, [x x], yl, 'LineStyle', style, 'Color', color, 'LineWidth', width);
end
