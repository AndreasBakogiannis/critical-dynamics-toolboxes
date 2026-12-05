function h = ts_hline(ax, y, style, color, width)
% TS_HLINE  Horizontal line at y across the current x limits of the axes.
    if nargin < 3, style = '--'; end
    if nargin < 4, color = 'k'; end
    if nargin < 5, width = 1.5; end
    xl = xlim(ax);
    h = line(ax, xl, [y y], 'LineStyle', style, 'Color', color, 'LineWidth', width);
end
