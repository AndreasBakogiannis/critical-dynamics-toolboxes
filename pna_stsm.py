"""
pna_stsm.py - PNA-STSM toolbox (prime-numbers-based algorithm, symbolic time-series method).

Run with:  streamlit run pna_stsm.py
(ts_common.py and ts_wavelet.py must be in the same folder.)
"""
import streamlit as st       
import pandas as pd       
import numpy as np       
import plotly.graph_objects as go       
from scipy.optimize import curve_fit, minimize_scalar, OptimizeWarning       
import warnings       
warnings.simplefilter('ignore', OptimizeWarning)       
from streamlit_plotly_events import plotly_events       
import io       
from PIL import Image       
import base64       
       
import ts_common as tc
import ts_wavelet as tw

# --- Shared building blocks (ts_common.py) ---
# Data import, window selection (1-based sample numbers), axis limits and publication-quality
# figure export are shared with the MCF and wavelet toolboxes.
PLOT_CONFIG = tc.PLOT_CONFIG
apply_plot_style = tc.apply_plot_style
render_axis_limits = tc.render_axis_limits
display_export_options = tc.display_export_options
       
# --- Mathematical Models for Curve Fitting ---      
def truncated_power_law(L, p1, p2, p3):     
    """ 
    Defines a Truncated Power-Law model.  
    Commonly utilized to approximate behaviors such as the 3D Ising model. 
    """     
    return p1 * (L**(-p2)) * np.exp(-p3 * L)     
     
def calculate_r2(y_true, y_pred):     
    """ 
    Computes the R-squared (Coefficient of Determination) to evaluate the goodness of fit. 
    """     
    ss_res = np.sum((y_true - y_pred)**2)     
    ss_tot = np.sum((y_true - np.mean(y_true))**2)     
    if ss_tot == 0:     
        return 0     
    return 1 - (ss_res / ss_tot)     
     
# --- Visualization and Utility Functions ---       
def create_download_link(val, filename, mime, label):       
    """ 
    Constructs an HTML anchor tag styled as a Streamlit button to facilitate file downloads. 
    """ 
    if isinstance(val, io.BytesIO): val = val.getvalue()       
    elif isinstance(val, io.StringIO): val = val.getvalue().encode()       
    elif isinstance(val, str): val = val.encode()       
    b64 = base64.b64encode(val).decode()       
    html = f"""       
    <a href="data:{mime};base64,{b64}" download="{filename}"       
       style="display: inline-flex; align-items: center; justify-content: center;       
              font-weight: 400; padding: 0.25rem 0.75rem; border-radius: 0.5rem;       
              margin: 0px; line-height: 1.6; color: inherit; width: auto;       
              user-select: none; background-color: rgb(255, 255, 255);       
              border: 1px solid rgba(49, 51, 63, 0.2); text-decoration: none;">       
        {label}       
    </a>       
    """       
    return html       
       
@st.cache_data       
def get_zeta3_approx():       
    """ 
    Computes a numerical approximation of Apery's constant, Riemann zeta(3). 
    Derived utilizing the product series over the first 168 prime numbers. 
    """       
    primes = []       
    num = 2       
    while len(primes) < 168:       
        if all(num % i != 0 for i in range(2, int(num**0.5) + 1)):       
            primes.append(num)       
        num += 1       
    primes = np.array(primes, dtype=float)       
    return np.prod((primes**3) / (primes**3 - 1))       
       
