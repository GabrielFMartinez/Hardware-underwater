%PLOT_SUPPLY +/-24 V supply capacity at 70 Vpp sine (README "±24 V supply").
% Data: supply_droop.csv (supply_droop.cir via supply2csv.py), supply_headroom.csv (supply_headroom.cir),
% supply_load.csv (tx_supply_load.cir). Limits from the LMR64010 / LMZ14201H / TPS22810 datasheets.
here = fileparts(mfilename('fullpath'));
D = readtable(fullfile(here, 'supply_droop.csv'));
H = readtable(fullfile(here, 'supply_headroom.csv'));
L = readtable(fullfile(here, 'supply_load.csv'));
C = lines(7);
f = figure('Visible', 'off', 'Position', [0 0 1400 950]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, '\pm24 V rails during a 70 Vpp TX packet (averaged converter models, packet 2-22 ms, worst load 9.6 nF)', 'FontWeight', 'bold');
fcs = [3 10 30]; lw = [1.2 2.2 1.2]; ls = {'-', '-', '-'};
rails = {'v_p24', '+24V\_TX (DC3 LMR64010 boost)'; 'v_n24', '-24V\_TX (DC4 LMZ14201H inverting)'};
for r = 1:2
    ax = nexttile(tl); hold(ax, 'on'); h = gobjects(0); nm = strings(0);
    xregion(ax, 2, 22, 'FaceColor', [0.85 0.85 0.85], 'FaceAlpha', 0.35, 'HandleVisibility', 'off');
    for i = 1:3
        for ld = 1:2
            q = D(D.fc_kHz == fcs(i) & D.load == ld & D.time_ms > 1, :);
            st = {'--', '-'}; hh = plot(ax, q.time_ms, q.(rails{r, 1}), st{ld}, 'Color', C(i,:), 'LineWidth', lw(i));
            if ld == 2, h(end+1) = hh; nm(end+1) = sprintf('loop f_c = %d kHz', fcs(i)); else, hh.HandleVisibility = 'off'; end %#ok<SAGROW>
        end
    end
    xlabel(ax, 'Time (ms)'); ylabel(ax, 'Rail voltage (V), 10 \mus average');
    xlim(ax, [1 30]);
    if r == 1, ylim(ax, [23.4 25.1]); else, ylim(ax, [-24.2 -23.6]); end
    legend(ax, h, nm, 'Location', 'southeast');
    title(ax, sprintf('%s; solid 100 kHz, dashed 80 kHz', rails{r, 2}));
end
% headroom
ax = nexttile(tl); hold(ax, 'on');
fsv = [80e3 100e3]; nmf = ["80 kHz (in band)", "100 kHz"];
for i = 1:2
    q = H(H.fs == fsv(i), :);
    plot(ax, q.dv, q.hy_pp, '-o', 'Color', C(i,:), 'LineWidth', 2.2 - 1.0*(i == 2), 'DisplayName', nmf(i));
end
xline(ax, max(24.26 - min(D.v_p24(D.time_ms > 1))), 'r--', 'worst simulated dip', 'LineWidth', 1.4, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'top');
xlabel(ax, 'Rail droop on both rails (V below \pm24 V)'); ylabel(ax, 'V(HY\_A,HY\_B) (Vpp)');
legend(ax, 'Location', 'southwest'); ylim(ax, [64 72]);
title(ax, 'Bridge swing vs rail droop (9.6 nF, POT1 max)');
% capacity
ax = nexttile(tl); hold(ax, 'on');
inb = L.fs <= 90e3;
need = [max(L.ip_avg(inb)) max(L.ip_avg); max(L.in_avg(inb)) max(L.in_avg)];
% LMR64010: Iout = (1-D)(Isw - D*Vin/(2 f L)), D = 0.58, L = 12 uH; Isw 1.0 A min @ 1.15 MHz, 1.5 A typ @ 1.6 MHz
lim = [0.42*(1.0 - 0.58*11.8/(2*1.15e6*12e-6)), 0.42*(1.5 - 0.58*11.8/(2*1.6e6*12e-6));
% LMZ14201H inverting: Iout = Imod * Vin/(Vin+|Vo|): 1 A rated, 1.5 A current limit (min)
       1.0*12/36, 1.5*12/36];
b = bar(ax, 1:2, [need lim], 'grouped', 'EdgeColor', 'none');
b(1).FaceColor = C(1,:); b(2).FaceColor = C(1,:)*0.6 + 0.4; b(3).FaceColor = C(2,:); b(4).FaceColor = C(2,:)*0.6 + 0.4;
set(ax, 'XTick', 1:2, 'XTickLabel', {'+24 V (DC3)', '-24 V (DC4)'});
ylabel(ax, 'Rail current (A)');
legend(ax, {'needed, worst in band', 'needed, worst incl. 100 kHz', 'available (datasheet min / rated)', 'available (typ / current limit min)'}, 'Location', 'northwest');
title(ax, 'Average current needed vs available');
ylim(ax, [0 0.7]);
plot_style(f);
exportgraphics(f, fullfile(here, 'supply.png'), 'Resolution', 130, 'BackgroundColor', 'white');
