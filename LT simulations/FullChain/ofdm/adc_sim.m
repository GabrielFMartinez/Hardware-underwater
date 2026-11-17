function [tn, y] = adc_sim(t, v, a)
%ADC_SIM ADC121S101 behavioural model: sample v(t) at a.fs with aperture jitter, 3rd-order nonlinearity
% (HD3 = a.thd for a full-scale sine), thermal noise so that the total SNR = a.snr, 12-bit quantiser 0..VA.
tn = (0:1/a.fs:t(end))'; tn = tn(tn >= t(1));
ts = tn + a.jitter * randn(size(tn));
x = interp1(t, v, ts, 'linear', 'extrap');
h = a.VA / 2; z = (x - h) / h;                        % -1..1 around mid-scale
z = z + 4 * 10^(a.thd/20) * z.^3;
q = a.VA / 2^a.bits;
nq = q / sqrt(12); ntot = (h / sqrt(2)) / 10^(a.snr/20); nth = sqrt(max(ntot^2 - nq^2, 0));
x = h + h * z + nth * randn(size(z));
y = min(max(round(x / q), 0), 2^a.bits - 1) * q;
end
