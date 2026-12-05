function ts_font_setup(hFig, phase)
% TS_FONT_SETUP  Font sizes that follow the screen and the window size.
%   ts_font_setup(hFig, 'start'): font size of the controls from the window height (8-11 pt)
%                                 and scale factor of the plot fonts (used by ts_apply_style)
%   ts_font_setup(hFig, 'end')  : the fonts of all controls become proportional to their
%                                 height, so that they shrink and grow with the window
    switch phase
        case 'start'
            % from the height of the window in pixels: ~11 pt at 900 px, at least 8 pt
            old = get(hFig, 'Units'); set(hFig, 'Units', 'pixels');
            pos = get(hFig, 'Position'); set(hFig, 'Units', old);
            fs = max(8, min(11, round(pos(4) / 82)));
            set(hFig, 'DefaultUicontrolFontSize', fs);
            setappdata(0, 'ts_font_scale', max(0.7, min(1, pos(4) / 900)));
        case 'end'
            try
                set(findobj(hFig, 'Type', 'uicontrol'), 'FontUnits', 'normalized');
            catch
            end
    end
end
