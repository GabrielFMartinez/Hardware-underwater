%PLOT_ISOLATION_DETAIL Q1/Q2 = 2SK209-BL (rework fix 6) in detail: switch voltages, ADC during a 70 Vpp packet, RX and TX gain.
% Data (isodetail2csv.py): isod_vdg_wave.csv, isod_tx_grid.csv, isod_tx_clip.csv (tx_iso_grid/clip.cir),
% isod_packet_wave.csv (trx_packet.cir), isod_rx_ac.csv (rx_isolation_ac.cir), isod_tx_ac.csv (tx_iso_ac.cir).
here = fileparts(mfilename('fullpath'));
W = readtable(fullfile(here, 'isod_vdg_wave.csv'));
G = readtable(fullfile(here, 'isod_tx_grid.csv'));
K = readtable(fullfile(here, 'isod_tx_clip.csv'));
P = readtable(fullfile(here, 'isod_packet_wave.csv'), 'TextType', 'string', 'Delimiter', ',');
P.raw = string(P.raw);
R = readtable(fullfile(here, 'isod_rx_ac.csv'));
T = readtable(fullfile(here, 'isod_tx_ac.csv'));
C = lines(7); cJ = C(2,:); cS = C(1,:);
f = figure('Visible', 'off', 'Position', [0 0 1500 1350]);
tl = tiledlayout(f, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'RX switch Q1/Q2 = 2SK209-BL (fix 6) vs MMBFJ108 as built: 70 Vpp TX, worst swing 9.6 nF @ 80 kHz unless noted', 'FontWeight', 'bold');
% 1) switch voltages over two TX periods
ax = nexttile(tl); hold(ax, 'on');
q = W(W.swcase == 3, :); j = W(W.swcase == 1, :);
plot(ax, q.t_us, q.vdg2, '-', 'Color', cS, 'LineWidth', 2.2, 'DisplayName', 'Q2 V_{DG} (drain = HY\_A)');
plot(ax, q.t_us, q.vdg1, '-', 'Color', C(5,:), 'LineWidth', 1.6, 'DisplayName', 'Q1 V_{DG} (drain = HY\_B)');
plot(ax, q.t_us, -q.vgs2, '--', 'Color', cS, 'LineWidth', 1.4, 'DisplayName', 'Q2 -V_{GS} (source = RX side)');
plot(ax, j.t_us, j.vdg2, ':', 'Color', cJ, 'LineWidth', 1.8, 'DisplayName', 'J108 as built: Q2 V_{DG} (clamped by breakdown)');
yline(ax, 50, 'r--', '2SK209 rating |V_{GDS}| 50 V', 'LineWidth', 1.2, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
yline(ax, 25, 'k:', 'J108 rating 25 V', 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
xlabel(ax, 'Time (\mus, two TX periods)'); ylabel(ax, 'Reverse gate voltage (V)'); ylim(ax, [-5 55]); xlim(ax, [0 25]);
legend(ax, 'Location', 'south', 'NumColumns', 2, 'FontSize', 8); title(ax, '2SK209-BL typ: gate reverse voltages during TX');
% 2) worst VDG over the grid
ax = nexttile(tl); hold(ax, 'on');
cz = [6.4e-9 8e-9 9.6e-9]; fsv = [80e3 85e3 90e3]; lab = {}; Y = [];
for a = 1:3
    for b = 1:3
        m = abs(G.cpz - cz(a)) < 1e-12 & G.fs == fsv(b);
        Y(end+1, :) = [max(G.vdg2_max(m & G.swcase == 3), G.vdg1_max(m & G.swcase == 3)), ...
                       max(G.vdg2_max(m & G.swcase == 4), G.vdg1_max(m & G.swcase == 4)), ...
                       max(G.vdg2_max(m & G.swcase == 5), G.vdg1_max(m & G.swcase == 5))]; %#ok<AGROW>
        lab{end+1} = sprintf('%.1f nF %d k (%.0f Vpp)', cz(a)*1e9, fsv(b)/1e3, G.hy_pp(m & G.swcase == 3)); %#ok<AGROW>
    end
end
Y(end+1, :) = max(max(K.vdg2_max, K.vdg1_max)); lab{end+1} = 'fault: DAC past 2.9 V';
b = bar(ax, Y, 'EdgeColor', 'none'); b(1).FaceColor = cS; b(2).FaceColor = cS*0.6; b(3).FaceColor = C(6,:);
yline(ax, 50, 'r--', '50 V rating', 'LineWidth', 1.2, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
set(ax, 'XTick', 1:numel(lab), 'XTickLabel', lab, 'XTickLabelRotation', 30, 'FontSize', 8); ylim(ax, [30 58]);
ylabel(ax, 'max V_{DG} of Q1/Q2 (V)'); legend(ax, {'2SK209-BL typ', '2SK209 worst V_{GS(off)}', '2SK209-BL low I_{DSS}'}, 'Location', 'north', 'NumColumns', 3, 'FontSize', 8);
title(ax, 'Worst gate-drain voltage, POT1 max, all hydrophone/frequency corners');
% 3) ADC during the packet (sequence: Q1/Q2 off 3.2 ms, TX 3.5-5.5 ms, SW3 off 5.6 ms, Q1/Q2 on 5.7 ms)
ev = [3.2 3.5 5.5 5.7]; evl = {'Q1/Q2 off', 'TX on', 'TX off', 'Q1/Q2 on'};
ax = nexttile(tl); hold(ax, 'on');
sty = {1, "5000", cJ, 'J108 as built, POT2 mid'; 3, "5000", C(5,:), '2SK209, POT2 mid'; 3, "25", cS, '2SK209, POT2 max'};
for i = 1:size(sty, 1)
    q = P(P.swcase == sty{i,1} & P.raw == sty{i,2} & P.signal == "ADCIN", :);
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], sty{i,3}, 'FaceAlpha', 0.25, 'EdgeColor', sty{i,3}, 'LineWidth', 0.5, 'DisplayName', sty{i,4});
end
yline(ax, [-0.3 5.3], 'r--', {'ADC abs max -0.3 V', 'ADC abs max V_A+0.3 V'}, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
xline(ax, ev, 'k:', evl, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'middle', 'FontSize', 8);
xlabel(ax, 'Time (ms)'); ylabel(ax, 'V(ADCIN) envelope (V)'); ylim(ax, [-0.6 5.6]); xlim(ax, [2.8 9]);
legend(ax, 'Location', 'southeast', 'FontSize', 8); title(ax, 'ADC input over one packet, 9.6 nF @ 80 kHz (ADC on +5V\_RX)');
% 4) RX front end during the packet
ax = nexttile(tl); hold(ax, 'on');
sg = {"PRE_A", 3, C(3,:), 1.0, 'PRE\_A (LSK170 drain)'; "OP6+", 3, C(5,:), 1.0, 'OP6 +IN'; "HY_A_RX", 3, cS, 1.0, 'HY\_A\_RX (LSK170 gate)'};
for i = 1:size(sg, 1)
    q = P(P.swcase == sg{i,2} & P.signal == sg{i,1}, :);
    fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], sg{i,3}, 'FaceAlpha', 0.3, 'EdgeColor', sg{i,3}, 'LineWidth', 0.5, 'DisplayName', sg{i,5});
