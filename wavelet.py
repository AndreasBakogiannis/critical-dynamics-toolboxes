"""
wavelet.py - Wavelet-based detection of scaling behavior in laminar-length distributions.

Run with:  streamlit run wavelet.py
(ts_common.py must be in the same folder.)

Workflow (supervisor's specifications):
  (a) MCF as in mcf.py on a LONG critical window (> ~100,000 values); the phi_l giving the
      smallest |p3| is proposed automatically and the user confirms it or chooses another one
      (by clicking on the p2/p3 plot or by typing it);
  (b) the laminar-length distribution for that phi_l is used at ALL scales (no L_max cut);
  (c) the wavelet-based algorithm of Contoyiannis et al., Front. Complex Syst. (2025),
      Sect. 2.2.2 (first introduced in Contoyiannis et al., Phys. Rev. E 101, 052104 (2020)):
        1. lambda(Delta) from Eq. 10 and Q_lambda from Eq. 12 (last ten values) -> Delta_max,
        2. <R> from Eq. 11 over the last ten values,
        3. exponent p by solving Eq. 11 numerically for a pure power law f(i) = c i^-p;
  (d) a figure like Figure 4 of the paper, with Delta_max printed on panel C.

The numerical definitions follow the supervisor's two reference Fortran programs exactly
(integer division of the scale limits, inclusive sums for the data, exclusive sums for the
theoretical power law).
"""
import numpy as np
import streamlit as st
import ts_common as tc
import ts_wavelet as tw

# =====================================================================================
# App
# =====================================================================================

st.set_page_config(page_title="Wavelet-based Scaling Identification", layout="wide", page_icon="🌊")
st.title("🌊 Wavelet-based Detection of Scaling Behavior")
st.markdown("""
MCF on a long critical window to choose the laminar region, followed by the wavelet-based detection of
power-law behavior in the laminar-length distribution at all scales (Contoyiannis et al., 2020; 2025).
""")

tc.init_state(dict(selected_phi_l=None, auto_phi_l_run_id=-1, wl_params=None))
uploaded_file, col_idx = tc.render_sidebar()

MIN_LEN = 100_000
MIN_LEN_MSG = ("The wavelet-based method needs a much longer window than MCF (e.g. more than 100,000 values), "
               "so that the laminar-length distribution extends to large scales.")

if uploaded_file is not None:
    raw_data = tc.load_data(uploaded_file, col_idx, reset_keys=('selected_phi_l', 'wl_params'))
    if raw_data is not None:
        st.info("ℹ️ " + MIN_LEN_MSG)
        step, start_val, end_val, section = tc.select_window(raw_data)

        if section is not None:
            tab1, tab2, tab3, tab4 = st.tabs(["📊 Statistics", "📐 Histogram & φ₀", "📉 Laminar Analysis (MCF)",
                                              "🌊 Wavelet Analysis"])
            with tab1:
                tc.render_statistics_tab(raw_data, section, start_val, end_val, step,
                                         min_len=MIN_LEN, min_len_msg=MIN_LEN_MSG)
            with tab2:
                data_hist, processing_info, hist_settings = tc.render_histogram_tab(section)

            meta = dict(file=uploaded_file.name, column=col_idx + 1, first=start_val + 1,
                        last=end_val, n=len(section), **processing_info)

            # ---------------- (a) MCF and choice of phi_l ----------------
            with tab3:
                st.info("Run MCF for several φₗ values (e.g. 'Equally spaced values', L_max = 40). The φₗ with the "
                        "smallest |p₃| is proposed automatically; confirm it or choose another one.")
                st.checkbox("Choose φₗ by clicking on a point of the p₂/p₃ plot", key="phi_l_click_mode")
                res_df = tc.render_laminar_tab(data_hist, meta, selectable=True)

                st.divider()
                st.subheader("φₗ for the wavelet analysis")
                best = None
                if res_df is not None and len(res_df) > 0:
                    best = res_df.loc[res_df['p3'].abs().idxmin()]
                    # A new MCF run proposes its own best phi_l
                    if st.session_state.auto_phi_l_run_id != st.session_state.mcf_run_id:
                        st.session_state.auto_phi_l_run_id = st.session_state.mcf_run_id
                        st.session_state.selected_phi_l = float(best['phi_l'])
                    st.success(f"Automatic choice (smallest |p₃|): φₗ = {best['phi_l']:g}  "
                               f"(p₃ = {best['p3']:.4f} ± {best['p3_err']:.4f}, p₂ = {best['p2']:.3f})")

                    def _use_auto(v=float(best['phi_l'])):
                        st.session_state.selected_phi_l = v
                    st.button("Use the automatic choice", on_click=_use_auto)
                st.number_input("φₗ used in the wavelet analysis", key="selected_phi_l",
                                format="%.4f", help="Confirm the automatic choice, click on the p₂/p₃ plot, or type a value.")

            # ---------------- (b)-(d) Wavelet analysis ----------------
            with tab4:
                st.subheader("Wavelet-based Scaling Identification")
                phi_0, phi_l = st.session_state.phi_0, st.session_state.selected_phi_l
                if len(section) < MIN_LEN:
                    st.warning(f"The critical window has {len(section):,} values. " + MIN_LEN_MSG)
                if phi_l is None:
                    st.info("Choose φₗ in the 'Laminar Analysis (MCF)' tab first.")
                elif phi_l <= phi_0:
                    st.error(f"φₗ = {phi_l:g} must be greater than φ₀ = {phi_0:g}.")
                else:
                    st.markdown(f"Laminar region: **φ₀ = {phi_0:g} < φ ≤ φₗ = {phi_l:g}**, all scales (no L_max cut).")
                    lengths = tc.get_laminar_lengths(data_hist, phi_0, phi_l)
                    if len(lengths) == 0:
                        st.error("No laminar lengths found.")
                        st.stop()
                    P = tw.laminar_counts(lengths)
                    l_max_obs = int(lengths.max())
                    st.caption(f"{len(lengths):,} laminar lengths; largest L = {l_max_obs}.")

                    tw.render_wavelet_analysis(
                        P, meta, panel_a=tw.mcf_panel_a(data_hist, hist_settings, phi_0, phi_l), key="wl",
                        default_lo=150, default_hi=min(800, max(l_max_obs, 160)),
                        header_extra=[f"# Normalized to [0,1]: {meta['normalized']}; uniform noise epsilon: "
                                      f"{meta['noise_eps']:g}, seed: {meta['noise_seed']}",
                                      f"# Laminar region: phi_0 = {phi_0:g} < phi <= phi_l = {phi_l:g}"],
                        file_tag=f"wavelet_phil_{phi_l:g}")
