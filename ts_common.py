"""
ts_common.py - Shared building blocks of the time-series toolboxes (MCF, wavelet, ...).

Contains:
  * data import (txt/csv/dat, column selection) and critical-window selection (1-based samples),
  * publication-quality figure export (PDF/SVG/TIFF/PNG, exact size in cm, fonts in pt, DPI),
  * the statistics, histogram/phi_0 and MCF laminar-analysis tabs, implemented once and used
    by every toolbox, so that a correction made here applies to all of them.

References: Potirakis et al., Eur. Phys. J. Spec. Top. 230, 151-177 (2021), Sect. 3.1;
the supervisor's reference Fortran programs (laminar lengths, autocorrelation).
"""
import streamlit as st  
import pandas as pd  
import numpy as np  
import plotly.graph_objects as go  
from plotly.subplots import make_subplots  
from scipy.optimize import curve_fit  
from streamlit_plotly_events import plotly_events  
import io  
from PIL import Image  
  
# --- Config ---
# Plotly configuration for the camera button in the on-screen toolbar (quick PNG snapshot).
# For figures meant for the thesis/papers use the "Publication export" panel under each plot.
PLOT_CONFIG = {'toImageButtonOptions': {'format': 'png', 'scale': 8}}

# Full-width charts. Streamlit >= 1.46 uses width="stretch"; older versions (e.g. 1.40.1, the last
# version for Python 3.8, installed on the ELSEM-Net server) use use_container_width=True.
def _stretch_kwargs():
    try:
        from packaging.version import Version
        if Version(st.__version__) >= Version("1.46"):
            return {"width": "stretch"}
    except Exception:
        pass
    return {"use_container_width": True}

STRETCH = _stretch_kwargs()

# --- Publication export configuration ---
# Plotly/Kaleido lay figures out in CSS pixels, where 1 inch = 96 px (verified: a 480 px wide
# figure becomes a 360 pt = 5 in wide PDF page). Using this convention, sizes given in cm and
# font sizes given in pt come out exactly at that physical size in every export format.
CSS_PX_PER_INCH = 96
CM_PER_INCH = 2.54
PT = CSS_PX_PER_INCH / 72          # 1 typographic point expressed in CSS px
SCREEN_BASE_FONT_PX = 18           # base font size of apply_plot_style (on-screen look)

# Typical journal figure widths (Elsevier / Springer / APS / IEEE are all close to these)
PUB_WIDTHS_CM = {
    "Single column (8.5 cm)": 8.5,
    "1.5 column (11.4 cm)": 11.4,
    "Double column (17.5 cm)": 17.5,
    "Custom": None,
}
PUB_FORMATS = {
    "PDF (vector)": "pdf",
    "SVG (vector)": "svg",
    "TIFF (raster)": "tiff",
    "PNG (raster)": "png",
}
PUB_MIME = {"pdf": "application/pdf", "svg": "image/svg+xml",
            "tiff": "image/tiff", "png": "image/png"}

# Okabe & Ito colour-blind safe palette (also distinguishable when printed in grayscale)
PALETTE_CB = ["#000000", "#0072B2", "#D55E00", "#009E73", "#E69F00", "#56B4E9", "#CC79A7"]
PALETTE_GRAY = ["#000000", "#555555", "#888888", "#AAAAAA"]
LINE_DASHES = ["solid", "dash", "dot", "dashdot", "longdash"]
CONTEXT_TRACE_NAMES = {"Full Data"}  # background/context traces, always drawn in light grey

# Filled in by the sidebar (render_export_settings) on every rerun
EXPORT_SETTINGS = {}
  
# --- Helper Functions ---  
  
def apply_plot_style(fig):  
    """  
    Applies consistent styling with larger fonts to a Plotly figure.  
    This ensures that all visualizations in the app share the same aesthetic,
    which is particularly useful for academic/publication purposes.
    """  
    fig.update_layout(  
        font=dict(  
            family="Arial, sans-serif",  
            size=18,  
            color="black"  
        ),  
        title=dict(  
            font=dict(size=24)  
        ),  
        legend=dict(  
            font=dict(size=16)  
        ),  
        template="plotly_white", # Clean, white background  
        margin=dict(l=60, r=40, t=60, b=60) # Standardize margins 
    )  
    
    # Emphasize axes with thick black lines to make the charts stand out
    fig.update_xaxes(
        title_font=dict(size=24, family="Arial, sans-serif", color="black"),  
        tickfont=dict(size=20, family="Arial, sans-serif", color="black"),
        showline=True,
        linewidth=2,
        linecolor='black',
        tickwidth=2,
        color='black'
    )
    fig.update_yaxes(
        title_font=dict(size=24, family="Arial, sans-serif", color="black"),  
        tickfont=dict(size=20, family="Arial, sans-serif", color="black"),
        showline=True,
        linewidth=2,
        linecolor='black',
        tickwidth=2,
        color='black'
    )
    return fig  
  
def render_export_settings():
    """
    Sidebar panel with the publication export settings. They are global, so that every
    figure of the thesis/paper is exported with the same width, fonts and resolution.
    """
    st.markdown("### Publication Export")
    fmt_label = st.selectbox("File format", list(PUB_FORMATS.keys()), index=2,  # default: TIFF
                             help="PDF/SVG are vector (sharp at any zoom, preferred by most journals). "
                                  "TIFF/PNG are raster images at the chosen DPI.")
    width_label = st.selectbox("Figure width", list(PUB_WIDTHS_CM.keys()), index=0)
    width_cm = PUB_WIDTHS_CM[width_label]
    if width_cm is None:
        width_cm = st.number_input("Custom width (cm)", min_value=3.0, max_value=30.0, value=12.0, step=0.5)
    dpi = st.selectbox("Resolution (DPI, raster formats)", [300, 600, 1200], index=1)
    font_family = st.selectbox("Font", ["Arial", "Helvetica", "Times New Roman"], index=0)
    font_pt = st.number_input("Font size (pt)", min_value=6.0, max_value=14.0, value=9.0, step=0.5)
    palette = st.radio("Colours", ["Original", "Colour-blind safe", "Grayscale"], index=0)
    include_title = st.checkbox("Include title in figure", value=False,
                                help="Journals normally put the title in the caption, not in the figure.")
    show_grid = st.checkbox("Show grid lines", value=False)

    fmt = PUB_FORMATS[fmt_label]
    if fmt in ("pdf", "svg"):
        st.caption(f"Vector output: resolution-independent. Choose TIFF/PNG if a {dpi} DPI image file is required.")
    return dict(format=fmt, width_cm=float(width_cm), dpi=int(dpi), font_family=font_family,
                font_pt=float(font_pt), palette=palette, include_title=include_title, show_grid=show_grid)

def _palette_colour(palette, i):
    """Colour number i of the selected palette (None = keep the original colour)."""
    if palette == "Colour-blind safe":
        return PALETTE_CB[i % len(PALETTE_CB)]
    if palette == "Grayscale":
        return PALETTE_GRAY[i % len(PALETTE_GRAY)]
    return None

