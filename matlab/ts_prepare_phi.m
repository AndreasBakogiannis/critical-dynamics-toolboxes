function [phi, info] = ts_prepare_phi(sec, addNoise, normalize, eps, seed)
% TS_PREPARE_PHI  Order parameter values of the critical window, as render_histogram_tab() of
% ts_common.py (Potirakis et al. 2021, step 5):
%   - if addNoise: optionally normalise the window to [0, 1], then add uniform noise in
%     [-eps, +eps] generated with the given random seed (reproducible results).
% info: struct with the fields normalized, noise_eps, noise_seed (written in the results file).
% Note: MATLAB and NumPy use different random generators, so the noise values themselves
% differ between the two toolboxes (the statistics of the results are the same).
    phi = double(sec(:));
    info = struct('normalized', false, 'noise_eps', 0, 'noise_seed', []);
    if ~addNoise
        return;
    end
    if normalize
        lo = min(phi); hi = max(phi);
        if hi > lo
            phi = (phi - lo) / (hi - lo);
        else
            phi = zeros(size(phi));
        end
        info.normalized = true;
    end
    info.noise_eps = eps;
    if eps > 0
        rng(seed, 'twister');
        phi = phi + (-eps + 2 * eps * rand(size(phi)));
        info.noise_seed = seed;
    end
end