end
yline(ax, -0.2, 'r--', 'OP6 +IN abs max -0.2 V', 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'right', 'FontSize', 8);
xline(ax, ev, 'k:', evl, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'bottom', 'FontSize', 8);
xlabel(ax, 'Time (ms)'); ylabel(ax, 'Envelope, 2 \mus min/max (V)'); xlim(ax, [2.8 9]); ylim(ax, [-3 5.5]);
legend(ax, 'Location', 'southeast', 'FontSize', 8); title(ax, '2SK209 typ: RX front end, TX leakage and switch edges (J108: see isolation.png)');
% 5) RX gain vs f
ax = nexttile(tl); hold(ax, 'on');
q0 = R(R.swcase == 0 & abs(R.cpz - 8e-9) < 1e-12, :);
yyaxis(ax, 'left');
plot(ax, q0.f_hz/1e3, q0.adc_db, '-', 'Color', cJ, 'LineWidth', 2.2, 'DisplayName', 'J108 (as built)');
cc = {3, cS, '-', '2SK209-BL typ'; 4, cS*0.6, '--', '2SK209 worst V_{GS(off)}'; 5, C(6,:), ':', '2SK209-BL low I_{DSS}'};
for i = 1:3
    q = R(R.swcase == cc{i,1} & abs(R.cpz - 8e-9) < 1e-12, :);
    plot(ax, q.f_hz/1e3, q.adc_db, cc{i,3}, 'Color', cc{i,2}, 'LineWidth', 1.4, 'DisplayName', cc{i,4});
