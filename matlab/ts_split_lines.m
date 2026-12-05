function parts = ts_split_lines(lines)
% TS_SPLIT_LINES  Splits text lines into fields. The delimiter (comma, semicolon, tab or |) is
% detected from the first 20 lines; without one, the fields are separated by white space.
    sample = strjoin(lines(1:min(20, numel(lines))), char(10));
    cands = {',', ';', char(9), '|'};
    counts = cellfun(@(d) numel(strfind(sample, d)), cands);
    if max(counts) > 0
        [~, k] = max(counts);
        parts = cellfun(@(s) strsplit(s, cands{k}, 'CollapseDelimiters', false), lines, ...
                        'UniformOutput', false);
    else
        parts = cellfun(@(s) strsplit(strtrim(s)), lines, 'UniformOutput', false);
    end
end