def build_publication_figure(fig, settings, height_cm):
    """
    Returns a copy of 'fig' restyled for print: exact physical size (cm), fonts in pt,
    thin axis lines, lines/markers scaled down from their on-screen size, optional title,
    grid and palette. The on-screen figure is not modified.
    """
    pub = go.Figure(fig.to_dict())
    font_px = settings['font_pt'] * PT
    family = settings['font_family']
    k = font_px / SCREEN_BASE_FONT_PX          # shrink factor for screen-sized lines/markers
    min_lw = 0.5 * PT                           # thinnest line allowed (0.5 pt)
    width_px = settings['width_cm'] / CM_PER_INCH * CSS_PX_PER_INCH
    height_px = height_cm / CM_PER_INCH * CSS_PX_PER_INCH
    palette = settings['palette']

    # WebGL traces (Scattergl) would be embedded as a bitmap in PDF/SVG -> convert to SVG Scatter
    traces = []
    for tr in pub.data:
        if tr.type == "scattergl":
            d = tr.to_plotly_json()
            d.pop("type", None)
            tr = go.Scatter(d)
        traces.append(tr)
    pub = go.Figure(data=traces, layout=pub.layout)

    # --- Traces: line widths, marker sizes, colours ---
    colour_i = 0
    for tr in pub.data:
        is_context = tr.name in CONTEXT_TRACE_NAMES
        colour = "#BBBBBB" if (is_context and palette != "Original") else (
            None if is_context else _palette_colour(palette, colour_i))
        if tr.type == "scatter":
            mode = tr.mode or "lines"
            if "lines" in mode:
                lw = tr.line.width if tr.line.width is not None else 2
                tr.line.width = max(lw * k, min_lw)
                if colour: tr.line.color = colour
                if palette == "Grayscale" and not is_context:
                    tr.line.dash = LINE_DASHES[colour_i % len(LINE_DASHES)]
            if "markers" in mode:
                ms = tr.marker.size if tr.marker.size is not None else 6
                tr.marker.size = max(ms * k, 2)
                if colour: tr.marker.color = colour
            if tr.error_y is not None and tr.error_y.array is not None:
                tr.error_y.thickness = max(1.0 * PT * 0.75, min_lw)
                tr.error_y.width = 3 * PT
                if colour: tr.error_y.color = colour
        elif tr.type == "bar":
            # Bars: Okabe-Ito blue, or mid grey, so that black reference lines stay visible on top
            if colour: tr.marker.color = PALETTE_CB[1] if palette == "Colour-blind safe" else "#AAAAAA"
            # Filled bars: no outline. Outline-only bars (transparent fill): keep a thin outline.
            if tr.marker.line is not None and tr.marker.line.width:
                tr.marker.line.width = max(tr.marker.line.width * k, min_lw)
            else:
                tr.marker.line = dict(width=0)
        if not is_context:
            colour_i += 1

    # Highlight colour for vertical markers (e.g. phi_0) and their labels
    accent = {"Colour-blind safe": "#D55E00", "Grayscale": "#000000"}.get(palette)

    # --- Shapes (vertical lines) ---
    for shp in pub.layout.shapes:
        lw = shp.line.width if shp.line.width is not None else 2
        shp.line.width = max(lw * k, min_lw)
        if accent: shp.line.color = accent

    # --- Annotations (subplot titles, fit-result box, phi_0 label) ---
    for ann in pub.layout.annotations:
        ann.font.size = font_px
        ann.font.family = family
        if ann.borderwidth: ann.borderwidth = 0.75 * PT
        if accent and ann.font.color not in (None, "black"):
            ann.font.color = accent

    # --- Layout: exact size, fonts, margins, title ---
    has_title = settings['include_title'] and bool(pub.layout.title.text)
    pub.update_layout(
        width=round(width_px), height=round(height_px),
        template="plotly_white",
        font=dict(family=family, size=font_px, color="black"),
        legend=dict(font=dict(size=font_px, family=family), bgcolor="rgba(255,255,255,0.8)"),
        paper_bgcolor="white", plot_bgcolor="white",
        margin=dict(l=4, r=8, t=(font_px * 2.2 if has_title else font_px * 0.8), b=4, pad=0),
    )
    if has_title:
        pub.update_layout(title=dict(font=dict(size=font_px * 1.1, family=family), x=0.5, xanchor="center"))
    else:
        pub.update_layout(title=dict(text=""))
    # Subplot titles live at the top of the paper: keep room for them
    has_subplot_titles = any(ann.yref == "paper" and ann.y is not None and ann.y >= 1
                             for ann in pub.layout.annotations)
    if has_subplot_titles:
        pub.update_layout(margin_t=pub.layout.margin.t + font_px * 1.4)

    # Legend: a side legend wastes ~1/3 of a single-column figure, so place it horizontally
    # above the plot. Stacked subplots already name their panels, so the legend is hidden there.
    if has_subplot_titles:
        pub.update_layout(showlegend=False)
    else:
        pub.update_layout(legend=dict(orientation="h", x=0, xanchor="left", y=1.0, yanchor="bottom",
                                      bgcolor="rgba(0,0,0,0)", itemwidth=30,
                                      tracegroupgap=0, entrywidth=0))

    axis_style = dict(
        title_font=dict(size=font_px, family=family, color="black"),
        tickfont=dict(size=font_px * 0.9, family=family, color="black"),
        showline=True, linewidth=0.75 * PT, linecolor="black", mirror=True,
        ticks="outside", tickwidth=0.75 * PT, ticklen=3 * PT, tickcolor="black",
        showgrid=settings['show_grid'], gridcolor="#E0E0E0", gridwidth=0.5 * PT,
        zeroline=False, automargin=True,
    )
    pub.update_xaxes(**axis_style)
    pub.update_yaxes(**axis_style)
    return pub

def export_publication_figure(fig, settings, height_cm):
    """
    Renders the publication figure with Kaleido and returns (BytesIO, error_message).
    Raster formats are rendered at exactly width_cm / 2.54 * DPI pixels and carry the DPI
    in their metadata, so they are placed at the correct size in Word/LaTeX.
    """
    try:
        pub = build_publication_figure(fig, settings, height_cm)
        fmt = settings['format']
        if fmt in ("pdf", "svg"):
            return io.BytesIO(pub.to_image(format=fmt)), None

        dpi = settings['dpi']
        # Scale so that the output is exactly width_cm / 2.54 * DPI pixels wide
        target_px = round(settings['width_cm'] / CM_PER_INCH * dpi)
        png_bytes = pub.to_image(format="png", scale=target_px / pub.layout.width)
        image = Image.open(io.BytesIO(png_bytes))
        if image.mode != "RGB":   # flatten transparency onto white (journals reject alpha channels)
            background = Image.new("RGB", image.size, "white")
            background.paste(image, mask=image.convert("RGBA").split()[-1])
            image = background
        buffer = io.BytesIO()
        if fmt == "tiff":
            image.save(buffer, format="TIFF", dpi=(dpi, dpi), compression="tiff_lzw")
        else:
            image.save(buffer, format="PNG", dpi=(dpi, dpi))
        buffer.seek(0)
        return buffer, None
    except Exception as e:
        return None, str(e)

