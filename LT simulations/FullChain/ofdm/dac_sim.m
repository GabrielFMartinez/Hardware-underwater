function [t, v, u] = dac_sim(F, c, d)
%DAC_SIM Behavioural DAC: quantise to d.bits over 0..d.vfs, update at d.fs (zero-order hold), then a
% slew-limited first-order output amplifier (d.SR in V/s, d.tau in s). Returns v(t) on a 10 ns grid.
% d.bits = Inf and d.SR = Inf with d.tau = 0 gives an ideal ZOH.
dt = 10e-9; t = (0:dt:F.tEnd)';
tn = (0:1/d.fs:F.tEnd)'; xs = c.Vmid + ofdm_wave(F, c, tn);
if isfinite(d.bits)
    q = d.vfs / 2^d.bits; code = min(max(round(xs / q), 0), 2^d.bits - 1); xs = code * q;
end
u = xs(min(floor(t * d.fs) + 1, numel(xs)));
if d.tau == 0 && ~isfinite(d.SR), v = u; return; end
v = zeros(size(t)); v(1) = u(1); a = dt / max(d.tau, dt);
for n = 2:numel(t)
    dv = (u(n-1) - v(n-1)) * a;
    lim = d.SR * dt; if dv > lim, dv = lim; elseif dv < -lim, dv = -lim; end
    v(n) = v(n-1) + dv;
end
end
