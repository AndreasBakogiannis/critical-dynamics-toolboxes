function Bk = ts_pna_field(I, a, d, Ival)
% TS_PNA_FIELD  Quantized magnetic field B_k of the prime-numbers-based algorithm (PNA), as
% compute_quantized_magnetic_field() of pna_stsm.py:
%   B_k = 0.5 a^2 d^-3 I (I_k c^-3 + piA_k + piB_k),  c = a/d,
%   piA_k = zeta(3) * prod_{j<=k} P_j,  P_1 = 1, P_j = I_1 ... I_{j-1}   (forward products)
%   piB_k = zeta(3) * prod_{j<=k} Q_j,  Q_j = I_{j+1} ... I_{N-1}, Q_{N-1} = Q_N = 1 (backward)
% I: symbols +1 / -1 (column vector).
    if nargin < 2, a = 1; end
    if nargin < 3, d = 10; end
    if nargin < 4, Ival = 1; end
    I = double(I(:));
    N = numel(I);
    c = a / d;
    coef = 0.5 * a^2 * d^(-3) * Ival;
    z = ts_zeta3();
    P = ones(N, 1);
    if N > 1
        P(2:end) = cumprod(I(1:end-1));
    end
    piA = z * cumprod(P);
    Q = ones(N, 1);
    if N > 2
        Q(1:N-2) = flipud(cumprod(I(N-1:-1:2)));
    end
    piB = z * cumprod(Q);
    Bk = coef * (I * c^(-3) + piA + piB);
end
