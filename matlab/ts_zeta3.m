function z = ts_zeta3()
% TS_ZETA3  Approximation of zeta(3) by the Euler product over the first 168 prime numbers
% (as the reference Fortran program primenew.for and pna_stsm.py).
    pr = primes(1000);            % exactly the 168 primes below 1000
    pr = double(pr(1:168));
    z = prod(pr.^3 ./ (pr.^3 - 1));
end
