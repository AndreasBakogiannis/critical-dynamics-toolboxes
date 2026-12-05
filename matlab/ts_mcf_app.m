function ts_mcf_app(withWavelet)
% TS_MCF_APP  Graphical user interface of the MCF toolbox (withWavelet = false, started by MCF.m)
% and of the wavelet-based toolbox (withWavelet = true, started by Wavelet.m).
% The MATLAB counterpart of mcf.py / wavelet.py with ts_common.py: the same steps, defaults,
% numerical definitions and results files.
%
% Tabs: 1. Data & Selection  2. Statistics  3. Histogram & phi_0  4. MCF Analysis
%       5. Wavelet Analysis (withWavelet only)
% The status bar at the bottom shows the next step; buttons are enabled when their step can run.

    if nargin < 1, withWavelet = false; end

    if withWavelet
        MIN_LEN = 100000;
        MIN_LEN_MSG = ['The wavelet-based method needs a much longer window than MCF (e.g. more than ' ...
                       '100,000 values), so that the laminar-length distribution extends to large scales.'];
        figName = 'Wavelet-based Detection of Scaling Behavior';
        appName = 'Wavelet';
    else
        MIN_LEN = 5000;
        MIN_LEN_MSG = 'MCF needs at least ~5000 values for reliable results (Potirakis et al. 2021, step 1).';
        figName = 'Method of Critical Fluctuations (MCF)';
        appName = 'MCF';
    end

    %% --- Data ---
    D = struct();
    D.raw = []; D.file = ''; D.path = ''; D.col = 1;
    D.first = []; D.last = [];            % selected window: sample numbers (1-based, inclusive)
    D.results = [];                       % MCF results (struct array)
    D.phiL_vals = [];                     % phi_l values of the last MCF run (histogram lines)
    D.runLmax = 40; D.runPhi0 = NaN; D.runInfo = [];
    D.mcfStale = false; D.statsDone = false;

    COLOR_FULL = [0.75 0.75 0.75]; COLOR_CW = [1 0 0];
    COLOR_MEAN = [0.12 0.47 0.71]; COLOR_STD = [1 0.65 0];
    COLOR_P2 = [0.12 0.47 0.71]; COLOR_P3 = [0 0.5 0];
    wapi = [];

    %% --- Figure, tabs and status bar ---
    hFig = figure('Name', figName, 'NumberTitle', 'off', ...
                  'MenuBar', 'figure', 'Toolbar', 'figure', 'Color', 'w');
    ts_window(hFig, 'init');
    ts_font_setup(hFig, 'start');
    tg = uitabgroup('Parent', hFig, 'Units', 'normalized', 'Position', [0 0.04 1 0.96]);
    hBar = uicontrol(hFig, 'Style', 'text', 'Tag', 'ts_statusbar', 'String', '', 'Units', 'normalized', ...
                     'Position', [0.005 0.004 0.99 0.032], 'HorizontalAlignment', 'left', 'FontWeight', 'bold', ...
                     'BackgroundColor', [0.94 0.94 0.94]);
    tabData = uitab('Parent', tg, 'Title', '1. Data & Selection');
    tabStats = uitab('Parent', tg, 'Title', '2. Statistics');
    tabHist = uitab('Parent', tg, 'Title', '3. Histogram & Phi_0');
    tabMCF = uitab('Parent', tg, 'Title', '4. MCF Analysis');
    if withWavelet
        tabWav = uitab('Parent', tg, 'Title', '5. Wavelet Analysis');
    end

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
              'Save all the settings (file, column, window, noise, phi_0, phi_l, ...) to a .mat file.');
    uicontrol(tabData, 'Style', 'pushbutton', 'String', 'Load settings', 'Units', 'normalized', ...
              'Position', [0.895 0.925 0.09 0.05], 'Callback', ts_cb(@cb_load_settings), 'TooltipString', ...
              'Restore the settings of an earlier session (the analyses are then run again).');
    hStatus = uicontrol(tabData, 'Style', 'text', 'String', ...
              ['Load a data file. Sample numbers start from 1; both the first and the last sample are ' ...
               'included in the critical window.'], 'Units', 'normalized', ...
              'Position', [0.01 0.81 0.97 0.09], 'HorizontalAlignment', 'left');
    uicontrol(tabData, 'Style', 'text', 'String', 'File preview (first rows)', 'Units', 'normalized', ...
              'Position', [0.70 0.765 0.28 0.03], 'HorizontalAlignment', 'left', 'FontWeight', 'bold');
    hPreview = uitable(tabData, 'Units', 'normalized', 'Position', [0.70 0.10 0.28 0.66], 'Data', cell(0, 1));

    %% --- TAB 2: STATISTICS ---
    uicontrol(tabStats, 'Style', 'text', 'String', 'Window step w (samples):', 'Units', 'normalized', ...
              'Position', [0.01 0.935 0.12 0.04], 'HorizontalAlignment', 'right');
    hWin = uicontrol(tabStats, 'Style', 'edit', 'String', '500', 'Units', 'normalized', ...
              'Position', [0.135 0.94 0.06 0.045], 'TooltipString', 'Nested windows 1..w, 1..2w, ..., 1..N');
    uicontrol(tabStats, 'Style', 'text', 'String', 'Maximum lag:', 'Units', 'normalized', ...
              'Position', [0.20 0.935 0.07 0.04], 'HorizontalAlignment', 'right');
    hMaxLag = uicontrol(tabStats, 'Style', 'edit', 'String', '500', 'Units', 'normalized', ...
              'Position', [0.275 0.94 0.06 0.045], 'TooltipString', 'The reference Fortran program uses lags 0-500.');
    hStatsBtn = uicontrol(tabStats, 'Style', 'pushbutton', 'String', 'Calculate Stats', 'Units', 'normalized', ...
              'Position', [0.35 0.935 0.12 0.055], 'FontWeight', 'bold', 'Callback', ts_cb(@cb_stats));
    axMean = ts_axes(tabStats, [0 0.62 1 0.26]);
    axStd = ts_axes(tabStats, [0 0.35 1 0.27]);
    axCorr = ts_axes(tabStats, [0 0 1 0.35]);
    uicontrol(tabStats, 'Style', 'pushbutton', 'String', 'Limits Cumulative', 'Units', 'normalized', ...
              'Position', [0.55 0.94 0.1 0.045], 'Callback', ts_cb(@ts_set_limits, [axMean axStd]));
    uicontrol(tabStats, 'Style', 'pushbutton', 'String', 'Save Cumulative', 'Units', 'normalized', ...
              'Position', [0.655 0.94 0.1 0.045], 'Callback', ts_cb(@ts_save_axes, [axMean axStd]));
    uicontrol(tabStats, 'Style', 'pushbutton', 'String', 'Limits Autocorr', 'Units', 'normalized', ...
              'Position', [0.77 0.94 0.1 0.045], 'Callback', ts_cb(@ts_set_limits, axCorr));
    uicontrol(tabStats, 'Style', 'pushbutton', 'String', 'Save Autocorr', 'Units', 'normalized', ...
              'Position', [0.875 0.94 0.1 0.045], 'Callback', ts_cb(@ts_save_axes, axCorr));
    hStatsMsg = uicontrol(tabStats, 'Style', 'text', 'String', '', 'Units', 'normalized', ...
              'Position', [0.02 0.885 0.95 0.04], 'HorizontalAlignment', 'left', 'ForegroundColor', [0.7 0.3 0]);

    %% --- TAB 3: HISTOGRAM & PHI_0 ---
    hNoise = uicontrol(tabHist, 'Style', 'checkbox', 'String', 'Add uniform noise in [-eps, +eps]', ...
              'Units', 'normalized', 'Position', [0.02 0.93 0.17 0.04], 'Callback', ts_cb(@cb_noise_toggle));
    hNorm = uicontrol(tabHist, 'Style', 'checkbox', 'String', 'Normalize the window to [0, 1] before adding noise', ...
              'Value', 1, 'Enable', 'off', 'Units', 'normalized', 'Position', [0.19 0.93 0.24 0.04], ...
              'Callback', ts_cb(@cb_norm_toggle), 'TooltipString', ...
              'As Potirakis et al. (2021), step 5. phi_0 and phi_l are then given in normalized units.');
    uicontrol(tabHist, 'Style', 'text', 'String', 'Noise eps:', 'Units', 'normalized', ...
              'Position', [0.43 0.925 0.05 0.04], 'HorizontalAlignment', 'right');
    hEps = uicontrol(tabHist, 'Style', 'edit', 'String', '0.01', 'Enable', 'off', 'Units', 'normalized', ...
              'Position', [0.485 0.93 0.05 0.045], 'Callback', ts_cb(@cb_values_changed), ...
              'TooltipString', 'The paper suggests eps ~ 1e-2 for normalized values.');
    uicontrol(tabHist, 'Style', 'text', 'String', 'Random seed:', 'Units', 'normalized', ...
              'Position', [0.54 0.925 0.06 0.04], 'HorizontalAlignment', 'right');
    hSeed = uicontrol(tabHist, 'Style', 'edit', 'String', '0', 'Enable', 'off', 'Units', 'normalized', ...
              'Position', [0.605 0.93 0.04 0.045], 'Callback', ts_cb(@cb_values_changed), ...
              'TooltipString', 'The same seed gives the same noise.');

    uicontrol(tabHist, 'Style', 'text', 'String', 'Binning:', 'Units', 'normalized', ...
              'Position', [0.01 0.865 0.05 0.04], 'HorizontalAlignment', 'right');
    hBinMode = uicontrol(tabHist, 'Style', 'popupmenu', 'String', {'Auto', 'Manual Number', 'Custom Edges'}, ...
              'Value', 2, 'Units', 'normalized', 'Position', [0.065 0.87 0.09 0.045]);
    uicontrol(tabHist, 'Style', 'text', 'String', 'Bins / edges:', 'Units', 'normalized', ...
              'Position', [0.16 0.865 0.06 0.04], 'HorizontalAlignment', 'right');
    hBins = uicontrol(tabHist, 'Style', 'edit', 'String', '50', 'Units', 'normalized', ...
              'Position', [0.225 0.87 0.17 0.045], 'TooltipString', ...
              'Number of bins (e.g. 50) or edges, space separated, may have unequal widths (e.g. 430 440 450 455 460 470 500)');
    hRange = uicontrol(tabHist, 'Style', 'checkbox', 'String', 'Set histogram min / max:', ...
              'Units', 'normalized', 'Position', [0.40 0.87 0.12 0.04]);
    hHMin = uicontrol(tabHist, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.52 0.87 0.06 0.045], 'TooltipString', 'Min');
    hHMax = uicontrol(tabHist, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.585 0.87 0.06 0.045], 'TooltipString', 'Max');
    hHistBtn = uicontrol(tabHist, 'Style', 'pushbutton', 'String', 'Calculate Histogram', 'Units', 'normalized', ...
              'Position', [0.66 0.865 0.13 0.055], 'BackgroundColor', [0.8 0.9 1], 'FontWeight', 'bold', ...
              'Callback', ts_cb(@cb_hist));

    uicontrol(tabHist, 'Style', 'text', 'String', 'Start of laminar regions, Phi_0:', 'Units', 'normalized', ...
              'Position', [0.01 0.805 0.15 0.04], 'HorizontalAlignment', 'right', 'FontWeight', 'bold');
    hPhi0 = uicontrol(tabHist, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.165 0.81 0.07 0.045], 'Callback', ts_cb(@cb_phi0_changed));
    hPhi0Btn = uicontrol(tabHist, 'Style', 'pushbutton', 'String', 'Select Phi_0 (Mouse)', 'Units', 'normalized', ...
              'Position', [0.245 0.81 0.11 0.045], 'Callback', ts_cb(@cb_mouse_phi0), ...
              'TooltipString', 'Click on the histogram (Esc cancels).');
    axHist = ts_axes(tabHist, [0 0 1 0.79]);
    uicontrol(tabHist, 'Style', 'pushbutton', 'String', 'Set Limits', 'Units', 'normalized', ...
              'Position', [0.37 0.81 0.08 0.045], 'Callback', ts_cb(@ts_set_limits, axHist));
    uicontrol(tabHist, 'Style', 'pushbutton', 'String', 'Save Plot', 'Units', 'normalized', ...
              'Position', [0.46 0.81 0.08 0.045], 'Callback', ts_cb(@ts_save_axes, axHist));
    hHistMsg = uicontrol(tabHist, 'Style', 'text', 'String', '', 'Units', 'normalized', ...
              'Position', [0.55 0.805 0.43 0.045], 'HorizontalAlignment', 'left', 'ForegroundColor', [0.7 0.3 0]);

    %% --- TAB 4: MCF ANALYSIS ---
    uicontrol(tabMCF, 'Style', 'text', 'String', 'Phi_l values:', 'Units', 'normalized', ...
              'Position', [0.005 0.935 0.06 0.04], 'HorizontalAlignment', 'right');
    hPhiLMode = uicontrol(tabMCF, 'Style', 'popupmenu', 'String', {'List of values', 'Equally spaced values'}, ...
              'Units', 'normalized', 'Position', [0.07 0.94 0.11 0.045], 'Callback', ts_cb(@cb_phil_mode));
    hPhiL = uicontrol(tabMCF, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
              'Position', [0.185 0.94 0.17 0.045], 'Callback', ts_cb(@cb_mcf_inputs_changed), ...
              'TooltipString', 'List (space separated), e.g. 470 473 476');
    uicontrol(tabMCF, 'Style', 'text', 'String', 'From:', 'Units', 'normalized', ...
              'Position', [0.36 0.935 0.03 0.04], 'HorizontalAlignment', 'right');
    hFrom = uicontrol(tabMCF, 'Style', 'edit', 'String', '', 'Units', 'normalized', 'Enable', 'off', ...
              'Position', [0.395 0.94 0.05 0.045], 'Callback', ts_cb(@cb_mcf_inputs_changed), ...
              'TooltipString', 'Empty = phi_0 (not itself used as a value)');
    uicontrol(tabMCF, 'Style', 'text', 'String', 'To:', 'Units', 'normalized', ...
              'Position', [0.445 0.935 0.02 0.04], 'HorizontalAlignment', 'right');
    hTo = uicontrol(tabMCF, 'Style', 'edit', 'String', '', 'Units', 'normalized', 'Enable', 'off', ...
              'Position', [0.47 0.94 0.05 0.045], 'Callback', ts_cb(@cb_mcf_inputs_changed), ...
              'TooltipString', 'Empty = largest value');
    uicontrol(tabMCF, 'Style', 'text', 'String', 'Number:', 'Units', 'normalized', ...
              'Position', [0.52 0.935 0.04 0.04], 'HorizontalAlignment', 'right');
    hNum = uicontrol(tabMCF, 'Style', 'edit', 'String', '6', 'Units', 'normalized', 'Enable', 'off', ...
              'Position', [0.565 0.94 0.03 0.045], 'Callback', ts_cb(@cb_mcf_inputs_changed));
    uicontrol(tabMCF, 'Style', 'text', 'String', 'Lmax for fitting:', 'Units', 'normalized', ...
              'Position', [0.60 0.935 0.08 0.04], 'HorizontalAlignment', 'right');
    hLmax = uicontrol(tabMCF, 'Style', 'edit', 'String', '40', 'Units', 'normalized', ...
              'Position', [0.685 0.94 0.035 0.045], 'Callback', ts_cb(@cb_mcf_inputs_changed), ...
              'TooltipString', '0 to include all points');
    hRunBtn = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'RUN ANALYSIS', 'Units', 'normalized', ...
              'Position', [0.73 0.935 0.1 0.055], 'BackgroundColor', [0.6 1 0.6], 'FontWeight', 'bold', ...
              'Callback', ts_cb(@cb_run_mcf));
    hSaveTxt = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save results (TXT)', 'Units', 'normalized', ...
              'Position', [0.84 0.94 0.075 0.045], 'Callback', ts_cb(@cb_save_txt));
    hSaveCsv = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save results (CSV)', 'Units', 'normalized', ...
              'Position', [0.92 0.94 0.075 0.045], 'Callback', ts_cb(@cb_save_csv));

    uicontrol(tabMCF, 'Style', 'text', 'String', 'View result for:', 'Units', 'normalized', ...
              'Position', [0.005 0.875 0.07 0.04], 'HorizontalAlignment', 'right');
    hSelect = uicontrol(tabMCF, 'Style', 'popupmenu', 'String', {'(Run Analysis First)'}, 'Units', 'normalized', ...
              'Position', [0.08 0.88 0.15 0.045], 'Callback', ts_cb(@cb_show_fit), ...
              'TooltipString', 'Or click a point of the p2 / p3 plot.');
    if withWavelet
        uicontrol(tabMCF, 'Style', 'text', 'String', 'Phi_l for the wavelet analysis:', 'Units', 'normalized', ...
                  'Position', [0.24 0.875 0.14 0.04], 'HorizontalAlignment', 'right', 'FontWeight', 'bold');
        hWPhiL = uicontrol(tabMCF, 'Style', 'edit', 'String', '', 'Units', 'normalized', ...
                  'Position', [0.385 0.88 0.07 0.045], 'Callback', ts_cb(@cb_wphil_changed), 'TooltipString', ...
                  'Confirm the automatic choice, use the phi_l shown on the left, or type a value.');
        hUseAuto = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Use the automatic choice', 'Units', 'normalized', ...
                  'Position', [0.46 0.88 0.12 0.045], 'Callback', ts_cb(@cb_use_auto), ...
                  'TooltipString', 'The phi_l with the smallest |p3|.');
        hUseShown = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Use the shown Phi_l', 'Units', 'normalized', ...
                  'Position', [0.585 0.88 0.11 0.045], 'Callback', ts_cb(@cb_use_shown), ...
                  'TooltipString', 'The phi_l selected in ''View result for'' (or clicked on the p2 / p3 plot).');
    end
    hExport = uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Export all (results, figures, settings)', ...
              'Units', 'normalized', 'Position', [0.80 0.88 0.195 0.045], 'Callback', ts_cb(@cb_export_all), ...
              'TooltipString', 'Write every result file, every figure (PNG) and the settings to one folder.');
    hMcfStale = uicontrol(tabMCF, 'Style', 'text', 'String', ...
              'Results out of date: the data or the settings changed after this run. Run the analysis again.', ...
              'Units', 'normalized', 'Position', [0.01 0.835 0.6 0.035], 'HorizontalAlignment', 'left', ...
              'ForegroundColor', [0.85 0 0], 'FontWeight', 'bold', 'Visible', 'off');

    axFit = ts_axes(tabMCF, [0 0.36 0.445 0.47]);
    axP2 = ts_axes(tabMCF, [0.49 0.595 0.46 0.235]);
    axP3 = ts_axes(tabMCF, [0.49 0.36 0.46 0.235]);
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Lim', 'Units', 'normalized', ...
              'Position', [0.45 0.77 0.03 0.03], 'Callback', ts_cb(@ts_set_limits, axFit));
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.45 0.735 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, axFit));
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Lim', 'Units', 'normalized', ...
              'Position', [0.955 0.77 0.03 0.03], 'Callback', ts_cb(@ts_set_limits, [axP2 axP3]));
    uicontrol(tabMCF, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
              'Position', [0.955 0.735 0.03 0.03], 'Callback', ts_cb(@ts_save_axes, [axP2 axP3]));
    RES_COLS = {'phi_l', 'p1', 'p1_err', 'p2', 'p2_err', 'p3', 'p3_err', 'R2', 'adj_R2', 'RMSE', 'SSE', ...
                'n_points', 'n_laminar', 'L_max_observed'};
    hTable = uitable(tabMCF, 'Units', 'normalized', 'Position', [0.01 0.02 0.64 0.33], ...
                     'ColumnName', RES_COLS, 'Data', cell(0, numel(RES_COLS)));
    MCF_HELP = {['Laminar lengths L = numbers of successive values with phi_0 < phi <= phi_l. Each ' ...
                 'distribution is fitted with f(L) = p1 L^-p2 exp(-p3 L) for 1 <= L <= Lmax.'], ...
                'p2 > 1 and p3 ~ 0 for a wide range of phi_l: critical dynamics.', ...
                'p2 < 1 and p3 ~ 0: tricritical crossover (departure from criticality).'};
    hMsg = uicontrol(tabMCF, 'Style', 'listbox', 'String', MCF_HELP, ...
                     'Units', 'normalized', 'Position', [0.66 0.02 0.33 0.33], 'Max', 2);

    %% --- TAB 5: WAVELET ANALYSIS ---
    if withWavelet
        hWInfo = uicontrol(tabWav, 'Style', 'text', 'String', ...
                  ['MCF on a long critical window to choose the laminar region (tab 4), followed by the ' ...
                   'wavelet-based detection of power-law behavior in the laminar-length distribution at ' ...
                   'all scales (Contoyiannis et al., 2020; 2025).'], 'Units', 'normalized', ...
                  'Position', [0.01 0.95 0.98 0.045], 'HorizontalAlignment', 'left');
        wPanel = uipanel('Parent', tabWav, 'Units', 'normalized', 'Position', [0 0 1 0.95], ...
                         'BorderType', 'none', 'BackgroundColor', get(hFig, 'Color'));
        wapi = ts_wavelet_panel(wPanel, @wavelet_input, @update_state);
    end

    for a = [axMain axMean axStd axCorr axHist axFit axP2 axP3], ts_apply_style(a); end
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
        % Reads column COL of the file; for a new file also fills the preview and the column list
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
        D.first = []; D.last = [];
        set(hFirst, 'String', ''); set(hLast, 'String', '');
        reset_analysis();
        plot_main();
        update_status();
        update_state();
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
            warndlg(sprintf('The first sample must come before the last sample (1-%d).', numel(D.raw)), ...
                    'Selection');
        end
    end

    function cb_mouse_select(~, ~)
        if isempty(D.raw), return; end
        title(axMain, 'Click the FIRST sample, then the LAST sample (Esc cancels)');
        x = ts_ginput(axMain, 2);
        if isempty(x)
            plot_main();
            return;
        end
        x = sort(round(x));
        s = max(1, x(1)); e = min(numel(D.raw), x(2));
        if s < e
            set_window(s, e);
        else
            plot_main();
        end
    end

    function set_window(s, e)
        D.first = s; D.last = e;
        set(hFirst, 'String', num2str(s)); set(hLast, 'String', num2str(e));
        reset_analysis();
        plot_main();
        update_status();
        update_state();
    end

    function reset_analysis()
        % A new file or window invalidates all the results (as the Python tools)
        D.results = []; D.phiL_vals = []; D.mcfStale = false; D.statsDone = false;
        set(hTable, 'Data', cell(0, numel(RES_COLS)));
        set(hSelect, 'String', {'(Run Analysis First)'}, 'Value', 1);
        set(hMsg, 'String', MCF_HELP, 'Value', 1);
        set(hMcfStale, 'Visible', 'off');
        for a = [axMean axStd axCorr axHist axFit axP2 axP3], cla(a, 'reset'); ts_apply_style(a); end
        set(hStatsMsg, 'String', ''); set(hHistMsg, 'String', '');
        if withWavelet
            set(hWPhiL, 'String', '');
            wapi.reset();
        end
    end

    function sec = section()
        if isempty(D.raw) || isempty(D.first)
            sec = [];
        else
            sec = D.raw(D.first:D.last);
        end
    end

    function update_status()
        if isempty(D.raw), return; end
        s = sprintf('Loaded %d points from column %d of %s.', numel(D.raw), D.col, D.file);
        if isempty(D.first)
            s = [s ' Select the critical window: type the first and last sample numbers or use the mouse.'];
        else
            n = D.last - D.first + 1;
            s = sprintf('%s  Critical window: samples #%d-#%d (N = %d).', s, D.first, D.last, n);
            if n < MIN_LEN
                s = sprintf('%s  WARNING: the critical window has %d values. %s', s, n, MIN_LEN_MSG);
            end
        end
        set(hStatus, 'String', s);
    end

    function plot_main()
        cla(axMain, 'reset');
        if isempty(D.raw), ts_apply_style(axMain); return; end
        n = numel(D.raw);
        h1 = plot(axMain, 1:n, D.raw, 'Color', COLOR_FULL, 'LineWidth', 1);
        hold(axMain, 'on');
        if ~isempty(D.first)
            h2 = plot(axMain, D.first:D.last, D.raw(D.first:D.last), 'Color', COLOR_CW, 'LineWidth', 1.2);
            ts_vline(axMain, D.first, '--', COLOR_CW, 2);
            ts_vline(axMain, D.last, '--', COLOR_CW, 2);
            legend(axMain, [h1 h2], {'Full Data', 'CW'}, 'Location', 'best');
            title(axMain, sprintf('Selected Window (samples #%d-#%d, N = %d)', D.first, D.last, ...
                                  D.last - D.first + 1));
        else
            legend(axMain, h1, {'Full Data'}, 'Location', 'best');
            title(axMain, 'Full Time Series');
        end
        hold(axMain, 'off');
        xlim(axMain, [1 max(n, 2)]);
        xlabel(axMain, 'Sample number'); ylabel(axMain, 'Amplitude');
        ts_apply_style(axMain);
    end

    %% =========================== GUIDANCE ===========================

    function update_state()
        % Enables the buttons whose step can run and shows the next step in the status bar
        hasWin = ~isempty(D.first);
        phi0ok = ~isnan(str2double(get(hPhi0, 'String')));
        hasRes = ~isempty(D.results);
        en = @(h, tf) set(h, 'Enable', ternary(tf, 'on', 'off'));
        en(hMouseSel, ~isempty(D.raw));
        en([hStatsBtn hHistBtn hPhi0Btn], hasWin);
        en(hRunBtn, hasWin && phi0ok);
        en([hSaveTxt hSaveCsv], hasRes);
        en(hExport, hasWin);
        wphOk = false;
        if withWavelet
            en([hUseAuto hUseShown], hasRes);
            wphOk = ~isnan(str2double(get(hWPhiL, 'String')));
            wapi.setRunEnabled(hasWin && phi0ok && wphOk);
        end
        if isempty(D.raw)
            s = 'Next step: load a data file (Tab 1).';
        elseif ~hasWin
            s = 'Next step: select the critical window (Tab 1).';
        elseif ~phi0ok
            if D.statsDone
                s = 'Next step: compute the histogram and set Phi_0 (Tab 3).';
            else
                s = ['Next step: check the stationarity of the window (Tab 2), then compute the ' ...
                     'histogram and set Phi_0 (Tab 3).'];
            end
        elseif ~hasRes
            s = 'Next step: enter the Phi_l values and run the MCF analysis (Tab 4).';
        elseif D.mcfStale
            s = 'Settings changed: run the MCF analysis again (Tab 4).';
        elseif withWavelet && ~wphOk
            s = 'Next step: choose Phi_l for the wavelet analysis (Tab 4).';
        elseif withWavelet && ~wapi.hasResults()
            s = 'Next step: run the wavelet analysis (Tab 5).';
        elseif withWavelet && wapi.isStale()
            s = 'Settings changed: run the wavelet analysis again (Tab 5).';
        else
            s = 'All steps done. Save the results, or use ''Export all'' (Tab 4).';
        end
        set(hBar, 'String', ['  ' s], 'ForegroundColor', [0 0 0]);
    end

    function mark_stale(mcf, wav)
        if mcf && ~isempty(D.results)
            D.mcfStale = true;
            set(hMcfStale, 'Visible', 'on');
        end
        if wav && withWavelet
            wapi.markStale();
        end
        update_state();
    end

    function cb_values_changed(~, ~)
        % noise eps or seed changed: the values of the order parameter change
        mark_stale(true, true);
    end

    function cb_mcf_inputs_changed(~, ~)
        mark_stale(true, false);
    end

    function cb_phil_mode(~, ~)
        if get(hPhiLMode, 'Value') == 1
            set(hPhiL, 'Enable', 'on'); set([hFrom hTo hNum], 'Enable', 'off');
        else
            set(hPhiL, 'Enable', 'off'); set([hFrom hTo hNum], 'Enable', 'on');
        end
        mark_stale(true, false);
    end

    %% =========================== STATISTICS ===========================

    function ok = need_window()
        ok = ~isempty(D.first);
        if ~ok
            msgbox('Please load a file and select the critical window first (Tab 1).', 'No Selection');
        end
    end

    function cb_stats(~, ~)
        if ~need_window(), return; end
        sec = section();
        w = round(str2double(get(hWin, 'String')));
        if isnan(w) || w < 50, w = 500; set(hWin, 'String', '500'); end
        maxLag = round(str2double(get(hMaxLag, 'String')));
        if isnan(maxLag) || maxLag < 10 || maxLag > 10000, maxLag = 500; set(hMaxLag, 'String', '500'); end
        msg = '';
        if numel(sec) < MIN_LEN
            msg = sprintf('The critical window has %d values. %s', numel(sec), MIN_LEN_MSG);
        end
        cla(axMean, 'reset'); cla(axStd, 'reset');
        if numel(sec) >= w
            [wins, means, stds] = ts_cumulative_stats(sec, w);
            plot(axMean, wins, means, '-o', 'Color', COLOR_MEAN, 'MarkerFaceColor', COLOR_MEAN, ...
                 'LineWidth', 1.5, 'MarkerSize', 4);
            ylabel(axMean, 'Mean');
            title(axMean, 'Cumulative Mean and Standard Deviation');
            plot(axStd, wins, stds, '-o', 'Color', COLOR_STD, 'MarkerFaceColor', COLOR_STD, ...
                 'LineWidth', 1.5, 'MarkerSize', 4);
            ylabel(axStd, 'Std Dev'); xlabel(axStd, 'End of window (samples)');
            xl = [0 numel(sec)]; xlim(axMean, xl); xlim(axStd, xl);
            set(axMean, 'XTickLabel', {});              % same x axis as the plot below
        else
            msg = strtrim([msg ' Selection shorter than the window step.']);
        end
        set(hStatsMsg, 'String', msg);
        corr = ts_autocorr(sec, maxLag);
        cla(axCorr, 'reset');
        plot(axCorr, 0:numel(corr) - 1, corr, 'k-', 'LineWidth', 1.5);
        xlim(axCorr, [0 max(numel(corr) - 1, 1)]);
        ts_hline(axCorr, 0, '-', [0.5 0.5 0.5], 1);
        title(axCorr, 'Autocorrelation Function'); xlabel(axCorr, 'Lag m'); ylabel(axCorr, 'C(m)/C(0)');
        ts_apply_style([axMean axStd axCorr]);
        D.statsDone = true;
        update_state();
    end

    %% =========================== HISTOGRAM AND PHI_0 ===========================

    function cb_noise_toggle(~, ~)
        st = ternary(get(hNoise, 'Value'), 'on', 'off');
        set([hNorm hEps hSeed], 'Enable', st);
        mark_stale(true, true);
        if ~isempty(D.first) && ~isempty(get(axHist, 'Children')), cb_hist(); end
    end

    function cb_norm_toggle(~, ~)
        % default eps: 0.01 for normalized values, 0.001 otherwise (as the Python tool)
        set(hEps, 'String', ternary(get(hNorm, 'Value'), '0.01', '0.001'));
        mark_stale(true, true);
        if ~isempty(D.first) && ~isempty(get(axHist, 'Children')), cb_hist(); end
    end

    function cb_phi0_changed(~, ~)
        mark_stale(true, true);
        if ~isempty(D.first), cb_hist(); end
    end

    function [phi, info] = get_phi()
        % Order parameter values: the window, optionally normalized and with uniform noise
        addNoise = logical(get(hNoise, 'Value'));
        normalize = addNoise && logical(get(hNorm, 'Value'));
        eps = str2double(get(hEps, 'String'));
        if isnan(eps) || eps < 0, eps = 0; end
        seed = round(str2double(get(hSeed, 'String')));
        if isnan(seed) || seed < 0, seed = 0; end
        [phi, info] = ts_prepare_phi(section(), addNoise, normalize, eps, seed);
    end

    function edges = hist_edges(phi)
        mode = get(hBinMode, 'Value');
        txt = get(hBins, 'String');
        rng_ = [];
        if mode ~= 3 && get(hRange, 'Value')
            lo = str2double(get(hHMin, 'String')); hi = str2double(get(hHMax, 'String'));
            if isnan(lo), lo = min(phi); set(hHMin, 'String', num2str(lo)); end
            if isnan(hi), hi = max(phi); set(hHMax, 'String', num2str(hi)); end
            if hi > lo
                rng_ = [lo hi];
            else
                set(hHistMsg, 'String', 'Max must be greater than Min.');
            end
        end
        switch mode
            case 1
                edges = ts_hist_edges(phi, 'auto', [], rng_);
            case 2
                nb = round(str2double(txt));
                if isnan(nb) || nb < 5 || nb > 10000, nb = 50; set(hBins, 'String', '50'); end
                edges = ts_hist_edges(phi, 'number', nb, rng_);
            otherwise
                e = str2double(regexp(strtrim(strrep(txt, ',', ' ')), '\s+', 'split'));
                if numel(e) < 2 || any(isnan(e))
                    set(hHistMsg, 'String', 'Invalid edges, using 50 bins.');
                    edges = ts_hist_edges(phi, 'number', 50, []);
                else
                    edges = ts_hist_edges(phi, 'edges', e, []);
                end
        end
    end

    function cb_hist(~, ~)
        if ~need_window(), return; end
        set(hHistMsg, 'String', '');
        [phi, info] = get_phi();
        edges = hist_edges(phi);
        counts = ts_histcounts(phi, edges);
        cla(axHist, 'reset');
        ts_draw_hist(axHist, edges, counts);
        yTop = max([counts 1]);
        xlim(axHist, [edges(1) edges(end)]); ylim(axHist, [0 yTop * 1.1]);
        phi0 = str2double(get(hPhi0, 'String'));
        if ~isnan(phi0)
            ts_vline(axHist, phi0, '--', 'r', 2);
            text(axHist, phi0, yTop * 1.05, '\phi_0 ', 'Color', 'r', 'FontSize', 16, 'HorizontalAlignment', 'right');
            if info.normalized && (phi0 < 0 || phi0 > 1)
                set(hHistMsg, 'String', 'Note: the values are normalized, so phi_0 should lie in [0, 1].');
            end
        end
        % phi_l values of the last laminar analysis, as Fig. 1(b) of Potirakis et al. (2021)
        for v = D.phiL_vals(:)'
            ts_vline(axHist, v, ':', [0.4 0.4 0.4], 1.5);
        end
        if ~isempty(D.phiL_vals)
            text(axHist, max(D.phiL_vals), yTop * 1.05, ' \phi_l', 'Color', [0.4 0.4 0.4], 'FontSize', 16);
        end
        title(axHist, 'Distribution of CW values');
        xlabel(axHist, ternary(info.normalized, 'Normalized value', 'Value')); ylabel(axHist, 'Count');
        ts_apply_style(axHist);
        update_state();
    end

    function cb_mouse_phi0(~, ~)
        if ~need_window(), return; end
        cb_hist();
        title(axHist, 'Click to set Phi_0 (Esc cancels)');
        x = ts_ginput(axHist, 1);
        if isempty(x)
            cb_hist();
            return;
        end
        set(hPhi0, 'String', num2str(x, 6));
        cb_phi0_changed();
    end

    %% =========================== MCF ANALYSIS ===========================

    function cb_run_mcf(~, ~)
        if ~need_window(), return; end
        phi0 = str2double(get(hPhi0, 'String'));
        if isnan(phi0)
            msgbox('Please set Phi_0 in Tab 3 first.', 'Error');
            return;
        end
        [phi, info] = get_phi();
        if get(hPhiLMode, 'Value') == 1
            vals = str2double(regexp(strtrim(strrep(get(hPhiL, 'String'), ',', ' ')), '\s+', 'split'));
            if any(isnan(vals)), vals = []; end
        else
            % "progressively increasing the number of equally spaced values" (paper, step 4).
            % 'From' is phi_0 by default, which is not itself a valid end point.
            a = str2double(get(hFrom, 'String')); b = str2double(get(hTo, 'String'));
            nv = round(str2double(get(hNum, 'String')));
            if isnan(a), a = phi0; end                       % empty 'From' = phi_0
            if isnan(b), b = max(phi); end                   % empty 'To' = largest value
            if isnan(nv) || nv < 2, nv = 6; set(hNum, 'String', '6'); end
            vals = linspace(a, b, nv + 1);
            vals = vals(2:end);
        end
        lmax = round(str2double(get(hLmax, 'String')));
        if isnan(lmax) || lmax < 0, lmax = 40; set(hLmax, 'String', '40'); end

        msgs = {};
        invalid = vals(vals <= phi0);
        vals = vals(vals > phi0);
        if ~isempty(invalid)
            msgs{end + 1} = sprintf('Ignored phi_l values not greater than phi_0 = %g: %s', phi0, ...
                                    strjoin(arrayfun(@(v) sprintf('%g', v), invalid, 'UniformOutput', false), ', '));
        end
        if isempty(vals)
            msgs{end + 1} = 'Please enter at least one phi_l value greater than phi_0.';
            set(hMsg, 'String', msgs, 'Value', 1);
            return;
        end

        res = struct('phi_l', {}, 'p1', {}, 'p1_err', {}, 'p2', {}, 'p2_err', {}, 'p3', {}, 'p3_err', {}, ...
                     'R2', {}, 'adj_R2', {}, 'RMSE', {}, 'SSE', {}, 'n_points', {}, 'n_laminar', {}, ...
                     'L_max_observed', {}, 'x_fit', {}, 'y_fit', {});
        solver = '';
        for v = vals
            L = ts_laminar_lengths(phi, phi0, v);
            if isempty(L)
                msgs{end + 1} = sprintf('phi_l = %g: no laminar regions found.', v); %#ok<AGROW>
                continue;
            end
            [c, n] = ts_laminar_distribution(L);
            lObs = max(L);
            % Empirical rule of the paper (step 4): P(L) non-zero at least up to L = 20-30
            if lObs < 20
                msgs{end + 1} = sprintf(['phi_l = %g: P(L) is non-zero only up to L = %d. The method requires ' ...
                    'non-zero values at least up to L = 20-30; consider adding uniform noise (Tab 3).'], v, lObs); %#ok<AGROW>
            elseif lObs < 30
                msgs{end + 1} = sprintf('phi_l = %g: P(L) is non-zero up to L = %d (borderline for the L = 20-30 rule).', ...
                                        v, lObs); %#ok<AGROW>
            end
            mask = n > 0;
            if lmax > 0, mask = mask & c <= lmax; end
            x = c(mask); y = n(mask);
            if numel(x) < 4
                msgs{end + 1} = sprintf('phi_l = %g: not enough points to fit (at least 4 non-empty bins are needed).', v); %#ok<AGROW>
                continue;
            end
            try
                f = ts_fit_tpl(x, y);
            catch ME
                msgs{end + 1} = sprintf('phi_l = %g: fit failed: %s', v, ME.message); %#ok<AGROW>
                continue;
            end
            solver = f.solver;
            if ~isempty(f.at_bound)
                msgs{end + 1} = sprintf('phi_l = %g: parameter(s) %s reached the fit bounds; their values and errors are not reliable.', ...
                                        v, strjoin(f.at_bound, ', ')); %#ok<AGROW>
            end
            k = numel(res) + 1;
            res(k).phi_l = v; res(k).p1 = f.p1; res(k).p1_err = f.p1_err; res(k).p2 = f.p2;
            res(k).p2_err = f.p2_err; res(k).p3 = f.p3; res(k).p3_err = f.p3_err; res(k).R2 = f.R2;
            res(k).adj_R2 = f.adj_R2; res(k).RMSE = f.RMSE; res(k).SSE = f.SSE; res(k).n_points = f.n_points;
            res(k).n_laminar = numel(L); res(k).L_max_observed = lObs; res(k).x_fit = x; res(k).y_fit = y;
        end
        D.results = res; D.phiL_vals = vals;
        D.runLmax = lmax; D.runPhi0 = phi0; D.runInfo = info;
        D.mcfStale = false;
        set(hMcfStale, 'Visible', 'off');

        if isempty(res)
            msgs{end + 1} = 'No valid laminar regions found.';
            set(hMsg, 'String', msgs, 'Value', 1);
            set(hTable, 'Data', cell(0, numel(RES_COLS)));
            set(hSelect, 'String', {'(Run Analysis First)'}, 'Value', 1);
            for a = [axFit axP2 axP3], cla(a, 'reset'); ts_apply_style(a); end
            update_state();
            return;
        end
        msgs{end + 1} = sprintf('Fit solver: %s.', solver);
        set(hSelect, 'String', arrayfun(@(r) sprintf('phi_l = %g', r.phi_l), res, 'UniformOutput', false), 'Value', 1);
        tab = cell(numel(res), numel(RES_COLS));
        for k = 1:numel(res)
            for j = 1:numel(RES_COLS)
                val = res(k).(RES_COLS{j});
                if j >= 12, tab{k, j} = val; else, tab{k, j} = sprintf('%.4f', val); end
            end
        end
        set(hTable, 'Data', tab);
        plot_exponents();
        cb_show_fit();

        if withWavelet
            [~, b] = min(abs([res.p3]));
            msgs{end + 1} = sprintf('Automatic choice (smallest |p3|): phi_l = %g (p3 = %.4f +/- %.4f, p2 = %.3f)', ...
                                    res(b).phi_l, res(b).p3, res(b).p3_err, res(b).p2);
            if isnan(str2double(get(hWPhiL, 'String')))
                set(hWPhiL, 'String', num2str(res(b).phi_l, 8));
            end
            msgs{end + 1} = 'Confirm or change ''Phi_l for the wavelet analysis'', then go to Tab 5.';
        end
        set(hMsg, 'String', msgs, 'Value', 1);
        if ~isempty(get(axHist, 'Children')), cb_hist(); end   % show the phi_l lines
        update_state();
    end

    function plot_exponents()
        res = D.results;
        cla(axP2, 'reset'); cla(axP3, 'reset');
        e2 = errorbar(axP2, [res.phi_l], [res.p2], [res.p2_err], '-o');
        set(e2, 'Color', COLOR_P2, 'MarkerFaceColor', COLOR_P2, 'LineWidth', 1.5, 'MarkerSize', 6);
        ylabel(axP2, 'p_2'); title(axP2, 'Exponents p_2, p_3 vs \phi_l (click a point)');
        e3 = errorbar(axP3, [res.phi_l], [res.p3], [res.p3_err], '-o');
        set(e3, 'Color', COLOR_P3, 'MarkerFaceColor', COLOR_P3, 'LineWidth', 1.5, 'MarkerSize', 6);
        ylabel(axP3, 'p_3'); xlabel(axP3, '\phi_l');
        if numel(res) > 1
            xl = [min([res.phi_l]) max([res.phi_l])]; pad = 0.05 * diff(xl);
            xlim(axP2, xl + [-pad pad]); xlim(axP3, xl + [-pad pad]);
        end
        ts_hline(axP2, 1, '--', 'k', 2);                     % critical limit p2 = 1
        ts_hline(axP3, 0, ':', [0.5 0.5 0.5], 1);
        ts_apply_style([axP2 axP3]);
        % a click on a point shows its fit (linked selection)
        for a = [axP2 axP3]
            set(a, 'ButtonDownFcn', ts_cb(@cb_click_exponents));
            set(get(a, 'Children'), 'ButtonDownFcn', ts_cb(@cb_click_exponents));
        end
    end

    function cb_click_exponents(src, ~)
        if isempty(D.results), return; end
        ax = ancestor(src, 'axes');
        cp = get(ax, 'CurrentPoint');
        [~, b] = min(abs([D.results.phi_l] - cp(1, 1)));
        set(hSelect, 'Value', b);
        cb_show_fit();
    end

    function cb_show_fit(~, ~)
        if isempty(D.results), return; end
        k = get(hSelect, 'Value');
        if k > numel(D.results), k = 1; set(hSelect, 'Value', 1); end
        r = D.results(k);
        cla(axFit, 'reset');
        loglog(axFit, r.x_fit, r.y_fit, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 6);
        hold(axFit, 'on');
        xs = logspace(log10(min(r.x_fit)), log10(max(r.x_fit)), 200);
        loglog(axFit, xs, ts_tpl([r.p1 r.p2 r.p3], xs), 'r-', 'LineWidth', 2.5);
        hold(axFit, 'off');
        set(axFit, 'XScale', 'log', 'YScale', 'log');
        legend(axFit, {'Data', 'Fit'}, 'Location', 'southwest');
        xlabel(axFit, 'Laminar Length L'); ylabel(axFit, 'P(L)');
        title(axFit, sprintf('Distribution of Laminar lengths (\\phi_0 = %g, \\phi_l = %g)', D.runPhi0, r.phi_l));
        text(axFit, 0.95, 0.95, sprintf('p_2 = %.3f \\pm %.3f\np_3 = %.3f \\pm %.3f\nR^2 = %.4f', ...
             r.p2, r.p2_err, r.p3, r.p3_err, r.R2), 'Units', 'normalized', 'VerticalAlignment', 'top', ...
             'HorizontalAlignment', 'right', 'BackgroundColor', 'w', 'EdgeColor', 'k', 'FontSize', 12);
        ts_apply_style(axFit);
        ts_log_ticks(axFit);
        % mark the shown phi_l on the p2 / p3 plots
        delete(findobj([axP2 axP3], 'Tag', 'ts_selected'));
        for a = [axP2 axP3]
            hold(a, 'on');
            if a == axP2, yv = r.p2; else, yv = r.p3; end
            plot(a, r.phi_l, yv, 'o', 'MarkerSize', 13, 'Color', 'r', 'LineWidth', 2, 'Tag', 'ts_selected', ...
                 'ButtonDownFcn', ts_cb(@cb_click_exponents));
            hold(a, 'off');
        end
    end

    function write_mcf_txt(fullPath)
        info = D.runInfo;
        fid = fopen(fullPath, 'w', 'n', 'UTF-8');
        fprintf(fid, '# Method of Critical Fluctuations (MCF) - results\n');
        fprintf(fid, '# Date: %s\n', datestr(now, 'yyyy-mm-dd HH:MM'));
        fprintf(fid, '# Data file: %s, column %d\n', D.file, D.col);
        fprintf(fid, '# Critical window: samples #%d to #%d (N = %d)\n', D.first, D.last, D.last - D.first + 1);
        fprintf(fid, '# Normalized to [0,1]: %s\n', ternary(info.normalized, 'True', 'False'));
        if isempty(info.noise_seed), sd = 'None'; else, sd = num2str(info.noise_seed); end
        fprintf(fid, '# Uniform noise epsilon: %g, seed: %s\n', info.noise_eps, sd);
        fprintf(fid, '# phi_0 = %g; laminar condition: phi_0 < phi <= phi_l\n', D.runPhi0);
        if D.runLmax > 0, lm = num2str(D.runLmax); else, lm = 'max'; end
        fprintf(fid, '# Fit: f(L) = p1 * L^-p2 * exp(-p3*L), unweighted least squares, 1 <= L <= %s\n', lm);
        fprintf(fid, '# Errors are standard errors; adj_R2, RMSE, SSE as in MATLAB''s gof (dfe = n_points - 3)\n');
        if D.mcfStale
            fprintf(fid, '# NOTE: the settings were changed after this run (results out of date).\n');
        end
        write_table(fid, sprintf('\t'), '%.6g');
        fclose(fid);
    end

    function write_mcf_csv(fullPath)
        fid = fopen(fullPath, 'w', 'n', 'UTF-8');
        write_table(fid, ',', '%.17g');
        fclose(fid);
    end

    function cb_save_txt(~, ~)
        if isempty(D.results)
            msgbox('No results to save. Run the analysis first.', 'Warning');
            return;
        end
        [file, path] = uiputfile('mcf_results.txt', 'Save results');
        if isequal(file, 0), return; end
        write_mcf_txt(fullfile(path, file));
        msgbox(['Results saved to ' file], 'Saved');
    end

    function cb_save_csv(~, ~)
        if isempty(D.results)
            msgbox('No results to save. Run the analysis first.', 'Warning');
            return;
        end
        [file, path] = uiputfile('mcf_results.csv', 'Save results');
        if isequal(file, 0), return; end
        write_mcf_csv(fullfile(path, file));
        msgbox(['Results saved to ' file], 'Saved');
    end

    function write_table(fid, sep, fmt)
        fprintf(fid, '%s\n', strjoin(RES_COLS, sep));
        for k = 1:numel(D.results)
            parts = cell(1, numel(RES_COLS));
            for j = 1:numel(RES_COLS)
                val = D.results(k).(RES_COLS{j});
                if j >= 12, parts{j} = sprintf('%d', val); else, parts{j} = sprintf(fmt, val); end
            end
            fprintf(fid, '%s\n', strjoin(parts, sep));
        end
    end

    %% =========================== CHOICE OF PHI_L (WAVELET) ===========================

    function cb_use_auto(~, ~)
        if isempty(D.results), return; end
        [~, b] = min(abs([D.results.p3]));
        set(hWPhiL, 'String', num2str(D.results(b).phi_l, 8));
        cb_wphil_changed();
    end

    function cb_use_shown(~, ~)
        if isempty(D.results), return; end
        set(hWPhiL, 'String', num2str(D.results(get(hSelect, 'Value')).phi_l, 8));
        cb_wphil_changed();
    end

    function cb_wphil_changed(~, ~)
        mark_stale(false, true);
    end

    function in = wavelet_input()
        % Input of the wavelet analysis: laminar lengths at ALL scales for the chosen phi_l
        if isempty(D.first)
            error('Please load a file and select the critical window first (Tab 1).');
        end
        phi0 = str2double(get(hPhi0, 'String'));
        phil = str2double(get(hWPhiL, 'String'));
        if isnan(phi0)
            error('Please set Phi_0 in Tab 3 first.');
        end
        if isnan(phil)
            error('Choose Phi_l in the ''MCF Analysis'' tab first.');
        end
        if phil <= phi0
            error('Phi_l = %g must be greater than Phi_0 = %g.', phil, phi0);
        end
        [phi, info] = get_phi();
        L = ts_laminar_lengths(phi, phi0, phil);
        if isempty(L)
            error('No laminar lengths found.');
        end
        n = D.last - D.first + 1;
        txt = sprintf(['Laminar region: phi_0 = %g < phi <= phi_l = %g, all scales (no L_max cut). ' ...
                       '%d laminar lengths; largest L = %d.'], phi0, phil, numel(L), max(L));
        if n < MIN_LEN
            txt = sprintf('%s  WARNING: the critical window has %d values. %s', txt, n, MIN_LEN_MSG);
        end
        set(hWInfo, 'String', txt);
        edges = hist_edges(phi);
        in.P = ts_laminar_counts(L);
        in.meta = struct('file', D.file, 'column', D.col, 'first', D.first, 'last', D.last, 'n', n);
        if isempty(info.noise_seed), sd = 'None'; else, sd = num2str(info.noise_seed); end
        in.header_extra = {sprintf('# Normalized to [0,1]: %s; uniform noise epsilon: %g, seed: %s', ...
                                   ternary(info.normalized, 'True', 'False'), info.noise_eps, sd), ...
                           sprintf('# Laminar region: phi_0 = %g < phi <= phi_l = %g', phi0, phil)};
        in.drawPanelA = @(ax) panel_a(ax, phi, edges, phi0, phil);
        in.default_lo = 150;
        in.default_hi = min(800, max(max(L), 160));
        in.file_tag = sprintf('wavelet_phil_%g', phil);
        in.info = sprintf('%d laminar lengths; largest L = %d.', numel(L), max(L));
    end

    %% =========================== SETTINGS AND EXPORT ===========================

    function st = get_settings()
        st = struct();
        st.app = appName;
        st.version = 1;
        st.file = D.path; st.column = D.col; st.first = D.first; st.last = D.last;
        st.stats = struct('w', get(hWin, 'String'), 'maxlag', get(hMaxLag, 'String'));
        st.hist = struct('noise', get(hNoise, 'Value'), 'normalize', get(hNorm, 'Value'), ...
                         'eps', get(hEps, 'String'), 'seed', get(hSeed, 'String'), ...
                         'binMode', get(hBinMode, 'Value'), 'bins', get(hBins, 'String'), ...
                         'useRange', get(hRange, 'Value'), 'min', get(hHMin, 'String'), ...
                         'max', get(hHMax, 'String'), 'phi0', get(hPhi0, 'String'));
        st.mcf = struct('mode', get(hPhiLMode, 'Value'), 'list', get(hPhiL, 'String'), ...
                        'from', get(hFrom, 'String'), 'to', get(hTo, 'String'), ...
                        'number', get(hNum, 'String'), 'lmax', get(hLmax, 'String'));
        if withWavelet
            st.wavelet_phil = get(hWPhiL, 'String');
            st.wavelet = wapi.getSettings();
        end
    end

    function cb_save_settings(~, ~)
        [file, path] = uiputfile([lower(appName) '_settings.mat'], 'Save settings');
        if isequal(file, 0), return; end
        settings = get_settings(); %#ok<NASGU>
        save(fullfile(path, file), 'settings');
        msgbox(['Settings saved to ' file], 'Saved');
    end

    function cb_load_settings(~, ~)
        [file, path] = uigetfile('*.mat', 'Load settings');
        if isequal(file, 0), return; end
        tmp = load(fullfile(path, file));
        if ~isfield(tmp, 'settings')
            errordlg('This file does not contain toolbox settings.', 'Load settings');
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
        set(hWin, 'String', st.stats.w); set(hMaxLag, 'String', st.stats.maxlag);
        h = st.hist;
        set(hNoise, 'Value', h.noise); set(hNorm, 'Value', h.normalize); set(hEps, 'String', h.eps);
        set(hSeed, 'String', h.seed); set(hBinMode, 'Value', h.binMode); set(hBins, 'String', h.bins);
        set(hRange, 'Value', h.useRange); set(hHMin, 'String', h.min); set(hHMax, 'String', h.max);
        set(hPhi0, 'String', h.phi0);
        set([hNorm hEps hSeed], 'Enable', ternary(h.noise, 'on', 'off'));
        m = st.mcf;
        set(hPhiLMode, 'Value', m.mode); set(hPhiL, 'String', m.list); set(hFrom, 'String', m.from);
        set(hTo, 'String', m.to); set(hNum, 'String', m.number); set(hLmax, 'String', m.lmax);
        cb_phil_mode();
        if withWavelet && isfield(st, 'wavelet')
            set(hWPhiL, 'String', st.wavelet_phil);
            wapi.setSettings(st.wavelet);
        end
        if ~isempty(D.first) && ~isnan(str2double(h.phi0)), cb_hist(); end
        update_state();
        msgbox(['Settings loaded. The results are not stored in the settings file: run the analyses ' ...
                'again (Tabs 2-5).'], 'Load settings');
    end

    function cb_export_all(~, ~)
        if isempty(D.first), return; end
        folder = ts_pick_folder('Folder for all the results');
        if isempty(folder), return; end
        files = {};
        export_if(axMain, 'data_window.png');
        if D.statsDone
            export_if([axMean axStd], 'statistics_cumulative.png');
            export_if(axCorr, 'statistics_autocorrelation.png');
        end
        export_if(axHist, 'histogram_phi0.png');
        if ~isempty(D.results)
            write_mcf_txt(fullfile(folder, 'mcf_results.txt'));
            write_mcf_csv(fullfile(folder, 'mcf_results.csv'));
            files = [files, {'mcf_results.txt', 'mcf_results.csv'}];
            export_if([axP2 axP3], 'mcf_exponents.png');
            keep = get(hSelect, 'Value');
            for k = 1:numel(D.results)             % one figure of the fit for every phi_l
                set(hSelect, 'Value', k);
                cb_show_fit();
                export_if(axFit, sprintf('mcf_fit_phil_%g.png', D.results(k).phi_l));
            end
            set(hSelect, 'Value', keep);
            cb_show_fit();
        end
        if withWavelet
            files = [files, wapi.exportTo(folder)];
        end
        settings = get_settings(); %#ok<NASGU>
        save(fullfile(folder, [lower(appName) '_settings.mat']), 'settings');
        files{end + 1} = [lower(appName) '_settings.mat'];
        msgbox([{sprintf('%d files written to %s:', numel(files), folder)}, files], 'Export all');

        function export_if(ax, name)
            if ~isempty(get(ax(1), 'Children'))
                ts_export_axes(ax, fullfile(folder, name), 'png', 300);
                files{end + 1} = name;
            end
        end
    end
