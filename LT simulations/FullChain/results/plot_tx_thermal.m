%PLOT_TX_THERMAL Junction temperature of OP3/OP4 under 50 % TDD bursts at 70 Vpp, from thermal_burst.cir / thermal_sens.cir.
% Data: tx_thermal_peaks.csv, tx_thermal_wave.csv, tx_thermal_sens.csv (thermal2csv.py), tx_heat.csv (heat2csv.py).
% Panel 4 shifts the 25 C results 1:1 with box air (the model is linear).
% Bold = nominal hydrophone (8 nF, 85 kHz: 1.79 W per amp while transmitting);
% dashed = worst case in the 80-90 kHz band (9.6 nF, 80 kHz: 2.38 W). Box air 25 C.
here = fileparts(mfilename('fullpath'));
P = readtable(fullfile(here, 'tx_thermal_peaks.csv'), 'TextType', 'string');
W = readtable(fullfile(here, 'tx_thermal_wave.csv'));
S = readtable(fullfile(here, 'tx_thermal_sens.csv'), 'TextType', 'string');
C = lines(7); C(3,:) = [0.80 0.55 0.00];
Pn = 1.79; Pw = 2.38;
desc = arrayfun(@(k) P.description(find(P.cfg == k, 1)), 1:10); desc = strrep(desc, '_', '\_');
lim = @(ax) [yline(ax, 125, 'r-', 'LineWidth', 1.4), yline(ax, 150, 'r--', 'LineWidth', 1.4), ...
             yline(ax, 160, 'k:', 'LineWidth', 1.6)];

f = figure('Visible', 'off', 'Position', [0 0 1400 1050]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'OP3/OP4 junction temperature, 70 Vpp, 50 % TDD, box air 25 \circC (estimate; bold = 8 nF at 85 kHz, dashed = 9.6 nF at 80 kHz)', ...
    'FontWeight', 'bold');

% 1) peak junction temperature per case
ax1 = nexttile(tl); hold(ax1, 'on');
pk = @(k, ton, p) P.tj_pk_C(P.cfg == k & P.Ton_s == ton & abs(P.Ptx_W - p) < 0.01);
x = 1:10; off = [-0.18 0.18]; tons = [0.25 0.5];
h = gobjects(4, 1);
for j = 1:2
    yn = arrayfun(@(k) pk(k, tons(j), Pn), x); yw = arrayfun(@(k) pk(k, tons(j), Pw), x);
    h(j) = bar(ax1, x + off(j), yn, 0.33, 'FaceColor', C(j,:), 'EdgeColor', 'none');
    h(j+2) = bar(ax1, x + off(j), yw, 0.33, 'FaceColor', 'none', 'EdgeColor', C(j,:), 'LineStyle', '--', 'LineWidth', 1.3);
end
hl = lim(ax1);
set(ax1, 'XTick', x, 'XTickLabel', desc, 'XTickLabelRotation', 25); xlim(ax1, [0.4 10.6]); ylim(ax1, [0 250]);
ylabel(ax1, 'Peak T_j (\circC)');
legend(ax1, [h; hl(:)], {'250 ms bursts, 8 nF / 85 kHz', '500 ms bursts, 8 nF / 85 kHz', ...
    '250 ms, 9.6 nF / 80 kHz', '500 ms, 9.6 nF / 80 kHz', 'T_j 125 \circC (specified range)', ...
    'T_j 150 \circC (absolute max)', 'Thermal shutdown \approx160 \circC'}, 'Location', 'northeast', 'NumColumns', 2);
title(ax1, 'Peak T_j per configuration (2-7: /TX\_EN switches the \pm24 V rails off in RX; 1, 8-10: rails on)');

% 2) Tj(t), 500 ms bursts
ax2 = nexttile(tl); hold(ax2, 'on');
show = [1 8 9 10]; h = gobjects(numel(show) + 1, 1);
for i = 1:numel(show)
    k = show(i);
    a = W(W.cfg == k & abs(W.Ptx_W - Pn) < 0.01, :); b = W(W.cfg == k & abs(W.Ptx_W - Pw) < 0.01, :);
    plot(ax2, b.time_s, b.tj_C, '--', 'Color', C(i,:), 'LineWidth', 1.0, 'HandleVisibility', 'off');
    h(i) = plot(ax2, a.time_s, a.tj_C, '-', 'Color', C(i,:), 'LineWidth', 2.4);
