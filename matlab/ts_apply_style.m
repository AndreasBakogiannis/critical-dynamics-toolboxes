function ts_apply_style(ax)
% TS_APPLY_STYLE  Common plot style of the toolboxes (Arial, black axes, ticks outside).
    sc = 1;
    if isappdata(0, 'ts_font_scale'), sc = getappdata(0, 'ts_font_scale'); end
    FONT_NAME = 'Arial'; FS_TICK = round(14 * sc); FS_TITLE = round(16 * sc);
    FS_LABEL = round(16 * sc); FS_LEGEND = round(12 * sc);
    for a = ax(:)'
        % keep the region of the axes (labels inside it), see ts_axes
        try
            p = get(a, 'Parent');
            if isappdata(p, 'ts_outer')
                reg = getappdata(p, 'ts_outer');
                k = find([reg.ax] == a, 1);
                if ~isempty(k)
                    try
                        set(a, 'PositionConstraint', 'outerposition');
                    catch
                        try, set(a, 'ActivePositionProperty', 'outerposition'); catch, end
                    end
                    if ~isequal(get(a, 'Units'), 'normalized'), set(a, 'Units', 'normalized'); end
                    set(a, 'OuterPosition', reg(k).outer);
                end
            end
        catch
        end
        set(a, 'FontName', FONT_NAME, 'FontSize', FS_TICK, 'XColor', 'k', 'YColor', 'k', ...
               'LineWidth', 1.5, 'TickDir', 'out', 'Box', 'off', 'Color', 'w');
        set(get(a, 'Title'), 'FontName', FONT_NAME, 'FontSize', FS_TITLE, 'Color', 'k', 'FontWeight', 'normal');
        set(get(a, 'XLabel'), 'FontName', FONT_NAME, 'FontSize', FS_LABEL, 'Color', 'k');
        set(get(a, 'YLabel'), 'FontName', FONT_NAME, 'FontSize', FS_LABEL, 'Color', 'k');
        try, lg = get(a, 'Legend'); catch, lg = []; end
        if ~isempty(lg)
            set(lg, 'FontName', FONT_NAME, 'FontSize', FS_LEGEND, 'TextColor', 'k', 'EdgeColor', 'k');
        end
    end
end
