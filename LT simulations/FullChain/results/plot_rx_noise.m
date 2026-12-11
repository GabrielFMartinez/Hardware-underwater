%PLOT_RX_NOISE RX noise: input-referred noise, noise at the ADC, and the smallest usable OFDM signal with the analog
% noise + ADC121S101 model. Data: rx_noise_density.csv, rx_noise_summary.csv, rx_noise_evm.csv (ofdm/rx_noise_analyze.m)
% and ofdm_rx_evm_vs_level.csv (ADC-limited, ofdm/ofdm_rx_analyze.m). Current board (rework fixes 1-7) average case unless noted:
% 8 nF, 2SK209-BL 49 ohm, LSK170B 1.04 nV/rtHz. Best: 33 ohm, 0.90 nV/rtHz; worst: 68 ohm, 1.9 nV/rtHz (datasheet max).
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'ofdm')); c = ofdm_cfg();
D = readtable(fullfile(here, 'rx_noise_density.csv'), 'TextType', 'string');
Q = readtable(fullfile(here, 'rx_noise_summary.csv'), 'TextType', 'string');
L = readtable(fullfile(here, 'rx_noise_evm.csv'), 'TextType', 'string');
A = readtable(fullfile(here, 'ofdm_rx_evm_vs_level.csv'), 'TextType', 'string');
req = -(c.snrReq + 10); C = lines(7); C(3,:) = [0.80 0.55 0.00];
gv = {'evm_4qam', 'evm_16qam', 'evm_64qam', 'evm_ook'}; fv = {'fit_4qam', 'fit_16qam', 'fit_64qam', 'fit_ook'};
mv = {'min_4qam_uV', 'min_16qam_uV', 'min_64qam_uV', 'min_ook_uV'};
band = c.band/1e3;
f = figure('Visible', 'off', 'Position', [0 0 1900 1050]);
tl = tiledlayout(f, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'RX noise, current board (rework fixes 1-7: 2SK209-BL, R57 = 0 \Omega): hydrophone + switches + electronics + ADC121S101 model, 8 nF', 'FontWeight', 'bold');

% 1) input-referred noise density and its parts
ax = nexttile(tl); hold(ax, 'on');
q = D(D.scenario == "cur_avg" & D.raw == 25, :); qm = D(D.scenario == "cur_avg" & D.raw == 5000, :);
parts = {'e_total', 'k', 2.4, 'total'; 'e_hyd', C(1,:), 1.4, 'hydrophone R(f)'; 'e_switch', C(2,:), 1.4, 'switch channels (2 \times 47 \Omega)';
         'e_lsk170', C(3,:), 1.4, 'LSK170B (1.04)'; 'e_rest', C(5,:), 1.4, 'op-amps + other R'};
for k = 1:size(parts, 1)
    plot(ax, q.freq/1e3, 1e9*q.(parts{k,1}), '-', 'Color', parts{k,2}, 'LineWidth', parts{k,3}, 'DisplayName', parts{k,4});
end
q6 = D(D.scenario == "f16_avg" & D.raw == 25, :);
plot(ax, q6.freq/1e3, 1e9*q6.e_total, '--', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.6, 'DisplayName', 'total, fixes 1-6');
plot(ax, q6.freq/1e3, 1e9*q6.e_r57, ':', 'Color', C(4,:), 'LineWidth', 1.4, 'DisplayName', 'R57 part (removed by fix 7)');
plot(ax, q.freq/1e3, 1e9*q.e_adc, ':', 'Color', C(7,:), 'LineWidth', 1.6, 'DisplayName', 'ADC noise / gain, POT2 max');
plot(ax, qm.freq/1e3, 1e9*qm.e_adc, '--', 'Color', C(7,:), 'LineWidth', 1.6, 'DisplayName', 'ADC noise / gain, POT2 mid');
xregion(ax, band(1), band(2), 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.12, 'HandleVisibility', 'off');
xlim(ax, [40 140]); ylim(ax, [0 6.5]); xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'Noise referred to the hydrophone EMF (nV/\surdHz)');
legend(ax, 'Location', 'north', 'FontSize', 8, 'NumColumns', 2);
title(ax, sprintf('Input-referred noise: %.2f nV/\\surdHz at 85 kHz, %.2f \\muV rms in band', ...
    1e9*interp1(q.freq, q.e_total, 85e3), Q.nin_band_uV(Q.scenario == "cur_avg" & Q.raw == 25)));

