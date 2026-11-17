%PLOT_TX_HEAT Bridge-amplifier heating at full swing, from tx_heat.csv (heat2csv.py) and hyd_model.csv (hyd_model.py).
% Hydrophone measured 2026-11-16: 8 nF +/-20 % in series with R(f). Bold solid = 8 nF, dashed = 6.4 nF and 9.6 nF.
% Series: board as built at full swing (tx_tran.cir) and at ~45 Vpp (tx_tran_limited.cir, tx_heat_limited.csv),
% (Future-PCB what-ifs are not plotted here; see the README.)
here = fileparts(mfilename('fullpath'));
H = readtable(fullfile(here, 'tx_heat.csv'));
H2 = readtable(fullfile(here, 'tx_heat_limited.csv'));   % board as built at ~45 Vpp (SW3-safe swing)
H2.Lt_uH(:) = -1; H = [H; H2];
M = readtable(fullfile(here, 'hyd_model.csv'));
band = [80e3 90e3];
C = lines(7); C(3,:) = [0.80 0.55 0.00];
Ls0 = unique(H.Lt_uH)'; Ls = [0 -1 Ls0(Ls0 > 0)];   % plotting order
CL = [C(1,:); C(4,:); C(2,:); C(3,:)];
shade = @(ax) xregion(ax, band(1), band(2), 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
dashKey = @(ax) plot(ax, nan, nan, 'k--', 'LineWidth', 1.0);
cz = [6.4 8 9.6];
lname = @(L) ternary(L == 0, 'Board as built, full swing 70 Vpp', ternary(L < 0, 'Board as built, reduced to 45 Vpp', ...
    sprintf('What-if: %g \\muH tuning inductor, 70 Vpp', L)));
pick = @(L, var) cell2mat(arrayfun(@(c) H.(var)(H.Lt_uH == L & abs(H.Cpz_nF - c) < 0.01), cz, 'UniformOutput', false));
fq = @(L) H.freq(H.Lt_uH == L & abs(H.Cpz_nF - 8) < 0.01) / 1e3;
lim125 = (125 - 25) / 96.7; lim150 = (150 - 25) / 96.7;   % W per amplifier at 25 C ambient

f = figure('Visible', 'off', 'Position', [0 0 1400 1000]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'TX bridge (OP3/OP4, SOIC-8), hydrophone 8 nF \pm20 % + R(f) (bold = 8 nF, dashed = 6.4 / 9.6 nF)', ...
    'FontWeight', 'bold');

% 1) hydrophone model
ax1 = nexttile(tl);
h = gobjects(3, 1);
h(1) = plot_tol(ax1, M.freq, [M.R_ohm M.R_ohm M.R_ohm], C(1,:));
h(2) = plot_tol(ax1, M.freq, abs([M.X_6n4_ohm M.X_8n_ohm M.X_9n6_ohm]), C(2,:));
h(3) = dashKey(ax1);
set(ax1, 'XScale', 'log', 'YScale', 'log'); shade(ax1);
xlim(ax1, [10e3 1e6]); ylim(ax1, [1 2000]); xlabel(ax1, 'Frequency (Hz)'); ylabel(ax1, 'Ohm');
legend(ax1, h, {'R(f), fit to measurement (160 \Omega at 89 kHz, Q 5.8)', '|X| = 1/(2\pi f C)', 'C \pm20 %'}, 'Location', 'southwest');
title(ax1, 'Hydrophone model: C in series with R(f)');

% 2) dissipation per amplifier while transmitting
ax2 = nexttile(tl); h = gobjects(numel(Ls) + 3, 1);
for k = 1:numel(Ls), h(k) = plot_tol(ax2, fq(Ls(k)), pick(Ls(k), 'pamp_tx_W'), CL(k,:)); end
h(end-2) = yline(ax2, lim125, 'r-', 'LineWidth', 1.5);
h(end-1) = yline(ax2, lim150, 'r:', 'LineWidth', 1.5);
h(end) = dashKey(ax2);
xlim(ax2, [80 100]); ylim(ax2, [0 3.2]); ylabel(ax2, 'W per amplifier'); xlabel(ax2, 'Tone frequency (kHz)');
xregion(ax2, 80, 90, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
legend(ax2, h, [arrayfun(lname, Ls, 'UniformOutput', false), {'Continuous limit, Tj 125 \circC', 'Continuous limit, Tj 150 \circC', 'C \pm20 %'}], ...
    'Location', 'northwest');
title(ax2, 'During a long TX burst (steady state, 25 \circC ambient)');

% 3) 50 % TDD average, rails left on during RX
ax3 = nexttile(tl); h = gobjects(numel(Ls) + 3, 1);
for k = 1:numel(Ls), h(k) = plot_tol(ax3, fq(Ls(k)), pick(Ls(k), 'pamp_tdd50_railson_W'), CL(k,:)); end
h(end-2) = yline(ax3, lim125, 'r-', 'LineWidth', 1.5);
h(end-1) = yline(ax3, lim150, 'r:', 'LineWidth', 1.5);
h(end) = dashKey(ax3);
xlim(ax3, [80 100]); ylim(ax3, [0 2.2]); ylabel(ax3, 'W per amplifier'); xlabel(ax3, 'Tone frequency (kHz)');
xregion(ax3, 80, 90, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
legend(ax3, h, [arrayfun(lname, Ls, 'UniformOutput', false), {'Tj 125 \circC', 'Tj 150 \circC', 'C \pm20 %'}], 'Location', 'northwest');
title(ax3, 'Average at 50 % TX (short bursts), \pm24 V rails on during RX');

% 4) current per MAX14757 channel
ax4 = nexttile(tl); h = gobjects(numel(Ls) + 3, 1);
for k = 1:numel(Ls), h(k) = plot_tol(ax4, fq(Ls(k)), pick(Ls(k), 'isw_per_ch_mA'), CL(k,:)); end
h(end-2) = yline(ax4, 50, 'r-', 'LineWidth', 1.5);
h(end-1) = yline(ax4, 100, 'r:', 'LineWidth', 1.5);
h(end) = dashKey(ax4);
xlim(ax4, [80 100]); ylim(ax4, [0 130]); ylabel(ax4, 'Peak current per channel (mA)'); xlabel(ax4, 'Tone frequency (kHz)');
xregion(ax4, 80, 90, 'FaceColor', [0.2 0.7 0.3], 'FaceAlpha', 0.15);
legend(ax4, h, [arrayfun(lname, Ls, 'UniformOutput', false), {'Operating spec \pm50 mA', 'Absolute max \pm100 mA', 'C \pm20 %'}], ...
    'Location', 'northwest');
title(ax4, 'SW3 (MAX14757), two channels in parallel per leg');

plot_style(f);
exportgraphics(f, fullfile(here, 'tx_heat.png'), 'Resolution', 130, 'BackgroundColor', 'white');

function out = ternary(c, a, b)
if c, out = a; else, out = b; end
end
