function folder = ts_pick_folder(titleStr)
% TS_PICK_FOLDER  Asks for an output folder (uigetdir, or the name of a new subfolder of the
% current folder where uigetdir is not available). Returns '' when cancelled.
    folder = '';
    try
        f = uigetdir(pwd, titleStr);
        if ~isequal(f, 0), folder = f; end
        return;
    catch
    end
    a = inputdlg('Name of the new folder (in the current folder):', titleStr, [1 50], ...
                 {['results_' datestr(now, 'yyyymmdd_HHMM')]});
    if isempty(a) || isempty(strtrim(a{1})), return; end
    folder = fullfile(pwd, strtrim(a{1}));
    if ~exist(folder, 'dir'), mkdir(folder); end
end