def display_export_options(fig, filename_prefix, aspect=0.75):
    """
    Displays the export controls under a chart.
    'aspect' is the default height/width ratio of the exported figure (taller for stacked subplots).
    Rendering print-quality files is computationally expensive, so it is hidden behind a
    'Prepare' button and the app does not lag while users are tweaking parameters.
    """
    st.markdown("---")
    col_d1, col_d2 = st.columns([2, 1])

    # Generate unique keys for Streamlit widgets to avoid DuplicateKey errors
    fname = filename_prefix.lower().replace(" ", "_")
    prepare_key = f"prep_{fname}"
    dl_key = f"dl_{fname}"
    settings = EXPORT_SETTINGS
    fmt = settings['format']

    with col_d1:
        with st.expander("📄 Publication export", expanded=False):
            ratio = st.number_input("Height / width ratio", min_value=0.3, max_value=2.0,
                                    value=float(aspect), step=0.05, key=f"aspect_{fname}")
            height_cm = settings['width_cm'] * ratio
            res_txt = "vector" if fmt in ("pdf", "svg") else f"{settings['dpi']} DPI"
            st.caption(f"{fmt.upper()} · {settings['width_cm']:.1f} × {height_cm:.1f} cm · "
                       f"{settings['font_family']} {settings['font_pt']:g} pt · {res_txt} "
                       f"(change defaults in the sidebar)")

            # 1. Opt-in button that triggers the heavy Kaleido export
            if st.button(f"📥 Prepare {fmt.upper()}", key=prepare_key):
                with st.spinner(f"Rendering {fmt.upper()}..."):
                    file_data, err = export_publication_figure(fig, settings, height_cm)
                if file_data:
                    # 2. Once the file is generated, show the actual Download button
                    st.download_button(
                        label=f"✅ Download {fname}.{fmt}",
                        data=file_data,
                        file_name=f"{fname}.{fmt}",
                        mime=PUB_MIME[fmt],
                        key=dl_key
                    )
                else:
                    st.error(f"Export failed (check that 'kaleido' is installed): {err}")

    with col_d2:
        # HTML export is purely text-based (JSON/JS) and extremely fast. 
        # We generate this automatically without needing a 'Prepare' step.
        buffer_html = io.StringIO()  
        fig.write_html(buffer_html)  
         
        st.download_button(  
            label="🌐 Download Interactive HTML",  
            data=buffer_html.getvalue().encode(),  
            file_name=f"{fname}.html",  
            mime="text/html", 
            key=f"html_{fname}" 
        ) 

def render_axis_limits(key_prefix, has_y2=False, is_log_x=False, is_log_y=False):
    """
    Renders an expandable UI container allowing the user to manually override axis zoom limits.
    Returns a dictionary of kwargs to unpack directly into fig.update_layout().
    Handles both linear and logarithmic scales.
    """
    layout_kwargs = {}
    with st.expander("⚙️ Set Axis Limits"):
        col1, col2 = st.columns(2)
        
        # X-Axis constraints
        with col1:
            x_min = st.number_input("X Min", value=None, key=f"{key_prefix}_xmin")
            x_max = st.number_input("X Max", value=None, key=f"{key_prefix}_xmax")
            # If both limits are provided, add them to our kwargs dictionary
            if x_min is not None and x_max is not None:
                # Plotly expects log10 values for ranges if the axis type is set to 'log'
                layout_kwargs['xaxis_range'] = [np.log10(x_min) if is_log_x and x_min > 0 else x_min, 
                                                np.log10(x_max) if is_log_x and x_max > 0 else x_max]
        
        # Y-Axis constraints
        with col2:
            y_min = st.number_input("Y Min", value=None, key=f"{key_prefix}_ymin")
            y_max = st.number_input("Y Max", value=None, key=f"{key_prefix}_ymax")
            if y_min is not None and y_max is not None:
                layout_kwargs['yaxis_range'] = [np.log10(y_min) if is_log_y and y_min > 0 else y_min, 
                                                np.log10(y_max) if is_log_y and y_max > 0 else y_max]

        # Optional Y2-Axis constraints (used in plots with secondary Y axes, like rolling stats)
        if has_y2:
            st.markdown("---")
            col3, col4 = st.columns(2)
            with col3:
                y2_min = st.number_input("Y2 Min", value=None, key=f"{key_prefix}_y2min")
            with col4:
                y2_max = st.number_input("Y2 Max", value=None, key=f"{key_prefix}_y2max")
            if y2_min is not None and y2_max is not None:
                layout_kwargs['yaxis2_range'] = [y2_min, y2_max]
                
    return layout_kwargs
  
@st.cache_data  # Cache so it doesn't recalculate on arbitrary UI interactions 
def calculate_autocorrelation(y, max_lag=500):  
    """
    Computes the autocorrelation function of a 1D time series for lags from 0 up to 'max_lag',
    exactly as the reference Fortran program does (variable 'corr'):
        corr(m) = sum_{i=1}^{n-m} (y_i - ybar)(y_{i+m} - ybar) / sum_{i=1}^{n} (y_i - ybar)^2
    No library autocorrelation routine is used, as required by the specifications.
    """
    n = len(y)  
    if n == 0: return np.zeros(max_lag+1)  
      
    # Mean-center the data to calculate correlation rather than raw dot-product
    y_centered = y - np.mean(y)  
    var = np.sum(y_centered**2)  
      
    if var == 0: return np.zeros(max_lag+1)  
      
    # Ensure we don't ask for a lag larger than the dataset size
    effective_lag = min(max_lag, n - 1)  
    corr = np.zeros(effective_lag + 1)  
      
    # Manual convolution/dot-product for autocorrelation
    for m in range(effective_lag + 1):  
        val = np.dot(y_centered[:n-m], y_centered[m:])  
        corr[m] = val  
          
    # Normalize so lag 0 is strictly 1.0
    return corr / var  
  
@st.cache_data  
def get_laminar_lengths(data, phi_0, phi_l):  
    """
    Finds the lengths of contiguous blocks (laminar regions) where the data values 
    fall strictly between phi_0 and phi_l.
    """
    # Create boolean mask where True means the data point is inside the threshold bounds
    condition = (data > phi_0) & (data <= phi_l)  
    
    # Pad with 0s at the boundaries so we cleanly catch segments that touch the edges of the array
    padded = np.concatenate(([0], condition.astype(int), [0]))

    # diffs > 0 indicates a transition INTO a laminar region
    # diffs < 0 indicates a transition OUT OF a laminar region
    diffs = np.diff(padded)
    starts = np.where(diffs == 1)[0]
    ends = np.where(diffs == -1)[0]

    # Length of each contiguous region
    lengths = ends - starts

    # As in the reference Fortran program, a laminar length is recorded only when the series
    # LEAVES the laminar region. A run still open at the end of the window is not complete
    # (its true length is unknown), so it is discarded.
    if len(lengths) > 0 and condition[-1]:
        lengths = lengths[:-1]
    return lengths[lengths > 0]

def laminar_distribution(lengths):
    """
    Histogram of laminar lengths with unit-width bins centred on the integers 1, 2, ..., max(L).
    Returns (L values, counts). The counts are what the reference analysis (Origin) fits.
    """
    bins = np.arange(1, np.max(lengths) + 2) - 0.5
    counts, edges = np.histogram(lengths, bins=bins)
    centers = (edges[:-1] + edges[1:]) / 2
    return centers, counts

def fit_truncated_power_law(x, y):
    """
    Unweighted non-linear least-squares fit of f(L) = p1 * L^-p2 * exp(-p3 L)
    (Eq. 4 of Potirakis et al. 2021), as in the reference analysis.
    Returns a dict with the parameters, their standard errors and goodness-of-fit
    measures equivalent to MATLAB's 'gof' structure (SSE, R², adjusted R², RMSE).
    """
    lower, upper = [0, 0, -1], [np.inf, 5, 1]
    p0_guess = [np.max(y), 1.33, 0.01]   # [amplitude, power-law exponent, exponential decay]
    popt, pcov = curve_fit(truncated_power_law, x, y, p0=p0_guess, bounds=(lower, upper))
    perr = np.sqrt(np.diag(pcov))        # standard errors from the covariance matrix

    n, k = len(x), len(popt)
    residuals = y - truncated_power_law(x, *popt)
    sse = float(np.sum(residuals**2))
    sst = float(np.sum((y - np.mean(y))**2))
    r2 = 1 - sse / sst
    dfe = n - k                          # degrees of freedom of the error
    adj_r2 = 1 - (1 - r2) * (n - 1) / dfe if dfe > 0 else np.nan
    rmse = np.sqrt(sse / dfe) if dfe > 0 else np.nan

    # A parameter sitting on a bound means the fit is constrained and its error is unreliable
    at_bound = [name for name, v, lo, hi in zip(["p1", "p2", "p3"], popt, lower, upper)
                if np.isclose(v, lo) or (np.isfinite(hi) and np.isclose(v, hi))]
    return dict(p1=popt[0], p2=popt[1], p3=popt[2],
                p1_err=perr[0], p2_err=perr[1], p3_err=perr[2],
                R2=r2, adj_R2=adj_r2, RMSE=rmse, SSE=sse, n_points=n, at_bound=at_bound)

