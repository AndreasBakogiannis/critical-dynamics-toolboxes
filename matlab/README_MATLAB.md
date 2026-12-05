# MATLAB toolboxes (MCF, Wavelet, PNA-STSM)

MATLAB versions of `mcf.py`, `wavelet.py` and `pna_stsm.py`, with the same steps, defaults,
numerical definitions and results files. Keep all `.m` files in one folder (or add it to the path).

| Start with | Python counterpart |
|---|---|
| `MCF`      | `mcf.py` |
| `Wavelet`  | `wavelet.py` |
| `PNA_STSM` | `pna_stsm.py` |
| `test_toolboxes` | checks the numerical functions against the Python results on the example data |

Shared functions (as `ts_common.py` / `ts_wavelet.py`):

* data and statistics: `ts_read_series`, `ts_cumulative_stats`, `ts_autocorr`, `ts_prepare_phi`, `ts_hist_edges`, `ts_histcounts`
* MCF: `ts_laminar_lengths`, `ts_laminar_distribution`, `ts_tpl`, `ts_fit_tpl`
* wavelet: `ts_laminar_counts`, `ts_wavelet_R_lambda`, `ts_wavelet_scan`, `ts_theoretical_R`, `ts_solve_p`, `ts_candidate_dmax`, `ts_classify_Q`, `ts_classify_p`, `ts_wavelet_panel` (user interface)
* PNA: `ts_zeta3`, `ts_pna_field`, `ts_pna_lengths`
* user interface: `ts_mcf_app`, `ts_axes`, `ts_resize`, `ts_window`, `ts_cb`, `ts_ginput`, `ts_preview_file`, `ts_export_axes`, `ts_pick_folder`, `ts_font_setup`, `ts_apply_style`, `ts_log_ticks`, `ts_set_limits`, `ts_save_axes`, `ts_draw_hist`, `ts_vline`, `ts_hline`

User interface

* The status bar at the bottom of the window shows the next step; buttons are enabled only
  when their step can run.
* Tab 1 shows a preview of the first rows of the file; the column is chosen from a list
  (with the header names, if the file has a header).
* When the data or a setting changes after a run, the results are marked "out of date" (red
  text) until the analysis is run again; result files saved in that state carry a note.
* In the MCF tab, a click on a point of the p2 / p3 plot shows the fit for that phi_l.
* Mouse selections can be cancelled with Esc; errors are shown in a dialog.
* "Save settings" / "Load settings" (Tab 1) store and restore every setting in a .mat file.
* "Export all" writes all result files, all figures (PNG, 300 dpi) and the settings to one folder.
* The window opens at a size that fits the screen (docked in MATLAB Online); fonts follow
  the window size. Each plot keeps its title and labels inside its own region (`ts_axes`), so
  plots do not overlap when the window becomes smaller.

Notes

* Column numbers and sample numbers start from 1; the first and the last sample are both included.
* The fit uses the Curve Fitting Toolbox (`fit`) when it is installed, otherwise a built-in
  Levenberg-Marquardt solver; standard errors are computed as in `curve_fit` (cov = inv(J'J)·SSE/(n−3)).
* MATLAB and NumPy have different random generators: with noise, the same seed gives
  different noise values in the two toolboxes (same statistics).
* Requires MATLAB R2016b or later (no other toolbox is required).
