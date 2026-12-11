%PLOT_R57 R57 (9.1k in series with OP6-) kept vs shorted: RX response, OP6 stability, noise, and a 70 Vpp TX packet with
% the ADA4807 differential input clamps modelled. Data (r57_2csv.py): r57_ac.csv (rx_r57_ac.cir), r57_loop.csv
% (rx_op6_loop.cir), r57_packet_wave.csv + r57_packet_settle.csv (trx_packet_r57.cir + _rx.cir), rx_noise_density.csv.
here = fileparts(mfilename('fullpath'));
A = readtable(fullfile(here, 'r57_ac.csv'));
Lp = readtable(fullfile(here, 'r57_loop.csv'));
W = readtable(fullfile(here, 'r57_packet_wave.csv'), 'TextType', 'string');
St = readtable(fullfile(here, 'r57_packet_settle.csv'), 'TextType', 'string');
D = readtable(fullfile(here, 'rx_noise_density.csv'), 'TextType', 'string');
ck = [0.00 0.45 0.74]; cs = [0.85 0.33 0.10];           % kept / shorted
f = figure('Visible', 'off', 'Position', [0 0 1900 1050]);
tl = tiledlayout(f, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'R57 (9.1k, in series with OP6-): kept (blue, fixes 1-6) vs shorted (orange, rework fix 7). 2SK209-BL, 8 nF / packet 9.6 nF @ 80 kHz', 'FontWeight', 'bold');

% 1) RX response hydrophone -> ADC
ax = nexttile(tl); hold(ax, 'on');
for r = [25 5000]
    k = A(A.r57v > 1 & A.raw == r, :); s = A(A.r57v < 1 & A.raw == r, :);
    nm = 'max'; if r == 5000, nm = 'mid'; end
    dmax = max(abs(s.adc_dB - k.adc_dB) .* (k.freq > 70e3 & k.freq < 100e3));
    plot(ax, k.freq/1e3, k.adc_dB, '-', 'Color', ck, 'LineWidth', 2.4, 'DisplayName', ['kept, POT2 ' nm]);
    plot(ax, s.freq/1e3, s.adc_dB, '--', 'Color', cs, 'LineWidth', 1.6, 'DisplayName', sprintf('shorted, POT2 %s (\\Delta \\leq %.3f dB, 70-100 kHz)', nm, dmax));
end
xregion(ax, 78.2, 88.2, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.12, 'HandleVisibility', 'off');
set(ax, 'XScale', 'log'); xlim(ax, [1 2000]); ylim(ax, [-20 105]);
xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'Hydrophone EMF \rightarrow ADCIN (dB)'); legend(ax, 'Location', 'south', 'FontSize', 8);
title(ax, 'RX response: identical');

% 2) OP6 loop gain
ax = nexttile(tl); hold(ax, 'on');
sty = {9100, 1e-12, ck, '-', 2.0; 9100, 5e-12, ck, ':', 1.4; 1e-3, 1e-12, cs, '-', 2.0; 1e-3, 5e-12, cs, ':', 1.4};
for i = 1:size(sty, 1)
    q = Lp(abs(Lp.r57 - sty{i,1}) < 1 & abs(Lp.cst - sty{i,2}) < 1e-13, :);
    k = find(q.T_dB(1:end-1) > 0 & q.T_dB(2:end) <= 0, 1); pm = 180 + q.T_deg(k); fc = q.freq(k);
    nm = 'kept'; if sty{i,1} < 1, nm = 'shorted'; end
    yyaxis(ax, 'left'); plot(ax, q.freq/1e6, q.T_dB, sty{i,4}, 'Color', sty{i,3}, 'LineWidth', sty{i,5}, ...
        'DisplayName', sprintf('%s, %g pF at OP6-: PM %.0f\\circ at %.0f MHz', nm, 1e12*sty{i,2}, pm, fc/1e6));
    yyaxis(ax, 'right'); plot(ax, q.freq/1e6, q.T_deg, sty{i,4}, 'Color', sty{i,3}, 'LineWidth', 0.8, 'HandleVisibility', 'off');
end
yyaxis(ax, 'left'); ylabel(ax, 'Loop gain |T| (dB)'); ylim(ax, [-40 100]); ax.YAxis(1).Color = 'k';
yyaxis(ax, 'right'); ylabel(ax, 'Phase of T (deg, thin)'); ylim(ax, [-270 90]); ax.YAxis(2).Color = 'k';
set(ax, 'XScale', 'log'); xlim(ax, [1e-3 1000]); xlabel(ax, 'Frequency (MHz)'); legend(ax, 'Location', 'southwest', 'FontSize', 8);
title(ax, 'OP6 loop gain: shorting R57 removes a pole (more phase margin)');

