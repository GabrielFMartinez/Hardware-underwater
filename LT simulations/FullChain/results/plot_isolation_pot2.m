%PLOT_ISOLATION_POT2 ADC input over a 70 Vpp TX packet with POT2 (AD5245) turned down for TX.
% Data: isod_pot2_wave.csv (trx_packet_pot2_rx.cir via isodetail2csv.py). 2SK209-BL typ, 9.6 nF @ 80 kHz,
% sequence with SW3 held 0.5 ms: Q1/Q2 off 3.2 ms, TX 3.5-5.5 ms, SW3 off 6.0 ms, Q1/Q2 on 6.1 ms.
here = fileparts(mfilename('fullpath'));
P = readtable(fullfile(here, 'isod_pot2_wave.csv'));
C = lines(7);
sty = {1, C(1,:), 'POT2 max throughout (as now)';
       2, C(5,:), 'POT2 min throughout (under the purple trace until 6.67 ms)';
       3, C(2,:), 'min for TX, back to max at Q1/Q2 on (+73 \mus I^2C)';
       4, C(4,:), 'min for TX, back to max 0.5 ms after Q1/Q2 on'};
ev = [3.2 3.5 5.5 6.0 6.1]; evl = {'Q1/Q2 off', 'TX on', 'TX off', 'SW3 off', 'Q1/Q2 on'};
f = figure('Visible', 'off', 'Position', [0 0 1500 900]);
tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'ADC input over one 70 Vpp packet with POT2 turned down for TX (2SK209-BL, 9.6 nF @ 80 kHz, SW3 held 0.5 ms)', 'FontWeight', 'bold');
for z = 1:2
    ax = nexttile(tl, z); hold(ax, 'on');
    for i = 1:size(sty, 1)
        q = P(P.mode == sty{i,1}, :);
        fill(ax, [q.time_ms; flipud(q.time_ms)], [q.vmin; flipud(q.vmax)], sty{i,2}, 'FaceAlpha', 0.25, ...
             'EdgeColor', sty{i,2}, 'LineWidth', 0.5, 'DisplayName', sty{i,3});
    end
    yline(ax, [-0.3 5.3], 'r--', {'ADC abs max -0.3 V', 'ADC abs max V_A+0.3 V'}, 'HandleVisibility', 'off', 'LabelHorizontalAlignment', 'left');
    xline(ax, ev, 'k:', evl, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'middle', 'FontSize', 8);
    ylabel(ax, 'V(ADCIN) envelope, 2 \mus min/max (V)'); ylim(ax, [-0.6 5.6]);
    if z == 1
        xlim(ax, [2.8 8]); title(ax, 'Whole packet');
        legend(ax, 'Location', 'southeast', 'FontSize', 8);
    else
        xlim(ax, [6.0 7.2]); title(ax, 'Zoom: TX \rightarrow RX turnaround');
    end
    xlabel(ax, 'Time (ms)');
end
ax = nexttile(tl, [1 2]); hold(ax, 'on');
for i = [1 3 4]
    q = P(P.mode == sty{i,1}, :);
    plot(ax, q.time_ms, q.pot2_gain_db, '-', 'Color', sty{i,2}, 'LineWidth', 1.8, 'DisplayName', sty{i,3});
end
q = P(P.mode == 2, :); plot(ax, q.time_ms, q.pot2_gain_db, '--', 'Color', sty{2,2}, 'LineWidth', 1.4, 'DisplayName', sty{2,3});
xline(ax, ev, 'k:', evl, 'HandleVisibility', 'off', 'LabelVerticalAlignment', 'middle', 'FontSize', 8);
xlim(ax, [2.8 8]); ylim(ax, [0 45]); xlabel(ax, 'Time (ms)'); ylabel(ax, 'OP7 gain set by POT2 (dB)');
legend(ax, 'Location', 'east', 'FontSize', 8); title(ax, 'POT2 setting (code 255 = 41 dB, code 0 = 3.3 dB; each I^2C write about 73 \mus at 400 kHz)');
plot_style(f);
exportgraphics(f, fullfile(here, 'isolation_pot2.png'), 'Resolution', 120, 'BackgroundColor', 'white');
