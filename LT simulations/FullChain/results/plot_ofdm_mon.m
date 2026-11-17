%PLOT_OFDM_MON OFDM frame through the TX monitor path: TX at 70 Vpp -> off RX switch (2SK209-BL) -> RX chain,
% POT2 code 0 -> ADC121S101 model. Data: ofdm_mon_*.csv (ofdm/ofdm_mon_analyze.m).
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'ofdm')); c = ofdm_cfg();
E = readtable(fullfile(here, 'ofdm_mon_evm.csv'), 'TextType', 'string');
K = readtable(fullfile(here, 'ofdm_mon_constellation.csv'), 'TextType', 'string');
G = readtable(fullfile(here, 'ofdm_mon_gain.csv'), 'TextType', 'string');
S = readtable(fullfile(here, 'ofdm_mon_symbol.csv'), 'TextType', 'string');
W = readtable(fullfile(here, 'ofdm_mon_wave.csv'), 'TextType', 'string');
P = readtable(fullfile(here, 'ofdm_mon_psd.csv'));
req = -(c.snrReq + 10);
C = lines(7); C(3,:) = [0.80 0.55 0.00];
cs = ["ltc2630_1M_8n", "ltc2630_1M_9n6", "dac8411_500k_8n"];
cc = [C(1,:); C(1,:)*0.55; C(2,:)];
f = figure('Visible', 'off', 'Position', [0 0 1900 1050]);
tl = tiledlayout(f, 2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'OFDM TX monitor: 70 Vpp frame leaking through the OFF RX switch (2SK209-BL) into the RX chain, POT2 code 0, ADC121S101 model', 'FontWeight', 'bold');

% 1) ADC input over the packet
ax = nexttile(tl); hold(ax, 'on');
for i = [1 3]
    q = W(W.run == cs(i), :);
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.adc_min; flipud(q.adc_max)], cc(i,:), 'FaceAlpha', 0.3, 'EdgeColor', cc(i,:), 'LineWidth', 0.5, ...
        'DisplayName', E.description(E.run == cs(i)));
end
yline(ax, [0 5], 'k-', 'HandleVisibility', 'off'); yline(ax, [-0.3 5.3], 'r--', {'abs max', 'abs max'}, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
xline(ax, [3.0 43.6], 'k:', {'Q1/Q2 off', 'Q1/Q2 on'}, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'bottom', 'FontSize', 8);
xregion(ax, 4.0, 43.0, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.08, 'HandleVisibility', 'off');
xlim(ax, [2.8 44.7]); ylim(ax, [-0.5 5.5]); xlabel(ax, 'Time (ms)'); ylabel(ax, 'V(ADCIN), 10 \mus min/max (V)');
legend(ax, 'Location', 'north', 'FontSize', 8); title(ax, 'ADC input during the packet (green: symbols; no clipping)');

% 2) monitor path gain across the band
ax = nexttile(tl); hold(ax, 'on');
for i = 1:3
    q = G(G.run == cs(i), :);
    yyaxis(ax, 'left'); plot(ax, q.f_kHz, q.gain_dB, '-o', 'Color', cc(i,:), 'LineWidth', 1.6, 'MarkerFaceColor', cc(i,:), 'DisplayName', E.description(E.run == cs(i)));
    yyaxis(ax, 'right'); plot(ax, q.f_kHz, q.gdelay_us, ':', 'Color', cc(i,:), 'LineWidth', 1.2, 'HandleVisibility', 'off');
end
yyaxis(ax, 'left'); ylabel(ax, 'ADC / hydrophone voltage (dB)'); ax.YAxis(1).Color = 'k';
yyaxis(ax, 'right'); ylabel(ax, 'Group delay (\mus, dotted)'); ax.YAxis(2).Color = 'k';
xlim(ax, [78 88.5]); xlabel(ax, 'Subcarrier (kHz)'); legend(ax, 'Location', 'south', 'FontSize', 8);
title(ax, 'Monitor path across the band (from the preambles)');

% 3) EVM: TX truth vs monitor vs path floor
ax = nexttile(tl, [1 2]); hold(ax, 'on');
Ym = [E.mon_4qam E.mon_16qam E.mon_64qam E.mon_ook]; Yt = [E.tx_4qam E.tx_16qam E.tx_64qam E.tx_ook]; Yp = [E.path_4qam E.path_16qam E.path_64qam E.path_ook];
b = bar(ax, 1:height(E), Ym, 'grouped', 'EdgeColor', 'none');
for j = 1:4, b(j).FaceColor = C(j,:); end
for j = 1:4
    xe = b(j).XEndPoints;
    plot(ax, xe, Yt(:, j), 'kd', 'MarkerFaceColor', 'w', 'MarkerSize', 7, 'HandleVisibility', 'off');
    plot(ax, xe, Yp(:, j), 'kx', 'MarkerSize', 8, 'LineWidth', 1.4, 'HandleVisibility', 'off');
    yline(ax, req(j), '--', 'Color', C(j,:), 'LineWidth', 1.4, 'HandleVisibility', 'off');
