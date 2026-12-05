"""
ts_wavelet.py - Wavelet-based detection of scaling behavior (shared by wavelet.py and pna_stsm.py).

Contoyiannis et al., Front. Complex Syst. (2025), Sect. 2.2.2 (introduced in Contoyiannis et al.,
Phys. Rev. E 101, 052104 (2020)):
  1. lambda(Delta) from Eq. 10 and Q_lambda from Eq. 12 (last ten values) -> Delta_max,
  2. <R> from Eq. 11 over the last ten values,
  3. exponent p by solving Eq. 11 numerically for a pure power law f(i) = c i^-p.
The numerical definitions follow the supervisor's two reference Fortran programs exactly
(integer division of the scale limits, inclusive sums for the data, exclusive sums for the
theoretical power law).

render_wavelet_analysis() is the complete user interface (search of Delta_max, results,
figure like Figure 4, results files) for a given distribution P(L).
"""
import numpy as np
import pandas as pd
import plotly.graph_objects as go
from plotly.subplots import make_subplots
from scipy.optimize import brentq
import streamlit as st
import ts_common as tc

SQRT2 = np.sqrt(2.0)
N_LAST = 10   # "last ten values" of lambda and R (paper, steps 1-3)

# =====================================================================================
# Wavelet-based scaling identification: numerical core
# =====================================================================================

def laminar_counts(lengths, n_min=0):
    """P[i] = number of laminar lengths equal to i (i = 0, 1, ..., max L); P[0] = 0."""
    P = np.bincount(lengths, minlength=n_min + 1).astype(float)
    P[0] = 0.0
    return P

def wavelet_R_lambda(P, N):
    """
    R (Eq. 11) and lambda (Eq. 10) of the distribution P for the scale Delta = N, computed as in
    the reference Fortran program (j = k = 0):
        u1 = [N/2], q1 = [N/4], r1 = [N/8]  (integer division)
        d00 ~ sum_{0}^{u1} P - sum_{u1}^{N} P,  d10 ~ sum_{0}^{q1} P - sum_{q1}^{N/2} P,
        d20 ~ sum_{0}^{r1} P - sum_{r1}^{N/4} P   (both limits included, P[0] = 0)
        R = d00 / d10 / sqrt(2),  R2 = d10 / d20 / sqrt(2),  lambda = R / R2.
    Returns (R, lambda); NaN when a denominator is zero.
    """
    if len(P) < N + 1:
        P = np.concatenate((P, np.zeros(N + 1 - len(P))))
    C = np.cumsum(P)
    S = lambda a, b: C[b] - (C[a - 1] if a > 0 else 0.0)   # inclusive sum P[a..b]
    u1, u3 = N // 2, N
    q1, q3 = N // 4, N // 2
    r1, r3 = N // 8, N // 4
    d00 = S(0, u1) - S(u1, u3)
    d10 = S(0, q1) - S(q1, q3)
    d20 = S(0, r1) - S(r1, r3)
    R = d00 / d10 / SQRT2 if d10 != 0 else np.nan
    R2 = d10 / d20 / SQRT2 if d20 != 0 else np.nan
    lam = R / R2 if (np.isfinite(R) and np.isfinite(R2) and R2 != 0) else np.nan
    return R, lam

def wavelet_scan(P, d_lo, d_hi, n_last=N_LAST):
    """
    Computes R and lambda for every scale N needed by the candidate Delta_max values in
    [d_lo, d_hi], and Q_lambda(Delta_max) = mean over the last n_last values of (1 - lambda)^2
    (Eq. 12). Returns (per-scale DataFrame [N, R, lambda], per-Delta_max DataFrame [D, Q, R_mean]).
    """
    Ns = np.arange(d_lo - n_last + 1, d_hi + 1)
    vals = np.array([wavelet_R_lambda(P, int(N)) for N in Ns])
    scales = pd.DataFrame({'N': Ns, 'R': vals[:, 0], 'lambda': vals[:, 1]})
    lam, R = scales['lambda'].values, scales['R'].values
    rows = []
    for i in range(n_last - 1, len(Ns)):
        w_lam, w_R = lam[i - n_last + 1:i + 1], R[i - n_last + 1:i + 1]
        Q = np.mean((1 - w_lam)**2) if np.all(np.isfinite(w_lam)) else np.nan
        rows.append({'D': int(Ns[i]), 'Q': Q, 'R_mean': np.mean(w_R)})
    return scales, pd.DataFrame(rows)

