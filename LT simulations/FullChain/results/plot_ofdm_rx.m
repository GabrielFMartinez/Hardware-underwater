%PLOT_OFDM_RX OFDM RX results with the ADC121S101 model (ADC-limited; analog noise not yet included).
% Data: rx_ac.csv, ofdm_rx_*.csv (ofdm/ofdm_rx_analyze.m). Bold = 8 nF, dashed = 6.4 / 9.6 nF.
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'ofdm')); c = ofdm_cfg();
A = readtable(fullfile(here, 'rx_ac.csv'));
L = readtable(fullfile(here, 'ofdm_rx_evm_vs_level.csv'), 'TextType', 'string');
S = readtable(fullfile(here, 'ofdm_rx_summary.csv'), 'TextType', 'string');
K = readtable(fullfile(here, 'ofdm_rx_constellation.csv'), 'TextType', 'string');
P = readtable(fullfile(here, 'ofdm_rx_psd.csv'));
req = -(c.snrReq + 10);
C = lines(7); C(3,:) = [0.80 0.55 0.00];
f = figure('Visible', 'off', 'Position', [0 0 1500 1050]);
tl = tiledlayout(f, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'OFDM RX with the ADC121S101 model (12-bit, 500 kSPS, SNR 72.5 dB): ADC-limited, analog front-end noise not included', 'FontWeight', 'bold');

% 1) RX gain to the ADC across the band
ax = nexttile(tl); hold(ax, 'on'); h = gobjects(3, 1);
for p = 1:2   % steps: odd = POT2 max, even = POT2 mid; 1-2 6.4 nF, 3-4 8 nF, 5-6 9.6 nF
    st = [1 3 5] + (p - 1);
    y = cell2mat(arrayfun(@(s) A.adc_dB(A.step == s), st, 'UniformOutput', false)); fr = A.freq(A.step == 1);
    h(p) = plot_tol(ax, fr/1e3, y, C(p,:));
end
h(3) = plot(ax, nan, nan, 'k--');
xregion(ax, c.band(1)/1e3, c.band(2)/1e3, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.2);
xlim(ax, [60 110]); ylim(ax, [40 100]); xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'Hydrophone \rightarrow ADC pin (dB)');
legend(ax, h, {'POT2 max', 'POT2 mid', 'C_{pz} \pm20 %'}, 'Location', 'southwest');
title(ax, 'RX gain across the band (4.2 dB tilt, equalised per subcarrier)');

% 2-3) EVM vs hydrophone level, POT2 max and POT2 mid
pp = {["potmax_6n4" "potmax_8n" "potmax_9n6"], 'POT2 max'; ["potmid_8n" "potmid_8n" "potmid_8n"], 'POT2 mid'};
for p = 1:2
    ax = nexttile(tl); hold(ax, 'on'); h = gobjects(0);
    cs = pp{p, 1}; s8 = S(S.run == cs(2), :);
    gmax = min(s8.headroom_adc_dB, s8.headroom_amp1_dB);
    for j = 1:4
        nm = ["evm_4qam" "evm_16qam" "evm_64qam" "evm_ook"]; nm = nm(j);
        y = zeros(sum(L.run == cs(2)), 3); x = 20*log10(L.vin_pk_V(L.run == cs(2)));
        for k = 1:3, y(:, k) = L.(nm)(L.run == cs(k)); end
        ok = L.rel_dB(L.run == cs(2)) <= gmax;
        h(end+1) = plot_tol(ax, x(ok), y(ok, :), C(j,:)); %#ok<SAGROW>
        yline(ax, req(j), ':', 'Color', C(j,:), 'LineWidth', 1.5, 'HandleVisibility', 'off');
    end
    xline(ax, 20*log10(s8.vin_pk_V) + gmax, 'k-', 'LineWidth', 1.5, 'HandleVisibility', 'off');
    q = L(L.run == cs(2), :); plot(ax, 20*log10(q.vin_pk_V(q.rel_dB <= gmax)), q.evm_64qam_snrmin(q.rel_dB <= gmax), '-.', 'Color', C(3,:), 'LineWidth', 1.2);
    h(end+1) = plot(ax, nan, nan, '-.', 'Color', C(3,:)); %#ok<SAGROW>
    ylim(ax, [-70 0]); xlabel(ax, 'Hydrophone EMF peak (dBV)'); ylabel(ax, 'EVM after the ADC (dB)');
    lab = [c.groups, {'64-QAM, ADC SNR at datasheet min'}];
    if p == 1, h(end+1) = plot(ax, nan, nan, 'k--'); lab{end+1} = 'C_{pz} \pm20 %'; end %#ok<SAGROW>
    legend(ax, h, lab, 'Location', 'northeast', 'FontSize', 8);
    title(ax, sprintf('%s: EVM vs level (dotted = targets, black line = clipping)', pp{p, 2}));
end

% 4-5) 64-QAM constellation at the simulated level
cs = ["potmax_8n", "potmid_8n"];
for i = 1:2
    ax = nexttile(tl); q = K(K.run == cs(i) & K.group == "64-QAM", :); s = S(S.run == cs(i), :);
    plot(ax, q.rx_re, q.rx_im, '.', 'Color', C(i,:), 'MarkerSize', 8); hold(ax, 'on'); plot(ax, q.tx_re, q.tx_im, 'k+');
    axis(ax, 'equal'); xlim(ax, [-1.5 1.5]); ylim(ax, [-1.5 1.5]); xlabel(ax, 'I'); ylabel(ax, 'Q');
    title(ax, sprintf('%s, EMF %.3g mV peak: 64-QAM EVM %.1f dB', s.description, s.vin_pk_V*1e3, s.evm_64qam));
end

% 6) spectrum of the ADC samples
ax = nexttile(tl); hold(ax, 'on');
plot(ax, P.freq/1e3, P.potmax_8n - max(P.potmax_8n), '-', 'Color', C(1,:), 'LineWidth', 2);
plot(ax, P.freq/1e3, P.potmid_8n - max(P.potmid_8n), '-', 'Color', C(2,:), 'LineWidth', 1.2);
xregion(ax, c.band(1)/1e3, c.band(2)/1e3, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.2);
xlim(ax, [0 250]); ylim(ax, [-130 5]); xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'PSD rel. to peak (dB)');
legend(ax, {'POT2 max', 'POT2 mid'}, 'Location', 'northeast'); title(ax, 'Spectrum of the ADC samples');

plot_style(f);
exportgraphics(f, fullfile(here, 'ofdm_rx.png'), 'Resolution', 130, 'BackgroundColor', 'white');
