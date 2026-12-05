function ts_window(hFig, action)
% TS_WINDOW  Size of the application window.
%   ts_window(hFig, 'init')    initial size that fits the screen (at most 1500 x 900 pixels),
%                              centred; in MATLAB Online the window is docked
    switch action
        case 'init'
            scr = screen_px();
            w = min(round(scr(3) * 0.9), 1500);
            h = min(round(scr(4) * 0.82), 900);
            set(hFig, 'Units', 'pixels', 'Position', [scr(1) + round((scr(3) - w) / 2), ...
                scr(2) + round((scr(4) - h) / 2), w, h]);
            if is_online()
                try, set(hFig, 'WindowStyle', 'docked'); catch, end
            end
    end
end

function scr = screen_px()
% Size of the screen in pixels (the one with the mouse pointer, for several monitors)
    old = get(0, 'Units');
    set(0, 'Units', 'pixels');
    scr = get(0, 'ScreenSize');
    try
        mp = get(0, 'MonitorPositions');
        pt = get(0, 'PointerLocation');
        for k = 1:size(mp, 1)
            if pt(1) >= mp(k, 1) && pt(1) < mp(k, 1) + mp(k, 3) && pt(2) >= mp(k, 2) && pt(2) < mp(k, 2) + mp(k, 4)
                scr = mp(k, :);
                break;
            end
        end
    catch
    end
    set(0, 'Units', old);
    if scr(3) < 400 || scr(4) < 300, scr = [1 1 1280 800]; end
end

function tf = is_online()
% True when running in MATLAB Online
    tf = false;
    try
        tf = matlab.internal.environment.context.isMATLABOnline;
    catch
        try
            tf = ~isempty(getenv('MW_MATLAB_ONLINE')) || strcmpi(getenv('MATLAB_ONLINE'), 'true');
        catch
        end
    end
end
