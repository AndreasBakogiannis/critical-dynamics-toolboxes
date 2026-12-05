function ts_resize(hFig)
% TS_RESIZE  Called when the window changes size: the fonts of all plots follow the height of
% the window (scale 0.6-1 of the normal sizes) and the plots keep their regions.
    try
        old = get(hFig, 'Units'); set(hFig, 'Units', 'pixels');
        pos = get(hFig, 'Position'); set(hFig, 'Units', old);
        setappdata(0, 'ts_font_scale', max(0.6, min(1, pos(4) / 900)));
        ax = findobj(hFig, 'Type', 'axes');
        for a = ax(:)'
            ts_apply_style(a);
        end
    catch
    end
end
