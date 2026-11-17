function R = ofdm_demod(F, c, t, y, delay)
%OFDM_DEMOD Demodulate a real waveform y(t) (uniform t). FFT window = 1 ms starting mid-CP (+delay).
% Uses the analytic signal so no negative-frequency leakage. Channel estimate from the preambles.
dt = t(2) - t(1);
Y = fft(y - mean(y)); N = numel(Y); h = zeros(N, 1); h(1) = 1; h(2:ceil(N/2)) = 2;
if mod(N, 2) == 0, h(N/2+1) = 1; end
ya = ifft(Y .* h);
nW = round(c.Tu / dt);
Z = zeros(F.nTot, numel(c.fk));
for s = 1:F.nTot
    i0 = round((F.tStart(s) + c.Tcp/2 + delay - t(1)) / dt) + 1;
    idx = i0:i0+nW-1; tt = t(idx) - F.tUse(s);
    Z(s, :) = (ya(idx).' * exp(-2j*pi*tt*c.fk)) / nW;
end
H = mean(Z(1:c.nPre, :) ./ F.A(1:c.nPre, :), 1);    % per-subcarrier channel (gain, phase)
R.Zeq = Z ./ H; R.H = H;
R.evm = zeros(1, numel(c.groups)); R.evmSub = zeros(numel(c.groups), numel(c.fk));
for g = 1:numel(c.groups)
    m = F.grp == g; e = R.Zeq(m, :) - F.A(m, :); a = F.A(m, :);
    R.evm(g) = 10*log10(mean(abs(e(:)).^2) / mean(abs(a(:)).^2));
    R.evmSub(g, :) = 10*log10(mean(abs(e).^2, 1) / mean(abs(a(:)).^2));
end
end
