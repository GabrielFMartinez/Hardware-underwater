%MAKE_CASES Regenerate the OFDM test frame and every LTspice netlist/PWL used by the OFDM TX/RX checks.
% Then run the netlists (../run.sh tx_ofdm_*.cir, rx_ofdm_*.cir), and ofdm_tx_analyze / ofdm_rx_analyze.
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
c = ofdm_cfg(); F = ofdm_frame(c); save(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c');
tL = dac_fit_tau(4.4e-6, 1.0e6, 1.25, 2.5/4096);     % LTC2630A-LZ12: 4.4 us settling (12-bit, 1/4-3/4), 1.0 V/us
tD = dac_fit_tau(6e-6, 0.7e6, 2.5, 5/65536);         % DAC8411: 6 us typ, 0.7 V/us
L1  = struct('bits', 12, 'fs', 1e6,   'SR', 1.0e6,  'tau', tL,     'vfs', 3.3);
L1p = struct('bits', 12, 'fs', 1e6,   'SR', 0.8e6,  'tau', 1.3*tL, 'vfs', 3.3);   % pessimistic: -20 % slew, +30 % tau
D1  = struct('bits', 16, 'fs', 1e6,   'SR', 0.7e6,  'tau', tD,     'vfs', 3.3);
D5  = struct('bits', 16, 'fs', 500e3, 'SR', 0.7e6,  'tau', tD,     'vfs', 3.3);
write_tx_case(F, c, 'ideal_8n', [], 8e-9, 0.1e-6);
write_tx_case(F, c, 'ltc2630_1M_8n', L1, 8e-9, 0.1e-6);
write_tx_case(F, c, 'ltc2630_1M_6n4', L1, 6.4e-9, 0.1e-6);
write_tx_case(F, c, 'ltc2630_1M_9n6', L1, 9.6e-9, 0.1e-6);
write_tx_case(F, c, 'ltc2630pess_1M_8n', L1p, 8e-9, 0.1e-6);
write_tx_case(F, c, 'dac8411_1M_8n', D1, 8e-9, 0.1e-6);
write_tx_case(F, c, 'dac8411_500k_8n', D5, 8e-9, 0.1e-6);
write_rx_case(F, c, 'potmid_8n', 3.8e-3, 5000, 8e-9);
write_rx_case(F, c, 'potmax_8n', 85e-6, 25, 8e-9);
write_rx_case(F, c, 'potmax_6n4', 85e-6, 25, 6.4e-9);
write_rx_case(F, c, 'potmax_9n6', 85e-6, 25, 9.6e-9);
