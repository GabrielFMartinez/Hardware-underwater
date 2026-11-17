function x = ofdm_wave(F, c, t, scale)
%OFDM_WAVE Ideal transmitted waveform (deviation around Vmid) at times t (column vector).
if nargin < 4, scale = F.scale; end
x = zeros(size(t));
for s = 1:F.nTot
    m = t >= F.tStart(s) & t < F.tStart(s) + c.Ts;
    if ~any(m), continue; end
    tt = t(m) - F.tUse(s);
    x(m) = real(exp(2j*pi*tt*c.fk) * F.A(s, :).');
end
x = scale * x;
end