% 2) noise density at the ADC input
ax = nexttile(tl); hold(ax, 'on');
for r = [25 5000]
    q = D(D.scenario == "cur_avg" & D.raw == r, :); s = Q(Q.scenario == "cur_avg" & Q.raw == r, :);
    loglog(ax, q.freq/1e3, 1e6*q.e_total .* q.gain, '-', 'LineWidth', 1.8, ...
        'DisplayName', sprintf('POT2 %s: %.1f mV rms total, %.0f \\muV in band', string(ifelse(r == 25, 'max', 'mid')), s.nout_total_mV, s.nout_band_uV));
end
yline(ax, 1e6*q.e_adc(1)*q.gain(1), 'k--', 'ADC121S101 own noise (SNR 72.5 dB)', 'LineWidth', 1.2, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
xregion(ax, band(1), band(2), 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.12, 'HandleVisibility', 'off');
set(ax, 'XScale', 'log', 'YScale', 'log'); xlim(ax, [10 1000]); ylim(ax, [0.01 200]);
xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'Noise at ADCIN (\muV/\surdHz)'); legend(ax, 'Location', 'southwest', 'FontSize', 8);
title(ax, 'Noise at the ADC input (band-pass peak at 38 kHz, dominant outside the band)');

% 3) noise power at 85 kHz per scenario: current board (all rework fixes) best / average / worst, highlighted
ax = nexttile(tl); hold(ax, 'on');
sn = ["j108", "f16_best", "f16_avg", "f16_worst", "cur_best", "cur_avg", "cur_worst"];
lb = ["Before fixes 6-7 (J108, R57 9.1k), average", "Fixes 1-6 (R57 9.1k): best", "Fixes 1-6 (R57 9.1k): average", "Fixes 1-6 (R57 9.1k): worst", ...
      "Current board: best", "Current board: AVERAGE", "Current board: worst"];
P = zeros(numel(sn), 5); tot = zeros(numel(sn), 1); m64 = tot;
for k = 1:numel(sn)
    q = D(D.scenario == sn(k) & D.raw == 25, :);
    P(k, :) = 1e18 * interp1(q.freq, [q.e_hyd q.e_switch q.e_lsk170 q.e_r57 q.e_rest].^2, 85e3);
    tot(k) = 1e9 * interp1(q.freq, q.e_total, 85e3); m64(k) = Q.min_64qam_uV(Q.scenario == sn(k) & Q.raw == 25);
end
fill(ax, [0 15 15 0], [4.5 4.5 7.5 7.5], [1.0 0.93 0.75], 'EdgeColor', [0.85 0.6 0.1], 'LineWidth', 1.5, 'HandleVisibility', 'off');
b = barh(ax, 1:numel(sn), P, 'stacked', 'EdgeColor', 'none', 'BarWidth', 0.7);
for k = 1:5, b(k).FaceColor = C(k,:); end
b(1).BaseLine.Visible = 'off';
plot(ax, sum(P(6, :)) * [1 1], [0.5 7.5], ':', 'Color', [0.45 0.45 0.45], 'LineWidth', 1.0, 'HandleVisibility', 'off');
for k = 1:numel(sn)
    fw = 'normal'; if k == 6, fw = 'bold'; end
    text(ax, sum(P(k, :)) + 0.15, k, sprintf('%.2f nV/\\surdHz, 64-QAM %.0f \\muV', tot(k), m64(k)), 'FontSize', 8.5, 'FontWeight', fw);