def theoretical_R(p, N):
    """
    R of Eq. 11 for the pure power law f(i) = i^-p, as in the reference Fortran program
    'exponent p' (sums over the open intervals (0, u1), (u1, N), (0, q1), (q1, N/2)).
    """
    u1, u3, q1, q3 = N // 2, N, N // 4, N // 2
    i = np.arange(1, N + 1, dtype=float)
    f = i**(-p)
    S = lambda a, b: f[a:b - 1].sum()        # sum of f(i) for a+1 <= i <= b-1
    s1, s2, s3, s4 = S(0, u1), S(u1, u3), S(0, q1), S(q1, q3)
    return (s1 - s2) / (s3 - s4) / SQRT2

def solve_p(R_target, N, p_lo=0.3, p_hi=3.0):
    """
    Exponent p such that theoretical_R(p, N) = <R> (paper, step 4). The equation is solved
    with Brent's method on a bracketing interval found on a fine grid. Returns NaN when <R>
    is outside the values a pure power law can produce in [p_lo, p_hi].
    """
    grid = np.arange(p_lo, p_hi + 1e-9, 0.01)
    g = np.array([theoretical_R(p, N) for p in grid]) - R_target
    idx = np.where(np.sign(g[:-1]) * np.sign(g[1:]) <= 0)[0]
    if len(idx) == 0:
        return np.nan
    a, b = grid[idx[0]], grid[idx[0] + 1]
    if g[idx[0]] == 0:
        return a
    return brentq(lambda p: theoretical_R(p, N) - R_target, a, b, xtol=1e-10)

def candidate_dmax(qdf, n=5):
    """The n local minima of Q(Delta_max) with the smallest Q values."""
    q = qdf['Q'].values
    is_min = np.zeros(len(q), dtype=bool)
    for i in range(len(q)):
        if not np.isfinite(q[i]):
            continue
        left = q[i - 1] if i > 0 else np.inf
        right = q[i + 1] if i < len(q) - 1 else np.inf
        is_min[i] = q[i] <= (left if np.isfinite(left) else np.inf) and q[i] <= (right if np.isfinite(right) else np.inf)
    return qdf[is_min].nsmallest(n, 'Q')

def classify_Q(Q, q_thr):
    """Power-law criterion on Q_lambda (paper, Sect. 2.2.2; threshold set by the user)."""
    if not np.isfinite(Q):
        return "undefined"
    if Q < q_thr:
        return "power law"
    if Q < 1e-2:
        return "close to power law"
    return "no power law"

def classify_p(p):
    """p in [1, 2): critical; p in [0.66, 1): close to the tricritical point (paper, Sect. 2.2.2)."""
    if not np.isfinite(p):
        return "undefined"
    if 1.0 <= p < 2.0:
        return "critical (1 ≤ p < 2)"
    if 0.66 <= p < 1.0:
        return "tricritical (0.66 ≤ p < 1)"
    return "outside the critical / tricritical ranges"

def sci(x, digits=2):
    """Number in the form 3.62·10<sup>−5</sup> for plot annotations."""
    if not np.isfinite(x) or x == 0:
        return f"{x:g}"
    e = int(np.floor(np.log10(abs(x))))
    return f"{x / 10**e:.{digits}f}·10<sup>{'−' if e < 0 else ''}{abs(e)}</sup>"

# =====================================================================================
# Figures
# =====================================================================================

