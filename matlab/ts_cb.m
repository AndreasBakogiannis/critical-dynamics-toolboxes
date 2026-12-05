function f = ts_cb(fn, varargin)
% TS_CB  Wraps a callback FN(src, evt, varargin{:}) so that while it runs the figure shows a busy
% pointer and "Working..." in its status bar, and any error is shown in an error dialog
% (instead of only in the Command Window).
    f = @(src, evt) run_cb(fn, src, evt, varargin{:});
end

function run_cb(fn, src, evt, varargin)
    fig = ancestor(src, 'figure');
    st = findobj(fig, 'Tag', 'ts_statusbar');
    old = '';
    if ~isempty(st)
        old = get(st, 'String');
        set(st, 'String', 'Working...', 'ForegroundColor', [0.8 0.4 0]);
    end
    if ~isempty(fig), set(fig, 'Pointer', 'watch'); end
    drawnow;
    try
        fn(src, evt, varargin{:});
    catch ME
        errordlg(sprintf('%s', ME.message), 'Error');
    end
    if ~isempty(fig) && ishandle(fig), set(fig, 'Pointer', 'arrow'); end
    if ~isempty(st) && ishandle(st) && strcmp(get(st, 'String'), 'Working...')
        set(st, 'String', old, 'ForegroundColor', [0 0 0]);
    end
end
