function test_toolboxes(refFolder)
% TEST_TOOLBOXES  Checks the numerical functions of the MATLAB toolboxes against the results of
% the Python toolboxes (mcf.py, wavelet.py, pna_stsm.py) on the supervisor's example data.
%
%   test_toolboxes                      asks for the folder 'References' (Codes/References)
%   test_toolboxes('C:\...\References') uses the given folder
%
% Every line shows the MATLAB value, the Python value and PASS / FAIL (relative tolerance
% 1e-3 for fitted parameters, 1e-6 for everything else). The fit is checked with both solvers:
% the Curve Fitting Toolbox ('fit', if installed) and the built-in solver.

    if nargin < 1
        refFolder = uigetdir(pwd, 'Select the folder References (with MCF, Wavelet, PNA-STSM)');
        if isequal(refFolder, 0), return; end
    end
    nPass = 0; nFail = 0;
    need = {fullfile('MCF', 'Data', 'M2013008.csv'), fullfile('Wavelet', 'Data', 'CriticalWindow.txt'), ...
            fullfile('PNA-STSM', 'Data', 'tmsSyDy12.for')};
    missing = need(~cellfun(@(f) exist(fullfile(refFolder, f), 'file') == 2, need));
    fprintf('\nFolder: %s\n', refFolder);
    if ~isempty(missing)
        fprintf(2, ['\nThe following files were not found in this folder:\n  %s\n' ...
                    'Select the folder ''References'' itself (the one that contains the folders MCF, ' ...
                    'Wavelet and PNA-STSM).\n'], strjoin(missing, sprintf('\n  ')));
        return;
    end

    fprintf('\n=== 1. Data import ===\n');
    try
        [x, nd, msg] = ts_read_series(fullfile(refFolder, 'MCF', 'Data', 'M2013008.csv'), 6);
        if ~isempty(msg), fprintf(2, '  Read error: %s\n', msg); end
        check('M2013008.csv column 6: number of values', numel(x), 86400, 0);
        check('M2013008.csv column 6: first value', x(1), 475.6, 1e-9);
        check('M2013008.csv column 6: dropped entries', nd, 0, 0);
        x2 = ts_read_series(fullfile(refFolder, 'MCF', 'Data', 'M2013008.DAT'), 9);
        check('M2013008.DAT column 9 = M2013008.csv column 6', double(isequal(x, x2)), 1, 0);
        s = ts_read_series(fullfile(refFolder, 'PNA-STSM', 'Data', 'tmsSyDy12.for'), 1);
        check('tmsSyDy12.for: number of values', numel(s), 120000, 0);
    catch ME
        nFail = nFail + 1;
        fprintf(2, '  ERROR in this section: %s\n', ME.message);
    end

    fprintf('\n=== 2. MCF (CriticalWindow_CW__41MHz_M2013008_9000-2000.txt) ===\n');
    try
        cw = ts_read_series(fullfile(refFolder, 'MCF', 'Data', 'CriticalWindow_CW__41MHz_M2013008_9000-2000.txt'), 1);
        check('number of values', numel(cw), 23000, 0);
        [w, m, sd] = ts_cumulative_stats(cw, 500);
        check('cumulative statistics: number of windows (w = 500)', numel(w), 46, 0);
        check('mean of 1..500', m(1), 460.122799328, 1e-9);
        check('population std of 1..500', sd(1), 7.054673877558867, 1e-9);
        check('population std of 1..N', sd(end), 10.381779565359853, 1e-9);
        c = ts_autocorr(cw, 500);
        check('autocorrelation, lag 1', c(2), 0.54934081, 1e-6);
        check('autocorrelation, lag 10', c(11), 0.53609119, 1e-6);
        check('autocorrelation, lag 100', c(101), 0.48592636, 1e-6);
        check('autocorrelation, lag 500', c(501), 0.43274675, 1e-6);
        L = ts_laminar_lengths(cw, 450, 473);
        [cc, n] = ts_laminar_distribution(L);
        mask = n > 0 & cc <= 40;
        for method = {'auto', 'builtin'}
            f = ts_fit_tpl(cc(mask), n(mask), [], [], [], method{1});
            fprintf('  -- solver: %s\n', f.solver);
            check('phi_0 = 450, phi_l = 473, Lmax = 40: p1', f.p1, 1282.4520705842697, 1e-3);
            check('p2', f.p2, 1.3757805549751398, 1e-3);
            check('p2 standard error', f.p2_err, 0.03647492957849734, 1e-3);
            check('p3', f.p3, 0.020203874932533724, 1e-3);
            check('p3 standard error', f.p3_err, 0.011963274726467644, 1e-3);
            check('R2', f.R2, 0.9975927202762407, 1e-5);
            check('adjusted R2', f.adj_R2, 0.9974589825138096, 1e-5);
            check('RMSE', f.RMSE, 10.760954955076423, 1e-3);
            check('number of points', f.n_points, 39, 0);
        end
    catch ME
        nFail = nFail + 1;
        fprintf(2, '  ERROR in this section: %s\n', ME.message);
    end

    fprintf('\n=== 3. Wavelet (Wavelet/Data/CriticalWindow.txt, column 2) ===\n');
    try
        y = ts_read_series(fullfile(refFolder, 'Wavelet', 'Data', 'CriticalWindow.txt'), 2);
        check('number of values', numel(y), 179000, 0);
        L = ts_laminar_lengths(y, 360, 399);
        check('phi_0 = 360, phi_l = 399: number of laminar lengths', numel(L), 2047, 0);
        check('largest laminar length', max(L), 4651, 0);
        P = ts_laminar_counts(L);
        [~, q] = ts_wavelet_scan(P, 150, 800);
        k = find(q.D == 368);
        check('Q at Delta_max = 368', q.Q(k), 3.623087372819595e-05, 1e-6);
        check('<R> at Delta_max = 368', q.R_mean(k), 0.7570450423724384, 1e-6);
        check('p at Delta_max = 368', ts_solve_p(q.R_mean(k), 368), 1.2766534394865179, 1e-6);
        [~, j] = min(q.Q);
        check('automatic Delta_max (minimum Q in 150-800)', q.D(j), 359, 0);
        check('minimum Q', q.Q(j), 8.567834159933406e-06, 1e-6);
        ci = ts_candidate_dmax(q.Q, 5);
        check('best local minima of Q', double(isequal(q.D(ci)', [359 445 341 421 287])), 1, 0);
    catch ME
        nFail = nFail + 1;
        fprintf(2, '  ERROR in this section: %s\n', ME.message);
    end

    fprintf('\n=== 4. PNA-STSM ===\n');
    try
        files = {'tmsMOSFET (1).txt', 'tmsSyDy12.for'};
        expN = [25001 31173]; expMax = [137 19];
        expP2 = [1.0 1.2205544713]; expP3 = [0 0.1];
        expD = [75 29]; expQ = [0.009739268926906568 0.19913299350604546];
        expR = [0.9643438417026349 0.7508271738545836]; expP = [0.8258939922374413 2.095621602500356];
        for i = 1:2
            fprintf('  -- %s\n', files{i});
            x = ts_read_series(fullfile(refFolder, 'PNA-STSM', 'Data', files{i}), 1);
            u = unique(x);
            if numel(u) == 2, I = 2 * (x == max(u)) - 1; else, I = 2 * (x > median(x)) - 1; end
            Bk = ts_pna_field(I, 1, 10, 1);
            L = ts_pna_lengths(Bk);
            check('number of k-waiting lengths', numel(L), expN(i), 0);
            check('largest k-waiting length', max(L), expMax(i), 0);
            [cc, n] = ts_laminar_distribution(L);
            mask = n > 0 & cc >= 2 & cc <= 40;
            f = ts_fit_tpl(cc(mask) - 1, n(mask), [500 1 0], [100 1 0], [1e5 2 0.1]);
            check('MCF fit (Lmin = 2, Lmax = 40): p2', f.p2, expP2(i), 1e-3);
            check('MCF fit: p3', f.p3, expP3(i), 1e-3);
            Lw = L(L >= 2) - 1;
            Pw = ts_laminar_counts(Lw);
            if max(Lw) >= 300, lo = 150; else, lo = 28; end
            hi = min(800, max(max(Lw), 29));
            [~, q] = ts_wavelet_scan(Pw, lo, hi);
            [~, j] = min(q.Q);
            check('wavelet: automatic Delta_max', q.D(j), expD(i), 0);
            check('wavelet: Q', q.Q(j), expQ(i), 1e-6);
            check('wavelet: <R>', q.R_mean(j), expR(i), 1e-6);
            check('wavelet: p', ts_solve_p(q.R_mean(j), q.D(j)), expP(i), 1e-6);
        end
    catch ME
        nFail = nFail + 1;
        fprintf(2, '  ERROR in this section: %s\n', ME.message);
    end

    fprintf('\n%d PASS, %d FAIL\n', nPass, nFail);

    function check(name, got, expected, relTol)
        if relTol == 0
            ok = isequal(got, expected);
        else
            ok = abs(got - expected) <= relTol * max(abs(expected), 1e-12) + 1e-12;
        end
        if ok, tag = 'PASS'; nPass = nPass + 1; else, tag = 'FAIL'; nFail = nFail + 1; end
        fprintf('  %-4s  %-55s MATLAB = %-14.8g Python = %.8g\n', tag, name, got, expected);
    end
end