def log_ticks():
    tick_vals = [m * 10**k for k in range(0, 7) for m in range(1, 10)]
    tick_text = [str(v) if str(v).startswith('1') and set(str(v)[1:]) <= set('0') else "" for v in tick_vals]
    return tick_vals, tick_text

def mcf_panel_a(data_hist, hist_settings, phi_0, phi_l):
    """Panel A of Figure 4: distribution of the order parameter with phi_0 (solid), phi_L (dashed) and arrow."""
    def draw(fig):
        counts, edges = np.histogram(data_hist, bins=hist_settings['bins'], range=hist_settings['range'])
        centers, widths = (edges[:-1] + edges[1:]) / 2, np.diff(edges)
        top = max(counts) if len(counts) else 1
        fig.add_trace(go.Bar(x=centers, y=counts, width=widths, name='Distribution',
                             marker=dict(color='rgba(255,255,255,0)', line=dict(color='#1f3fbf', width=1.5))),
                      row=1, col=1)
        fig.add_vline(x=phi_0, line_width=2, line_dash="solid", line_color="black", row=1, col=1)
        fig.add_vline(x=phi_l, line_width=2, line_dash="dash", line_color="green", row=1, col=1)
        fig.add_annotation(x=phi_l, y=top * 1.12, ax=phi_0, ay=top * 1.12, xref='x', yref='y', axref='x', ayref='y',
                           showarrow=True, arrowhead=2, arrowsize=1, arrowwidth=2, arrowcolor="red", text="")
        fig.add_annotation(x=phi_0, y=top * 1.22, xref='x', yref='y', text="φ<sub>0</sub>", showarrow=False,
                           xanchor="right", font=dict(color="black"))
        fig.add_annotation(x=phi_l, y=top * 1.22, xref='x', yref='y', text="φ<sub>L</sub>", showarrow=False,
                           xanchor="left", font=dict(color="black"))
        fig.update_yaxes(range=[0, top * 1.3], title_text="Count", row=1, col=1)
        fig.update_xaxes(title_text="φ", row=1, col=1)
    return draw

def figure4(P, d_max, scales, Q, R_mean, p_val, panel_a=None, show_guide=True):
    """
    Figure like Figure 4 of Contoyiannis et al. (2025), with Delta_max printed on panel C.
    'panel_a' is a function fig -> None that draws panel A (row 1, col 1), e.g. mcf_panel_a(...).
    """
    fig = make_subplots(rows=2, cols=2, horizontal_spacing=0.13, vertical_spacing=0.16)
    if panel_a is not None:
        panel_a(fig)

    # (B) laminar-length distribution at all scales (log-log)
    L = np.nonzero(P)[0]
    L = L[L > 0]
    fig.add_trace(go.Scatter(x=L, y=P[L], mode='markers', name='P(L)',
                             marker=dict(color='#1f3fbf', size=6, line=dict(color='black', width=0.5))),
                  row=1, col=2)
    if show_guide and np.isfinite(p_val):
        # Guide line ~ L^-p (not a fit): its level is matched to the data for L <= Delta_max
        sel = L[L <= d_max]
        if len(sel) > 0:
            log_c = np.mean(np.log(P[sel]) + p_val * np.log(sel))
            xg = np.array([1, d_max], dtype=float)
            fig.add_trace(go.Scatter(x=xg, y=np.exp(log_c) * xg**(-p_val), mode='lines', name='~L^-p',
                                     line=dict(color='black', width=1.5)), row=1, col=2)
    tv, tt = log_ticks()
    fig.update_xaxes(type="log", tickmode='array', tickvals=tv, ticktext=tt, title_text="L", row=1, col=2)
    fig.update_yaxes(type="log", tickmode='array', tickvals=tv, ticktext=tt, title_text="P(L)", row=1, col=2)

    # (C) lambda vs Delta for the last ten values, (D) R vs Delta for the last ten values
    last = scales[(scales['N'] > d_max - N_LAST) & (scales['N'] <= d_max)]
    marker = dict(color='#1f3fbf', size=9, line=dict(color='black', width=0.5))
    fig.add_trace(go.Scatter(x=last['N'], y=last['lambda'], mode='markers', name='λ', marker=marker), row=2, col=1)
    fig.add_hline(y=1, line_width=1.5, line_dash="dash", line_color="black", row=2, col=1)
    fig.add_trace(go.Scatter(x=last['N'], y=last['R'], mode='markers', name='R', marker=marker), row=2, col=2)
    for col, ymax, ttl in ((1, 1.2, "λ"), (2, 1.0, "R")):
        fig.update_xaxes(title_text="Δ", dtick=2, range=[d_max - N_LAST + 0.5 - 1, d_max + 0.5], row=2, col=col)
        fig.update_yaxes(title_text=ttl, range=[0, ymax], dtick=0.2, row=2, col=col)
    fig.add_annotation(xref="x3 domain", yref="y3 domain", x=0.5, y=0.35, showarrow=False, align="center",
                       text=f"Δ<sub>max</sub> = {d_max}<br>Q = {sci(Q)}", font=dict(color="black"))
    fig.add_annotation(xref="x4 domain", yref="y4 domain", x=0.5, y=0.35, showarrow=False, align="center",
                       text=f"&lt;R&gt; = {R_mean:.3f}<br>p = {p_val:.2f}", font=dict(color="black"))

    # Panel letters
    for i, letter in enumerate("ABCD", start=1):
        ax = "" if i == 1 else str(i)
        fig.add_annotation(xref=f"x{ax} domain", yref=f"y{ax} domain", x=0.98, y=0.98, xanchor="right",
                           yanchor="top", text=f"<b>{letter}</b>", showarrow=False, font=dict(color="black"))
    fig.update_layout(height=900, showlegend=False, title_text="Wavelet-based scaling analysis")
    return tc.apply_plot_style(fig)

