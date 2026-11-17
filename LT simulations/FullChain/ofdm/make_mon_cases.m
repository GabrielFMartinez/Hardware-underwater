%MAKE_MON_CASES Netlists for the OFDM frame through the TX monitor path (README "TX monitor through the RX").
% Run order: trx_ofdm_mon_<n>.cir -> python3 raw2pwl.py trx_ofdm_mon_<n>.raw 'V(bp1)' pwl/mon_<n>_bp1.txt
%            -> trx_ofdm_mon_<n>_rx.cir -> ofdm/ofdm_mon_analyze.m -> results/plot_ofdm_mon.m
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c');
tL = dac_fit_tau(4.4e-6, 1.0e6, 1.25, 2.5/4096);
tD = dac_fit_tau(6e-6, 0.7e6, 2.5, 5/65536);
L1 = struct('bits', 12, 'fs', 1e6,   'SR', 1.0e6, 'tau', tL, 'vfs', 3.3);
D5 = struct('bits', 16, 'fs', 500e3, 'SR', 0.7e6, 'tau', tD, 'vfs', 3.3);   % deliberately poor TX (64-QAM EVM about -23 dB)
write_mon_case(F, c, 'ltc2630_1M_8n', L1, 8e-9);
write_mon_case(F, c, 'ltc2630_1M_9n6', L1, 9.6e-9);
write_mon_case(F, c, 'dac8411_500k_8n', D5, 8e-9);
