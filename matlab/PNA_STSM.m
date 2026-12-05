function PNA_STSM()
% PNA_STSM  Symbolic time-series analysis with the prime-numbers-based algorithm (PNA-STSM),
% MATLAB version of pna_stsm.py.
%
%   1. Data & Selection : data file (.txt, .dat, .csv, .for) with preview, column, window
%                         (default: the whole series; sample numbers from 1)
%   2. PNA Mapping      : symbols +1 / -1 (two-symbol series: smaller value -> -1, larger -> +1;
%                         otherwise > phi_0 -> +1, <= phi_0 -> -1, phi_0 = median by default),
%                         quantized magnetic field B_k (device parameters a, d, I) and the
%                         k-waiting lengths at the central levels +/-0.5 (recomputed automatically)
%   3. MCF Analysis     : fit of f(L) = p1 L^-p2 exp(-p3 L) to the distribution of the
%                         k-waiting lengths for Lmin <= L <= Lmax (lengths shifted by Lmin-1),
%                         with editable start point and bounds
%   4. Wavelet Analysis : wavelet-based detection of scaling behavior (as Wavelet.m)
% The status bar at the bottom shows the next step.
%
% All functions ts_*.m must be in the same folder (or on the MATLAB path).

    %% --- Data ---
    D = struct('raw', [], 'file', '', 'path', '', 'col', 1, 'first', [], 'last', [], ...
               'I', [], 'Bk', [], 'lengths', [], 'twoSymbol', false, 'symVals', [], 'phi0', NaN, ...
               'dev', [1 10 1], 'mcf', [], 'mcfStale', false, 'rec', '');
    COLOR_FULL = [0.75 0.75 0.75]; COLOR_CW = [1 0 0];

    hFig = figure('Name', 'PNA-STSM Symbolic Time Series Analysis', 'NumberTitle', 'off', ...
                  'MenuBar', 'figure', ...
                  'Toolbar', 'figure', 'Color', 'w');
    ts_window(hFig, 'init');
    ts_font_setup(hFig, 'start');
    tg = uitabgroup('Parent', hFig, 'Units', 'normalized', 'Position', [0 0.04 1 0.96]);
    hBar = uicontrol(hFig, 'Style', 'text', 'Tag', 'ts_statusbar', 'String', '', 'Units', 'normalized', ...
                     'Position', [0.005 0.004 0.99 0.032], 'HorizontalAlignment', 'left', 'FontWeight', 'bold', ...
                     'BackgroundColor', [0.94 0.94 0.94]);
    tabData = uitab('Parent', tg, 'Title', '1. Data & Selection');
    tabMap = uitab('Parent', tg, 'Title', '2. PNA Mapping');
    tabMCF = uitab('Parent', tg, 'Title', '3. MCF Analysis');
    tabWav = uitab('Parent', tg, 'Title', '4. Wavelet Analysis');

    %% --- TAB 1: DATA & SELECTION ---
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Load File', 'Units', 'normalized', ...
              'Position', [0.01 0.925 0.07 0.05], 'FontWeight', 'bold', 'Callback', ts_cb(@cb_load));
    uicontrol(tabData, 'Style', 'text', 'String', 'Column:', 'Units', 'normalized', ...
              'Position', [0.085 0.92 0.045 0.04], 'HorizontalAlignment', 'right');
    hCol = uicontrol(tabData, 'Style', 'popupmenu', 'String', {'1'}, 'Units', 'normalized', ...
              'Position', [0.135 0.925 0.11 0.05], 'Callback', ts_cb(@cb_column), 'TooltipString', ...
              'Column of the file (see the preview on the right).');
    uicontrol(tabData, 'Style', 'text', 'String', 'First sample #:', 'Units', 'normalized', ...
              'Position', [0.25 0.92 0.07 0.04], 'HorizontalAlignment', 'right');
    hFirst = uicontrol(tabData, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.325 0.925 0.06 0.05], 'Callback', ts_cb(@cb_typed_selection));
    uicontrol(tabData, 'Style', 'text', 'String', 'Last sample #:', 'Units', 'normalized', ...
              'Position', [0.39 0.92 0.065 0.04], 'HorizontalAlignment', 'right');
    hLast = uicontrol(tabData, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.46 0.925 0.06 0.05], 'Callback', ts_cb(@cb_typed_selection));
    hMouseSel = uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Select on Plot (Mouse)', 'Units', 'normalized', ...
              'Position', [0.53 0.925 0.11 0.05], 'Callback', ts_cb(@cb_mouse_select), ...
              'TooltipString', 'Click the first and the last sample (Esc cancels).');
    axMain = ts_axes(tabData, [0 0.02 0.68 0.79]);
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Set Limits', 'Units', 'normalized', ...
              'Position', [0.645 0.925 0.065 0.05], 'Callback', ts_cb(@ts_set_limits, axMain));
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Save Plot', 'Units', 'normalized', ...
              'Position', [0.715 0.925 0.065 0.05], 'Callback', ts_cb(@ts_save_axes, axMain));
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Save settings', 'Units', 'normalized', ...
              'Position', [0.80 0.925 0.09 0.05], 'Callback', ts_cb(@cb_save_settings), 'TooltipString', ...
              'Save all the settings (file, column, window, threshold, fit, ...) to a .mat file.');
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Load settings', 'Units', 'normalized', ...
              'Position', [0.895 0.925 0.09 0.05], 'Callback', ts_cb(@cb_load_settings), 'TooltipString', ...
              'Restore the settings of an earlier session (the analyses are then run again).');
    hStatus = uicontrol(tabData, 'Style', 'text', 'String', 'Load a data file (the whole series is selected by default).', ...
              'Units', 'normalized', 'Position', [0.01 0.81 0.97 0.09], 'HorizontalAlignment', 'left');
    uicontrol(tabData, 'Style', 'text', 'String', 'File preview (first rows)', 'Units', 'normalized', ...
              'Position', [0.70 0.765 0.28 0.03], 'HorizontalAlignment', 'left', 'FontWeight', 'bold');
    hPreview = uitable(tabData, 'Units', 'normalized', 'Position', [0.70 0.10 0.28 0.66], 'Data', cell(0, 1));

    %% --- TAB 2: PNA MAPPING ---
    uicontrol(tabMap, 'Style', 'text', 'String', 'Threshold Phi_0:', 'Units', 'normalized', ...
              'Position', [0.005 0.935 0.08 0.04], 'HorizontalAlignment', 'right');
    hPhi0 = uicontrol(tabMap, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.09 0.94 0.07 0.045], 'Callback', ts_cb(@cb_mapping_changed), ...
              'TooltipString', '> phi_0 -> +1, <= phi_0 -> -1 (default: median)');
    hPhi0Btn = uicontrol(tabMap, 'Style', 'pushbutton', 'String', 'Select Phi_0 (Mouse)', 'Units', 'normalized', ...
              'Position', [0.165 0.94 0.1 0.045], 'Callback', ts_cb(@cb_mouse_phi0), ...
              'TooltipString', 'Click on the amplitude distribution (Esc cancels).');
    uicontrol(tabMap, 'Style', 'text', 'String', 'Radius a:', 'Units', 'normalized', ...
              'Position', [0.27 0.935 0.045 0.04], 'HorizontalAlignment', 'right');
    hA = uicontrol(tabMap, 'Style', 'edit', 'String', '1', 'Units', 'normalized', ...
              'Position', [0.32 0.94 0.035 0.045], 'Callback', ts_cb(@cb_mapping_changed));
    uicontrol(tabMap, 'Style', 'text', 'String', 'Distance d:', 'Units', 'normalized', ...
              'Position', [0.36 0.935 0.05 0.04], 'HorizontalAlignment', 'right');
    hD = uicontrol(tabMap, 'Style', 'edit', 'String', '10', 'Units', 'normalized', ...
              'Position', [0.415 0.94 0.035 0.045], 'Callback', ts_cb(@cb_mapping_changed));
    uicontrol(tabMap, 'Style', 'text', 'String', 'Intensity I:', 'Units', 'normalized', ...
              'Position', [0.455 0.935 0.05 0.04], 'HorizontalAlignment', 'right');
    hI = uicontrol(tabMap, 'Style', 'edit', 'String', '1', 'Units', 'normalized', ...
              'Position', [0.51 0.94 0.035 0.045], 'Callback', ts_cb(@cb_mapping_changed));
    uicontrol(tabMap, 'Style', 'text', 'String', 'B_k points shown:', 'Units', 'normalized', ...
              'Position', [0.55 0.935 0.08 0.04], 'HorizontalAlignment', 'right');
    hNpts = uicontrol(tabMap, 'Style', 'edit', 'String', '2000', 'Units', 'normalized', ...
              'Position', [0.635 0.94 0.05 0.045], 'Callback', ts_cb(@cb_npts), ...
              'TooltipString', 'Number of B_k values shown in the two lower plots (0 = all).');
    hMapInfo = uicontrol(tabMap, 'Style', 'text', 'String', 'Load a data file first.', 'Units', 'normalized', ...
              'Position', [0.70 0.93 0.29 0.05], 'HorizontalAlignment', 'left');
    axAmp = ts_axes(tabMap, [0 0.48 0.46 0.43]);
    axQuant = ts_axes(tabMap, [0.5 0.48 0.46 0.43]);
    axBpos = ts_axes(tabMap, [0 0 0.46 0.42]);
    axBneg = ts_axes(tabMap, [0.5 0 0.46 0.42]);
    uicontrol(tabMap, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.465 0.82 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axAmp));
    uicontrol(tabMap, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.965 0.82 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axQuant));
    uicontrol(tabMap, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.465 0.37 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axBpos));
    uicontrol(tabMap, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.965 0.37 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axBneg));
    hMapRes = uicontrol(tabMap, 'Style', 'text', 'String', '', 'Units', 'normalized', ...
              'Position', [0.06 0.43 0.9 0.04], 'HorizontalAlignment', 'left', 'ForegroundColor', [0 0.4 0]);

    %% --- TAB 3: MCF ANALYSIS ---
    lbl = @(s, pos) uicontrol(tabMCF, 'Style', 'text', 'String', s, 'Units', 'normalized', ...
                              'Position', pos, 'HorizontalAlignment', 'right');
    ed = @(s, pos, tip) uicontrol(tabMCF, 'Style', 'edit', 'String', s, 'Units', 'normalized', ...
                                  'Position', pos, 'TooltipString', tip, 'Callback', ts_cb(@cb_mcf_inputs_changed));
    lbl('Min Length Lmin:', [0.005 0.935 0.08 0.04]);
    hLmin = ed('2', [0.09 0.94 0.04 0.045], 'Discard L = 1 and start the analysis from L = 2 (shifted to 1)');
    lbl('Max Length Lmax:', [0.135 0.935 0.08 0.04]);
    hLmax = ed('40', [0.22 0.94 0.04 0.045], 'Typically 40 for MCF. 0 = fit all lengths.');
    lbl('Min Y Count:', [0.265 0.935 0.06 0.04]);
    hMinY = ed('0', [0.33 0.94 0.04 0.045], 'Only lengths with count > Min Y are used');
    lbl('Plot scale:', [0.375 0.935 0.05 0.04]);
    hScale = uicontrol(tabMCF, 'Style', 'popupmenu', 'String', {'Log-Log', 'Semi-Log'}, 'Units', 'normalized', ...
              'Position', [0.43 0.94 0.07 0.045], 'Callback', ts_cb(@cb_scale));
    hRunFit = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'RUN FIT', 'Units', 'normalized', ...
              'Position', [0.52 0.935 0.08 0.055], 'BackgroundColor', [0.6 1 0.6], 'FontWeight', 'bold', ...
              'Callback', ts_cb(@cb_run_mcf));
    hSaveSum = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save Summary (CSV)', 'Units', 'normalized', ...
              'Position', [0.61 0.94 0.1 0.045], 'Callback', ts_cb(@cb_save_mcf));
    hExport = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Export all (results, figures, settings)', ...
              'Units', 'normalized', 'Position', [0.72 0.94 0.19 0.045], 'Callback', ts_cb(@cb_export_all), ...
              'TooltipString', 'Write every result file, every figure (PNG) and the settings to one folder.');
    hMcfStale = uicontrol(tabMCF, 'Style', 'text', 'String', ...
              'Results out of date: the data or the settings changed after this fit. Run the fit again.', ...
              'Units', 'normalized', 'Position', [0.35 0.885 0.64 0.035], 'HorizontalAlignment', 'left', ...
              'ForegroundColor', [0.85 0 0], 'FontWeight', 'bold', 'Visible', 'off');
    uicontrol(tabMCF, 'Style', 'text', 'String', 'Fitting parameters', 'Units', 'normalized', ...
              'Position', [0.01 0.875 0.15 0.035], 'HorizontalAlignment', 'left', 'FontWeight', 'bold');
    lbl('Initial p1, p2, p3:', [0.005 0.835 0.09 0.035]);
    hP0 = [ed('500', [0.10 0.84 0.05 0.04], 'p1 (Init)'), ed('1', [0.155 0.84 0.05 0.04], 'p2 (Init)'), ...
           ed('0', [0.21 0.84 0.05 0.04], 'p3 (Init)')];
    lbl('Lower bounds:', [0.005 0.79 0.09 0.035]);
    hLB = [ed('100', [0.10 0.795 0.05 0.04], 'p1 (Lower)'), ed('1', [0.155 0.795 0.05 0.04], 'p2 (Lower)'), ...
           ed('0', [0.21 0.795 0.05 0.04], 'p3 (Lower)')];
    lbl('Upper bounds:', [0.005 0.745 0.09 0.035]);
    hUB = [ed('100000', [0.10 0.75 0.05 0.04], 'p1 (Upper)'), ed('2', [0.155 0.75 0.05 0.04], 'p2 (Upper)'), ...
           ed('0.1', [0.21 0.75 0.05 0.04], 'p3 (Upper)')];
    MCF_HELP = {'Run the fit to the distribution of the k-waiting lengths.'};
    hMcfRes = uicontrol(tabMCF, 'Style', 'listbox', 'String', MCF_HELP, ...
              'Units', 'normalized', 'Position', [0.01 0.05 0.27 0.66], 'Max', 2);
    axMcf = ts_axes(tabMCF, [0.29 0 0.66 0.87]);
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Lim', 'Units', 'normalized', ...
              'Position', [0.955 0.81 0.03 0.03], 'Callback', ts_cb(@ts_set_limits, axMcf));
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.955 0.775 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axMcf));

    %% --- TAB 4: WAVELET ANALYSIS ---
    uicontrol(tabWav, 'Style', 'text', 'String', 'Min Length Lmin:', 'Units', 'normalized', ...
              'Position', [0.005 0.955 0.08 0.035], 'HorizontalAlignment', 'right');
    hWLmin = uicontrol(tabWav, 'Style', 'edit', 'String', '2', 'Units', 'normalized', ...
              'Position', [0.09 0.955 0.04 0.04], 'Callback', ts_cb(@cb_wlmin_changed), 'TooltipString', ...
              'Discard lengths below Lmin and start the analysis from L = Lmin (shifted to 1)');
    hWInfo = uicontrol(tabWav, 'Style', 'text', 'String', '', 'Units', 'normalized', ...
              'Position', [0.14 0.95 0.85 0.04], 'HorizontalAlignment', 'left');
    wPanel = uipanel('Parent', tabWav, 'Units', 'normalized', 'Position', [0 0 1 0.95], ...
                     'BorderType', 'none', 'BackgroundColor', get(hFig, 'Color'));
    wapi = ts_wavelet_panel(wPanel, @wavelet_input, @update_state);

    for a = [axMain axAmp axQuant axBpos axBneg axMcf], ts_apply_style(a); end
    ts_font_setup(hFig, 'end');
    set(hFig, 'SizeChangedFcn', @(s, e) ts_resize(hFig));
    update_state();

    %% =========================== DATA ===========================

    function cb_load(~, ~)
        [file, path] = uigetfile({'*.txt;*.dat;*.csv;*.for', 'Data files (*.txt, *.dat, *.csv, *.for)'; ...
                                  '*.*', 'All files'}, 'Load time series');
        if isequal(file, 0), return; end
        load_data(fullfile(path, file), 1, true);
    end

    function cb_column(~, ~)
        if isempty(D.path), return; end
        load_data(D.path, get(hCol, 'Value'), false);
    end

    function ok = load_data(fullPath, col, newFile)
        ok = false;
        if newFile
            [tab, names] = ts_preview_file(fullPath, 10);
            set(hPreview, 'Data', tab, 'ColumnName', names);
            set(hCol, 'String', names);
            col = min(col, numel(names));
            set(hCol, 'Value', col);
        end
        [x, nDropped, msg] = ts_read_series(fullPath, col);
        if ~isempty(msg)
            errordlg(['Error loading file: ' msg], 'Load Error');
            return;
        end
        [~, n, e] = fileparts(fullPath);
        D.raw = x; D.file = [n e]; D.path = fullPath; D.col = col;
        set_window(1, numel(x));                % by default the whole time series
        ok = true;
        if nDropped > 0
            warndlg(sprintf(['%d non-numeric entries (e.g. empty cells or text) were removed from the ' ...
                     'selected column. Note that the sample numbering of the values after them is shifted.'], ...
                     nDropped), 'Non-numeric entries');
        end
    end

    function cb_typed_selection(~, ~)
        if isempty(D.raw), return; end
        s = round(str2double(get(hFirst, 'String')));
        e = round(str2double(get(hLast, 'String')));
        if isnan(s) || isnan(e), return; end
        if s >= 1 && e <= numel(D.raw) && s < e
            set_window(s, e);
        else
            warndlg(sprintf('The first sample must come before the last sample (1-%d).', numel(D.raw)), 'Selection');
        end
    end

    function cb_mouse_select(~, ~)
        if isempty(D.raw), return; end
        title(axMain, 'Click the FIRST sample, then the LAST sample (Esc cancels)');
        x = ts_ginput(axMain, 2);
        if isempty(x), plot_main(); return; end
        x = sort(round(x));
        s = max(1, x(1)); e = min(numel(D.raw), x(2));
        if s < e, set_window(s, e); else, plot_main(); end
    end

    function set_window(s, e)
        D.first = s; D.last = e;
        set(hFirst, 'String', num2str(s)); set(hLast, 'String', num2str(e));
        sec = section();
        u = unique(sec);
        D.twoSymbol = numel(u) == 2;
        D.symVals = u;
        if D.twoSymbol
            set(hPhi0, 'String', '', 'Enable', 'off'); set(hPhi0Btn, 'Enable', 'off');
            set(hMapInfo, 'String', sprintf('Two-symbol time series detected: %g -> -1, %g -> +1.', u(1), u(2)));
        else
            set(hPhi0, 'String', num2str(median(sec), 8), 'Enable', 'on'); set(hPhi0Btn, 'Enable', 'on');
            set(hMapInfo, 'String', 'Continuous or multi-value sequence: > phi_0 -> +1, <= phi_0 -> -1.');
        end
        % new data: every result is cleared
        D.mcf = []; D.mcfStale = false;
        set(hMcfStale, 'Visible', 'off');
        set(hMcfRes, 'String', MCF_HELP, 'Value', 1);
        cla(axMcf, 'reset'); ts_apply_style(axMcf);
        wapi.reset();
        plot_main();
        set(hStatus, 'String', sprintf('Loaded %d points from column %d of %s.  Window: samples #%d-#%d (N = %d).', ...
            numel(D.raw), D.col, D.file, s, e, e - s + 1));
        compute_mapping();
    end

    function sec = section()
        if isempty(D.first), sec = []; else, sec = D.raw(D.first:D.last); end
    end

    function plot_main()
        cla(axMain, 'reset');
        if isempty(D.raw), ts_apply_style(axMain); return; end
        n = numel(D.raw);
        h1 = plot(axMain, 1:n, D.raw, 'Color', COLOR_FULL, 'LineWidth', 1);
        hold(axMain, 'on');
        h2 = plot(axMain, D.first:D.last, D.raw(D.first:D.last), 'Color', COLOR_CW, 'LineWidth', 1.2);
        hold(axMain, 'off');
        legend(axMain, [h1 h2], {'Full', 'CW'}, 'Location', 'best');
        xlim(axMain, [1 max(n, 2)]);
        title(axMain, sprintf('Selected Window (samples #%d-#%d, N = %d)', D.first, D.last, D.last - D.first + 1));
        xlabel(axMain, 'Sample number'); ylabel(axMain, 'Amplitude');
        ts_apply_style(axMain);
    end

    %% =========================== GUIDANCE ===========================

    function update_state()
        hasData = ~isempty(D.raw);
        hasL = ~isempty(D.lengths);
        en = @(h, tf) set(h, 'Enable', ternary(tf, 'on', 'off'));
        en(hMouseSel, hasData);
        en(hRunFit, hasL);
        en(hSaveSum, ~isempty(D.mcf));
        en(hExport, hasData);
        wapi.setRunEnabled(hasL);
        if ~hasData
            s = 'Next step: load a data file (Tab 1).';
        elseif ~hasL
            s = 'No k-waiting lengths at the central levels: change the threshold (Tab 2) or the window (Tab 1).';
        elseif D.mcfStale
            s = 'Settings changed: run the MCF fit again (Tab 3).';
        elseif wapi.isStale()
            s = 'Settings changed: run the wavelet analysis again (Tab 4).';
        elseif isempty(D.mcf) && ~wapi.hasResults()
            s = ['Next step: check the mapping (Tab 2), then ' D.rec];
        else
            s = 'Save the results, run the other analysis, or use ''Export all'' (Tab 3).';
        end
        set(hBar, 'String', ['  ' s], 'ForegroundColor', [0 0 0]);
    end

    function mark_stale()
        if ~isempty(D.mcf)
            D.mcfStale = true;
            set(hMcfStale, 'Visible', 'on');
        end
        wapi.markStale();
        update_state();
    end

    function cb_mcf_inputs_changed(~, ~)
        if ~isempty(D.mcf)
            D.mcfStale = true;
            set(hMcfStale, 'Visible', 'on');
        end
        update_state();
    end

    function cb_wlmin_changed(~, ~)
        wapi.markStale();
        update_state();
    end

    %% =========================== PNA MAPPING ===========================

    function I = symbols()
        sec = section();
        if D.twoSymbol
            I = 2 * (sec == max(D.symVals)) - 1;
            D.phi0 = NaN;
        else
            phi0 = str2double(get(hPhi0, 'String'));
            if isnan(phi0), phi0 = median(sec); set(hPhi0, 'String', num2str(phi0, 8)); end
            D.phi0 = phi0;
            I = 2 * (sec > phi0) - 1;
        end
    end

    function cb_mapping_changed(~, ~)
        if isempty(D.raw), return; end
        compute_mapping();
        mark_stale();
    end

    function cb_npts(~, ~)
        if ~isempty(D.Bk), draw_bk(); end
    end

    function compute_mapping()
        % symbols, B_k and k-waiting lengths (recomputed whenever the data or the mapping change)
        sec = section();
        if isempty(sec), return; end
        I = symbols();
        draw_amplitude(sec, I);
        a = str2double(get(hA, 'String')); d = str2double(get(hD, 'String')); Iv = str2double(get(hI, 'String'));
        if any(isnan([a d Iv]))
            a = 1; d = 10; Iv = 1;
            set(hA, 'String', '1'); set(hD, 'String', '10'); set(hI, 'String', '1');
        end
        D.dev = [a d Iv];
        D.I = I;
        D.Bk = ts_pna_field(I, a, d, Iv);
        D.lengths = ts_pna_lengths(D.Bk);
        draw_bk();
        if isempty(D.lengths), mx = 0; else, mx = max(D.lengths); end
        % Heuristics for the choice of the method
        if mx <= 40
            rec = 'Recommendation: proceed with MCF Analysis.';
            D.rec = 'run the MCF fit (recommended, Tab 3).';
        elseif mx > 100
            rec = 'Recommendation: proceed with Wavelet Analysis.';
            D.rec = 'run the wavelet analysis (recommended, Tab 4).';
        else
            rec = 'Recommendation: both MCF and Wavelet Analysis are viable.';
            D.rec = 'run the MCF fit (Tab 3) and / or the wavelet analysis (Tab 4).';
        end
        set(hMapRes, 'String', sprintf('Calculated %d central k-waiting lengths. Max Length: %d.   %s', ...
                                       numel(D.lengths), mx, rec));
        update_state();
    end

    function draw_amplitude(sec, I)
        cla(axAmp, 'reset'); cla(axQuant, 'reset');
        if D.twoSymbol
            c = [sum(sec == D.symVals(1)), sum(sec == D.symVals(2))];
            draw_bars(axAmp, c, {num2str(D.symVals(1)), num2str(D.symVals(2))});
            title(axAmp, 'Amplitude Distribution (Two-Symbol)'); xlabel(axAmp, 'Original Value');
            text(axQuant, 0.5, 0.5, {'For two-symbol sequences, the amplitude distribution', ...
                 'and the quantized distribution are identical.'}, 'Units', 'normalized', ...
                 'HorizontalAlignment', 'center');
            axis(axQuant, 'off');
        else
            edges = ts_hist_edges(sec, 'number', 50, []);
            counts = ts_histcounts(sec, edges);
            ts_draw_hist(axAmp, edges, counts);
            xlim(axAmp, [edges(1) edges(end)]); ylim(axAmp, [0 max([counts 1]) * 1.1]);
            ts_vline(axAmp, D.phi0, '--', 'r', 2);
            title(axAmp, 'Original Amplitude Distribution'); xlabel(axAmp, 'Value');
            draw_bars(axQuant, [sum(I == -1), sum(I == 1)], {'-1', '+1'});
            title(axQuant, 'Quantized Values Distribution'); xlabel(axQuant, 'Symbol');
            ts_apply_style(axQuant);
        end
        ylabel(axAmp, 'Count');
        ts_apply_style(axAmp);
    end

    function draw_bars(ax, c, names)
        bar(ax, 1, c(1), 0.4, 'FaceColor', [0.86 0.21 0.27]);
        hold(ax, 'on');
        bar(ax, 2, c(2), 0.4, 'FaceColor', [0.16 0.65 0.27]);
        hold(ax, 'off');
        tot = sum(c);
        for k = 1:2
            text(ax, k, c(k), sprintf('%.1f%%', 100 * c(k) / max(tot, 1)), 'HorizontalAlignment', 'center', ...
                 'VerticalAlignment', 'bottom', 'FontSize', 12);
        end
        set(ax, 'XTick', 1:2, 'XTickLabel', names);
        xlim(ax, [0.4 2.6]); ylim(ax, [0 max(c) * 1.15 + 1]);
        ylabel(ax, 'Count');
    end

    function draw_bk()
        np = round(str2double(get(hNpts, 'String')));
        if isnan(np) || np < 0, np = 2000; set(hNpts, 'String', '2000'); end
        if np == 0, np = numel(D.Bk); end
        bk = D.Bk(1:min(np, end)); k = (0:numel(bk) - 1)';
        cla(axBpos, 'reset'); cla(axBneg, 'reset');
        plot(axBpos, k(bk > 0), bk(bk > 0), 'k.', 'MarkerSize', 10);
        ts_hline(axBpos, 0.5, '--', 'r', 1.5);
        title(axBpos, 'Quantized Magnetic Field (Positive)'); xlabel(axBpos, 'Position k'); ylabel(axBpos, 'B_k');
        plot(axBneg, k(bk < 0), bk(bk < 0), 'k.', 'MarkerSize', 10);
        ts_hline(axBneg, -0.5, '--', 'r', 1.5);
        title(axBneg, 'Quantized Magnetic Field (Negative)'); xlabel(axBneg, 'Position k'); ylabel(axBneg, 'B_k');
        ts_apply_style([axBpos axBneg]);
    end

    function cb_mouse_phi0(~, ~)
        if isempty(D.raw) || D.twoSymbol, return; end
        title(axAmp, 'Click to set Phi_0 (Esc cancels)');
        x = ts_ginput(axAmp, 1);
        if isempty(x)
            title(axAmp, 'Original Amplitude Distribution');
            return;
        end
        set(hPhi0, 'String', num2str(x, 8));
        cb_mapping_changed();
    end

    %% =========================== MCF FIT ===========================

    function cb_scale(~, ~)
        if ~isempty(D.mcf) && ~D.mcfStale, cb_run_mcf(); end
    end

    function cb_run_mcf(~, ~)
        if isempty(D.lengths)
            set(hMcfRes, 'String', {'No k-waiting lengths (check the mapping in Tab 2).'}, 'Value', 1);
            return;
        end
        lmin = round(str2double(get(hLmin, 'String')));
        if isnan(lmin) || lmin < 2, lmin = 2; set(hLmin, 'String', '2'); end
        lmax = round(str2double(get(hLmax, 'String')));
        if isnan(lmax), lmax = 40; set(hLmax, 'String', '40'); end
        minY = str2double(get(hMinY, 'String'));
        if isnan(minY) || minY < 0, minY = 0; set(hMinY, 'String', '0'); end
        p0 = str2double(get(hP0, 'String'))'; lb = str2double(get(hLB, 'String'))'; ub = str2double(get(hUB, 'String'))';
        if any(isnan([p0 lb ub])) || any(lb > ub)
            errordlg('Invalid start point or bounds.', 'Fit');
            return;
        end
        [c, n] = ts_laminar_distribution(D.lengths);
        mask = n > minY & c >= lmin;
        if lmax > 0, mask = mask & c <= lmax; end
        shift = lmin - 1;                                % lengths shifted so that Lmin -> 1
        x = c(mask) - shift; y = n(mask);
        cAll = c - shift;
        if numel(x) < 3
            % no fit possible: the previous result no longer applies
            D.mcf = []; D.mcfStale = false;
            set(hMcfStale, 'Visible', 'off');
            cla(axMcf, 'reset'); ts_apply_style(axMcf);
            set(hMcfRes, 'String', {'Not enough points to fit (at least 3 lengths are needed).'}, 'Value', 1);
            update_state();
            return;
        end
        f = ts_fit_tpl(x, y, p0, lb, ub);
        D.mcf = f; D.mcfStale = false;
        set(hMcfStale, 'Visible', 'off');
        cla(axMcf, 'reset');
        allMask = n > minY & cAll > 0;
        plot(axMcf, cAll(allMask), n(allMask), 'o', 'Color', [0.7 0.7 0.7], 'MarkerFaceColor', [0.83 0.83 0.83], 'MarkerSize', 7);
        hold(axMcf, 'on');
        plot(axMcf, x, y, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 8);
        xs = logspace(log10(min(x)), log10(max(x)), 200);
        plot(axMcf, xs, ts_tpl([f.p1 f.p2 f.p3], xs), 'r-', 'LineWidth', 2.5);
        hold(axMcf, 'off');
        if get(hScale, 'Value') == 1, set(axMcf, 'XScale', 'log'); else, set(axMcf, 'XScale', 'linear'); end
        set(axMcf, 'YScale', 'log');
        ylim(axMcf, [10^-0.1, max(n) * 1.5]);
        legend(axMcf, {'All Filtered Data', 'Fitted Data', 'Fit Line'}, 'Location', 'southwest');
        title(axMcf, 'Central Laminar Lengths'); xlabel(axMcf, 'Laminar Length L'); ylabel(axMcf, 'P(L)');
        text(axMcf, 0.95, 0.95, sprintf('Truncated Power-Law\np_2 = %.2f \\pm %.2f\np_3 = %.2f \\pm %.2f\nR^2 = %.3f', ...
             f.p2, f.p2_err, f.p3, f.p3_err, f.R2), 'Units', 'normalized', 'VerticalAlignment', 'top', ...
             'HorizontalAlignment', 'right', 'BackgroundColor', 'w', 'EdgeColor', 'k', 'FontSize', 12);
        ts_apply_style(axMcf);
        if get(hScale, 'Value') == 1, ts_log_ticks(axMcf, 'xy'); else, ts_log_ticks(axMcf, 'y'); end
        msg = {'Model: Truncated Power-Law', ...
               sprintf('Dynamic Exponent p2 = %.2f +/- %.2f', f.p2, f.p2_err), ...
               sprintf('Exponential Fall p3 = %.2f +/- %.2f', f.p3, f.p3_err), ...
               sprintf('R^2 (Fit) = %.3f', f.R2), '', ...
               sprintf('p1 = %.4g +/- %.4g', f.p1, f.p1_err), ...
               sprintf('%d points, %d <= L <= %s (shifted by %d)', f.n_points, lmin, num2str(lmax), shift), ...
               ['Solver: ' f.solver]};
        if ~isempty(f.at_bound)
            msg{end + 1} = ['Parameter(s) ' strjoin(f.at_bound, ', ') ' reached the fit bounds; ' ...
                            'their values and errors are not reliable.'];
        end
        set(hMcfRes, 'String', msg, 'Value', 1);
        update_state();
    end

    function write_summary(fullPath)
        f = D.mcf;
        fid = fopen(fullPath, 'w', 'n', 'UTF-8');
        fprintf(fid, 'Parameter,Value\n');
        fprintf(fid, 'Model,Truncated Power-Law\n');
        fprintf(fid, 'Dynamic Exponent (p2),%.4f\n', f.p2);
        fprintf(fid, 'Error p2,%s\n', sprintf('±%.4f', f.p2_err));
        fprintf(fid, '"Exponential Fall (p3, base e)",%.4f\n', f.p3);
        fprintf(fid, 'Error p3,%s\n', sprintf('±%.4f', f.p3_err));
        fprintf(fid, 'R² (Fit),%.4f\n', f.R2);
        fclose(fid);
    end

    function cb_save_mcf(~, ~)
        if isempty(D.mcf)
            msgbox('Run the fit first.', 'Warning');
            return;
        end
        [file, path] = uiputfile('mcf_summary.csv', 'Save summary');
        if isequal(file, 0), return; end
        write_summary(fullfile(path, file));
        msgbox(['Summary saved to ' file], 'Saved');
    end

    %% =========================== WAVELET ===========================

    function in = wavelet_input()
        if isempty(D.lengths)
            error('No k-waiting lengths were found (check the mapping in Tab 2).');
        end
        wl = round(str2double(get(hWLmin, 'String')));
        if isnan(wl) || wl < 2, wl = 2; set(hWLmin, 'String', '2'); end
        L = D.lengths(D.lengths >= wl) - (wl - 1);        % lengths shifted so that Lmin -> 1
        if isempty(L)
            error('No data points remaining after applying the minimum length filter.');
        end
        lmaxW = max(L);
        set(hWInfo, 'String', sprintf('%d k-waiting lengths after the Lmin filter; largest L = %d.', numel(L), lmaxW));
        sec = section();
        in.P = ts_laminar_counts(L);
        in.meta = struct('file', D.file, 'column', D.col, 'first', D.first, 'last', D.last, 'n', numel(sec));
        if D.twoSymbol
            thr = 'two-symbol series (smaller value -> -1, larger -> +1)';
        else
            thr = sprintf('threshold phi_0 = %g (> phi_0 -> +1, <= phi_0 -> -1)', D.phi0);
        end
        in.header_extra = {['# Symbolization: ' thr], ...
                           sprintf('# PNA device: a = %g, d = %g, I = %g', D.dev(1), D.dev(2), D.dev(3)), ...
                           sprintf('# k-waiting lengths at the central levels +/-0.5; L_min = %d (lengths shifted by %d)', wl, wl - 1)};
        twoSym = D.twoSymbol; symV = D.symVals; phi0 = D.phi0;
        in.drawPanelA = @(ax) pna_panel_a(ax, sec, twoSym, symV, phi0);
        if lmaxW >= 300, in.default_lo = 150; else, in.default_lo = 28; end
        in.default_hi = min(800, max(lmaxW, 29));
        in.file_tag = 'pna_wavelet';
        in.info = sprintf('%d k-waiting lengths (L_min = %d); largest L = %d.', numel(L), wl, lmaxW);
    end

    %% =========================== SETTINGS AND EXPORT ===========================

    function st = get_settings()
        st = struct('app', 'PNA_STSM', 'version', 1, 'file', D.path, 'column', D.col, ...
                    'first', D.first, 'last', D.last, 'phi0', get(hPhi0, 'String'), ...
                    'a', get(hA, 'String'), 'd', get(hD, 'String'), 'I', get(hI, 'String'), ...
                    'npts', get(hNpts, 'String'), 'lmin', get(hLmin, 'String'), 'lmax', get(hLmax, 'String'), ...
                    'miny', get(hMinY, 'String'), 'scale', get(hScale, 'Value'), ...
                    'wlmin', get(hWLmin, 'String'));
        st.p0 = get(hP0, 'String'); st.lb = get(hLB, 'String'); st.ub = get(hUB, 'String');
        st.wavelet = wapi.getSettings();
    end

    function cb_save_settings(~, ~)
        [file, path] = uiputfile('pna_stsm_settings.mat', 'Save settings');
        if isequal(file, 0), return; end
        settings = get_settings(); %#ok<NASGU>
        save(fullfile(path, file), 'settings');
        msgbox(['Settings saved to ' file], 'Saved');
    end

    function cb_load_settings(~, ~)
        [file, path] = uigetfile('*.mat', 'Load settings');
        if isequal(file, 0), return; end
        tmp = load(fullfile(path, file));
        if ~isfield(tmp, 'settings') || ~isfield(tmp.settings, 'app') || ~strcmp(tmp.settings.app, 'PNA_STSM')
            errordlg('This file does not contain PNA-STSM settings.', 'Load settings');
            return;
        end
        st = tmp.settings;
        dataFile = st.file;
        if ~exist(dataFile, 'file')
            [~, n, e] = fileparts(dataFile);
            uiwait(msgbox(sprintf('The data file %s was not found. Please locate it.', [n e]), 'Load settings'));
            [f2, p2] = uigetfile({'*.txt;*.dat;*.csv;*.for', 'Data files'; '*.*', 'All files'}, ['Locate ' n e]);
            if isequal(f2, 0), return; end
            dataFile = fullfile(p2, f2);
        end
        if ~load_data(dataFile, st.column, true), return; end
        if ~isempty(st.first), set_window(st.first, st.last); end
        if ~D.twoSymbol, set(hPhi0, 'String', st.phi0); end
        set(hA, 'String', st.a); set(hD, 'String', st.d); set(hI, 'String', st.I); set(hNpts, 'String', st.npts);
        set(hLmin, 'String', st.lmin); set(hLmax, 'String', st.lmax); set(hMinY, 'String', st.miny);
        set(hScale, 'Value', st.scale); set(hWLmin, 'String', st.wlmin);
        for k = 1:3
            set(hP0(k), 'String', st.p0{k}); set(hLB(k), 'String', st.lb{k}); set(hUB(k), 'String', st.ub{k});
        end
        wapi.setSettings(st.wavelet);
        compute_mapping();
        msgbox(['Settings loaded. The results are not stored in the settings file: run the fit and the ' ...
                'wavelet analysis again.'], 'Load settings');
    end

    function cb_export_all(~, ~)
        if isempty(D.raw), return; end
        folder = ts_pick_folder('Folder for all the results');
        if isempty(folder), return; end
        files = {};
        export_if(axMain, 'data_window.png');
        export_if(axAmp, 'pna_amplitude_distribution.png');
        if ~D.twoSymbol, export_if(axQuant, 'pna_quantized_distribution.png'); end
        export_if([axBpos axBneg], 'pna_magnetic_field.png');
        if ~isempty(D.mcf)
            write_summary(fullfile(folder, 'mcf_summary.csv'));
            files{end + 1} = 'mcf_summary.csv';
            export_if(axMcf, 'mcf_fit.png');
        end
        files = [files, wapi.exportTo(folder)];
        settings = get_settings(); %#ok<NASGU>
        save(fullfile(folder, 'pna_stsm_settings.mat'), 'settings');
        files{end + 1} = 'pna_stsm_settings.mat';
        msgbox([{sprintf('%d files written to %s:', numel(files), folder)}, files], 'Export all');

        function export_if(ax, name)
            if ~isempty(get(ax(1), 'Children'))
                ts_export_axes(ax, fullfile(folder, name), 'png', 300);
                files{end + 1} = name;
            end
        end
    end
end

function pna_panel_a(ax, sec, twoSym, symV, phi0)
% Panel A: distribution of the analysed values (with the threshold, if one was used)
    blue = [0.12 0.25 0.75];
    if twoSym
        c = [sum(sec == symV(1)), sum(sec == symV(2))];
        bar(ax, 1:2, c, 0.4, 'FaceColor', 'none', 'EdgeColor', blue, 'LineWidth', 1.5);
        set(ax, 'XTick', 1:2, 'XTickLabel', {num2str(symV(1)), num2str(symV(2))});
        xlim(ax, [0.4 2.6]); ylim(ax, [0 max(c) * 1.1]);
        xlabel(ax, 'Symbol');
    else
        edges = ts_hist_edges(sec, 'number', 50, []);
        counts = ts_histcounts(sec, edges);
        ts_draw_hist(ax, edges, counts, 'none', blue);
        xlim(ax, [edges(1) edges(end)]); ylim(ax, [0 max([counts 1]) * 1.1]);
        ts_vline(ax, phi0, '--', 'r', 2);
        xlabel(ax, 'Value');
    end
    ylabel(ax, 'Count');
end

function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end
