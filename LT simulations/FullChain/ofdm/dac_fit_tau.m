function tau = dac_fit_tau(ts, SR, dV, lsb)
%DAC_FIT_TAU Time constant of a slew-limited first-order output amplifier that reproduces a datasheet
% settling time ts for a step dV to within lsb: ts = (dV - SR*tau)/SR + tau*ln(SR*tau/lsb).
f = @(tau) (dV - SR*tau)/SR + tau*log(SR*tau/lsb) - ts;
tau = fzero(f, [lsb/SR*3, dV/SR]);
end
