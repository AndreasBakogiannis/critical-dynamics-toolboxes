function ts_save_axes(~, ~, axToSave)
% TS_SAVE_AXES  Asks for a file name and saves one or more axes (with their legends) as a
% 600 dpi TIFF or PNG, a PDF or a MATLAB .fig file (see ts_export_axes).
    [file, path, indx] = uiputfile({'*.tif', 'TIFF image (600 dpi)'; '*.png', 'PNG image (600 dpi)'; ...
                                    '*.pdf', 'PDF (vector)'; '*.fig', 'MATLAB figure (*.fig)'}, 'Save Plot');
    if isequal(file, 0), return; end
    fmts = {'tif', 'png', 'pdf', 'fig'};
    if isempty(indx) || indx < 1, indx = 2; end
    ts_export_axes(axToSave, fullfile(path, file), fmts{indx});
    msgbox(['Saved to ' file], 'Saved');
end