@st.cache_data       
def compute_quantized_magnetic_field(I, a=1.0, d=10.0, I_val=1.0):       
    """ 
    Executes the Prime-Numbers-Based Algorithm (PNA).  
    Calculates the quantized magnetic field (Bk) precisely replicating the logic of native Fortran implementations. 
    """       
    Number = len(I)       
    c = a / d       
    coef = 0.5 * (a**2) * (d**(-3)) * I_val       
    zeta3 = get_zeta3_approx()       
           
    # Compute forward product state piA 
    P = np.ones(Number)       
    if Number > 1:       
        P[1:] = np.cumprod(I[:-1])       
    piA = zeta3 * np.cumprod(P)       
           
    # Compute backward product state piB 
    Q = np.ones(Number)       
    if Number > 2:       
        Q[:Number-2] = np.cumprod(I[Number-2:0:-1])[::-1]       
    piB = zeta3 * np.cumprod(Q)       
           
    # Final assembly of the Bk field 
    Bk = coef * (I * (c**(-3)) + piA + piB)       
    return Bk       
       
@st.cache_data       
def get_pna_laminar_lengths(Bk):     
    """     
    Extracts the waiting/laminar lengths from the Bk sequence for PNA-STSM.     
    Concurrently captures sequences bounded within both central critical levels (+0.5 and -0.5). 
    """     
    lengths = []     
    lamin = 0     
    for b in Bk:     
        if (0.499 < b < 0.501) or (-0.501 < b < -0.499):     
            lamin += 1     
        else:     
            if lamin > 0:     
                lengths.append(lamin)     
            lamin = 0     
                   
    if lamin > 0:     
        lengths.append(lamin)     
               
    return np.array(lengths)       
     
def extract_laminar_lengths(data, threshold):     
    """     
    Converts a continuous time series into a binary state sequence based on a given threshold. 
    Counts and returns the consecutive lengths (laminar lengths) of states remaining unchanged. 
    """     
    states = np.where(data >= threshold, 1, -1)     
    lengths = []     
    current_length = 1     
         
    for i in range(1, len(states)):     
        if states[i] == states[i-1]:     
            current_length += 1     
        else:     
            lengths.append(current_length)     
            current_length = 1     
    lengths.append(current_length)     
    return np.array(lengths)     
       
st.set_page_config(page_title="PNA-STSM Analysis", layout="wide", page_icon="📈")       
st.title("📈 PNA-STSM Symbolic Time Series Analysis")       
st.markdown("Analyze time series using the Prime-Numbers-Based Algorithm mapping and scaling identification.")       
       
# --- Left Sidebar Configurations ---       
tc.init_state()
uploaded_file, col_idx = tc.render_sidebar(file_types=['txt', 'csv', 'dat', 'for'])
with st.sidebar:       
    st.divider()       
    st.markdown("### PNA Device Settings")       
    pna_a = st.number_input("Radius (a)", value=1.0)       
    pna_d = st.number_input("Distance (d)", value=10.0)       
    pna_i = st.number_input("Intensity (I)", value=1.0)       
       
