%PLOT_RX_AC RX stage frequency response from rx_ac.csv (exported from rx_ac.raw by raw2csv.py).
% Hydrophone measured 2026-11-16: 8 nF +/-20 % in series with R(f) (hyd_model.py). Bold solid = 8 nF, dashed = 6.4 nF and 9.6 nF.
% Steps: 1 = POT2 max, 6.4n; 2 = POT2 mid, 6.4n; 3 = max, 8n; 4 = mid, 8n; 5 = max, 9.6n; 6 = mid, 9.6n.
here = fileparts(mfilename('fullpath'));
T = readtable(fullfile(here, 'rx_ac.csv'));
band = [80e3 90e3];
fr = T.freq(T.step == 1);
col = @(name, steps) cell2mat(arrayfun(@(k) T.(name)(T.step == k), steps, 'UniformOutput', false));
C = lines(7); C(3,:) = [0.80 0.55 0.00]; mx = [1 3 5]; md = [2 4 6];
shade = @(ax) xregion(ax, band(1), band(2), 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
dashKey = @(ax) plot(ax, nan, nan, 'k--', 'LineWidth', 1.0);

f = figure('Visible', 'off', 'Position', [0 0 1400 1000]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'RX stage, hydrophone 8 nF \pm20 % in series with measured R(f) (bold = 8 nF, dashed = 6.4 / 9.6 nF)', 'FontWeight', 'bold');

% 1) cumulative gain, POT2 max
ax1 = nexttile(tl);
sig = {'in_dB', 'pre_dB', 'amp1_dB', 'fil_dB', 'rxamp_dB', 'adc_dB'};
h = gobjects(numel(sig) + 1, 1);
for k = 1:numel(sig), h(k) = plot_tol(ax1, fr, col(sig{k}, mx), C(k,:), 1.9); end
h(end) = dashKey(ax1);
set(ax1, 'XScale', 'log'); shade(ax1);
xlim(ax1, [100 10e6]); ylim(ax1, [-80 105]); ylabel(ax1, 'Gain from hydrophone (dB)');
legend(ax1, h, {'After switch (HY\_A\_RX)', 'LSK170 preamp (PRE\_A)', 'LN amp OP6 (AMP\_1)', ...
    'After 4x MFB (RX\_FIL)', 'OP7 out (RX\_AMP)', 'ADC pin (ADCIN)', 'C_{pz} \pm20 %'}, ...
    'Location', 'southwest', 'NumColumns', 2);
title(ax1, 'Cumulative gain (POT2 max gain)');

% 2) input coupling: the only part of the RX that depends on the hydrophone capacitance
ax2 = nexttile(tl);
h = gobjects(2, 1);
h(1) = plot_tol(ax2, fr, col('in_dB', mx), C(1,:));
h(2) = dashKey(ax2);
set(ax2, 'XScale', 'log'); shade(ax2);
xlim(ax2, [100 1e6]); ylim(ax2, [-2 0.2]); ylabel(ax2, 'Gain (dB)');
legend(ax2, h, {'Hydrophone \rightarrow HY\_A\_RX (C_{pz} against the input R and C)', 'C_{pz} \pm20 %'}, ...
    'Location', 'southeast');
title(ax2, 'Input coupling, the only part that depends on C_{pz}');

% 3) band-pass filter stage by stage (independent of Cpz)
ax3 = nexttile(tl);
st = {'s1_dB', 's2_dB', 's3_dB', 's4_dB'};
h = gobjects(5, 1);
for k = 1:4, h(k) = plot_tol(ax3, fr, col(st{k}, mx), C(k,:), 1.6); end
h(5) = plot_tol(ax3, fr, col('filonly_dB', mx), [0 0 0], 2.6);
set(ax3, 'XScale', 'log'); shade(ax3);
xlim(ax3, [1e3 1e6]); ylim(ax3, [-40 15]); xlabel(ax3, 'Frequency (Hz)'); ylabel(ax3, 'Gain (dB)');
legend(ax3, h, {'MFB 1 (OP5D)', 'MFB 2 (OP5A)', 'MFB 3 (OP5B)', 'MFB 4 (OP5C)', 'Whole filter RX\_FIL/AMP\_1'}, ...
    'Location', 'southwest');
title(ax3, 'Band-pass filter, stage by stage');

% 4) total at the ADC, both POT2 settings, zoom on the band
ax4 = nexttile(tl);
h = gobjects(3, 1);
h(1) = plot_tol(ax4, fr, col('adc_dB', mx), C(1,:));
h(2) = plot_tol(ax4, fr, col('adc_dB', md), C(2,:));
h(3) = dashKey(ax4);
set(ax4, 'XScale', 'log'); shade(ax4);
xlim(ax4, [5e3 500e3]); ylim(ax4, [30 105]); xlabel(ax4, 'Frequency (Hz)'); ylabel(ax4, 'Gain (dB)');
legend(ax4, h, {'POT2 max', 'POT2 mid', 'C_{pz} \pm20 %'}, 'Location', 'southwest');
title(ax4, 'Total gain hydrophone \rightarrow ADC pin (\pm20 % lines overlap: < 0.1 dB)');

plot_style(f);
exportgraphics(f, fullfile(here, 'rx_ac.png'), 'Resolution', 130, 'BackgroundColor', 'white');
