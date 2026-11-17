function h = plot_tol(ax, f, y, c, lw)
%PLOT_TOL Plot nominal (bold, solid) and +/-20 % hydrophone cases (thin, dashed) in the same colour.
%   y is N-by-3: [Cpz-20%  Cpz nominal  Cpz+20%]. Returns the handle of the nominal line (for legends).
if nargin < 5, lw = 2.4; end
hold(ax, 'on');
plot(ax, f, y(:,1), '--', 'Color', c, 'LineWidth', 1.0, 'HandleVisibility', 'off');
plot(ax, f, y(:,3), '--', 'Color', c, 'LineWidth', 1.0, 'HandleVisibility', 'off');
h = plot(ax, f, y(:,2), '-', 'Color', c, 'LineWidth', lw);
end