def parse_phi_l_list(txt):
    """Parses a space/comma separated list of phi_l values (empty list if invalid)."""
    try:
        return [float(v) for v in txt.replace(",", " ").split()]
    except ValueError:
        return []
  
def truncated_power_law(x, p1, p2, p3):  
    """
    The theoretical function used to fit the distribution of laminar lengths.
    p1 = Scaling constant
    p2 = Power law exponent (critical exponent)
    p3 = Exponential decay factor
    """
    return p1 * (x**-p2) * np.exp(-p3 * x)  
  
@st.cache_data  
def parse_uploaded_file(file_content, filename, col_idx):  
    """
    A robust parser to handle multiple types of user-uploaded data files.
    Tries multiple methods (numpy loadtxt, pandas csv with different delimiters)
    to extract a specific column (0-based index col_idx) as a 1D numpy array.
    Returns (data, error_message, preview_dataframe, number_of_dropped_non_numeric_entries).
    """
    try:  
        file_buffer = io.BytesIO(file_content)  
        preview = None  
        df = None  
          
        # Attempt to read plain numeric files first using NumPy (any extension: .txt, .for, .dat, ...).
        # This also handles leading spaces (e.g. ' 1' on the first line of tmsSyDy12.for), which
        # the delimiter sniffing of pandas below would misread as an extra column.
        if not filename.lower().endswith('.csv'):  
            try:  
                raw_data = np.loadtxt(file_buffer)  
                if raw_data.ndim == 1:  
                    return raw_data, None, pd.DataFrame(raw_data[:5], columns=["Value"]), 0  
                elif raw_data.ndim == 2:  
                    df = pd.DataFrame(raw_data)  
            except Exception:  
                file_buffer.seek(0) # Reset buffer if it failed  
          
        # Fallback to Pandas if not a simple txt or if numpy failed
        if df is None:  
            try:  
                # Try inferring the separator (sep=None)
                df = pd.read_csv(file_buffer, sep=None, engine='python', header=None)  
                
                # Check if the desired column contains numeric data
                try:  
                    if col_idx < df.shape[1]:  
                        pd.to_numeric(df.iloc[0, col_idx])  
                except (ValueError, TypeError):  
                    # If it failed to cast to numeric, the file might have a header row. 
                    # Re-read it while letting Pandas infer headers automatically.
                    file_buffer.seek(0)  
                    df = pd.read_csv(file_buffer, sep=None, engine='python')  
            except Exception:  
                file_buffer.seek(0)  
                try:  
                    # Final fallback: whitespace delimiting ('delim_whitespace' was removed in pandas 3)
                    df = pd.read_csv(file_buffer, sep=r"\s+", header=None)  
                except Exception as e:  
                    return None, f"Failed to parse file: {e}", None, 0  
  
        # If we successfully made a DataFrame, extract the requested column
        if isinstance(df, pd.DataFrame):  
            preview = df.head()  
            n_cols = df.shape[1]  
            if col_idx >= n_cols:  
                return None, f"Column {col_idx + 1} does not exist (the file has {n_cols} columns).", None, 0  
              
            # Coerce non-numeric entries to NaN and drop them, so we have purely numeric data.
            # The number of dropped entries is reported, because dropping values shifts the
            # sample numbering of everything that follows.
            column = pd.to_numeric(df.iloc[:, col_idx], errors='coerce')  
            n_dropped = int(column.isna().sum())  
            raw_data = column.dropna().values  
        else:  
             return None, "Failed to parse dataframe.", None, 0  
  
        return raw_data.flatten().astype(float), None, preview, n_dropped  
    except Exception as e:  
        return None, str(e), None, 0  
  
def render_interactive_selection(raw_data, step, key_prefix="main"):       
    """
    Plots the whole time series and lets the user select the critical window, either with the
    Box Select tool or by typing the first and last sample number.

    Samples are numbered from 1, as in the reference Fortran/MATLAB programs and in the
    specifications ("from sample #9000 to sample #32000"). Internally the selection is kept as
    a Python slice: sel_start = (first sample number - 1), sel_end = last sample number, so that
    raw_data[sel_start:sel_end] contains exactly the selected samples.
    """
    fig_main = go.Figure()       
    
    # x axis = sample number (1-based); the plot is subsampled for very long series
    x_vals = (np.arange(0, len(raw_data), step) + 1).tolist()
    y_vals = raw_data[::step].tolist()
    
    fig_main.add_trace(go.Scatter(       
        x=x_vals,         
        y=y_vals,       
        mode='lines+markers',         
        marker=dict(size=3, color='#007bff'),
        line=dict(color='#007bff', width=1.5),         
        name='Raw Data'       
    ))       
                  
    if st.session_state.sel_start < st.session_state.sel_end:       
        fig_main.add_vline(x=st.session_state.sel_start + 1, line_width=3, line_dash="dash", line_color="red")       
        fig_main.add_vline(x=st.session_state.sel_end, line_width=3, line_dash="dash", line_color="red")       
          
    fig_main.update_layout(       
        title="Full Time Series (Selection Fixed)",       
        xaxis_title="Sample number",         
        yaxis_title="Amplitude",       
        height=600,       
        dragmode='select',       
        newselection=dict(line=dict(color='red', dash='dash'))       
    )       
      
    fig_main = apply_plot_style(fig_main)   
      
    plot_key = f"{key_prefix}_plot_select_{st.session_state.plot_refresh_id}"  
      
    selected_points = plotly_events(  
        fig_main,   
        select_event=True,   
        key=plot_key,  
        override_height=600,  
        override_width="100%"  
    )  
      
    if selected_points:  
        xs = [p['x'] for p in selected_points]  
        if xs:  
            # Convert the selected sample numbers (1-based) to the internal slice
            new_start = max(int(min(xs)) - 1, 0)  
            new_end = min(int(max(xs)), len(raw_data))  
            if new_start != st.session_state.sel_start or new_end != st.session_state.sel_end:  
                st.session_state.sel_start = new_start  
                st.session_state.sel_end = new_end  
                st.rerun()  
  
    st.info("Select the critical window using the Box Select tool on the plot OR the boxes below "
            "(sample numbers start from 1; both the first and the last sample are included).")  
      
    # Keep the input boxes in sync with the current selection (e.g. after a Box Select).
    # Widget state may be set this way only before the widgets are created.
    start_key, end_key = f'{key_prefix}_sel_start_input', f'{key_prefix}_sel_end_input'
    st.session_state[start_key] = st.session_state.sel_start + 1
    st.session_state[end_key] = max(st.session_state.sel_end, 1)

    col_sel1, col_sel2 = st.columns(2)  
    with col_sel1:  
        st.number_input("First sample #", min_value=1, max_value=len(raw_data), step=1, key=start_key,
                        on_change=update_range_from_inputs, kwargs={'key_prefix': key_prefix})  
    with col_sel2:  
        st.number_input("Last sample #", min_value=1, max_value=len(raw_data), step=1, key=end_key,
                        on_change=update_range_from_inputs, kwargs={'key_prefix': key_prefix})


