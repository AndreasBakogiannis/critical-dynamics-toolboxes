function h = ts_draw_hist(ax, edges, counts, faceColor, edgeColor, faceAlpha)
% TS_DRAW_HIST  Draws a histogram from its edges and counts (bins of unequal width allowed).
    if nargin < 4 || isempty(faceColor), faceColor = [0.09 0.635 0.72]; end
    if nargin < 5 || isempty(edgeColor), edgeColor = 'w'; end
    if nargin < 6 || isempty(faceAlpha), faceAlpha = 0.7; end
    e = edges(:)'; c = counts(:)';
    X = [e(1:end-1); e(1:end-1); e(2:end); e(2:end)];
    Y = [zeros(size(c)); c; c; zeros(size(c))];
    if ischar(faceColor) && strcmpi(faceColor, 'none')
        h = patch(ax, X, Y, 'w', 'FaceColor', 'none', 'EdgeColor', edgeColor, 'LineWidth', 1.2);
    else
        h = patch(ax, X, Y, faceColor, 'FaceAlpha', faceAlpha, 'EdgeColor', edgeColor, 'LineWidth', 0.5);
    end
end
