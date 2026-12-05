function ax = ts_axes(parent, outer)
% TS_AXES  Axes that occupy the region OUTER = [x y w h] (normalized units of PARENT) together
% with their title, labels and tick labels. MATLAB shrinks the plot area so that the labels
% always stay inside this region: plots do not overlap when the window becomes smaller.
    ax = axes('Parent', parent, 'Units', 'normalized', 'OuterPosition', outer);
    try
        set(ax, 'PositionConstraint', 'outerposition');          % R2020a or later
    catch
        try, set(ax, 'ActivePositionProperty', 'outerposition'); catch, end
    end
    % remember the region (cla(ax, 'reset') does not keep it)
    reg = struct('ax', {}, 'outer', {});
    if isappdata(parent, 'ts_outer'), reg = getappdata(parent, 'ts_outer'); end
    reg(end + 1) = struct('ax', ax, 'outer', outer);
    setappdata(parent, 'ts_outer', reg);
end
