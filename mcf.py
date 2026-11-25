"""
mcf.py - Method of Critical Fluctuations (MCF) toolbox.

Run with:  streamlit run mcf.py
(ts_common.py must be in the same folder.)

All the building blocks (data import, window selection, statistics, histogram, laminar
analysis, publication export) live in ts_common.py and are shared with the other toolboxes.
Reference: Potirakis et al., Eur. Phys. J. Spec. Top. 230, 151-177 (2021), Sect. 3.1.
"""
import streamlit as st
import ts_common as tc

st.set_page_config(page_title="Method of Critical Fluctuations", layout="wide", page_icon="📈")

st.title("📈 Method of Critical Fluctuations (MCF)")
st.markdown("""
This toolbox allows you to analyze time series data using the Method of Critical Fluctuations.
Import your data, select a critical window, and analyze statistics and laminar length distributions.
""")

tc.init_state()
uploaded_file, col_idx = tc.render_sidebar()

if uploaded_file is not None:
    raw_data = tc.load_data(uploaded_file, col_idx)
    if raw_data is not None:
        step, start_val, end_val, section = tc.select_window(raw_data)

        if section is not None:
            tab1, tab2, tab3 = st.tabs(["📊 Statistics", "📐 Histogram & φ₀", "📉 Laminar Analysis"])

            with tab1:
                tc.render_statistics_tab(raw_data, section, start_val, end_val, step)

            with tab2:
                data_hist, processing_info, hist_settings = tc.render_histogram_tab(section)

            with tab3:
                meta = dict(file=uploaded_file.name, column=col_idx + 1, first=start_val + 1,
                            last=end_val, n=len(section), **processing_info)
                tc.render_laminar_tab(data_hist, meta)