def scan_figure(qdf, scales, d_max, q_thr):
    """Diagnostics: Q(Delta_max) (log scale) and lambda, R over the whole scanned range."""
    fig = make_subplots(rows=3, cols=1, shared_xaxes=True, vertical_spacing=0.07,
                        subplot_titles=("Q<sub>λ</sub> vs Δ<sub>max</sub>", "λ vs Δ", "R vs Δ"))
    fig.add_trace(go.Scatter(x=qdf['D'], y=qdf['Q'], mode='lines', name='Q', line=dict(color='black')), row=1, col=1)
    fig.add_hline(y=q_thr, line_dash="dash", line_color="red", row=1, col=1)
    fig.add_vline(x=d_max, line_dash="dot", line_color="#1f3fbf")
    fig.add_trace(go.Scatter(x=scales['N'], y=scales['lambda'], mode='lines', name='λ'), row=2, col=1)
    fig.add_hline(y=1, line_dash="dash", line_color="black", row=2, col=1)
    fig.add_trace(go.Scatter(x=scales['N'], y=scales['R'], mode='lines', name='R', line=dict(color='green')), row=3, col=1)
    fig.update_yaxes(type="log", exponentformat="power", title_text="Q<sub>λ</sub>", row=1, col=1)
    fig.update_yaxes(title_text="λ", row=2, col=1)
    fig.update_yaxes(title_text="R", row=3, col=1)
    fig.update_xaxes(title_text="Δ", row=3, col=1)
    fig.update_layout(height=900, showlegend=False, title_text="Scan of Δ")
    return tc.apply_plot_style(fig)

# =====================================================================================
# User interface
# =====================================================================================

