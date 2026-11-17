function plot_style(f)
%PLOT_STYLE Apply the project plot style: white background, black text, grid on every axes.
theme(f, 'light');
f.Color = 'w';
ax = findall(f, 'Type', 'axes');
for k = 1:numel(ax)
    ax(k).Color = 'w';
    grid(ax(k), 'on');
    grid(ax(k), 'minor');
    ax(k).GridAlpha = 0.25;
    ax(k).MinorGridAlpha = 0.10;
end
end