# =====================================================================================
# Session state, data import and window selection
# =====================================================================================

def init_state(extra=None):
    """Initialises the session-state variables shared by the toolboxes (plus 'extra' ones)."""
    defaults = dict(sel_start=0, sel_end=0, phi_0=0.0, plot_refresh_id=0,
                    laminar_analysis_run=False, laminar_phi_l_txt="", laminar_lmax=0,
                    laminar_phi_l_vals=[], mcf_run_id=0, mcf_results=None)
    defaults.update(extra or {})
    for k, v in defaults.items():
        if k not in st.session_state:
            st.session_state[k] = v

def update_range_from_inputs(key_prefix="main"):  
    """
    Callback fired when the user types into the First/Last sample number boxes.
    Converts the 1-based sample numbers to the internal slice and refreshes the plot key
    to force Plotly to discard its old selection box state.
    """
    st.session_state.plot_refresh_id += 1  
    st.session_state.sel_start = int(st.session_state[f'{key_prefix}_sel_start_input']) - 1  
    st.session_state.sel_end = int(st.session_state[f'{key_prefix}_sel_end_input'])  

def render_sidebar(file_types=('txt', 'csv', 'dat')):
    """Sidebar: data file, column number and publication export settings."""
    with st.sidebar:  
        st.header("1. Data Import")  
        uploaded_file = st.file_uploader("Upload Time Series", type=list(file_types))  
        # Column numbers start from 1 (e.g. column #9 of M2013008.DAT, column #6 'F' of M2013008.csv)
        col_num = st.number_input("Column number", min_value=1, value=1, step=1,
                                  help="For multi-column files (.dat/.csv). 1 = first column. Header rows are skipped.")  
        st.divider()
        EXPORT_SETTINGS.clear()
        EXPORT_SETTINGS.update(render_export_settings())
        st.divider()
        st.markdown("### Settings")
        st.info("Additional settings can be found in the main view tabs.")
    return uploaded_file, int(col_num) - 1

def load_data(uploaded_file, col_idx, reset_keys=()):
    """
    Reads the selected column of the uploaded file. Returns the data array or None.
    A new file (or column) resets the window selection and the analyses ('reset_keys' are
    additional session-state keys set to None).
    """
    file_bytes = uploaded_file.getvalue()  
    raw_data, error, preview, n_dropped = parse_uploaded_file(file_bytes, uploaded_file.name, col_idx)  
    if error:  
        st.error(f"Error loading file: {error}")  
        return None
    if len(raw_data) == 0:  
        st.error("The selected column contains no numeric values.")  
        return None
    data_id = (uploaded_file.name, uploaded_file.size, col_idx)  
    if st.session_state.get('data_id') != data_id:  
        st.session_state.data_id = data_id  
        st.session_state.sel_start = 0  
        st.session_state.sel_end = 0  
        st.session_state.laminar_analysis_run = False  
        st.session_state.mcf_results = None  
        for k in reset_keys:  
            st.session_state[k] = None  
        st.session_state.plot_refresh_id += 1  
    st.sidebar.success(f"Loaded {len(raw_data):,} points.")  
    if n_dropped > 0:  
        st.warning(f"{n_dropped:,} non-numeric entries (e.g. empty cells or text) were removed from the "
                   f"selected column. Note that the sample numbering of the values after them is shifted.")  
    if preview is not None:  
        with st.expander("Data Preview", expanded=False):  
            st.dataframe(preview)  
    return raw_data

def select_window(raw_data):
    """
    Section 2: plot of the whole series and selection of the critical window.
    Returns (step, start, end, section); section is None while no valid window is selected.
    'start' is 0-based (= first sample number - 1) and 'end' is the last sample number.
    """
    st.subheader("2. Select Critical Window")  
    # Subsample data dynamically based on file size to keep the UI snappy
    step = 1 if len(raw_data) < 50000 else int(len(raw_data) / 10000)  
    render_interactive_selection(raw_data, step, key_prefix="main")  
    start_val, end_val = st.session_state.sel_start, st.session_state.sel_end  
    if start_val >= end_val and end_val > 1:  
         st.warning("The first sample must come before the last sample.")  
    if start_val < end_val:  
        return step, start_val, end_val, raw_data[start_val:end_val]
    return step, start_val, end_val, None

# =====================================================================================
# Analysis tabs
# =====================================================================================

def render_statistics_tab(raw_data, section, start_val, end_val, step, min_len=5000,
                          min_len_msg="MCF needs at least ~5000 values for reliable results "
                                      "(Potirakis et al. 2021, step 1)."):
    """Selected window, cumulative mean/std (stationarity) and autocorrelation function."""
    # 1. Plot the "Zoomed In" Critical Window  
    fig_high = go.Figure()  
    # Plot faded full data for context
    fig_high.add_trace(go.Scattergl(x=np.arange(0, len(raw_data), step) + 1, y=raw_data[::step], mode='lines', line=dict(color='lightgray'), name='Full Data'))  
    # Overlap with bright red for the specific cropped section (sample numbers start from 1)
    fig_high.add_trace(go.Scattergl(x=np.arange(start_val, end_val) + 1, y=section, mode='lines', line=dict(color='red'), name='CW'))  
    fig_high.update_layout(title=f"Selected Window (samples #{start_val + 1}–#{end_val}, N = {len(section):,})",
                           xaxis_title="Sample number", yaxis_title="Amplitude", height=600)  
    if len(section) < min_len:  
        st.warning(f"The critical window has {len(section):,} values. {min_len_msg}")  

    fig_high = apply_plot_style(fig_high)  
    limits_high = render_axis_limits("cw_stats")
    fig_high.update_layout(**limits_high)
    st.plotly_chart(fig_high, **STRETCH, config=PLOT_CONFIG)  
    display_export_options(fig_high, "critical_window_plot")  

    st.divider()  

    # 2. Stationarity check: cumulative statistics over nested windows
    # (Potirakis et al. 2021, step 1; specifications (c)): windows 1..w, 1..2w, 1..3w, ...
    # up to the full length of the critical window.
    st.markdown("**Cumulative statistics (nested windows 1…w, 1…2w, …, 1…N)**")  
    c_r1, c_r2 = st.columns([2, 1])  
    with c_r1:  
        roll_win = st.number_input("Window step w (samples)", min_value=50, value=500, step=50)  

    if len(section) >= roll_win:  
        windows = np.arange(roll_win, len(section) + 1, roll_win)  
        if windows[-1] != len(section):  
            windows = np.append(windows, len(section))  # last window = whole critical window
        # Cumulative sums give all windows in one pass. Values are centred first to
        # avoid loss of precision when the variance is small compared to the mean.
        centred = section - np.mean(section)  
        cs = np.cumsum(centred)  
        cs2 = np.cumsum(centred**2)  
        m_c = cs[windows - 1] / windows  
        means = m_c + np.mean(section)  
        stds = np.sqrt(np.maximum(cs2[windows - 1] / windows - m_c**2, 0))  # population std (ddof=0)

        # Dual-row plot
        fig_roll = make_subplots(rows=2, cols=1, shared_xaxes=True, vertical_spacing=0.1)  
        fig_roll.add_trace(go.Scatter(x=windows, y=means, mode='lines+markers', name='Mean'), row=1, col=1)  
        fig_roll.add_trace(go.Scatter(x=windows, y=stds, mode='lines+markers', name='Std Dev', line=dict(color='orange')), row=2, col=1)  

        fig_roll.update_layout(height=700, showlegend=False, title_text="Cumulative Mean and Standard Deviation")  
        fig_roll.update_yaxes(title_text="Mean", row=1, col=1)  
        fig_roll.update_yaxes(title_text="Std Dev", row=2, col=1)  
        fig_roll.update_xaxes(title_text="End of window (samples)", row=2, col=1)  

        fig_roll = apply_plot_style(fig_roll)  
        limits_roll = render_axis_limits("roll_stats", has_y2=True)
        fig_roll.update_layout(**limits_roll)
        st.plotly_chart(fig_roll, **STRETCH, config=PLOT_CONFIG)  
        display_export_options(fig_roll, "cumulative_stats_plot", aspect=1.0)  
    else:  
        st.warning("Selection shorter than the window step.")  

    # 3. Autocorrelation function (computed as in the reference Fortran program)
    max_lag = st.number_input("Maximum lag", min_value=10, max_value=10000, value=500, step=50,
                              help="The reference Fortran program uses lags 0–500.")  
    with st.spinner("Computing autocorrelation..."):  
        corr = calculate_autocorrelation(section, int(max_lag))  

    fig_ac = go.Figure()  
    fig_ac.add_trace(go.Scatter(x=np.arange(len(corr)), y=corr, mode='lines', name='Autocorr', line=dict(color='black')))  
    fig_ac.add_hline(y=0, line_width=1, line_color="gray")  
    fig_ac.update_layout(  
        title="Autocorrelation Function",  
        xaxis_title="Lag m",  
        yaxis_title="C(m)/C(0)",  
        height=700,  
    )  

    fig_ac = apply_plot_style(fig_ac)  
    # Autoscaled y axis, so that negative correlations are visible; can be overridden
    limits_ac = render_axis_limits("ac_stats")
    fig_ac.update_layout(**limits_ac)

    st.plotly_chart(fig_ac, **STRETCH, config=PLOT_CONFIG)  
    display_export_options(fig_ac, "autocorrelation_plot")  


