function api = ts_wavelet_panel(parent, getInput, onChange)
% TS_WAVELET_PANEL  Complete wavelet-based analysis of a laminar-length distribution, built in
% the container PARENT (a tab or a panel). The MATLAB counterpart of render_wavelet_analysis()
% of ts_wavelet.py, shared by Wavelet.m and PNA_STSM.m.
%
% getInput is a function handle that returns a struct with the fields
%   P            distribution: P(i+1) = number of lengths equal to i (ts_laminar_counts)
%   meta         struct with file, column, first, last, n (written in the results file)
%   header_extra cell array of extra header lines (each starting with '# ')
%   drawPanelA   function handle @(ax) that draws panel A (distribution of the values)
%   default_lo, default_hi   default search range of Delta_max
%   file_tag     prefix of the names of the results files
%   info         one line shown above the results (optional)
% or throws an error with a message for the user.
% onChange (optional) is called after every run, so that the application can update its guidance.
%
% Returns api, a struct of function handles for the application:
%   api.markStale()        the input changed: mark the results as out of date
%   api.reset()            new data: clear the results and the automatic search range
%   api.setRunEnabled(tf)  enable / disable the 'Run' button
%   api.hasResults(), api.isStale()
%   api.exportTo(folder)   write the results TXT, the scan CSV and the figure (PNG) to a folder
%   api.getSettings(), api.setSettings(s)   settings of the panel (for the settings file)
%
% Steps (Contoyiannis et al., Front. Complex Syst. 2025, Sect. 2.2.2):
%   1. lambda(Delta) (Eq. 10) and Q_lambda (Eq. 12, last ten values) -> Delta_max
%      (automatic: minimum of Q in the search range, or chosen by the user);
%   2. <R> (Eq. 11) over the last ten values;
%   3. exponent p from <R> for a pure power law f(i) = c i^-p.

    N_LAST = 10;
    LO_MIN = 2 * N_LAST + 8;          % Delta > 8 for every one of the last ten values
    BLUE = [0.12 0.25 0.75];

    if nargin < 3, onChange = []; end
    S = struct('in', [], 'scales', [], 'qtab', [], 'prm', [], 'cand', [], 'dAuto', [], 'res', [], ...
               'stale', false, 'userRange', false);

    %% --- Controls ---
    uicontrol(parent, 'Style', 'text', 'String', 'Search Delta_max from:', 'Units', 'normalized', ...
              'Position', [0.01 0.935 0.11 0.035], 'HorizontalAlignment', 'right');
    hLo = uicontrol(parent, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.125 0.94 0.05 0.04], 'Callback', @cb_range_typed, 'TooltipString', ...
              'Delta_max is searched in the tail of the distribution (usually above 150). Empty = default.');
    uicontrol(parent, 'Style', 'text', 'String', 'to:', 'Units', 'normalized', ...
              'Position', [0.18 0.935 0.02 0.035], 'HorizontalAlignment', 'right');
    hHi = uicontrol(parent, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.205 0.94 0.05 0.04], 'Callback', @cb_range_typed, 'TooltipString', ...
              'The supervisor''s example uses scales up to ~800. Empty = default.');
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Defaults', 'Units', 'normalized', ...
              'Position', [0.26 0.94 0.05 0.04], 'Callback', ts_cb(@cb_defaults), 'TooltipString', ...
              'Use the default search range for the current data (recomputed at every run).');
    uicontrol(parent, 'Style', 'text', 'String', 'Power-law threshold for Q:', 'Units', 'normalized', ...
              'Position', [0.315 0.935 0.11 0.035], 'HorizontalAlignment', 'right');
    hThr = uicontrol(parent, 'Style', 'edit', 'String', '9e-4', 'Units', 'normalized', ...
              'Position', [0.43 0.94 0.05 0.04], 'TooltipString', ...
              'Q < 9e-4 (supervisor); the paper uses Q < order(1e-3).');
    hRun = uicontrol(parent, 'Style', 'pushbutton', 'String', 'Run wavelet analysis', 'Units', 'normalized', ...
              'Position', [0.49 0.935 0.13 0.05], 'BackgroundColor', [0.6 1 0.6], 'FontWeight', 'bold', ...
              'Callback', ts_cb(@cb_run));
    hStale = uicontrol(parent, 'Style', 'text', 'String', 'Results out of date: the input changed, run again.', ...
              'Units', 'normalized', 'Position', [0.63 0.935 0.36 0.04], 'HorizontalAlignment', 'left', ...
              'ForegroundColor', [0.85 0 0], 'FontWeight', 'bold', 'Visible', 'off');

    uicontrol(parent, 'Style', 'text', 'String', 'Delta_max:', 'Units', 'normalized', ...
              'Position', [0.01 0.875 0.06 0.035], 'HorizontalAlignment', 'right');
    hMode = uicontrol(parent, 'Style', 'popupmenu', 'String', {'Automatic (minimum Q)', 'Manual'}, ...
              'Units', 'normalized', 'Position', [0.075 0.88 0.13 0.04], 'Callback', ts_cb(@cb_mode));
    hDmax = uicontrol(parent, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.21 0.88 0.05 0.04], 'Enable', 'off', 'Callback', ts_cb(@cb_apply));
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Apply', 'Units', 'normalized', ...
              'Position', [0.265 0.88 0.05 0.04], 'Callback', ts_cb(@cb_apply));
    hGuide = uicontrol(parent, 'Style', 'checkbox', 'String', 'Guide line ~L^-p on panel B (not a fit)', ...
              'Value', 1, 'Units', 'normalized', 'Position', [0.325 0.88 0.2 0.04], 'Callback', ts_cb(@cb_apply));
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Diagnostics (Q, lambda, R)', 'Units', 'normalized', ...
              'Position', [0.53 0.88 0.12 0.04], 'Callback', ts_cb(@cb_diagnostics));
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Save figure', 'Units', 'normalized', ...
              'Position', [0.66 0.88 0.08 0.04], 'Callback', ts_cb(@cb_save_fig));
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Save results (TXT)', 'Units', 'normalized', ...
              'Position', [0.75 0.88 0.11 0.04], 'Callback', ts_cb(@cb_save_txt));
    uicontrol(parent, 'Style', 'pushbutton', 'String', 'Save full scan (CSV)', 'Units', 'normalized', ...
              'Position', [0.87 0.88 0.12 0.04], 'Callback', ts_cb(@cb_save_csv));

    %% --- Figure (as Figure 4 of Contoyiannis et al. 2025) ---
    axA = ts_axes(parent, [0 0.43 0.33 0.42]);
    axB = ts_axes(parent, [0.33 0.43 0.32 0.42]);
    axC = ts_axes(parent, [0 0 0.33 0.42]);
    axD = ts_axes(parent, [0.33 0 0.32 0.42]);
    allAx = [axA axB axC axD];
    for a = allAx, ts_apply_style(a); end

    %% --- Results ---
    hInfo = uicontrol(parent, 'Style', 'listbox', 'String', {'Run the wavelet analysis.'}, ...
              'Units', 'normalized', 'Position', [0.66 0.42 0.33 0.43], 'FontSize', 11, 'Max', 2);
    uicontrol(parent, 'Style', 'text', 'String', 'Best local minima of Q (stability of p):', ...
              'Units', 'normalized', 'Position', [0.66 0.37 0.33 0.03], 'HorizontalAlignment', 'left', ...
              'FontWeight', 'bold');
    hCand = uitable(parent, 'Units', 'normalized', 'Position', [0.66 0.07 0.33 0.30], ...
              'ColumnName', {'Delta_max', 'Q', '<R>', 'p'}, 'Data', cell(0, 4));

    api = struct('markStale', @mark_stale, 'reset', @reset_panel, 'setRunEnabled', @set_run_enabled, ...
                 'hasResults', @has_results, 'isStale', @is_stale, 'exportTo', @export_to, ...
                 'getSettings', @get_settings, 'setSettings', @set_settings);

    %% --- Callbacks ---
    function cb_range_typed(~, ~)
        S.userRange = ~(isempty(strtrim(get(hLo, 'String'))) && isempty(strtrim(get(hHi, 'String'))));
    end

    function cb_defaults(~, ~)
        S.userRange = false;
        set(hLo, 'String', ''); set(hHi, 'String', '');
        if ~isempty(S.in)
            set(hLo, 'String', num2str(max(LO_MIN, S.in.default_lo)));
            set(hHi, 'String', num2str(max(LO_MIN + 1, S.in.default_hi)));
        end
    end

    function mark_stale()
        if ~isempty(S.res)
            S.stale = true;
            set(hStale, 'Visible', 'on');
        end
        if ~S.userRange
            set(hLo, 'String', ''); set(hHi, 'String', '');       % recomputed at the next run
        end
    end

    function reset_panel()
        S.in = []; S.scales = []; S.qtab = []; S.cand = []; S.dAuto = []; S.res = []; S.stale = false;
        S.userRange = false;
        set(hLo, 'String', ''); set(hHi, 'String', ''); set(hDmax, 'String', '');
        set(hStale, 'Visible', 'off');
        set(hInfo, 'String', {'Run the wavelet analysis.'}, 'Value', 1);
        set(hCand, 'Data', cell(0, 4));
        for a = allAx, cla(a, 'reset'); ts_apply_style(a); end
    end

    function tf = has_results()
        tf = ~isempty(S.res);
    end

    function tf = is_stale()
        tf = S.stale;
    end

    function set_run_enabled(tf)
        if tf, set(hRun, 'Enable', 'on'); else, set(hRun, 'Enable', 'off'); end
    end

    function st = get_settings()
        st = struct('lo', get(hLo, 'String'), 'hi', get(hHi, 'String'), 'userRange', S.userRange, ...
                    'thr', get(hThr, 'String'), 'mode', get(hMode, 'Value'), 'dmax', get(hDmax, 'String'), ...
                    'guide', get(hGuide, 'Value'));
    end

    function set_settings(st)
        if isempty(st), return; end
        set(hLo, 'String', st.lo); set(hHi, 'String', st.hi); S.userRange = st.userRange;
        set(hThr, 'String', st.thr); set(hMode, 'Value', st.mode); set(hDmax, 'String', st.dmax);
        set(hGuide, 'Value', st.guide);
        if st.mode == 2, set(hDmax, 'Enable', 'on'); else, set(hDmax, 'Enable', 'off'); end
    end

    function files = export_to(folder)
        files = {};
        if isempty(S.res), return; end
        f1 = [S.in.file_tag '_results.txt']; write_txt(fullfile(folder, f1));
        f2 = [S.in.file_tag '_scan.csv']; write_csv(fullfile(folder, f2));
        f3 = [S.in.file_tag '_figure.png']; ts_export_axes(allAx, fullfile(folder, f3), 'png', 300);
        files = {f1, f2, f3};
    end
    function cb_run(~, ~)
        try
            S.in = getInput();
        catch ME
            errordlg(ME.message, 'Wavelet analysis');
            return;
        end
        P = S.in.P;
        if ~any(P(2:end))
            errordlg('The distribution is empty.', 'Wavelet analysis');
            return;
        end
        lo = str2double(get(hLo, 'String'));
        hi = str2double(get(hHi, 'String'));
        if ~S.userRange || isnan(lo), lo = max(LO_MIN, S.in.default_lo); set(hLo, 'String', num2str(lo)); end
        if ~S.userRange || isnan(hi), hi = max(LO_MIN + 1, S.in.default_hi); set(hHi, 'String', num2str(hi)); end
        thr = str2double(get(hThr, 'String'));
        if isnan(thr) || thr <= 0, thr = 9e-4; set(hThr, 'String', '9e-4'); end
        lo = round(lo); hi = round(hi);
        if lo < LO_MIN
            errordlg(sprintf('The search range must start at %d or above.', LO_MIN), 'Wavelet analysis');
            return;
        end
        if lo >= hi
            errordlg('The start of the search range must be smaller than its end.', 'Wavelet analysis');
            return;
        end
        [S.scales, S.qtab] = ts_wavelet_scan(P, lo, hi, N_LAST);
        if all(isnan(S.qtab.Q))
            errordlg('Q could not be computed in this range (zero denominators). Try other limits.', ...
                     'Wavelet analysis');
            S.qtab = [];
            return;
        end
        S.prm = struct('lo', lo, 'hi', hi, 'thr', thr);
        idx = ts_candidate_dmax(S.qtab.Q, 5);
        pc = zeros(numel(idx), 1);
        for k = 1:numel(idx)
            pc(k) = ts_solve_p(S.qtab.R_mean(idx(k)), S.qtab.D(idx(k)));
        end
        S.cand = struct('D', S.qtab.D(idx), 'Q', S.qtab.Q(idx), 'R_mean', S.qtab.R_mean(idx), 'p', pc);
        [~, iMin] = min(S.qtab.Q);                       % first minimum, as pandas idxmin
        S.dAuto = S.qtab.D(iMin);
        tab = cell(numel(idx), 4);
        for k = 1:numel(idx)
            tab(k, :) = {S.cand.D(k), sprintf('%.2e', S.cand.Q(k)), sprintf('%.4f', S.cand.R_mean(k)), ...
                         sprintf('%.3f', S.cand.p(k))};
        end
        set(hCand, 'Data', tab);
        if get(hMode, 'Value') == 1 || isnan(str2double(get(hDmax, 'String')))
            set(hDmax, 'String', num2str(S.dAuto));
        end
        S.stale = false;
        set(hStale, 'Visible', 'off');
        update_results();
        if ~isempty(onChange), onChange(); end
    end

    function cb_mode(~, ~)
        if get(hMode, 'Value') == 2
            set(hDmax, 'Enable', 'on');
        else
            set(hDmax, 'Enable', 'off');
            if ~isempty(S.dAuto), set(hDmax, 'String', num2str(S.dAuto)); end
        end
        if ~isempty(S.qtab), update_results(); end
    end

    function cb_apply(~, ~)
        if ~isempty(S.qtab), update_results(); end
    end

    function update_results()
        if get(hMode, 'Value') == 2
            d = round(str2double(get(hDmax, 'String')));
            if isnan(d) || d < S.prm.lo || d > S.prm.hi
                errordlg(sprintf('Delta_max must lie in the search range %d-%d.', S.prm.lo, S.prm.hi), ...
                         'Wavelet analysis');
                return;
            end
        else
            d = S.dAuto;
        end
        set(hDmax, 'String', num2str(d));
        k = find(S.qtab.D == d, 1);
        Q = S.qtab.Q(k); Rm = S.qtab.R_mean(k);
        p = ts_solve_p(Rm, d);                                  % step 4
        sel = S.scales.N > d - N_LAST & S.scales.N <= d;
        last = struct('N', S.scales.N(sel), 'lambda', S.scales.lambda(sel), 'R', S.scales.R(sel));
        P = S.in.P;
        Lp = find(P(2:end) > 0);                                % lengths present (L >= 1)
        lmaxObs = max(Lp);
        qc = ts_classify_Q(Q, S.prm.thr); pcl = ts_classify_p(p);
        S.res = struct('d', d, 'Q', Q, 'R_mean', Rm, 'p', p, 'last', last, 'qc', qc, 'pc', pcl, ...
                       'n_lengths', sum(P(2:end)), 'lmax', lmaxObs);

        % Messages (as the Python tool)
        msg = {};
        if isfield(S.in, 'info') && ~isempty(S.in.info), msg{end + 1} = S.in.info; end
        msg{end + 1} = sprintf('Delta_max = %d   (%s; automatic = %d)', d, ...
                               ternary(d == S.dAuto, 'automatic', 'manual'), S.dAuto);
        msg{end + 1} = sprintf('Q = %.2e     <R> = %.4f     p = %.3f', Q, Rm, p);
        switch qc
            case 'power law'
                msg{end + 1} = sprintf('Q = %.2e < %.0e: the distribution is a power law.', Q, S.prm.thr);
                msg{end + 1} = sprintf('Exponent p = %.2f: %s.', p, pcl);
            case 'close to power law'
                msg{end + 1} = sprintf('Q = %.2e: close to a power law (1e-3 < Q < 1e-2).', Q);
                msg{end + 1} = 'The paper suggests a truncated test function g(i) = c i^-p e^-qi;';
                msg{end + 1} = sprintf('the exponent p = %.2f shown assumes a pure power law.', p);
            case 'no power law'
                msg{end + 1} = sprintf('Q = %.2e: no power-law behavior (Q > 1e-2).', Q);
            otherwise
                msg{end + 1} = 'Q is undefined for this Delta_max (zero denominators).';
        end
        if ~isfinite(p)
            msg{end + 1} = 'WARNING: <R> is outside the values a pure power law with 0.3 <= p <= 3 can give.';
        end
        if lmaxObs < d
            msg{end + 1} = sprintf('WARNING: Delta_max = %d is larger than the largest length (%d).', d, lmaxObs);
        end
        msg{end + 1} = '';
        msg{end + 1} = 'Last ten values:   Delta    lambda       R';
        for i = 1:numel(last.N)
            msg{end + 1} = sprintf('                   %5d   %.6f   %.6f', last.N(i), last.lambda(i), last.R(i)); %#ok<AGROW>
        end
        set(hInfo, 'String', msg, 'Value', 1);
        draw_figure();
    end

    function draw_figure()
        r = S.res; P = S.in.P;
        % (A) distribution of the values
        cla(axA, 'reset'); hold(axA, 'on');
        try
            S.in.drawPanelA(axA);
        catch
        end
        hold(axA, 'off');
        % (B) laminar-length distribution at all scales (log-log)
        cla(axB, 'reset');
        L = find(P(2:end) > 0);
        loglog(axB, L, P(L + 1), 'o', 'MarkerFaceColor', BLUE, 'MarkerEdgeColor', 'k', 'MarkerSize', 5);
        if get(hGuide, 'Value') && isfinite(r.p)
            sel = L(L <= r.d);
            if ~isempty(sel)
                logc = mean(log(P(sel + 1)) + r.p * log(sel));
                xg = [1 r.d];
                hold(axB, 'on');
                loglog(axB, xg, exp(logc) * xg.^(-r.p), 'k-', 'LineWidth', 1.5);
                hold(axB, 'off');
            end
        end
        set(axB, 'XScale', 'log', 'YScale', 'log');
        xlabel(axB, 'L'); ylabel(axB, 'P(L)');
        ts_log_ticks(axB);
        % (C) lambda and (D) R for the last ten values
        cla(axC, 'reset');
        plot(axC, r.last.N, r.last.lambda, 'o', 'MarkerFaceColor', BLUE, 'MarkerEdgeColor', 'k', 'MarkerSize', 7);
        xlim(axC, [r.d - N_LAST - 0.5, r.d + 0.5]); ylim(axC, [0 1.2]);
        ts_hline(axC, 1, '--', 'k', 1.5);
        xlabel(axC, '\Delta'); ylabel(axC, '\lambda');
        text(axC, 0.5, 0.35, {sprintf('\\Delta_{max} = %d', r.d), ['Q = ' sci(r.Q)]}, 'Units', 'normalized', ...
             'HorizontalAlignment', 'center', 'FontSize', 12);
        cla(axD, 'reset');
        plot(axD, r.last.N, r.last.R, 'o', 'MarkerFaceColor', BLUE, 'MarkerEdgeColor', 'k', 'MarkerSize', 7);
        xlim(axD, [r.d - N_LAST - 0.5, r.d + 0.5]); ylim(axD, [0 1]);
        xlabel(axD, '\Delta'); ylabel(axD, 'R');
        text(axD, 0.5, 0.35, {sprintf('<R> = %.3f', r.R_mean), sprintf('p = %.2f', r.p)}, 'Units', 'normalized', ...
             'HorizontalAlignment', 'center', 'FontSize', 12);
        letters = 'ABCD';
        for i = 1:4
            ts_apply_style(allAx(i));
            text(allAx(i), 0.97, 0.97, letters(i), 'Units', 'normalized', 'FontWeight', 'bold', ...
                 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', 14);
        end
        ts_log_ticks(axB);
    end

    function cb_diagnostics(~, ~)
        if isempty(S.res), return; end
        f = figure('Name', 'Scan of Delta', 'NumberTitle', 'off', 'Color', 'w');
        a1 = subplot(3, 1, 1, 'Parent', f);
        semilogy(a1, S.qtab.D, S.qtab.Q, 'k-');
        ts_hline(a1, S.prm.thr, '--', 'r', 1); ts_vline(a1, S.res.d, ':', BLUE, 1.5);
        ylabel(a1, 'Q_\lambda'); title(a1, 'Q_\lambda vs \Delta_{max}');
        a2 = subplot(3, 1, 2, 'Parent', f);
        plot(a2, S.scales.N, S.scales.lambda, '-');
        ts_hline(a2, 1, '--', 'k', 1); ts_vline(a2, S.res.d, ':', BLUE, 1.5);
        ylabel(a2, '\lambda');
        a3 = subplot(3, 1, 3, 'Parent', f);
        plot(a3, S.scales.N, S.scales.R, '-', 'Color', [0 0.5 0]);
        ts_vline(a3, S.res.d, ':', BLUE, 1.5);
        ylabel(a3, 'R'); xlabel(a3, '\Delta');
        ts_apply_style([a1 a2 a3]);
    end

    function cb_save_fig(~, ~)
        if isempty(S.res), return; end
        ts_save_axes([], [], allAx);
    end

    function cb_save_txt(~, ~)
        if isempty(S.res)
            msgbox('Run the wavelet analysis first.', 'Warning');
            return;
        end
        [file, path] = uiputfile([S.in.file_tag '_results.txt'], 'Save results');
        if isequal(file, 0), return; end
        write_txt(fullfile(path, file));
        msgbox(['Results saved to ' file], 'Saved');
    end

    function write_txt(fullPath)
        r = S.res; m = S.in.meta;
        fid = fopen(fullPath, 'w', 'n', 'UTF-8');
        fprintf(fid, '# Wavelet-based detection of scaling behavior - results\n');
        fprintf(fid, '# Date: %s\n', datestr(now, 'yyyy-mm-dd HH:MM'));
        fprintf(fid, '# Data file: %s, column %d\n', m.file, m.column);
        fprintf(fid, '# Window: samples #%d to #%d (N = %d)\n', m.first, m.last, m.n);
        for i = 1:numel(S.in.header_extra)
            fprintf(fid, '%s\n', S.in.header_extra{i});
        end
        fprintf(fid, '# Distribution: %d lengths, largest L = %d\n', r.n_lengths, r.lmax);
        fprintf(fid, '# Delta_max search range: %d-%d; chosen Delta_max = %d (%s; automatic = %d)\n', ...
                S.prm.lo, S.prm.hi, r.d, ternary(r.d == S.dAuto, 'automatic', 'manual'), S.dAuto);
        fprintf(fid, '# Q = %.6e  (%s, threshold %g)\n', r.Q, r.qc, S.prm.thr);
        fprintf(fid, '# <R> = %.6f\n', r.R_mean);
        fprintf(fid, '# p = %.6f  (%s)\n', r.p, r.pc);
        fprintf(fid, '#\n# Last ten values (as ratioLambda.dat / ratioR.dat of the reference program):\n');
        fprintf(fid, 'N\tlambda\tR\n');
        for i = 1:numel(r.last.N)
            fprintf(fid, '%d\t%.9f\t%.9f\n', r.last.N(i), r.last.lambda(i), r.last.R(i));
        end
        fprintf(fid, '#\n# Best local minima of Q:\n');
        fprintf(fid, 'D\tQ\tR_mean\tp\n');
        for i = 1:numel(S.cand.D)
            fprintf(fid, '%d\t%.6g\t%.6g\t%.6g\n', S.cand.D(i), S.cand.Q(i), S.cand.R_mean(i), S.cand.p(i));
        end
        if S.stale
            fprintf(fid, '#\n# NOTE: the input was changed after this run (results out of date).\n');
        end
        fclose(fid);
    end

    function cb_save_csv(~, ~)
        if isempty(S.res)
            msgbox('Run the wavelet analysis first.', 'Warning');
            return;
        end
        [file, path] = uiputfile([S.in.file_tag '_scan.csv'], 'Save full scan');
        if isequal(file, 0), return; end
        write_csv(fullfile(path, file));
        msgbox(['Scan saved to ' file], 'Saved');
    end

    function write_csv(fullPath)
        fid = fopen(fullPath, 'w', 'n', 'UTF-8');
        fprintf(fid, 'N,R,lambda,Q,R_mean\n');
        for i = 1:numel(S.scales.N)
            k = find(S.qtab.D == S.scales.N(i), 1);
            if isempty(k), q = NaN; rm = NaN; else, q = S.qtab.Q(k); rm = S.qtab.R_mean(k); end
            fprintf(fid, '%d,%s,%s,%s,%s\n', S.scales.N(i), num(S.scales.R(i)), num(S.scales.lambda(i)), ...
                    num(q), num(rm));
        end
        fclose(fid);
    end
end

function s = num(x)
% number for the CSV file (empty for NaN, as pandas)
    if isnan(x), s = ''; else, s = sprintf('%.17g', x); end
end

function s = sci(x)
% number in the form 3.62x10^{-5} for the plot annotations
    if ~isfinite(x) || x == 0
        s = sprintf('%g', x);
        return;
    end
    e = floor(log10(abs(x)));
    s = sprintf('%.2f\\times10^{%d}', x / 10^e, e);
end

function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end
