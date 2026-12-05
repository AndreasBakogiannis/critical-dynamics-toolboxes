function y = ts_tpl(p, x)
% TS_TPL  Truncated power law f(L) = p1 * L^-p2 * exp(-p3 L) (Eq. 4 of Potirakis et al. 2021).
    y = p(1) .* x.^(-p(2)) .* exp(-p(3) .* x);
end
