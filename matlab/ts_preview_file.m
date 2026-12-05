function [tab, colNames] = ts_preview_file(filePath, nRows)
% TS_PREVIEW_FILE  The first NROWS non-empty lines of a data file split into columns, for the
% preview table, and the names of the columns ('1', '2: 41MHz', ...; a non-numeric first row is
% taken as the header).
    if nargin < 2, nRows = 10; end
    lines = {};
    fid = fopen(filePath, 'r');
    if fid < 0, error('Cannot open %s', filePath); end
    while numel(lines) < nRows + 1
        s = fgetl(fid);
        if ~ischar(s), break; end
        if ~isempty(strtrim(s)), lines{end + 1} = s; end %#ok<AGROW>
    end
    fclose(fid);
    if isempty(lines)
        tab = cell(0, 1); colNames = {'1'};
        return;
    end
    parts = ts_split_lines(lines);
    nCols = max(cellfun(@numel, parts));
    tab = repmat({''}, numel(parts), nCols);
    for i = 1:numel(parts)
        p = regexprep(strtrim(parts{i}), '^"(.*)"$', '$1');
        tab(i, 1:numel(p)) = p;
    end
    header = all(cellfun(@(t) isempty(t) || isnan(str2double(t)), tab(1, :))) && ...
             any(~cellfun(@isempty, tab(1, :)));
    colNames = cell(1, nCols);
    for j = 1:nCols
        if header && ~isempty(tab{1, j})
            colNames{j} = sprintf('%d: %s', j, tab{1, j});
        else
            colNames{j} = sprintf('%d', j);
        end
    end
    tab = tab(1:min(nRows, size(tab, 1)), :);
end