# --- Main Application Execution Flow ---       
if uploaded_file is not None:       
    raw_data = tc.load_data(uploaded_file, col_idx)
    if raw_data is not None:       
        # By default the whole time series is selected (first to last sample)
        if st.session_state.sel_end == 0:       
            st.session_state.sel_start = 0       
            st.session_state.sel_end = len(raw_data)       
            st.session_state.plot_refresh_id += 1       

        step, start_val, end_val, section = tc.select_window(raw_data)
               
        if section is not None:       
            unique_vals = np.unique(section)       
                   
            # --- Analytical Process Tab Architecture ---       
            tab1, tab2, tab3, tab4 = st.tabs([   
                "📊 Overview",    
                "⚛️ PNA Mapping",    
                "📉 MCF Analysis",    
                "🌊 Wavelet Analysis"   
            ])     
                   
            # --- Tab 1: Sub-Selection Overview Window ---       
            with tab1:       
                st.subheader("Selected Window")       
                fig_high = go.Figure()       
                fig_high.add_trace(go.Scattergl(x=np.arange(0, len(raw_data), step) + 1, y=raw_data[::step], mode='lines', line=dict(color='lightgray'), name='Full'))       
                fig_high.add_trace(go.Scattergl(x=np.arange(start_val, end_val) + 1, y=section, mode='lines', line=dict(color='red'), name='CW'))       
                fig_high.update_layout(title=f"Selected Window (samples #{start_val + 1}–#{end_val}, N = {len(section):,})", xaxis_title="Sample number", yaxis_title="Amplitude", height=600)       
                fig_high = apply_plot_style(fig_high)      
                limits_high = render_axis_limits("cw_stats")     
                fig_high.update_layout(**limits_high)     
                st.plotly_chart(fig_high, width="stretch", config=PLOT_CONFIG)       
                display_export_options(fig_high, "critical_window_stats")      
                       
            # --- Tab 2: Symbolic Time Series Mapping (PNA) ---       
            with tab2:       
                st.subheader("Time-to-Space Symbolic Mapping")       
                       
                # Section 1: Pre-mapping logic based on data profile 
                if len(unique_vals) == 2:       
                    st.success("Two-symbol time series detected.")       
                    val_min, val_max = min(unique_vals), max(unique_vals)       
                    st.write(f"Mapping {val_min} ➔ -1 \n\n Mapping {val_max} ➔ +1")       
                    I = np.where(section == val_max, 1, -1)       
                else:       
                    st.info("Continuous or multi-value sequence detected.")       
                    st.session_state.phi_0 = st.number_input(r"Set Threshold ($\phi_0$)", value=float(np.median(section)), format="%g")       
                    enable_click = st.checkbox(r"Click on graph to set $\phi_0$", value=False)     
                    st.write(r"Mapping $> \phi_0 \rightarrow +1$")       
                    st.write(r"Mapping $\le \phi_0 \rightarrow -1$")       
                    I = np.where(section > st.session_state.phi_0, 1, -1)       
 
                st.divider() 
 
                # Section 2: Distribution Visualization Renderers 
                col_plot1, col_plot2 = st.columns(2) 
                 
                if len(unique_vals) == 2: 
                    # Discrete two-symbol distribution rendering 
                    count_min = np.sum(section == val_min)       
                    count_max = np.sum(section == val_max)       
                    total_count = count_min + count_max       
                    pct_min = (count_min / total_count) * 100       
                    pct_max = (count_max / total_count) * 100       
                           
                    fig_hist = go.Figure(go.Bar(       
                        x=[str(val_min), str(val_max)],        
                        y=[count_min, count_max],        
                        marker_color=['#dc3545', '#28a745'],       
                        width=[0.4, 0.4],       
                        text=[f"{pct_min:.1f}%", f"{pct_max:.1f}%"],       
                        textposition='auto',       
                        textfont=dict(size=14, color='black')       
                    ))       
                    fig_hist.update_layout(       
                        title="Amplitude Distribution (Two-Symbol)",        
                        xaxis_title="Original Value",        
                        yaxis_title="Count",        
                        height=700,        
                        yaxis=dict(range=[0, max(count_min, count_max) * 1.15])       
                    )       
                    fig_hist = apply_plot_style(fig_hist)     
 
                    with col_plot1: 
                        limits_hist_two = render_axis_limits("hist_two_symbol") 
                        fig_hist.update_layout(**limits_hist_two) 
                        st.plotly_chart(fig_hist, width="stretch", config=PLOT_CONFIG)       
                        display_export_options(fig_hist, "amplitude_distribution_twosymbol")      
                     
                    with col_plot2: 
                        st.info("For two-symbol sequences, the amplitude distribution and quantized distribution are identical.") 
                 
                else: 
                    # Continuous variable distribution mapping 
                    counts, edges = np.histogram(section, bins=50)       
                    centers = (edges[:-1] + edges[1:]) / 2       
                    fig_hist = go.Figure(go.Bar(x=centers, y=counts, marker_color='#17a2b8', opacity=0.7))       
                    fig_hist.add_vline(x=st.session_state.phi_0, line_width=2, line_dash="dash", line_color="red")       
                    fig_hist.update_layout(title="Original Amplitude Distribution", xaxis_title="Value", yaxis_title="Count", bargap=0, height=700)       
                    fig_hist = apply_plot_style(fig_hist)     
 
                    count_minus_1 = np.sum(I == -1)       
                    count_plus_1 = np.sum(I == 1)       
                    total_count = count_minus_1 + count_plus_1       
                    pct_minus = (count_minus_1 / total_count) * 100 if total_count > 0 else 0       
                    pct_plus = (count_plus_1 / total_count) * 100 if total_count > 0 else 0       
   
                    fig_quant = go.Figure(go.Bar(       
                        x=['-1', '+1'],        
                        y=[count_minus_1, count_plus_1],        
                        marker_color=['#dc3545', '#28a745'],        
                        width=[0.4, 0.4],       
                        text=[f"{pct_minus:.1f}%", f"{pct_plus:.1f}%"],       
                        textposition='auto',       
                        textfont=dict(size=14, color='black')        
                    ))       
                    fig_quant.update_layout(       
                        title="Quantized Values Distribution",        
                        xaxis_title="Symbol",        
                        yaxis_title="Count",        
                        height=700,        
                        yaxis=dict(range=[0, max(count_minus_1, count_plus_1) * 1.15])        
                    )       
                    fig_quant = apply_plot_style(fig_quant)     
 
                    with col_plot1: 
                        # Allow setting phi_0 through plot interactions 
                        if enable_click:     
                            st.info("Click mode active. Download buttons hidden while clicking.")        
                            selected = plotly_events(fig_hist, click_event=True, hover_event=False, override_height=700)        
                            if selected:        
                                st.session_state.phi_0 = selected[0]['x']        
                                st.rerun()        
                        else:     
                            limits_hist_cont = render_axis_limits("hist_continuous") 
                            fig_hist.update_layout(**limits_hist_cont) 
                            st.plotly_chart(fig_hist, width="stretch", config=PLOT_CONFIG)       
                            display_export_options(fig_hist, "amplitude_distribution_continuous")      
 
                    with col_plot2: 
                        limits_quant = render_axis_limits("quant_dist") 
                        fig_quant.update_layout(**limits_quant) 
                        st.plotly_chart(fig_quant, width="stretch", config=PLOT_CONFIG)       
                        display_export_options(fig_quant, "quantized_values_distribution")      
 
                st.divider()       
                st.markdown("### Quantized Magnetic Field Calculation ($B_k$)")       
                # B_k is recomputed automatically whenever the window, the threshold or the device
                # parameters change (cached, so unchanged inputs are not recomputed).
                with st.spinner("Executing Prime-Numbers-Based Algorithm..."):       
                    Bk = compute_quantized_magnetic_field(I.astype(float), a=pna_a, d=pna_d, I_val=pna_i)       
                    st.session_state.Bk = Bk       
                    st.session_state.pna_lengths = get_pna_laminar_lengths(Bk)       
                    st.session_state.max_len = int(np.max(st.session_state.pna_lengths)) if len(st.session_state.pna_lengths) > 0 else 0       
                if 'Bk' in st.session_state:       
                    bk_data = st.session_state.Bk[:2000]     
                    indices = np.arange(len(bk_data))     
                         
                    pos_mask = bk_data > 0     
                    neg_mask = bk_data < 0     
                         
                    col_bk1, col_bk2 = st.columns(2)     
                         
                    # Split B_k visualizations by sign components 
                    with col_bk1:     
                        fig_bk_pos = go.Figure(go.Scattergl(x=indices[pos_mask], y=bk_data[pos_mask], mode='markers', marker=dict(size=8, color='black')))     
                        fig_bk_pos.add_hline(y=0.5, line_dash="dash", line_color="red")     
                        fig_bk_pos.update_layout(title="Quantized Magnetic Field (Positive)", xaxis_title="Position k", yaxis_title="B_k", height=700)     
                        fig_bk_pos = apply_plot_style(fig_bk_pos)     
                        limits_bk_pos = render_axis_limits("bk_field_pos")     
                        fig_bk_pos.update_layout(**limits_bk_pos)     
                        st.plotly_chart(fig_bk_pos, width="stretch", config=PLOT_CONFIG)     
                        display_export_options(fig_bk_pos, "quantized_magnetic_field_pos")     
                             
                    with col_bk2:     
                        fig_bk_neg = go.Figure(go.Scattergl(x=indices[neg_mask], y=bk_data[neg_mask], mode='markers', marker=dict(size=8, color='black')))     
                        fig_bk_neg.add_hline(y=-0.5, line_dash="dash", line_color="red")     
                        fig_bk_neg.update_layout(title="Quantized Magnetic Field (Negative)", xaxis_title="Position k", yaxis_title="B_k", height=700)     
                        fig_bk_neg = apply_plot_style(fig_bk_neg)     
                        limits_bk_neg = render_axis_limits("bk_field_neg")     
                        fig_bk_neg.update_layout(**limits_bk_neg)     
                        st.plotly_chart(fig_bk_neg, width="stretch", config=PLOT_CONFIG)     
                        display_export_options(fig_bk_neg, "quantized_magnetic_field_neg")     
                           
                    st.success(f"Calculated {len(st.session_state.pna_lengths)} central k-waiting lengths. Max Length: {st.session_state.max_len}")       
                     
                    # Heuristics for algorithmic suitability 
                    if st.session_state.max_len <= 40: st.info("💡 Recommendation: Proceed with **MCF Analysis**.")       
                    elif st.session_state.max_len > 100: st.info("💡 Recommendation: Proceed with **Wavelet Analysis**.")       
                    else: st.info("💡 Recommendation: Both MCF and Wavelet Analysis are viable.")       
             
            # --- Tab 3: Model Fitting & MCF Extraction ---       
            with tab3:       
                st.subheader("Laminar Length Distribution Analysis")       
                col_m1, col_m2 = st.columns([1, 2])       
                       
                with col_m1:       
                    data_source = "PNA k-waiting Lengths (Bk)" 
                         
                    c_min, c_max = st.columns(2)     
                    with c_min:     
                        lmin = st.number_input("Min Length ($L_{min}$)", value=2, min_value=2, help="Discard $L=1$ and start analysis from $L=2$")     
                         
                    with c_max:     
                        lmax = st.number_input("Max Length ($L_{max}$)", value=40, help="Typically 40 for MCF. Set to 0 to fit all lengths.")       
                     
                    # Base assumption filter for distribution counts 
                    min_y = st.number_input("Min Y Count", value=0, min_value=0) 
                         
                    plot_scale = st.radio("Plot Scale", ["Log-Log", "Semi-Log"])     
                      
                    with st.expander("⚙️ Fitting Parameters & Bounds"):
                        st.markdown("**Initial Parameters**")
                        c_p1, c_p2, c_p3 = st.columns(3)
                        with c_p1:
                            p0_1 = st.number_input("p1 (Init)", value=500.0, format="%g")
                        with c_p2:
                            p0_2 = st.number_input("p2 (Init)", value=1.00, format="%g")
                        with c_p3:
                            p0_3 = st.number_input("p3 (Init)", value=0.00, format="%g")
                        
                        st.markdown("**Bounds (Lower)**")
                        c_bl1, c_bl2, c_bl3 = st.columns(3)
                        with c_bl1:
                            bl_1 = st.number_input("p1 (Lower)", value=100.0, format="%g")
                        with c_bl2:
                            bl_2 = st.number_input("p2 (Lower)", value=1.00, format="%g")
                        with c_bl3:
                            bl_3 = st.number_input("p3 (Lower)", value=0.0, format="%g")
                            
                        st.markdown("**Bounds (Upper)**")
                        c_bu1, c_bu2, c_bu3 = st.columns(3)
                        with c_bu1:
                            bu_1 = st.number_input("p1 (Upper)", value=100000.0, format="%g")
                        with c_bu2:
                            bu_2 = st.number_input("p2 (Upper)", value=2.0, format="%g")
                        with c_bu3:
                            bu_3 = st.number_input("p3 (Upper)", value=0.1, format="%g")

                with col_m2:     
                    if True:       
                             
                        # --- Evaluate Array Viability Before Fitting ---     
                        if 'pna_lengths' in st.session_state and len(st.session_state.pna_lengths) > 0:     
                            lengths = st.session_state.pna_lengths     
                        else:     
                            st.warning("Please compute Bk in the PNA Mapping tab first.")     
                            lengths = []     
                                     
                        if len(lengths) > 0:     
                            bins_fit = np.arange(1, np.max(lengths) + 2) - 0.5       
                            counts_l, edges_l = np.histogram(lengths, bins=bins_fit)       
                            centers_l = (edges_l[:-1] + edges_l[1:]) / 2       
                                   
                            # --- Isolate Viable Fits Based On Filters ---     
                            mask = (counts_l > min_y) & (centers_l >= lmin)     
                            if lmax > 0:     
                                mask = mask & (centers_l <= lmax)     
                                     
                            x_fit, y_fit = centers_l[mask], counts_l[mask]       
 
                            # --- Array Transformation --- 
                            # Normalize sequence shifting minimum length origin towards zero 
                            shift_val = lmin - 1 
                            x_fit = x_fit - shift_val 
                            centers_l = centers_l - shift_val 
                                   
                            if len(x_fit) >= 3:       
                                try:       
                                    p0_mix = [p0_1, p0_2, p0_3]  
                                    bnds_mix = ([bl_1, bl_2, bl_3], [bu_1, bu_2, bu_3])  
  
                                    best_model_name = "Truncated Power-Law" 
                                    # Execute fitting algorithm using Trust Region Reflective 
                                    popt, pcov = curve_fit(truncated_power_law, x_fit, y_fit, p0=p0_mix, bounds=bnds_mix, maxfev=10000, method='trf')     
                                    r2 = calculate_r2(y_fit, truncated_power_law(x_fit, *popt))     
                                    perr = np.sqrt(np.diag(pcov))     
                                    p1_opt, p2_opt, p3_opt = popt[0], popt[1], popt[2] 
     
                                    # --- Render Mathematical Overlay ---     
                                    fig_fit = go.Figure()       
                                         
                                    # Base distribution scattered plotting 
                                    all_mask = (counts_l > min_y) & (centers_l > 0) 
                                    fig_fit.add_trace(go.Scatter(x=centers_l[all_mask], y=counts_l[all_mask], mode='markers', name='All Filtered Data', marker=dict(color='lightgray', size=10)))       
                                         
                                    # Isolated specific lengths utilized for calculation  
                                    fig_fit.add_trace(go.Scatter(x=x_fit, y=y_fit, mode='markers', name='Fitted Data', marker=dict(color='black', size=12)))       
                                         
                                    # Generating the final modeled trajectory curve 
                                    x_smooth = np.logspace(np.log10(min(x_fit)), np.log10(max(x_fit)), 200)       
                                    y_smooth = truncated_power_law(x_smooth, p1_opt, p2_opt, p3_opt)     
                                    fig_fit.add_trace(go.Scatter(x=x_smooth, y=y_smooth, mode='lines', name='Fit Line', line=dict(color='red', width=3)))       
                                           
                                    result_text = f"<b>{best_model_name}</b><br>p<sub>2</sub> = {p2_opt:.2f} ± {perr[1]:.2f}<br>p<sub>3</sub> = {p3_opt:.2f} ± {perr[2]:.2f}<br>R² = {r2:.3f}"       
                                    fig_fit.add_annotation(text=result_text, align='left', showarrow=False, xref='paper', yref='paper', x=0.95, y=0.95, xanchor='right', yanchor='top', bordercolor='black', borderwidth=1, bgcolor='rgba(255, 255, 255, 0.8)', font=dict(size=16, color="black"))       
                                         
                                    tick_vals = [m * 10**i for i in range(0, 6) for m in range(1, 10)]      
                                    tick_text = [str(v) if str(v).startswith('1') and set(str(v)[1:]) <= set('0') else "" for v in tick_vals]      
                                         
                                    x_axis_type = "log" if plot_scale == "Log-Log" else "linear"     
                                         
                                    fig_fit.update_layout(     
                                        title=f"Central Laminar Lengths",      
                                        xaxis_title="Laminar Length L",      
                                        yaxis_title="P(L)",      
                                        xaxis_type=x_axis_type,      
                                        yaxis_type="log",      
                                        height=700,     
                                        xaxis=dict(      
                                            tickmode='array' if plot_scale == "Log-Log" else 'auto',      
                                            tickvals=tick_vals if plot_scale == "Log-Log" else None,      
                                            ticktext=tick_text if plot_scale == "Log-Log" else None,      
                                            ticks='outside',      
                                            showline=True,      
                                            linecolor='black'      
                                        ),      
                                        yaxis=dict(      
                                            tickmode='array',      
                                            tickvals=tick_vals,      
                                            ticktext=tick_text,      
                                            ticks='outside',      
                                            showline=True,      
                                            linecolor='black',      
                                            range=[-0.1, np.log10(max(counts_l) * 1.5)]    
                                        ),      
                                        plot_bgcolor='white'      
                                    )       
                                         
                                    fig_fit = apply_plot_style(fig_fit)     
                                    limits_fit = render_axis_limits("mcf_fit_limits", is_log_x=(plot_scale=="Log-Log"), is_log_y=True)     
                                    fig_fit.update_layout(**limits_fit)     
                                    st.plotly_chart(fig_fit, width="stretch", config=PLOT_CONFIG)       
                                    display_export_options(fig_fit, "mcf_fit")      
       
                                    with col_m1:   
                                        st.divider()       
                                        p3_base10 = p3_opt / np.log(10)       
                                               
                                        col_res1, col_res2, col_res3 = st.columns(3)       
                                        col_res1.metric(label="Dynamic Exponent (p2)", value=f"{p2_opt:.2f} ± {perr[1]:.2f}")       
                                        col_res2.metric(label="Exponential Fall (p3)", value=f"{p3_opt:.2f} ± {perr[2]:.2f}")       
                                        col_res3.metric(label="R² (Fit)", value=f"{r2:.3f}")       
                                              
                                    with col_m1: 
                                        st.divider()             
                                        summary_data_mcf = {             
                                            'Parameter': ['Model', 'Dynamic Exponent (p2)', 'Error p2', 'Exponential Fall (p3, base e)', 'Error p3', 'R² (Fit)'],             
                                            'Value': [             
                                                best_model_name,         
                                                f"{p2_opt:.4f}",               
                                                f"±{perr[1]:.4f}",               
                                                f"{p3_opt:.4f}",               
                                                f"±{perr[2]:.4f}",               
                                                f"{r2:.4f}"             
                                            ]             
                                        }             
                                        summary_df_mcf = pd.DataFrame(summary_data_mcf)             
                                        summary_df_mcf['Value'] = summary_df_mcf['Value'].astype(str)          
                                         
                                        # Generation logic for the downloadable payload 
                                        html_csv_mcf = create_download_link(        
                                            summary_df_mcf.to_csv(index=False).encode('utf-8'),        
                                            f"mcf_summary.csv",        
                                            "text/csv",        
                                            "📥 Download Summary (CSV)"        
                                        )        
                                        st.markdown(html_csv_mcf, unsafe_allow_html=True)    
 
 
       
                                except Exception as e: st.error(f"Fit failed: {e}")       
                            else: st.warning("Not enough points to fit.")       
       
            # --- Tab 4: Power-Law Scaling Extraction (Wavelet Method) ---      
            # The wavelet-based analysis itself (search of Delta_max, Q, <R>, p, figure like Figure 4,
            # results files) is the shared implementation of ts_wavelet.py, also used by wavelet.py.
            with tab4:      
                st.subheader("Wavelet Based Scaling Identification")      
                raw_lengths = np.array(st.session_state.get('pna_lengths', []))    
                if len(raw_lengths) == 0:    
                    st.warning("No k-waiting lengths were found (see the PNA Mapping tab).")    
                else:      
                    w_lmin = st.number_input("Min Length ($L_{min}$)", value=2, min_value=2, key="w_lmin",
                                             help="Discard lengths below $L_{min}$ and start the analysis from $L=L_{min}$ (shifted to 1)")    
                    # --- Apply Bounding Limit Operations ---    
                    lengths = raw_lengths[raw_lengths >= w_lmin]    
                    # Sequential array re-indexing 
                    lengths = lengths - (w_lmin - 1) 
                    if len(lengths) == 0:    
                        st.warning("No data points remaining after applying the minimum length filter.")    
                    else:    
                        P_w = tw.laminar_counts(lengths.astype(int))
                        l_max_w = int(lengths.max())
                        st.caption(f"{len(lengths):,} k-waiting lengths after the L_min filter; largest L = {l_max_w}.")

                        def pna_panel_a(fig, section=section, two_symbol=(len(unique_vals) == 2)):
                            """Panel A: distribution of the analysed values (with the threshold, if one was used)."""
                            if two_symbol:
                                vals, cnts = np.unique(section, return_counts=True)
                                fig.add_trace(go.Bar(x=[str(v) for v in vals], y=cnts, name='Distribution', width=0.4,
                                                     marker=dict(color='rgba(255,255,255,0)', line=dict(color='#1f3fbf', width=1.5))),
                                              row=1, col=1)
                                fig.update_xaxes(title_text="Symbol", row=1, col=1)
                            else:
                                cnts, edges = np.histogram(section, bins=50)
                                fig.add_trace(go.Bar(x=(edges[:-1] + edges[1:]) / 2, y=cnts, width=np.diff(edges), name='Distribution',
                                                     marker=dict(color='rgba(255,255,255,0)', line=dict(color='#1f3fbf', width=1.5))),
                                              row=1, col=1)
                                fig.add_vline(x=st.session_state.phi_0, line_width=2, line_dash="dash", line_color="red", row=1, col=1)
                                fig.update_xaxes(title_text="Value", row=1, col=1)
                            fig.update_yaxes(title_text="Count", rangemode="tozero", row=1, col=1)

                        threshold_txt = ("two-symbol series (smaller value -> -1, larger -> +1)" if len(unique_vals) == 2
                                         else f"threshold phi_0 = {st.session_state.phi_0:g} (> phi_0 -> +1, <= phi_0 -> -1)")
                        meta_w = dict(file=uploaded_file.name, column=col_idx + 1, first=start_val + 1, last=end_val, n=len(section))
                        tw.render_wavelet_analysis(
                            P_w, meta_w, panel_a=pna_panel_a, key="pna_wl",
                            default_lo=150 if l_max_w >= 300 else 2 * tw.N_LAST + 8,
                            default_hi=min(800, max(l_max_w, 2 * tw.N_LAST + 9)),
                            header_extra=[f"# Symbolization: {threshold_txt}",
                                          f"# PNA device: a = {pna_a:g}, d = {pna_d:g}, I = {pna_i:g}",
                                          f"# k-waiting lengths at the central levels +/-0.5; L_min = {w_lmin} (lengths shifted by {w_lmin - 1})"],
                            file_tag="pna_wavelet")
