# Matlab & Python toolboxes for the detection of critical dynamics in time series of complex systems

Interactive Python toolboxes (Streamlit apps) and equivalent Matlab toolboxes (GUI apps) developed in the framework of the diploma thesis
*"Εργαλειοθήκες Matlab & Python μεθόδων ανάλυσης χρονοσειρών πολύπλοκων συστημάτων για την ανίχνευση κρίσιμης δυναμικής"*
(Matlab & Python toolboxes of time-series analysis methods of complex systems for the detection of critical dynamics).

| Toolbox | Method | Run with |
|---|---|---|
| `mcf.py` | Method of Critical Fluctuations (MCF) | `streamlit run mcf.py` |
| `wavelet.py` | MCF followed by the wavelet-based detection of scaling behavior | `streamlit run wavelet.py` |
| `pna_stsm.py` | Prime-numbers-based algorithm – symbolic time-series method (PNA-STSM) | `streamlit run pna_stsm.py` |

The Matlab versions are in the [`matlab/`](matlab) folder (see [Matlab toolboxes](#matlab-toolboxes) below).

Shared Python modules:

- `ts_common.py` – data import, critical-window selection, statistics, histogram, MCF laminar-length analysis and publication-quality figure export, used by all toolboxes.
- `ts_wavelet.py` – numerical core and user interface of the wavelet-based scaling identification, used by `wavelet.py` and `pna_stsm.py`.

## Installation

Python 3.8 or newer is required (tested with Python 3.8 / Streamlit 1.40 and Python 3.13 / Streamlit 1.67).

```bash
pip install -r requirements.txt
```

Figure export (TIFF/PNG/PDF/SVG) uses Plotly's `kaleido` package. Recent versions of `kaleido` also need a Chrome browser; if the export reports an error, run:

```bash
pip install -U kaleido
plotly_get_chrome
```

## Usage

Run one of the toolboxes from this folder (the shared modules must be in the same folder):

```bash
streamlit run mcf.py
```

The app opens in the browser. The typical workflow is:

1. **Data import** (sidebar): a `.txt` file with one value per line, or a multi-column `.csv`/`.dat` file (choose the column number; header rows are skipped). `pna_stsm.py` also reads `.for` files.
2. **Window selection**: with the Box Select tool on the plot or by typing the first and last sample number (samples are numbered from 1; both limits are included).
3. **Analysis** in the tabs of each toolbox.
4. **Export**: every figure can be downloaded for publication (default TIFF, 600 DPI, single-column width 8.5 cm, Arial 9 pt; all adjustable in the sidebar). The numerical results can be downloaded as text files that also record all the analysis parameters.

### MCF (`mcf.py`)

Stationarity check (cumulative mean and standard deviation over nested windows), autocorrelation function, histogram and choice of the fixed point φ₀, optional normalisation to [0, 1] with uniform noise (reproducible with a random seed), laminar-length distributions for one or more φₗ values and fit of
f(L) = p₁·L^(−p₂)·e^(−p₃L) for 1 ≤ L ≤ L_max, with standard errors and R², adjusted R², RMSE, SSE.

### Wavelet-based scaling identification (`wavelet.py`)

MCF on a long critical window (> ~100,000 values), automatic proposal of the φₗ with the smallest |p₃| (confirmed or changed by the user), laminar-length distribution at all scales, search of Δmax by minimising Q_λ over the last ten values of λ, ⟨R⟩, exponent p by solving the equation of R for a pure power law, classification of Q and p, and a figure like Figure 4 of Contoyiannis et al. (2025) with Δmax printed on panel C.

### PNA-STSM (`pna_stsm.py`)

Conversion of the time series to a two-symbol (±1) series (directly or with a threshold), quantised magnetic field B_k computed with the prime-numbers-based algorithm (device parameters a, d, I), distribution of the k waiting lengths at the central levels ±0.5, and fit with the MCF function or wavelet-based analysis (the toolbox recommends one of the two from the largest length).

## Matlab toolboxes

The folder [`matlab/`](matlab) contains Matlab versions of the three toolboxes, with the same steps, default values, numerical definitions and results files as the Python versions.

| Start with | Python counterpart |
|---|---|
| `MCF` | `mcf.py` |
| `Wavelet` | `wavelet.py` |
| `PNA_STSM` | `pna_stsm.py` |
| `test_toolboxes` | checks the numerical functions against the Python results on the example data |

Keep all `.m` files in one folder (or add the folder to the Matlab path) and type the name of the toolbox in the Command Window, for example:

```matlab
addpath('matlab')
MCF
```

- Requires Matlab R2016b or later; no other toolbox is needed. The fit uses the Curve Fitting Toolbox (`fit`) when it is installed, otherwise a built-in Levenberg–Marquardt solver. Standard errors are computed as in SciPy's `curve_fit` (cov = inv(JᵀJ)·SSE/(n−3)).
- Tested with Matlab R2026b (MATLAB Online); `test_toolboxes` reports 57 PASS / 0 FAIL against the Python results.
- The user interface shows the next step in a status bar, marks results as out of date when a setting changes, saves/loads all settings in a `.mat` file and exports all figures (PNG, 300 dpi) and results with one button ("Export all").
- Matlab and NumPy use different random generators: with added noise, the same seed gives different noise values in the two implementations (same statistics).

More details: [`matlab/README_MATLAB.md`](matlab/README_MATLAB.md).

## Validation

The toolboxes (Python and Matlab) reproduce the reference examples provided by the thesis supervisor:

| Toolbox | Example | Result |
|---|---|---|
| MCF | 41 MHz recording, samples 9000–31999, φ₀ = 450, φₗ = 473, L_max = 40 | p₂ = 1.376 ± 0.036, p₃ = 0.020 ± 0.012, R² = 0.9976 |
| Wavelet | samples 25600–204599, φ₀ = 360, φₗ = 399, Δmax = 368 | Q = 3.62·10⁻⁵, ⟨R⟩ = 0.757, p = 1.28 |
| PNA-STSM | DNA sequence (120,000 symbols) | semilog slopes 0.270 / 0.292 (reference 0.269 / 0.291) |
| PNA-STSM | 3D Ising, MOSFET | p₂ = 1.21 ± 0.03 (3D Ising), p₂ = 1.01 ± 0.04 (MOSFET, L_max = 21) |

The example data are not included in this repository.

## Methods – references

- S. M. Potirakis, Y. Contoyiannis, A. Schekotov, K. Eftaxias, M. Hayakawa, "Evidence of critical dynamics in various electromagnetic precursors", *Eur. Phys. J. Spec. Top.* **230**, 151–177 (2021). https://doi.org/10.1140/epjst/e2020-000249-x
- Y. Contoyiannis et al., "Traces of tricritical dynamics beyond SSB in finite-size systems undergoing second-order phase transition: the case of the 3D Ising", *Front. Complex Syst.* (2025). https://doi.org/10.3389/fcpxs.2025.1612998
- Y. Contoyiannis et al., wavelet-based detection of scaling behavior, *Phys. Rev. E* **101**, 052104 (2020).
- PNA-STSM: *Symmetry* **14**, 2366 (2022) and *Symmetry* **15**, 1448 (2023).

## Author

**Andreas Konstantinos Bakogiannis** (Ανδρέας Κωνσταντίνος Μπακογιάννης)  
Diploma thesis, Department of Electrical and Electronics Engineering, University of West Attica, 2026  
Supervisor: Prof. S. M. Potirakis  
Contact: andreasbakogiannis@gmail.com