end

function panel_a(ax, phi, edges, phi0, phil)
% Panel A of Figure 4: distribution of the order parameter with phi_0 (solid), phi_L (dashed)
% and an arrow from phi_0 to phi_L.
    counts = ts_histcounts(phi, edges);
    ts_draw_hist(ax, edges, counts, 'none', [0.12 0.25 0.75]);
    top = max([counts 1]);
    xlim(ax, [edges(1) edges(end)]); ylim(ax, [0 top * 1.3]);
    line(ax, [phi0 phi0], [0 top * 1.3], 'Color', 'k', 'LineWidth', 2);
    line(ax, [phil phil], [0 top * 1.3], 'Color', [0 0.6 0], 'LineStyle', '--', 'LineWidth', 2);
    line(ax, [phi0 phil], top * [1.12 1.12], 'Color', 'r', 'LineWidth', 2);             % arrow phi_0 -> phi_L
    line(ax, phil, top * 1.12, 'Color', 'r', 'Marker', '>', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
    text(ax, phi0, top * 1.22, '\phi_0 ', 'HorizontalAlignment', 'right', 'FontSize', 12);
    text(ax, phil, top * 1.22, ' \phi_L', 'HorizontalAlignment', 'left', 'FontSize', 12);
    xlabel(ax, '\phi'); ylabel(ax, 'Count');
end

function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end