end
set(ax, 'YTick', 1:numel(sn), 'YTickLabel', lb, 'YDir', 'reverse'); xlim(ax, [0 15]); ylim(ax, [0.5 7.5]);
ax.YTickLabel{6} = '\bfCurrent board: AVERAGE';
xlabel(ax, 'Noise power at 85 kHz, input-referred (nV^2/Hz); dotted = current average');
legend(ax, b, {'hydrophone R', 'switch channels', 'LSK170B', 'R57', 'op-amps + rest'}, 'Location', 'southoutside', 'Orientation', 'horizontal', 'FontSize', 8);
title(ax, 'Where the noise comes from (85 kHz; 64-QAM = smallest EMF at POT2 max)');
text(ax, 14.8, 4.62, 'current board (rework fixes 1-7)', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', 8, 'Color', [0.6 0.4 0.0]);

% 4-5) EVM vs EMF level, POT2 max and mid
rn = {25, 'potmax_8n', 'POT2 max (83.7 dB)'; 5000, 'potmid_8n', 'POT2 mid (52.4 dB)'};
for z = 1:2
    ax = nexttile(tl); hold(ax, 'on');
    q = L(L.scenario == "cur_avg" & L.raw == rn{z,1}, :); a = A(A.run == rn{z,2}, :); s = Q(Q.scenario == "cur_avg" & Q.raw == rn{z,1}, :);
    for k = 1:4
        plot(ax, 1e6*q.vin_pk_V, q.(gv{k}), 'o', 'Color', C(k,:), 'MarkerSize', 3.5, 'HandleVisibility', 'off');
        plot(ax, 1e6*q.vin_pk_V, q.(fv{k}), '-', 'Color', C(k,:), 'LineWidth', 1.6, 'DisplayName', sprintf('%s: from %.1f \\muV', c.groups{k}, s.(mv{k})));
        plot(ax, 1e6*a.vin_pk_V, a.(gv{k}), ':', 'Color', C(k,:), 'LineWidth', 1.0, 'HandleVisibility', 'off');
        yline(ax, req(k), '--', 'Color', C(k,:), 'LineWidth', 1.0, 'HandleVisibility', 'off');
    end
    plot(ax, nan, nan, 'k:', 'DisplayName', 'ADC-limited (no analog noise)');
    xline(ax, s.clip_uV, 'r-', 'clip', 'LineWidth', 1.4, 'HandleVisibility', 'off');
    set(ax, 'XScale', 'log'); xlim(ax, [0.1 1.3*s.clip_uV]); ylim(ax, [-75 5]);
    xlabel(ax, 'Hydrophone EMF, OFDM peak (\muV)'); ylabel(ax, 'EVM (dB)'); legend(ax, 'Location', 'southwest', 'FontSize', 8);
    title(ax, sprintf('%s: dots = sim, lines = a/V^2 fit, dashed = targets', rn{z,3}));
end

% 6) usable range vs POT2 setting
ax = nexttile(tl); hold(ax, 'on');
q = Q(Q.scenario == "cur_avg", :); q = sortrows(q, 'gain85_dB');
for k = 1:4
    plot(ax, q.gain85_dB, q.(mv{k}), '-o', 'Color', C(k,:), 'LineWidth', 1.6, 'MarkerFaceColor', C(k,:), 'DisplayName', [c.groups{k} ' smallest EMF']);
end
plot(ax, q.gain85_dB, q.clip_uV, 'r-s', 'LineWidth', 2, 'MarkerFaceColor', 'r', 'DisplayName', 'clip (ADC, or AMP\_1 at low gain)');
r = Q(Q.scenario == "f16_avg", :);
plot(ax, r.gain85_dB, r.min_64qam_uV, 'd', 'Color', C(3,:), 'MarkerSize', 9, 'LineWidth', 1.4, 'DisplayName', '64-QAM, fixes 1-6 (R57 9.1k)');
plot(ax, [83.7 52.4], [0.85 38], 'kx', 'MarkerSize', 10, 'LineWidth', 1.6, 'DisplayName', '64-QAM, ADC-limited estimate (before)');
set(ax, 'YScale', 'log'); xlim(ax, [45 86]); ylim(ax, [0.5 1e4]);
xlabel(ax, 'RX gain at 85 kHz, hydrophone \rightarrow ADC (dB), set by POT2'); ylabel(ax, 'Hydrophone EMF, OFDM peak (\muV)');
legend(ax, 'Location', 'northeast', 'FontSize', 8);
title(ax, 'Usable range vs POT2 setting');
plot_style(f);
exportgraphics(f, fullfile(here, 'rx_noise.png'), 'Resolution', 120, 'BackgroundColor', 'white');

function y = ifelse(c, a, b)
if c, y = a; else, y = b; end
end
