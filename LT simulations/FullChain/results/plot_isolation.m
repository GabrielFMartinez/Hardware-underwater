%PLOT_ISOLATION TX/RX isolation of the RX switch Q1/Q2 during 70 Vpp TX: MMBFJ108 (as built) vs 2SK209.
% Data: isolation_tx.csv (tx_isolation.cir), isolation_j108_bv.csv (tx_isolation_bv.cir),
% rx_recovery.csv / rx_recovery_summary.csv (rx_recovery.cir via recovery2csv.py). Worst swing: 9.6 nF at 80 kHz.
here = fileparts(mfilename('fullpath'));
T = readtable(fullfile(here, 'isolation_tx.csv'));
B = readtable(fullfile(here, 'isolation_j108_bv.csv'));
R = readtable(fullfile(here, 'rx_recovery.csv'), 'TextType', 'string');
C = lines(7);
f = figure('Visible', 'off', 'Position', [0 0 1400 950]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'RX switch Q1/Q2 during TX at 70 Vpp (9.6 nF, 80 kHz): MMBFJ108 as built vs 2SK209', 'FontWeight', 'bold');
lab = {'J108, no breakdown (old model)', 'J108 typ, BV 25 V', 'J108 worst V_{GS(off)}, BV 25 V', '2SK209 typ, BV 50 V', '2SK209 worst V_{GS(off)}'};
col = [C(7,:); C(2,:); C(2,:)*0.6; C(1,:); C(1,:)*0.6];
% 1) TX swing and THD
ax = nexttile(tl); hold(ax, 'on');
b = bar(ax, 1:5, T.hy_pp, 'FaceColor', 'flat', 'EdgeColor', 'none'); b.CData = col;
yline(ax, 70, 'k--');
for i = 1:5, text(ax, i, T.hy_pp(i) + 0.6, sprintf('THD %.1f %%', T.thd_pct(i)), 'HorizontalAlignment', 'center', 'FontSize', 9); end
set(ax, 'XTick', 1:5, 'XTickLabel', lab, 'XTickLabelRotation', 20); ylim(ax, [50 75]);
ylabel(ax, 'V(HY\_A,HY\_B) (Vpp)'); title(ax, 'Hydrophone swing (dashed: 70 Vpp required)');
% 2) switch current and RX input
ax = nexttile(tl); hold(ax, 'on');
yyaxis(ax, 'left'); b = bar(ax, 1:5, 1e3*T.iq1_pk, 0.5, 'FaceColor', 'flat', 'EdgeColor', 'none'); b.CData = col;
set(ax, 'YScale', 'log'); ylim(ax, [1e-4 1e3]); ylabel(ax, 'Q1 peak current (mA)');
yyaxis(ax, 'right'); plot(ax, 1:5, T.rxin_min, 'ko-', 'LineWidth', 1.5, 'MarkerFaceColor', 'k');
ylabel(ax, 'V(HY\_A\_RX) minimum (V)'); ylim(ax, [-20 1]); ax.YAxis(2).Color = 'k';
set(ax, 'XTick', 1:5, 'XTickLabel', lab, 'XTickLabelRotation', 20);
title(ax, 'Current through the OFF switch (bars) and RX input (line)');
% 3) J108 breakdown sensitivity
ax = nexttile(tl); hold(ax, 'on');
q0 = T(T.swcase == 1, :); qw = T(T.swcase == 2, :);
bt = [25; B.swbvx(B.swcase == 1)]; yt = [q0.hy_pp; B.hy_pp(B.swcase == 1)];
bw = [25; B.swbvx(B.swcase == 2)]; yw = [qw.hy_pp; B.hy_pp(B.swcase == 2)];
plot(ax, bt, yt, '-o', 'Color', C(2,:), 'LineWidth', 2.2, 'DisplayName', 'J108 typ (V_{GS(off)} -4.5 V)');
plot(ax, bw, yw, '--o', 'Color', C(2,:)*0.6, 'LineWidth', 1.4, 'DisplayName', 'J108 worst (V_{GS(off)} -10 V)');
xline(ax, 25, 'k:', 'J108 datasheet min', 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'right');
xline(ax, max(T.vrev_max), 'r--', 'reverse voltage needed', 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'top', 'LabelHorizontalAlignment', 'left');
xlabel(ax, 'J108 gate breakdown voltage (V)'); ylabel(ax, 'V(HY\_A,HY\_B) (Vpp)'); ylim(ax, [55 72]); xlim(ax, [24 46]);
legend(ax, 'Location', 'southeast'); title(ax, 'J108 works only if its real breakdown is above about 40 V');
% 4) RX recovery
ax = nexttile(tl); hold(ax, 'on');
sty = {'6m', 'max', C(1,:), '-', 2.2, '2SK209 leak (6 mV), POT2 max'; '6m', 'mid', C(1,:), '--', 1.2, '2SK209 leak, POT2 mid';
       '50m', 'max', C(2,:), '-', 2.2, 'J108 leak (50 mV, best case), POT2 max'; '50m', 'mid', C(2,:), '--', 1.2, 'J108 leak, POT2 mid'};
for i = 1:4
    q = R(R.leak == sty{i, 1} & R.pot2 == sty{i, 2} & R.time_ms > 2, :);
    plot(ax, q.time_ms - 2, max(q.adcin_dev_max, 1e-6), sty{i, 4}, 'Color', sty{i, 3}, 'LineWidth', sty{i, 5}, 'DisplayName', sty{i, 6});
end
yline(ax, 5/4096, 'k:', '1 LSB', 'HandleVisibility', 'off');
set(ax, 'YScale', 'log'); xlim(ax, [0 12]); ylim(ax, [1e-5 5]);
xlabel(ax, 'Time after the TX leak stops (ms)'); ylabel(ax, '|V(ADCIN) - 2.5 V| (V), 5 \mus max');
legend(ax, 'Location', 'northeast'); title(ax, {'RX recovery after TX (linear RX chain; switch edges not included)', 'isolated spikes at POT2 max are LTspice numerical noise'});
plot_style(f);
exportgraphics(f, fullfile(here, 'isolation.png'), 'Resolution', 130, 'BackgroundColor', 'white');
