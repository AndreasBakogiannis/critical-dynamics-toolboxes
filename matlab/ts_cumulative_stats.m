function [wins, means, stds] = ts_cumulative_stats(sec, w)
% TS_CUMULATIVE_STATS  Mean and standard deviation over the nested windows 1..w, 1..2w, ...,
% and a last window 1..N (the whole critical window), as render_statistics_tab() of ts_common.py.
% The standard deviation is the population one (normalised by the number of values, ddof = 0).
    sec = sec(:);
    N = numel(sec);
    wins = (w:w:N)';
    if isempty(wins) || wins(end) ~= N
        wins = [wins; N];
    end
    mu = mean(sec);
    c = sec - mu;                        % centred values (no loss of precision)
    cs = cumsum(c);
    cs2 = cumsum(c.^2);
    m_c = cs(wins) ./ wins;
    means = m_c + mu;
    stds = sqrt(max(cs2(wins) ./ wins - m_c.^2, 0));
end
