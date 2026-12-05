function [x, nDropped, msg] = ts_read_series(filePath, col)
% TS_READ_SERIES  Reads column COL (1 = first column) of a data file as a column vector.
%   [x, nDropped, msg] = ts_read_series(filePath, col)
%   Same logic as parse_uploaded_file() of ts_common.py:
%   1. Files that are not .csv are first read as a plain numeric matrix (like numpy.loadtxt).
%      A file with a single column is returned whole (COL is ignored).
%   2. Otherwise the file is read as text: the delimiter (comma, semicolon, tab or white
%      space) is detected, a non-numeric first value in the column is taken as a header,
%      and every other non-numeric entry (empty cell, text) is removed and counted.
%   nDropped = number of removed non-numeric entries; msg = '' or an error message.

    x = []; nDropped = 0; msg = '';
    [~, ~, ext] = fileparts(filePath);

    % --- 1. Plain numeric file (as numpy.loadtxt) ---
    if ~strcmpi(ext, '.csv')
        try
            M = load(filePath, '-ascii');
            if isnumeric(M) && ~isempty(M)
                if size(M, 2) == 1 || size(M, 1) == 1
                    x = M(:);
                    return;
                end
                if col > size(M, 2)
                    msg = sprintf('Column %d does not exist (the file has %d columns).', col, size(M, 2));
                    return;
                end
                x = M(:, col);
                return;
            end
        catch
            % not a plain numeric file: continue with the text reader
        end
    end

    % --- 2. Text reader with delimiter detection ---
    try
        txt = fileread(filePath);
    catch ME
        msg = ['Failed to read the file: ' ME.message];
        return;
    end
    lines = regexp(txt, '\r\n|\n|\r', 'split');
    lines = lines(~cellfun(@(s) isempty(strtrim(s)), lines));     % blank lines are skipped
    if isempty(lines)
        msg = 'The file is empty.';
        return;
    end
    parts = ts_split_lines(lines);
    nCols = max(cellfun(@numel, parts));
    if col > nCols
        msg = sprintf('Column %d does not exist (the file has %d columns).', col, nCols);
        return;
    end
    tok = cell(numel(parts), 1);
    for i = 1:numel(parts)
        p = parts{i};
        if numel(p) >= col
            tok{i} = regexprep(strtrim(p{col}), '^"(.*)"$', '$1');
        else
            tok{i} = '';
        end
    end
    vals = str2double(tok);
    % A non-numeric first value is a header row (not counted as a dropped entry)
    if ~isempty(tok{1}) && isnan(vals(1))
        vals = vals(2:end);
    end
    bad = isnan(vals);
    nDropped = sum(bad);
    x = vals(~bad);
    x = x(:);
    if isempty(x)
        msg = 'The selected column contains no numeric values.';
    end
end