% 3) input-referred noise, current board best..worst band and average
ax = nexttile(tl); hold(ax, 'on');
cs3 = {'f16', ck, 'kept'; 'cur', cs, 'shorted'};
for i = 1:2
    b = D(D.scenario == cs3{i,1} + "_best" & D.raw == 25, :); a = D(D.scenario == cs3{i,1} + "_avg" & D.raw == 25, :);
    w = D(D.scenario == cs3{i,1} + "_worst" & D.raw == 25, :);
    fill(ax, [b.freq; flipud(w.freq)]/1e3, 1e9*[b.e_total; flipud(w.e_total)], cs3{i,2}, 'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    plot(ax, a.freq/1e3, 1e9*a.e_total, '-', 'Color', cs3{i,2}, 'LineWidth', 2, 'DisplayName', sprintf('R57 %s: %.2f nV/\\surdHz at 85 kHz (best %.2f, worst %.2f)', ...
        cs3{i,3}, 1e9*interp1(a.freq, a.e_total, 85e3), 1e9*interp1(b.freq, b.e_total, 85e3), 1e9*interp1(w.freq, w.e_total, 85e3)));
end
xregion(ax, 78.2, 88.2, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.12, 'HandleVisibility', 'off');
xlim(ax, [40 140]); ylim(ax, [0 4.5]); xlabel(ax, 'Frequency (kHz)'); ylabel(ax, 'Input-referred noise (nV/\surdHz)');
legend(ax, 'Location', 'south', 'FontSize', 8); title(ax, 'Noise: average (line), best..worst (band)');

% 4) packet: OP6 differential input and clamp current at the Q1/Q2 turn-on edge
ax = nexttile(tl); hold(ax, 'on');
for i = 1:2
    nm = ["kept", "shorted"]; c = [ck; cs]; q = W(W.r57 == nm(i) & W.swcase == 3 & W.signal == "Iclamp_mA", :);
    yyaxis(ax, 'left');
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], c(i,:), 'FaceAlpha', 0.35, 'EdgeColor', c(i,:), 'LineStyle', '-', 'LineWidth', 1, ...
        'DisplayName', sprintf('clamp current, R57 %s (peak %.2f mA)', nm(i), max(abs([q.vmin; q.vmax]))));
    q = W(W.r57 == nm(i) & W.swcase == 3 & W.signal == "OP6diff", :);
    yyaxis(ax, 'right'); plot(ax, q.time_ms, q.vmin, ':', 'Color', c(i,:), 'LineWidth', 1.2, 'HandleVisibility', 'off'); plot(ax, q.time_ms, q.vmax, ':', 'Color', c(i,:), 'LineWidth', 1.2, 'HandleVisibility', 'off');
end
yyaxis(ax, 'left'); ylabel(ax, 'Differential clamp current (mA)'); ylim(ax, [-3 3]); ax.YAxis(1).Color = 'k';
yyaxis(ax, 'right'); ylabel(ax, 'V(OP6+) - V(OP6-) (V, dotted)'); ylim(ax, [-2 2]); ax.YAxis(2).Color = 'k';
xline(ax, 6.1, 'k:', 'Q1/Q2 on', 'HandleVisibility', 'off'); xlim(ax, [6.09 6.16]); xlabel(ax, 'Time (ms)');
legend(ax, 'Location', 'southeast', 'FontSize', 8); title(ax, 'Packet: ADA4807 input clamps (datasheet: keep < 10 mA)');

% 5) packet: AMP_1 recovery
ax = nexttile(tl); hold(ax, 'on');
for i = 1:2
    nm = ["kept", "shorted"]; c = [ck; cs]; q = W(W.r57 == nm(i) & W.swcase == 3 & W.signal == "AMP_1", :);
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], c(i,:), 'FaceAlpha', 0.3, 'EdgeColor', c(i,:), 'LineWidth', 0.5, 'DisplayName', "AMP\_1, R57 " + nm(i));
end
xline(ax, [5.5 6.0 6.1], 'k:', {'TX off', 'SW3 off', 'Q1/Q2 on'}, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'bottom', 'FontSize', 8);
xlim(ax, [5.4 8]); ylim(ax, [0 5]); xlabel(ax, 'Time (ms)'); ylabel(ax, 'V(AMP\_1), 2 \mus min/max (V)');
legend(ax, 'Location', 'northeast', 'FontSize', 8); title(ax, 'Packet: OP6 output recovery');

% 6) packet: ADC input recovery, POT2 max
ax = nexttile(tl); hold(ax, 'on');
for i = 1:2
    nm = ["kept", "shorted"]; c = [ck; cs]; q = W(W.r57 == nm(i) & W.signal == "ADCIN" & W.raw == "25", :);
    s = St(St.r57 == nm(i) & St.raw == 25, :);
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], c(i,:), 'FaceAlpha', 0.3, 'EdgeColor', c(i,:), 'LineWidth', 0.5, ...
        'DisplayName', sprintf('R57 %s: 4 LSB at +%.2f ms, 1 %% FS at +%.2f ms', nm(i), s.settle_ms_4lsb, s.settle_ms_1pctFS));
end
xline(ax, 6.1, 'k:', 'Q1/Q2 on', 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'bottom');
xlim(ax, [6.0 7.2]); ylim(ax, [-0.2 5.2]); xlabel(ax, 'Time (ms)'); ylabel(ax, 'V(ADCIN), 2 \mus min/max (V)');
legend(ax, 'Location', 'northeast', 'FontSize', 8); title(ax, 'Packet: ADC input after Q1/Q2 on (POT2 max, worst case)');
plot_style(f);
exportgraphics(f, fullfile(here, 'r57.png'), 'Resolution', 120, 'BackgroundColor', 'white');
