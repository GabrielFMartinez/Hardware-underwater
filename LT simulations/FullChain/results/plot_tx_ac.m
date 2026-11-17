%PLOT_TX_AC TX stage frequency response from tx_ac.csv (exported from tx_ac.raw by raw2csv.py).
% Hydrophone measured 2026-11-16: 8 nF +/-20 % in series with R(f) (hyd_model.py). Bold solid = 8 nF, dashed = 6.4 nF and 9.6 nF.
% Steps: 1-3 = Cpz 6.4n/8n/9.6n with POT1 mid (5k); 4-6 = same with POT1 max (10k).
here = fileparts(mfilename('fullpath'));
T = readtable(fullfile(here, 'tx_ac.csv'));
band = [80e3 90e3]; Adac = 1.4;            % DAC peak amplitude used in tx_tran.cir (full swing)
fr = T.freq(T.step == 1);
col = @(name, steps) cell2mat(arrayfun(@(k) T.(name)(T.step == k), steps, 'UniformOutput', false));
C = lines(7); C(3,:) = [0.80 0.55 0.00]; mx = [4 5 6]; md = [1 2 3];
shade = @(ax) xregion(ax, band(1), band(2), 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
dashKey = @(ax) plot(ax, nan, nan, 'k--', 'LineWidth', 1.0);

f = figure('Visible', 'off', 'Position', [0 0 1400 1000]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'TX stage, hydrophone 8 nF \pm20 % in series with measured R(f) (bold = 8 nF, dashed = 6.4 / 9.6 nF)', 'FontWeight', 'bold');

% 1) stage by stage, POT1 max
ax1 = nexttile(tl);
h = gobjects(5, 1);
h(1) = plot_tol(ax1, fr, col('filt_dB', mx), C(1,:), 1.8);
h(2) = plot_tol(ax1, fr, col('stx_dB', mx), C(2,:), 1.8);
h(3) = plot_tol(ax1, fr, col('bridge_dB', mx), C(3,:), 1.8);
h(4) = plot_tol(ax1, fr, col('hy_dB', mx), [0 0 0], 2.6);
h(5) = dashKey(ax1);
set(ax1, 'XScale', 'log'); shade(ax1);
xlim(ax1, [100 10e6]); ylim(ax1, [-40 35]); ylabel(ax1, 'Gain (dB)');
legend(ax1, h, {'Reconstruction filter (DAC\_F/DAC)', 'After POT1 stage (S\_TX/DAC)', ...
    'Power bridge only (HY/S\_TX)', 'Total: V(HY\_A,HY\_B)/DAC', 'C_{pz} \pm20 %'}, 'Location', 'southwest');
title(ax1, 'Stage by stage (POT1 at max)');

% 2) total gain, both POT1 settings, zoom on the band
ax2 = nexttile(tl);
h = gobjects(3, 1);
h(1) = plot_tol(ax2, fr, col('hy_dB', mx), C(1,:));
h(2) = plot_tol(ax2, fr, col('hy_dB', md), C(2,:));
h(3) = dashKey(ax2);
set(ax2, 'XScale', 'log'); shade(ax2);
xlim(ax2, [10e3 1e6]); ylim(ax2, [16 30]); ylabel(ax2, 'Gain (dB)');
legend(ax2, h, {'POT1 max', 'POT1 mid', 'C_{pz} \pm20 %'}, 'Location', 'southwest');
title(ax2, 'Total gain DAC \rightarrow hydrophone (\pm20 % lines overlap: < 0.05 dB in band)');

% 3) hydrophone current at full swing
ax3 = nexttile(tl);
ipk = @(steps) 1e3 * Adac * 10.^(col('ipz_dB', steps) / 20);
h = gobjects(3, 1);
h(1) = plot_tol(ax3, fr, ipk(mx), C(1,:));
h(2) = plot_tol(ax3, fr, ipk(md), C(2,:));
h(3) = dashKey(ax3);
set(ax3, 'XScale', 'log'); shade(ax3);
xlim(ax3, [1e3 1e6]); ylim(ax3, [0 400]); xlabel(ax3, 'Frequency (Hz)'); ylabel(ax3, 'Peak current (mA)');
legend(ax3, h, {'POT1 max', 'POT1 mid', 'C_{pz} \pm20 %'}, 'Location', 'northwest');
title(ax3, sprintf('Hydrophone current, linear estimate at full DAC swing (\\pm%.1f V)', Adac));

% 4) phase and bridge imbalance, POT1 max
ax4 = nexttile(tl);
yyaxis(ax4, 'left');
ph = cell2mat(arrayfun(@(k) unwrap(deg2rad(T.hy_deg(T.step == k))) * 180/pi, mx, 'UniformOutput', false));
plot_tol(ax4, fr, ph, C(1,:), 2.0); ylabel(ax4, 'Phase (deg)');
yyaxis(ax4, 'right');
plot_tol(ax4, fr, col('cm_dB', mx) - col('hy_dB', mx), C(2,:), 2.0); ylabel(ax4, 'Common mode / differential (dB)');
set(ax4, 'XScale', 'log'); shade(ax4);
xlim(ax4, [100 10e6]); xlabel(ax4, 'Frequency (Hz)');
title(ax4, 'Total phase (left) and bridge imbalance (right), POT1 max');

plot_style(f);
exportgraphics(f, fullfile(here, 'tx_ac.png'), 'Resolution', 130, 'BackgroundColor', 'white');