end
h1 = plot(ax, nan, nan, 'kd', 'MarkerFaceColor', 'w');
h2 = plot(ax, nan, nan, 'kx', 'LineWidth', 1.4);
set(ax, 'XTick', 1:height(E), 'XTickLabel', E.description); ylim(ax, [-60 0]); ylabel(ax, 'EVM (dB)');
legend(ax, [b, h1, h2], [string(c.groups) + " seen at the ADC", "TX truth (hydrophone)", "path floor (ADC vs hydrophone)"], ...
    'Location', 'southwest', 'FontSize', 8, 'NumColumns', 2);
title(ax, 'EVM measured at the ADC (bars) vs the real TX at the hydrophone (diamonds); dashed = link targets');

% 4) per-symbol EVM: does the monitor follow the TX?
ax = nexttile(tl); hold(ax, 'on');
for i = [1 3]
    q = S(S.run == cs(i), :);
    plot(ax, q.symbol, q.evm_tx_dB, '-', 'Color', cc(i,:), 'LineWidth', 2.0, 'DisplayName', "TX truth, " + E.description(E.run == cs(i)));
    plot(ax, q.symbol, q.evm_mon_dB, '--o', 'Color', cc(i,:), 'LineWidth', 1.2, 'MarkerSize', 4, 'DisplayName', "monitor, " + E.description(E.run == cs(i)));
end
xline(ax, [6.5 12.5 18.5], 'k:', 'HandleVisibility', 'off');
text(ax, [3.5 9.5 15.5 21.5], [-3 -3 -3 -3], c.groups, 'HorizontalAlignment', 'center', 'FontSize', 9);
xlim(ax, [0.5 24.5]); ylim(ax, [-75 0]); xlabel(ax, 'Data symbol'); ylabel(ax, 'Symbol EVM (dB)');
legend(ax, 'Location', 'south', 'FontSize', 7, 'NumColumns', 2); title(ax, 'Per symbol: monitor vs TX truth');

% 5-6) 64-QAM constellations at the ADC
for k = 1:2
    i = [1 3]; i = i(k);
    ax = nexttile(tl); q = K(K.run == cs(i) & K.group == "64-QAM", :); e = E(E.run == cs(i), :);
    plot(ax, q.mon_re, q.mon_im, '.', 'Color', cc(i,:), 'MarkerSize', 8); hold(ax, 'on'); plot(ax, q.ideal_re, q.ideal_im, 'k+');
    axis(ax, 'equal'); xlim(ax, [-1.5 1.5]); ylim(ax, [-1.5 1.5]); xlabel(ax, 'I'); ylabel(ax, 'Q');
    title(ax, sprintf('%s: 64-QAM at the ADC %.1f dB (TX truth %.1f dB)', e.description, e.mon_64qam, e.tx_64qam), 'FontSize', 9);
end

% 7) spectrum: ADC samples vs hydrophone
ax = nexttile(tl); hold(ax, 'on');
plot(ax, P.freq/1e3, P.ltc2630_1M_8n_hyd, '-', 'Color', [0.5 0.5 0.5], 'LineWidth', 1.4, 'DisplayName', 'hydrophone (TX truth), LTC2630 8 nF');
plot(ax, P.freq/1e3, P.ltc2630_1M_8n_adc, '-', 'Color', cc(1,:), 'LineWidth', 1.8, 'DisplayName', 'ADC samples, LTC2630 8 nF');
plot(ax, P.freq/1e3, P.dac8411_500k_8n_adc, '-', 'Color', cc(3,:), 'LineWidth', 1.0, 'DisplayName', 'ADC samples, DAC8411 500 kSPS (poor TX)');
xregion(ax, c.band(1)/1e3, c.band(2)/1e3, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.2, 'HandleVisibility', 'off');
xlim(ax, [0 250]); ylim(ax, [-130 5]); xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'PSD rel. to peak (dB)');
legend(ax, 'Location', 'northeast', 'FontSize', 8); title(ax, 'Spectrum: ADC samples vs the hydrophone voltage');

plot_style(f);
exportgraphics(f, fullfile(here, 'ofdm_mon.png'), 'Resolution', 120, 'BackgroundColor', 'white');