def render_histogram_tab(section):
    """
    Histogram of the window, optional normalisation + uniform noise, and choice of phi_0.
    Returns (order parameter values, processing_info, histogram settings).
    """
    col_h1, col_h2 = st.columns([1, 2])  

    with col_h1:  
        st.subheader("Settings")  
        # Uniform noise (Potirakis et al. 2021, step 5): needed only when P(L) does not
        # extend up to L = 20-30. The paper adds it AFTER normalising the window to [0, 1].
        add_noise = st.checkbox("Add uniform noise in [−ε, +ε]")  
        normalize, eps, seed = False, 0.0, 0  
        if add_noise:  
            normalize = st.checkbox("Normalize the window to [0, 1] before adding noise", value=True,
                                    help="As described in Potirakis et al. (2021), step 5. "
                                         "φ₀ and φₗ are then given in normalized units.")  
            eps = st.number_input("Noise ε", min_value=0.0, value=0.01 if normalize else 0.001, format="%.4f",
                                  help="The paper suggests ε of the order of 10⁻² for normalized values.")  
            seed = st.number_input("Random seed", min_value=0, value=0, step=1,
                                   help="The same seed gives the same noise, so the results can be reproduced.")  

        # Configure numpy.histogram binning strategies
        bin_mode = st.radio("Binning", ["Auto", "Manual Number", "Custom Edges"], index=1)  
        bins_arg = 'auto'  
        if bin_mode == "Manual Number":  
            bins_arg = st.number_input("Number of Bins", 5, 10000, 50)  
        elif bin_mode == "Custom Edges":  
            edges_txt = st.text_input("Edges (space separated, may have unequal widths)", "",
                                      placeholder="e.g. 430 440 450 455 460 470 500")  
            try:   
                bins_arg = sorted([float(x) for x in edges_txt.replace(",", " ").split()])  
                if len(bins_arg) < 2: bins_arg = 50  
            except ValueError:   
                st.warning("Invalid edges, using 50 bins.")  
                bins_arg = 50  
        set_range = False  
        if bin_mode != "Custom Edges":  
            set_range = st.checkbox("Set histogram min / max")  

    # --- Order parameter phi: the window values, optionally normalized and with noise ---
    data_hist = section.astype(float).copy()  
    if add_noise:  
        if normalize:  
            lo, hi = np.min(data_hist), np.max(data_hist)  
            data_hist = (data_hist - lo) / (hi - lo) if hi > lo else np.zeros_like(data_hist)  
        if eps > 0:  
            rng = np.random.default_rng(int(seed))  
            data_hist = data_hist + rng.uniform(-eps, eps, len(data_hist))  
    # Kept for the results file
    processing_info = dict(normalized=normalize, noise_eps=eps if add_noise else 0.0,
                           noise_seed=int(seed) if add_noise and eps > 0 else None)

    with col_h1:  
        hist_range = None  
        if set_range:  
            c_min, c_max = st.columns(2)  
            h_min = c_min.number_input("Min", value=float(np.min(data_hist)), format="%.4f")  
            h_max = c_max.number_input("Max", value=float(np.max(data_hist)), format="%.4f")  
            if h_max > h_min:  
                hist_range = (h_min, h_max)  
            else:  
                st.warning("Max must be greater than Min.")  

        st.markdown("---")  

        # phi_0: the fixed point, "start of laminar regions" (phio in the Fortran program)
        st.markdown(r"**Start of laminar regions ($\phi_0$)**")  
        st.session_state.phi_0 = st.number_input(r"Set $\phi_0$", value=st.session_state.phi_0, format="%.4f")  
        if normalize and not (0 <= st.session_state.phi_0 <= 1):  
            st.caption("Note: the values are normalized, so φ₀ should lie in [0, 1].")  

        enable_click = st.checkbox(r"Click on graph to set $\phi_0$", value=False)  

    with col_h2:  
        # Generate histogram coordinates
        counts, edges = np.histogram(data_hist, bins=bins_arg, range=hist_range)  
        centers = (edges[:-1] + edges[1:]) / 2  
        widths = np.diff(edges)  

        # Plot Histogram Bar chart (explicit widths, so unequal custom bins are drawn correctly)
        fig_hist = go.Figure()  
        fig_hist.add_trace(go.Bar(  
            x=centers, y=counts, width=widths,  
            marker_color='#17a2b8', opacity=0.7,  
            name='Distribution'  
        ))  
        y_top = max(counts) if len(counts) else 1  
        # Draw a vertical marker for where phi_0 currently sits
        fig_hist.add_vline(x=st.session_state.phi_0, line_width=2, line_dash="dash", line_color="red")  
        fig_hist.add_annotation(x=st.session_state.phi_0, y=y_top, text="φ₀", showarrow=False, yshift=10, xanchor="right", xshift=-5, font=dict(size=20, color="red"))  
        # phi_l values of the last laminar analysis, as in Fig. 1(b) of Potirakis et al. (2021)
        if st.session_state.laminar_analysis_run:  
            for phi_l_line in st.session_state.get('laminar_phi_l_vals', []):  
                fig_hist.add_vline(x=phi_l_line, line_width=1.5, line_dash="dot", line_color="dimgray")  
            if st.session_state.get('laminar_phi_l_vals'):  
                fig_hist.add_annotation(x=max(st.session_state.laminar_phi_l_vals), y=y_top, text="φ<sub>l</sub>",
                                        showarrow=False, yshift=10, xanchor="left", xshift=5,
                                        font=dict(size=20, color="dimgray"))  

        fig_hist.update_layout(  
            title="Distribution of CW values",  
            xaxis_title="Normalized value" if normalize else "Value", yaxis_title="Count",  
            bargap=0, height=700,  
            hovermode="x"  
        )  

        fig_hist = apply_plot_style(fig_hist)  
        limits_hist = render_axis_limits("hist_plot")
        fig_hist.update_layout(**limits_hist)

        # Interactivity: let the user click directly on the histogram to choose phi_0
        if enable_click:  
            st.info("Click mode active: click on a bar to set φ₀.")
            selected = plotly_events(fig_hist, click_event=True, hover_event=False, override_height=700)
            if selected:
                st.session_state.phi_0 = selected[0]['x']
                st.rerun()  # Instantly update phi_0 UI and charts
        else:
            st.plotly_chart(fig_hist, **STRETCH, config=PLOT_CONFIG)
        # Export is available in both modes
        display_export_options(fig_hist, "histogram_plot")

    return data_hist, processing_info, dict(bins=bins_arg, range=hist_range)