def render_wavelet_analysis(P, meta, panel_a=None, key="wl", default_lo=150, default_hi=800,
                            header_extra=(), file_tag="wavelet"):
    """
    Complete wavelet-based analysis of the distribution P (P[i] = number of lengths equal to i).
    'meta' (file, column, first, last, n, ...) and 'header_extra' (lines starting with '# ') are
    written in the results file; 'panel_a' draws panel A of the figure; 'key' keeps the widgets
    of different callers apart.
    """
    L_present = np.nonzero(P)[0]
    L_present = L_present[L_present > 0]
    if len(L_present) == 0:
        st.error("The distribution is empty.")
        return
    l_max_obs = int(L_present.max())
    n_lengths = int(P[1:].sum())
    lo_min = 2 * N_LAST + 8      # Delta > 8 for every one of the last ten values

    with st.form(f"{key}_form"):
        c1, c2, c3 = st.columns(3)
        d_lo = c1.number_input("Search Δmax from", min_value=lo_min, value=int(max(lo_min, default_lo)), step=10,
                               help="Δmax is searched in the tail of the distribution (usually above 150).")
        d_hi = c2.number_input("to", min_value=lo_min + 1, value=int(max(lo_min + 1, default_hi)), step=10,
                               help="The supervisor's example uses scales up to ~800.")
        q_thr = c3.number_input("Power-law threshold for Q", value=9e-4, format="%.1e",
                                help="Q < 9·10⁻⁴ (supervisor); the paper uses Q < order(10⁻³).")
        run = st.form_submit_button("Run wavelet analysis")
    if run:
        st.session_state[f"{key}_params"] = dict(d_lo=int(d_lo), d_hi=int(d_hi), q_thr=float(q_thr))

    prm = st.session_state.get(f"{key}_params")
    if prm is None:
        return
    if prm['d_lo'] >= prm['d_hi']:
        st.error("The start of the search range must be smaller than its end.")
        return
    scales, qdf = wavelet_scan(P, prm['d_lo'], prm['d_hi'])
    if qdf['Q'].notna().sum() == 0:
        st.error("Q could not be computed in this range (zero denominators). Try other limits.")
        return
    cands = candidate_dmax(qdf)
    cands = cands.assign(p=[solve_p(r, int(d)) for r, d in zip(cands['R_mean'], cands['D'])])
    d_auto = int(qdf.loc[qdf['Q'].idxmin(), 'D'])

    # Steps 1-2: choice of Delta_max (automatic minimum of Q, or the user's choice)
    st.markdown("#### Δmax")
    cc1, cc2 = st.columns([1, 1])
    with cc1:
        mode = st.radio("Δmax", ["Automatic (minimum Q)", "Manual"], horizontal=True, key=f"{key}_mode")
        if mode == "Manual":
            d_max = int(st.number_input("Δmax", min_value=prm['d_lo'], max_value=prm['d_hi'],
                                        value=d_auto, step=1, key=f"{key}_dmax"))
        else:
            d_max = d_auto
    with cc2:
        st.markdown("**Best local minima of Q** (stability of p)")
        st.dataframe(cands.rename(columns={'D': 'Δmax', 'R_mean': '<R>'})
                     .style.format({'Q': '{:.2e}', '<R>': '{:.4f}', 'p': '{:.3f}'}),
                     hide_index=True)

    row = qdf[qdf['D'] == d_max].iloc[0]
    Q, R_mean = float(row['Q']), float(row['R_mean'])
    p_val = solve_p(R_mean, d_max)                       # step 4
    last = scales[(scales['N'] > d_max - N_LAST) & (scales['N'] <= d_max)]

    m1, m2, m3, m4 = st.columns(4)
    m1.metric("Δmax", d_max)
    m2.metric("Q", f"{Q:.2e}" if np.isfinite(Q) else "—")
    m3.metric("<R>", f"{R_mean:.4f}")
    m4.metric("p", f"{p_val:.3f}" if np.isfinite(p_val) else "—")
    q_class, p_class = classify_Q(Q, prm['q_thr']), classify_p(p_val)
    if q_class == "power law":
        st.success(f"Q = {Q:.2e} < {prm['q_thr']:.0e}: the distribution is a power law. "
                   f"Exponent p = {p_val:.2f}: {p_class}.")
    elif q_class == "close to power law":
        st.warning(f"Q = {Q:.2e}: close to a power law (10⁻³ < Q < 10⁻²). The paper suggests "
                   f"investigating further with a truncated test function g(i) = c·i⁻ᵖ·e⁻ᑫⁱ; "
                   f"the exponent p = {p_val:.2f} shown assumes a pure power law.")
    elif q_class == "no power law":
        st.error(f"Q = {Q:.2e}: no power-law behavior (Q > 10⁻²).")
    else:
        st.error("Q is undefined for this Δmax (zero denominators).")
    if not np.isfinite(p_val):
        st.warning("<R> is outside the values a pure power law with 0.3 ≤ p ≤ 3 can give.")
    if l_max_obs < d_max:
        st.warning(f"Δmax = {d_max} is larger than the largest length in the distribution ({l_max_obs}).")

    # Figure like Figure 4 of the paper
    st.markdown("#### Figure (as Figure 4 of Contoyiannis et al. 2025)")
    show_guide = st.checkbox("Show guide line ∝ L⁻ᵖ on panel B (not a fit)", value=True, key=f"{key}_guide")
    fig4 = figure4(P, d_max, scales, Q, R_mean, p_val, panel_a, show_guide)
    st.plotly_chart(fig4, **tc.STRETCH, config=tc.PLOT_CONFIG)
    tc.display_export_options(fig4, f"{file_tag}_figure4", aspect=0.8)

    # A checkbox instead of an expander: the export panel is itself an expander, and Streamlit
    # versions before 1.46 (e.g. 1.40.1 on the ELSEM-Net server) do not allow nested expanders.
    if st.checkbox("Show diagnostics: Q, λ and R over the whole search range", value=False, key=f"{key}_diag"):
        fig_scan = scan_figure(qdf, scales, d_max, prm['q_thr'])
        st.plotly_chart(fig_scan, **tc.STRETCH, config=tc.PLOT_CONFIG)
        tc.display_export_options(fig_scan, f"{file_tag}_scan", aspect=1.1)

    # Results file
    header = [
        "# Wavelet-based detection of scaling behavior - results",
        f"# Date: {pd.Timestamp.now():%Y-%m-%d %H:%M}",
        f"# Data file: {meta.get('file')}, column {meta.get('column')}",
        f"# Window: samples #{meta.get('first')} to #{meta.get('last')} (N = {meta.get('n')})",
        *header_extra,
        f"# Distribution: {n_lengths} lengths, largest L = {l_max_obs}",
        f"# Delta_max search range: {prm['d_lo']}-{prm['d_hi']}; chosen Delta_max = {d_max} "
        f"({'automatic' if d_max == d_auto else 'manual'}; automatic = {d_auto})",
        f"# Q = {Q:.6e}  ({q_class}, threshold {prm['q_thr']:g})",
        f"# <R> = {R_mean:.6f}",
        f"# p = {p_val:.6f}  ({p_class})",
        "#",
        "# Last ten values (as ratioLambda.dat / ratioR.dat of the reference program):",
    ]
    txt = ("\n".join(header) + "\n"
           + last[['N', 'lambda', 'R']].to_csv(index=False, sep="\t", float_format="%.9f")
           + "#\n# Best local minima of Q:\n"
           + cands.to_csv(index=False, sep="\t", float_format="%.6g"))
    d1, d2 = st.columns(2)
    d1.download_button("Download results (TXT)", txt.encode("utf-8"), file_name=f"{file_tag}_results.txt",
                       mime="text/plain", key=f"{key}_dl_txt")
    scan_out = scales.merge(qdf.rename(columns={'D': 'N'}), on='N', how='left')
    d2.download_button("Download full scan (CSV: N, R, lambda, Q, <R>)", scan_out.to_csv(index=False).encode("utf-8"),
                       file_name=f"{file_tag}_scan.csv", mime="text/csv", key=f"{key}_dl_csv")
    return dict(d_max=d_max, Q=Q, R_mean=R_mean, p=p_val)
