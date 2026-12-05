function L = ts_pna_lengths(Bk)
% TS_PNA_LENGTHS  k-waiting (laminar) lengths of PNA-STSM: numbers of successive B_k values
% at the central levels +0.5 or -0.5 (|B_k| in (0.499, 0.501)), as get_pna_laminar_lengths()
% of pna_stsm.py. A run still open at the end of the series is kept.
    b = Bk(:);
    cond = (b > 0.499 & b < 0.501) | (b > -0.501 & b < -0.499);
    dd = diff([0; cond; 0]);
    L = find(dd == -1) - find(dd == 1);
    L = L(L > 0);
end
