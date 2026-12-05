function c = ts_classify_Q(Q, qThr)
% TS_CLASSIFY_Q  Power-law criterion on Q_lambda (paper, Sect. 2.2.2; threshold set by the user,
% default 9e-4).
    if nargin < 2, qThr = 9e-4; end
    if ~isfinite(Q)
        c = 'undefined';
    elseif Q < qThr
        c = 'power law';
    elseif Q < 1e-2
        c = 'close to power law';
    else
        c = 'no power law';
    end
end