end
h(end) = plot(ax2, nan, nan, 'k--', 'LineWidth', 1.0);
hl = lim(ax2);
xlim(ax2, [0 4]); ylim(ax2, [20 275]); xlabel(ax2, 'Time (s), after reaching the long-run average'); ylabel(ax2, 'T_j (\circC)');
legend(ax2, [h; hl(:)], [desc(show), {'9.6 nF / 80 kHz', 'T_j 125 \circC', 'T_j 150 \circC', 'Shutdown \approx160 \circC'}], ...
    'Location', 'northeast', 'NumColumns', 2);
title(ax2, 'T_j(t) with 500 ms TX / 500 ms RX');

% 3) sensitivity of the heatsink/fan cases to the estimated thermal values (9.6 nF / 80 kHz, 500 ms)
ax3 = nexttile(tl); hold(ax3, 'on');
sc = [5 9 10]; lab = {'nominal', 'board-air \times1.5', 'heatsink-air \times1.5', 'both \times1.5', ...
                    'C_j \times0.5', 'C_j \times2'};
sel = {@(T) T.kB == 1 & T.kHS == 1 & T.kC == 1, @(T) T.kB == 1.5 & T.kHS == 1, @(T) T.kB == 1 & T.kHS == 1.5 & T.kC == 1, ...
       @(T) T.kB == 1.5 & T.kHS == 1.5, @(T) T.kC == 0.5, @(T) T.kC == 2};
Y = zeros(numel(sc), numel(sel));
for i = 1:numel(sc)
    for j = 1:numel(sel)
        q = S(S.cfg == sc(i) & sel{j}(S), :); Y(i, j) = q.tj_pk_C(1);
    end
end
b = bar(ax3, 1:numel(sc), Y, 'grouped', 'EdgeColor', 'none');
for j = 1:numel(b), b(j).FaceColor = C(mod(j-1, 7) + 1, :); end
hl = lim(ax3);
set(ax3, 'XTick', 1:numel(sc), 'XTickLabel', desc(sc)); ylim(ax3, [0 200]); ylabel(ax3, 'Peak T_j (\circC)');
legend(ax3, [b(:); hl(:)], [lab, {'125 \circC', '150 \circC', 'Shutdown'}], 'Location', 'northeast', 'NumColumns', 3);
title(ax3, 'Sensitivity to the estimated thermal values (9.6 nF / 80 kHz, 500 ms)');

% 4) peak Tj vs box air temperature, rails on during RX (the operating mode chosen), 500 ms packets
ax4 = nexttile(tl); hold(ax4, 'on');
Ta = 20:1:60; shw = [9 10]; h = gobjects(numel(shw) + 4, 1);
for i = 1:numel(shw)
    k = shw(i);
    plot(ax4, Ta, pk(k, 0.5, Pw) + Ta - 25, '--', 'Color', C(i+2,:), 'LineWidth', 1.0, 'HandleVisibility', 'off');
    h(i) = plot(ax4, Ta, pk(k, 0.5, Pn) + Ta - 25, '-', 'Color', C(i+2,:), 'LineWidth', 2.4);
end
q = S(S.cfg == 9 & S.kB == 1.5 & S.kHS == 1.5, :);
h(3) = plot(ax4, Ta, q.tj_pk_C(1) + Ta - 25, ':', 'Color', C(3,:), 'LineWidth', 1.8);
h(4) = plot(ax4, nan, nan, 'k--', 'LineWidth', 1.0);
hl = lim(ax4); h(5:6) = hl(1:2);
xlim(ax4, [20 60]); ylim(ax4, [40 180]); xlabel(ax4, 'Air temperature inside the box (\circC)'); ylabel(ax4, 'Peak T_j (\circC)');
legend(ax4, [h(1:6); hl(3)], [desc(shw), {'Small heatsink + fan, pessimistic (\times1.5), 9.6 nF / 80 kHz', '9.6 nF / 80 kHz', ...
    'T_j 125 \circC', 'T_j 150 \circC', 'Shutdown \approx160 \circC'}], 'Location', 'northwest');
title(ax4, 'Peak T_j vs box air, \pm24 V rails on during RX, 500 ms packets');

plot_style(f);
exportgraphics(f, fullfile(here, 'tx_thermal.png'), 'Resolution', 130, 'BackgroundColor', 'white');
