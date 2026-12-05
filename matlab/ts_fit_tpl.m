function r = ts_fit_tpl(x, y, p0, lb, ub, method)
% TS_FIT_TPL  Unweighted non-linear least-squares fit of f(L) = p1 * L^-p2 * exp(-p3 L),
% as fit_truncated_power_law() of ts_common.py (scipy.optimize.curve_fit).
%   r = ts_fit_tpl(x, y)                      default start point and bounds of the MCF tool:
%                                             p0 = [max(y) 1.33 0.01], lb = [0 0 -1], ub = [Inf 5 1]
%   r = ts_fit_tpl(x, y, p0, lb, ub)          user start point and bounds (PNA-STSM tool)
%   r = ts_fit_tpl(..., method)               'auto' (default): Curve Fitting Toolbox 'fit' if
%                                             available, otherwise the built-in solver;
%                                             'builtin': always the built-in solver.
% Returns a struct with p1, p2, p3, p1_err, p2_err, p3_err, R2, adj_R2, RMSE, SSE, n_points,
% at_bound (cell array of the parameter names that sit on a bound) and solver.
% Standard errors are computed as in curve_fit: cov = inv(J'J) * SSE / (n - 3), with the
% Jacobian J of the model at the optimum.

    x = double(x(:)); y = double(y(:));
    if nargin < 3 || isempty(p0), p0 = [max(y), 1.33, 0.01]; end
    if nargin < 4 || isempty(lb), lb = [0, 0, -1]; end
    if nargin < 5 || isempty(ub), ub = [Inf, 5, 1]; end
    if nargin < 6 || isempty(method), method = 'auto'; end
    p0 = double(p0(:))'; lb = double(lb(:))'; ub = double(ub(:))';
    p0 = min(max(p0, lb), ub);

    useFit = strcmpi(method, 'auto') && exist('fit', 'file') == 2 && exist('fittype', 'file') == 2;
    p = [];
    if useFit
        try
            ft = fittype('p1*x^(-p2)*exp(-p3*x)', 'dependent', 'y', 'independent', 'x', ...
                         'coefficients', {'p1', 'p2', 'p3'});
            opts = fitoptions(ft);
            opts.StartPoint = p0; opts.Lower = lb; opts.Upper = ub;
            opts.TolFun = 1e-12; opts.TolX = 1e-12;
            opts.MaxIter = 10000; opts.MaxFunEvals = 30000;
            fo = fit(x, y, ft, opts);
            p = [fo.p1, fo.p2, fo.p3];
            r.solver = 'Curve Fitting Toolbox (fit)';
        catch
            p = [];
        end
    end
    if isempty(p)
        p = lm_bounded(x, y, p0, lb, ub);
        r.solver = 'built-in Levenberg-Marquardt';
    end

    n = numel(x); k = 3;
    res = y - ts_tpl(p, x);
    sse = sum(res.^2);
    sst = sum((y - mean(y)).^2);
    if sst > 0, R2 = 1 - sse / sst; else, R2 = 0; end
    dfe = n - k;
    J = jac(p, x);
    if dfe > 0
        cov = pinv(J' * J) * sse / dfe;
        perr = sqrt(abs(diag(cov)))';
        adjR2 = 1 - (1 - R2) * (n - 1) / dfe;
        rmse = sqrt(sse / dfe);
    else
        perr = [Inf Inf Inf]; adjR2 = NaN; rmse = NaN;
    end
    names = {'p1', 'p2', 'p3'};
    onB = false(1, 3);
    for i = 1:3
        onB(i) = abs(p(i) - lb(i)) <= 1e-8 + 1e-5 * abs(lb(i)) || ...
                 (isfinite(ub(i)) && abs(p(i) - ub(i)) <= 1e-8 + 1e-5 * abs(ub(i)));
    end
    r.p1 = p(1); r.p2 = p(2); r.p3 = p(3);
    r.p1_err = perr(1); r.p2_err = perr(2); r.p3_err = perr(3);
    r.R2 = R2; r.adj_R2 = adjR2; r.RMSE = rmse; r.SSE = sse; r.n_points = n;
    r.at_bound = names(onB);
end

function J = jac(p, x)
% Jacobian of the model with respect to p1, p2, p3
    f0 = x.^(-p(2)) .* exp(-p(3) .* x);
    J = [f0, -p(1) .* log(x) .* f0, -p(1) .* x .* f0];
end

function p = lm_bounded(x, y, p, lb, ub)
% Levenberg-Marquardt with the parameters projected on the bounds (no toolbox needed)
    f = @(q) sum((y - ts_tpl(q, x)).^2);
    s = f(p); mu = 1e-3;
    for it = 1:20000
        r = y - ts_tpl(p, x);
        J = jac(p, x);
        A = J' * J; g = J' * r;
        improved = false;
        while mu < 1e20
            dp = (A + mu * diag(max(diag(A), 1e-12))) \ g;
            pn = min(max(p + dp', lb), ub);
            sn = f(pn);
            if isfinite(sn) && sn < s
                improved = true;
                break;
            end
            mu = mu * 4;
        end
        if ~improved
            break;
        end
        step = max(abs(pn - p) ./ max(abs(p), 1e-12));
        ds = (s - sn) / max(s, realmin);
        p = pn; s = sn; mu = max(mu / 3, 1e-15);
        if step < 1e-13 || ds < 1e-15
            break;
        end
    end
end
