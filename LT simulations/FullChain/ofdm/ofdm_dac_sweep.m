%OFDM_DAC_SWEEP EVM at the DAC pin (behavioural DAC only, no circuit) vs update rate for the datasheet models.
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c');
tL = dac_fit_tau(4.4e-6, 1.0e6, 1.25, 2.5/4096);           % LTC2630: 4.4 us (12-bit, 1/4-3/4), 1.0 V/us
tD = dac_fit_tau(6e-6, 0.7e6, 2.5, 5/65536);               % DAC8411: 6 us typ, 0.7 V/us
tDs = dac_fit_tau(10e-6, 0.7e6, 2.5, 5/65536);             % DAC8411: 10 us max
M = {'DAC8411 typ',             16, 0.7e6,  tD;
     'DAC8411 10 us settling',  16, 0.7e6,  tDs;
     'DAC8411 -20% slew',       16, 0.56e6, tD;
     'LTC2630 typ',             12, 1.0e6,  tL;
     'LTC2630 -20% slew +30% tau', 12, 0.8e6, 1.3*tL;
     'Ideal ZOH 16-bit',        16, Inf,    0};
fsv = [250 500 750 1000 1500] * 1e3;
T = table();
for i = 1:size(M, 1)
    for fs = fsv
        d = struct('bits', M{i, 2}, 'fs', fs, 'SR', M{i, 3}, 'tau', M{i, 4}, 'vfs', 3.3);
        [t, v] = dac_sim(F, c, d);
        n = floor(numel(v)/20)*20; vd = mean(reshape(v(1:n), 20, []), 1).'; td = t(10:20:n);
        R = ofdm_demod(F, c, td, vd, 1/fs/2 + d.tau);
        T = [T; table(string(M{i, 1}), fs/1e3, M{i, 3}/1e6, M{i, 4}*1e6, R.evm(1), R.evm(2), R.evm(3), R.evm(4), ...
            'VariableNames', {'dac', 'fs_kSPS', 'slew_V_per_us', 'tau_us', 'evm_4qam', 'evm_16qam', 'evm_64qam', 'evm_ook'})]; %#ok<AGROW>
    end
end
writetable(T, fullfile(here, 'results', 'ofdm_dac_only.csv')); disp(T(:, [1 2 5:8]));