end
ylabel(ax, 'ADCIN / hydrophone EMF (dB)'); ylim(ax, [0 100]);
yyaxis(ax, 'right');
q = R(R.swcase == 3 & abs(R.cpz - 8e-9) < 1e-12, :);
plot(ax, q.f_hz/1e3, q.adc_db - q0.adc_db, '-', 'Color', 'k', 'LineWidth', 1.2, 'DisplayName', '2SK209 typ - J108 (right)');
q = R(R.swcase == 5 & abs(R.cpz - 8e-9) < 1e-12, :);
plot(ax, q.f_hz/1e3, q.adc_db - q0.adc_db, ':', 'Color', 'k', 'LineWidth', 1.2, 'DisplayName', '2SK209 low I_{DSS} - J108 (right)');
ylabel(ax, 'Difference (dB)'); ylim(ax, [-0.5 0.5]); ax.YAxis(2).Color = 'k'; ax.YAxis(1).Color = 'k';
set(ax, 'XScale', 'log'); xlim(ax, [1 1000]); xregion(ax, 80, 90, 'FaceColor', [0.85 0.85 0.85], 'HandleVisibility', 'off');
xlabel(ax, 'Frequency (kHz)'); legend(ax, 'Location', 'southwest', 'FontSize', 8); title(ax, 'RX gain, switch ON, POT2 max, 8 nF');
% 6) TX gain and TX->RX isolation vs f
ax = nexttile(tl); hold(ax, 'on');
t0 = T(T.swcase == 0 & abs(T.cpz - 8e-9) < 1e-12, :); t3 = T(T.swcase == 3 & abs(T.cpz - 8e-9) < 1e-12, :);
yyaxis(ax, 'left');
plot(ax, t0.f_hz/1e3, t0.hy_db, '-', 'Color', cJ, 'LineWidth', 2.2, 'DisplayName', 'TX gain, J108');
plot(ax, t3.f_hz/1e3, t3.hy_db, '--', 'Color', cS, 'LineWidth', 1.6, 'DisplayName', 'TX gain, 2SK209');
ylabel(ax, 'V(HY\_A,HY\_B) / V_{DAC} (dB)'); ylim(ax, [-20 40]);
yyaxis(ax, 'right');
plot(ax, t0.f_hz/1e3, t0.iso_db, '-', 'Color', cJ*0.6, 'LineWidth', 1.2, 'DisplayName', 'HY\_A\_RX / V_{hyd}, J108 (right)');
plot(ax, t3.f_hz/1e3, t3.iso_db, '-', 'Color', cS*0.6, 'LineWidth', 1.2, 'DisplayName', 'HY\_A\_RX / V_{hyd}, 2SK209 (right)');
ylabel(ax, 'TX \rightarrow RX input, switch OFF (dB)'); ylim(ax, [-120 -40]); ax.YAxis(2).Color = 'k'; ax.YAxis(1).Color = 'k';
set(ax, 'XScale', 'log'); xlim(ax, [1 1000]); xregion(ax, 80, 90, 'FaceColor', [0.85 0.85 0.85], 'HandleVisibility', 'off');
xlabel(ax, 'Frequency (kHz)'); legend(ax, 'Location', 'southwest', 'FontSize', 8); title(ax, 'TX gain (POT1 max, 8 nF) and off-isolation (small signal)');
plot_style(f);
exportgraphics(f, fullfile(here, 'isolation_detail.png'), 'Resolution', 120, 'BackgroundColor', 'white');