def render_laminar_tab(data_hist, meta, selectable=False):
    """
    MCF laminar-length analysis for one or more phi_l values, with fits of Eq. 4.
    'meta' holds the information written in the results file (file, column, first, last, n,
    normalized, noise_eps, noise_seed). If 'selectable' is True, the exponents plot can be
    clicked to choose phi_l (st.session_state.selected_phi_l), as needed by the wavelet tool.
    Returns the results DataFrame (or None).
    """
    st.subheader("Laminar Length Distribution Analysis")  
    st.caption("Laminar lengths L = numbers of successive values with φ₀ < φ ≤ φₗ (as in the reference "
               "Fortran program). Each distribution is fitted with f(L) = p₁·L^(−p₂)·e^(−p₃L) "
               "(Eq. 4 of Potirakis et al. 2021) for 1 ≤ L ≤ Lmax.")  

    # A form, so that several values can be typed without a rerun on every keystroke
    with st.form("fit_form"):  
        phi_l_mode = st.radio(r"$\phi_l$ values", ["List of values", "Equally spaced values"], horizontal=True)  
        c1, c2 = st.columns(2)  
        with c1:  
            phi_l_txt = st.text_input(r"List of $\phi_l$ values (space separated)",
                                      value=st.session_state.laminar_phi_l_txt, placeholder="e.g. 470 473 476")  
        with c2:  
            c2a, c2b, c2c = st.columns(3)  
            sp_start = c2a.number_input("From", value=float(st.session_state.phi_0), format="%.4f")  
            sp_stop = c2b.number_input("To", value=float(np.max(data_hist)), format="%.4f")  
            sp_num = c2c.number_input("Number", min_value=2, max_value=200, value=6, step=1)  
        # Lmax excludes the noisy tail of long laminar lengths from the fit
        lmax = st.number_input(r"Max Length ($L_{\max}$) for fitting", min_value=0, step=1,
                               value=int(st.session_state.laminar_lmax) or 40, help="0 to include all points")  
        submitted = st.form_submit_button("Run Analysis")  

    # Save to session state so the results survive reruns (e.g. download clicks)
    if submitted: 
        if phi_l_mode == "List of values":  
            vals = parse_phi_l_list(phi_l_txt)  
        else:  
            # "progressively increasing the number of equally spaced values" (paper, step 4).
            # 'From' is the phi_0 by default, which is not itself a valid end point.
            vals = [float(v) for v in np.linspace(sp_start, sp_stop, int(sp_num) + 1)[1:]]  
        st.session_state.laminar_analysis_run = True 
        st.session_state.mcf_run_id = st.session_state.get('mcf_run_id', 0) + 1
        st.session_state.mcf_results = None
        st.session_state.laminar_phi_l_txt = phi_l_txt 
        st.session_state.laminar_phi_l_vals = vals 
        st.session_state.laminar_lmax = int(lmax) 
        st.rerun()  # so that the histogram tab also shows the new phi_l lines

    if st.session_state.laminar_analysis_run:  
        phi_0 = st.session_state.phi_0  
        current_lmax = st.session_state.laminar_lmax 
        phi_l_vals = st.session_state.get('laminar_phi_l_vals', [])  
        invalid = [v for v in phi_l_vals if v <= phi_0]  
        phi_l_vals = [v for v in phi_l_vals if v > phi_0]  
        if invalid:  
            st.warning(f"Ignored φₗ values not greater than φ₀ = {phi_0:g}: "
                       + ", ".join(f"{v:g}" for v in invalid))  

        if not phi_l_vals:  
            st.warning("Please enter at least one φₗ value greater than φ₀.")  
        else:  
            results = []  
            # One tab per phi_l
            res_tabs = st.tabs([f"φl = {p:g}" for p in phi_l_vals])  

            for i, phi_l in enumerate(phi_l_vals):  
                with res_tabs[i]:  
                    # 1. Laminar lengths inside the laminar region (phi_0, phi_l]
                    lengths = get_laminar_lengths(data_hist, phi_0, phi_l)  
                    if len(lengths) == 0:  
                        st.warning("No laminar regions found.")  
                        continue  

                    # 2. Distribution of the laminar lengths (unit bins centred on L = 1, 2, ...)
                    centers_l, counts_l = laminar_distribution(lengths)  
                    l_max_obs = int(np.max(lengths))  

                    # Empirical rule of the paper (step 4): P(L) should be non-zero at least up
                    # to L = 20-30, otherwise uniform noise has to be added (step 5).
                    if l_max_obs < 20:  
                        st.warning(f"P(L) is non-zero only up to L = {l_max_obs}. The method requires "
                                   f"non-zero values at least up to L = 20–30; consider adding uniform "
                                   f"noise (Histogram tab).")  
                    elif l_max_obs < 30:  
                        st.info(f"P(L) is non-zero up to L = {l_max_obs} (borderline for the L = 20–30 rule).")  

                    # 3. Keep 1 <= L <= Lmax and drop empty bins
                    mask = (counts_l > 0)  
                    if current_lmax > 0:  
                        mask &= (centers_l <= current_lmax)  
                    x_fit = centers_l[mask]  
                    y_fit = counts_l[mask].astype(float)  

                    if len(x_fit) < 4:  
                        st.warning("Not enough points to fit (at least 4 non-empty bins are needed).")  
                        continue  

                    # 4. Non-linear least squares fit of the truncated power law
                    try:  
                        fit = fit_truncated_power_law(x_fit, y_fit)  
                    except Exception as e:  
                        st.error(f"Fit failed: {e}")  
                        continue  
                    if fit['at_bound']:  
                        st.warning(f"Parameter(s) {', '.join(fit['at_bound'])} reached the fit bounds; "
                                   f"their values and errors are not reliable.")  

                    results.append({'phi_l': phi_l, 'p1': fit['p1'], 'p1_err': fit['p1_err'],
                                    'p2': fit['p2'], 'p2_err': fit['p2_err'],
                                    'p3': fit['p3'], 'p3_err': fit['p3_err'],
                                    'R2': fit['R2'], 'adj_R2': fit['adj_R2'], 'RMSE': fit['RMSE'],
                                    'SSE': fit['SSE'], 'n_points': fit['n_points'],
                                    'n_laminar': len(lengths), 'L_max_observed': l_max_obs})  

                    # 5. Data points and fitted curve on log-log axes
                    fig_fit = go.Figure()  
                    fig_fit.add_trace(go.Scatter(x=x_fit, y=y_fit, mode='markers', name='Data', marker=dict(color='black', size=10)))  
                    x_smooth = np.logspace(np.log10(min(x_fit)), np.log10(max(x_fit)), 200)  
                    y_smooth = truncated_power_law(x_smooth, fit['p1'], fit['p2'], fit['p3'])  
                    fig_fit.add_trace(go.Scatter(x=x_smooth, y=y_smooth, mode='lines', name='Fit', line=dict(color='red', width=3)))  

                    result_text = (  
                        f"p<sub>2</sub> = {fit['p2']:.3f} ± {fit['p2_err']:.3f}<br>"  
                        f"p<sub>3</sub> = {fit['p3']:.3f} ± {fit['p3_err']:.3f}<br>"  
                        f"R² = {fit['R2']:.4f}"  
                    )  
                    fig_fit.add_annotation(  
                        text=result_text, align='left', showarrow=False,  
                        xref='paper', yref='paper', x=0.95, y=0.95,  
                        xanchor='right', yanchor='top',  
                        bordercolor='black', borderwidth=1,  
                        bgcolor='rgba(255, 255, 255, 0.8)',  
                        font=dict(size=16, color="black")  
                    )  

                    # Log tick labels only at powers of ten (1, 10, 100, ...)
                    tick_vals = [m * 10**k for k in range(0, 6) for m in range(1, 10)]
                    tick_text = [str(v) if str(v).startswith('1') and set(str(v)[1:]) <= set('0') else "" for v in tick_vals]

                    fig_fit.update_layout(  
                        title=f"Distribution of Laminar lengths (φ<sub>0</sub> = {phi_0:g}, φ<sub>l</sub> = {phi_l:g})",  
                        xaxis_title="Laminar Length L", yaxis_title="P(L)",  
                        xaxis_type="log", yaxis_type="log",  
                        height=700,
                        xaxis=dict(tickmode='array', tickvals=tick_vals, ticktext=tick_text,
                                   ticks='outside', showline=True, linecolor='black'),
                        yaxis=dict(tickmode='array', tickvals=tick_vals, ticktext=tick_text,
                                   ticks='outside', showline=True, linecolor='black'),
                        plot_bgcolor='white'
                    )  

                    fig_fit = apply_plot_style(fig_fit)  
                    limits_fit = render_axis_limits(f"lam_fit_{i}", is_log_x=True, is_log_y=True)
                    fig_fit.update_layout(**limits_fit)
                    st.plotly_chart(fig_fit, **STRETCH, config=PLOT_CONFIG)  
                    display_export_options(fig_fit, f"laminar_fit_phil_{phi_l:g}")  

            # 6. Exponents vs phi_l (Fig. 1(d) of Potirakis et al. 2021)
            if len(results) > 0:  
                res_df = pd.DataFrame(results)  
                st.divider()  
                st.subheader("Exponents vs φₗ")  
                st.caption("p₂ > 1 and p₃ ≈ 0 for a wide range of φₗ: critical dynamics. "
                           "p₂ < 1 and p₃ ≈ 0: tricritical crossover (departure from criticality).")  

                fig_sum = make_subplots(rows=2, cols=1, shared_xaxes=True, vertical_spacing=0.1,  
                                        subplot_titles=("Exponent p<sub>2</sub>", "Exponent p<sub>3</sub>"))  
                fig_sum.add_trace(go.Scatter(  
                    x=res_df['phi_l'], y=res_df['p2'],  
                    error_y=dict(type='data', array=res_df['p2_err'], visible=True),  
                    mode='lines+markers', name='p2'  
                ), row=1, col=1)  
                fig_sum.add_trace(go.Scatter(  
                    x=res_df['phi_l'], y=res_df['p3'],  
                    error_y=dict(type='data', array=res_df['p3_err'], visible=True),  
                    mode='lines+markers', name='p3', line=dict(color='green')  
                ), row=2, col=1)  
                # Critical limit p2 = 1 (dashed line in Fig. 1(d) of the paper) and p3 = 0
                fig_sum.add_hline(y=1, line_width=2, line_dash="dash", line_color="black", row=1, col=1)  
                fig_sum.add_hline(y=0, line_width=1, line_dash="dot", line_color="gray", row=2, col=1)  

                fig_sum.update_layout(height=800, xaxis2_title="φ<sub>l</sub>", title_text="Exponents p<sub>2</sub>, p<sub>3</sub> vs φ<sub>l</sub>")  
                fig_sum.update_yaxes(title_text="p<sub>2</sub>", row=1, col=1)  
                fig_sum.update_yaxes(title_text="p<sub>3</sub>", row=2, col=1)  

                fig_sum = apply_plot_style(fig_sum)  
                limits_sum = render_axis_limits("param_sum", has_y2=True)
                fig_sum.update_layout(**limits_sum)
                if selectable and st.session_state.get('phi_l_click_mode', False):  
                    # Click on a point of the p2/p3 plot to choose phi_l (used by the wavelet tool)
                    clicked = plotly_events(fig_sum, click_event=True, hover_event=False, override_height=800,  
                                            key=f"sum_click_{st.session_state.get('mcf_run_id', 0)}")  
                    if clicked:  
                        st.session_state.selected_phi_l = float(clicked[0]['x'])  
                        st.rerun()  
                else:  
                    st.plotly_chart(fig_sum, **STRETCH, config=PLOT_CONFIG)  
                display_export_options(fig_sum, "exponents_vs_phil", aspect=1.0)  

                # 7. Numerical results
                st.markdown("#### Results") 
                st.dataframe(res_df.style.format({c: "{:.4f}" for c in
                             ['phi_l', 'p1', 'p1_err', 'p2', 'p2_err', 'p3', 'p3_err', 'R2', 'adj_R2', 'RMSE', 'SSE']}),
                             hide_index=True)  

                # Text file with all parameters needed to reproduce the analysis
                header_lines = [
                    "# Method of Critical Fluctuations (MCF) - results",
                    f"# Date: {pd.Timestamp.now():%Y-%m-%d %H:%M}",
                    f"# Data file: {meta['file']}, column {meta['column']}",
                    f"# Critical window: samples #{meta['first']} to #{meta['last']} (N = {meta['n']})",
                    f"# Normalized to [0,1]: {meta['normalized']}",
                    f"# Uniform noise epsilon: {meta['noise_eps']:g}, seed: {meta['noise_seed']}",
                    f"# phi_0 = {phi_0:g}; laminar condition: phi_0 < phi <= phi_l",
                    f"# Fit: f(L) = p1 * L^-p2 * exp(-p3*L), unweighted least squares, 1 <= L <= "
                    f"{current_lmax if current_lmax > 0 else 'max'}",
                    "# Errors are standard errors; adj_R2, RMSE, SSE as in MATLAB's gof (dfe = n_points - 3)",
                ]
                txt = "\n".join(header_lines) + "\n" + res_df.to_csv(index=False, sep="\t", float_format="%.6g")
                c_dl1, c_dl2 = st.columns(2)  
                c_dl1.download_button(
                    label="Download results (TXT)", data=txt.encode('utf-8'),
                    file_name="mcf_results.txt", mime="text/plain", key="download_results_txt")
                c_dl2.download_button( 
                    label="Download results (CSV)", 
                    data=res_df.to_csv(index=False).encode('utf-8'), 
                    file_name="mcf_results.csv", mime="text/csv", key="download_summary_csv") 
                st.session_state.mcf_results = res_df

    return st.session_state.get('mcf_results') if st.session_state.laminar_analysis_run else None

