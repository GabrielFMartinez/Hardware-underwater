%PLOT_OFDM_TX OFDM TX results: DAC-only EVM vs update rate, full-chain EVM, 64-QAM constellations, spectrum.
% Data: ofdm_dac_only.csv (ofdm/ofdm_dac_sweep.m), ofdm_tx_*.csv (ofdm/ofdm_tx_analyze.m). Bold = 8 nF, dashed = 6.4 / 9.6 nF.
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'ofdm')); c = ofdm_cfg();
D = readtable(fullfile(here, 'ofdm_dac_only.csv'), 'TextType', 'string');
E = readtable(fullfile(here, 'ofdm_tx_evm.csv'), 'TextType', 'string');
K = readtable(fullfile(here, 'ofdm_tx_constellation.csv'), 'TextType', 'string');
S = readtable(fullfile(here, 'ofdm_tx_evm_subcarrier.csv'), 'TextType', 'string');
P = readtable(fullfile(here, 'ofdm_tx_psd.csv'));
req = -(c.snrReq + 10);                % hardware EVM target: 10 dB better than the SNR needed for BER 1e-3
C = lines(7); C(3,:) = [0.80 0.55 0.00];
f = figure('Visible', 'off', 'Position', [0 0 1500 1050]);
tl = tiledlayout(f, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'OFDM TX (10 subcarriers 78.7-87.7 kHz, 1 ms + 0.5 ms CP), frame peak = 70 Vpp at the hydrophone, POT1 max', 'FontWeight', 'bold');

% 1) DAC only: 64-QAM EVM vs update rate
ax = nexttile(tl, [1 1]); hold(ax, 'on'); names = unique(D.dac, 'stable'); h = gobjects(numel(names) + 1, 1);
sty = {'-', '--', ':', '-', '--', '-'}; col = [1 1 1 2 2 7];
for i = 1:numel(names)
    q = D(D.dac == names(i), :);
    h(i) = plot(ax, q.fs_kSPS, q.evm_64qam, sty{i}, 'Color', C(col(i),:), 'LineWidth', 1.2 + 0.8*strcmp(sty{i}, '-'), 'Marker', 'o');
end
h(end) = yline(ax, req(3), 'r-', 'LineWidth', 1.4);
xlabel(ax, 'DAC update rate (kSPS)'); ylabel(ax, 'EVM 64-QAM at the DAC pin (dB)'); ylim(ax, [-85 -10]);
legend(ax, h, [names; "64-QAM target (-32.5 dB)"], 'Location', 'southwest', 'FontSize', 8);
title(ax, 'DAC models only (datasheet slew + settling)');

% 2) full-chain EVM at the hydrophone
ax = nexttile(tl, [1 2]); hold(ax, 'on');
Y = [E.hyd_4qam E.hyd_16qam E.hyd_64qam E.hyd_ook];
b = bar(ax, 1:height(E), Y, 'grouped', 'EdgeColor', 'none');
for j = 1:4, b(j).FaceColor = C(j,:); end
for j = 1:4, yline(ax, req(j), '--', 'Color', C(j,:), 'LineWidth', 1.6, 'HandleVisibility', 'off'); end
set(ax, 'XTick', 1:height(E), 'XTickLabel', E.description, 'XTickLabelRotation', 15); ylim(ax, [-60 0]);
ylabel(ax, 'EVM at the hydrophone (dB)');
legend(ax, b, c.groups, 'Location', 'southeast'); 
title(ax, 'Full chain in LTspice (dashed lines: target per modulation = required SNR + 10 dB)');

% 3-4) 64-QAM constellations
cs = ["ltc2630_1M_8n", "dac8411_1M_8n"]; ttl = ["LTC2630 @ 1 MSPS, 64-QAM", "DAC8411 @ 1 MSPS, 64-QAM"];
for i = 1:2
    ax = nexttile(tl); q = K(K.run == cs(i) & K.group == "64-QAM", :);
    plot(ax, q.rx_re, q.rx_im, '.', 'Color', C(i,:), 'MarkerSize', 8); hold(ax, 'on');
    plot(ax, q.tx_re, q.tx_im, 'k+', 'MarkerSize', 6);
    e = E.hyd_64qam(E.run == cs(i));
    axis(ax, 'equal'); xlim(ax, [-1.5 1.5]); ylim(ax, [-1.5 1.5]); xlabel(ax, 'I'); ylabel(ax, 'Q');
    title(ax, sprintf('%s (EVM %.1f dB)', ttl(i), e));
end

% 5) spectrum at the hydrophone
ax = nexttile(tl); hold(ax, 'on');
ser = {'ideal_8n', 'Ideal source', C(7,:), '-'; 'dac8411_500k_8n', 'DAC8411 @ 500 kSPS', C(5,:), '-'; 'dac8411_1M_8n', 'DAC8411 @ 1 MSPS', C(2,:), '-'; ...
       'ltc2630_1M_6n4', '', C(1,:), '--'; 'ltc2630_1M_9n6', '', C(1,:), '--'; 'ltc2630_1M_8n', 'LTC2630 @ 1 MSPS (8 nF)', C(1,:), '-'};
h = gobjects(0);
for i = 1:size(ser, 1)
    lw = 1.0 + 1.2*strcmp(ser{i, 1}, 'ltc2630_1M_8n');
    hh = plot(ax, P.freq/1e3, P.(ser{i, 1}) - max(P.(ser{i, 1})), ser{i, 4}, 'Color', ser{i, 3}, 'LineWidth', lw);
    if ~isempty(ser{i, 2}), h(end+1) = hh; else, hh.HandleVisibility = 'off'; end %#ok<SAGROW>
end
xregion(ax, c.band(1)/1e3, c.band(2)/1e3, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.2);
set(ax, 'XScale', 'log'); xlim(ax, [10 2500]); ylim(ax, [-130 5]);
xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'PSD rel. to peak (dB)');
legend(ax, h, ser(~cellfun(@isempty, ser(:, 2)), 2), 'Location', 'southwest', 'FontSize', 8);
title(ax, 'Spectrum of V(HY\_A,HY\_B)');

plot_style(f);
exportgraphics(f, fullfile(here, 'ofdm_tx.png'), 'Resolution', 130, 'BackgroundColor', 'white');
