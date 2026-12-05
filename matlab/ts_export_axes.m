function ts_export_axes(axList, fullPath, fmt, dpi)
% TS_EXPORT_AXES  Saves one or more axes (with their legends), keeping their relative layout,
% without dialogs. fmt: 'tif', 'png', 'pdf' or 'fig'; dpi: resolution of images (default 600).
    if nargin < 4, dpi = 600; end
    axList = axList(ishandle(axList));
    if isempty(axList), return; end
    src = ancestor(axList(1), 'figure');
    fTmp = figure('Visible', 'off', 'Color', 'w', 'Units', 'pixels', 'Position', [100 100 1000 750]);
    cleanup = onCleanup(@() close_if(fTmp));
    pos = zeros(numel(axList), 4);
    for k = 1:numel(axList)
        pos(k, :) = getpixelposition(axList(k), true);
    end
    box = [min(pos(:, 1)), min(pos(:, 2)), max(pos(:, 1) + pos(:, 3)), max(pos(:, 2) + pos(:, 4))];
    for k = 1:numel(axList)
        try, lg = get(axList(k), 'Legend'); catch, lg = []; end
        if ~isempty(lg)
            newObjs = copyobj([lg, axList(k)], fTmp);       % a legend is copied with its axes
        else
            newObjs = copyobj(axList(k), fTmp);
        end
        axNew = findobj(newObjs, 'flat', 'Type', 'axes');
        axNew = axNew(1);
        p = pos(k, :);
        nx = 0.12 + 0.83 * (p(1) - box(1)) / (box(3) - box(1));
        ny = 0.12 + 0.80 * (p(2) - box(2)) / (box(4) - box(2));
        nw = 0.83 * p(3) / (box(3) - box(1));
        nh = 0.80 * p(4) / (box(4) - box(2));
        set(axNew, 'Units', 'normalized', 'Position', [nx ny nw nh]);
    end
    r = sprintf('-r%d', dpi);
    switch lower(fmt)
        case {'tif', 'tiff'}, print(fTmp, fullPath, '-dtiff', r);
        case 'png', print(fTmp, fullPath, '-dpng', r);
        case 'pdf', print(fTmp, fullPath, '-dpdf', '-bestfit');
        case 'fig', set(fTmp, 'Visible', 'on'); savefig(fTmp, fullPath);
        otherwise, error('Unknown format %s', fmt);
    end
    if ishandle(src), figure(src); end
end

function close_if(f)
    if ishandle(f), close(f); end
end
