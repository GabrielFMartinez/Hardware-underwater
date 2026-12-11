%RX_NOISE_ANALYZE RX noise (README open item "RX noise analysis"): input-referred noise and the smallest OFDM
% signal each modulation can use, with the analog noise and the ADC121S101 model together.
% Noise: LTspice rx_noise.cir (R57 = 1m, fix 7) / rx_noise_f16.cir (R57 9.1k) (results/rx_noise*.csv, noise2csv.py) plus, added here:
%   hydrophone R(f) thermal noise   4kT*R(f)     (behavioural source in LTspice, noiseless there)
%   switch channels Q1 + Q2          4kT*2*Rch    (SPICE JFET channel noise ~0 at VDS = 0; Rd/Rs are in LTspice)
%   LSK170B: the vendor model (Gdsnoi = 7) gives about 1.9 nV/rtHz = datasheet max at our 0.8 mA; the best/average
%   cases rescale it (see the scenario list). sqrt(8kT/(3 gm)) = 1.04 nV/rtHz with gm = 10.2 mS (rx_op.out).
% Level sweep: the OFDM frame through the LTspice AC response (as ofdm_rx_analyze.m) + Gaussian noise shaped to the
% total output noise PSD at ADCIN (1 kHz..2 MHz, aliasing by the ADC sampling included) -> adc_sim -> demod.
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c'); rng(4);
kT4 = 4 * 1.380649e-23 * 300.15;                     % LTspice default 27 C
Rf = @(f) 160 ./ (1 + (5.8 * (f/89e3 - 89e3./f)).^2);
T0 = readtable(fullfile(here, 'results', 'rx_noise.csv')); T0.r57s = ones(height(T0), 1);           % R57 1m (fix 7)
T1 = readtable(fullfile(here, 'results', 'rx_noise_f16.csv')); T1 = T1(T1.r57v > 1, :);               % R57 9.1k only
T1.cpz = 8e-9 * ones(height(T1), 1); T1.r57s = zeros(height(T1), 1);
T = [T0; T1(:, T0.Properties.VariableNames)];
A = readtable(fullfile(here, 'results', 'rx_ac.csv'));
adc = struct('fs', c.fsADC, 'VA', 5, 'bits', 12, 'snr', 72.5, 'thd', -80, 'jitter', 30e-12);
eAdc = (adc.VA/2/sqrt(2)) / 10^(adc.snr/20) / sqrt(adc.fs/2);      % ADC noise density, V/rtHz (flat to fs/2)
S = readtable(fullfile(here, 'results', 'ofdm_rx_summary.csv'));
clipAdc = S.vin_pk_V(S.run == "potmax_8n") * 10^(S.headroom_adc_dB(S.run == "potmax_8n")/20);   % EMF peak at POT2 max
clipAmp1 = S.vin_pk_V(S.run == "potmid_8n") * 10^(S.headroom_amp1_dB(S.run == "potmid_8n")/20); % AMP_1 limit (POT2-independent)
req = -(c.snrReq + 10);                               % EVM targets (BER 1e-3 + 10 dB margin)
inb = @(f) f >= c.band(1) & f <= c.band(2);
dt = 0.2e-6; tg = (0:dt:F.tEnd - 1e-6)'; Nt = numel(tg);
fb = (0:Nt-1)'/(Nt*dt); fb(fb > 1/(2*dt)) = fb(fb > 1/(2*dt)) - 1/dt; af = abs(fb);
w0 = ofdm_wave(F, c, tg) / c.Vpk;                     % unit-peak EMF waveform
% scenarios: name, description, Cpz, swcase, Rch per device (ohm, hand-added), LSK170B noise at 85 kHz (nV/rtHz; NaN =
% vendor model = datasheet max), R57 shorted, POT2 Raw list. Current board (cur_*) = all rework fixes 1-7
% (fix 6: 2SK209-BL, fix 7: R57 = 0 ohm); f16_* = fixes 1-6 only (R57 9.1k, as in rx_common.inc / KiCad today).
%   best:    LSK170B 0.90 (datasheet typ, at 2 mA), 2SK209 rDS(on) 33 ohm (case 4: 31 ohm channel + Rd/Rs)
%   average: LSK170B 1.04 (sqrt(8kT/3gm) at our 0.8 mA), rDS(on) 49 ohm (2SK209-BL typ)
%   worst:   LSK170B 1.9 (datasheet max = vendor model), rDS(on) 68 ohm (BL low IDSS, case 5)
% The hydrophone R(f) is the measured fit; the op-amp macromodels are typical (no spread available).
sc = {'cur_avg',   'Current board (fixes 1-7), average', 8e-9,  3, 47,  1.04, 1, [25 100 300 800 2000 5000 9900];
      'cur_best',  'Current board (fixes 1-7), best',    8e-9,  3, 31,  0.90, 1, [25 5000];
      'cur_worst', 'Current board (fixes 1-7), worst',   8e-9,  3, 66,  NaN,  1, [25 5000];
      'f16_avg',   'Fixes 1-6 (R57 9.1k), average',      8e-9,  3, 47,  1.04, 0, [25 100 300 800 2000 5000 9900];
      'f16_best',  'Fixes 1-6 (R57 9.1k), best',         8e-9,  3, 31,  0.90, 0, [25 5000];
      'f16_worst', 'Fixes 1-6 (R57 9.1k), worst',        8e-9,  3, 66,  NaN,  0, [25 5000];
      'j108',      'MMBFJ108, R57 9.1k (before fixes 6-7), average', 8e-9, 0, 5.6, 1.04, 0, [25 5000];
      'cpz6n4',    'Current board, average, Cpz 6.4 nF', 6.4e-9, 3, 47, 1.04, 1, [25 5000];
      'cpz9n6',    'Current board, average, Cpz 9.6 nF', 9.6e-9, 3, 47, 1.04, 1, [25 5000]};
Q = table(); L = table(); D = table();
ref = T(T.raw == 25 & abs(T.cpz - 8e-9) < 1e-12 & T.swcase == 0 & T.r57s == 1, :);   % as rx_ac.csv (step 3)
gRef85 = interp1(ref.freq, ref.gain, 85e3);
for i = 1:size(sc, 1)
    for raw = sc{i, 8}
        q = T(T.raw == raw & abs(T.cpz - sc{i, 3}) < 1e-12 & T.swcase == sc{i, 4} & T.r57s == sc{i, 7}, :);
        f = q.freq; g = q.gain;
        lskIn = q.lsk170 ./ g; s = 1; if ~isnan(sc{i, 6}), s = 1e-9 * sc{i, 6} / interp1(f, lskIn, 85e3); end
        eHyd = sqrt(kT4 * Rf(f)); eSw = sqrt(kT4 * 2 * sc{i, 5}) * ones(size(f));
        eEl = sqrt(q.inoise.^2 - lskIn.^2 * (1 - s^2));            % LTspice electronics, LSK170 rescaled
        ein = sqrt(eEl.^2 + eHyd.^2 + eSw.^2);                      % total, referred to the hydrophone EMF
        So = (ein .* g).^2;                                         % output PSD at ADCIN, V^2/Hz
        fi = linspace(c.band(1), c.band(2), 201)';
        nIn = sqrt(trapz(fi, interp1(f, ein.^2, fi)));             % in-band input noise (rms)
        nOutTot = sqrt(trapz(f, So)); nOutIn = sqrt(trapz(fi, interp1(f, So, fi)));
        g85 = interp1(f, g, 85e3); e85 = interp1(f, ein, 85e3);
        clip = min(clipAdc * gRef85 / g85, clipAmp1);
        % input-referred breakdown (V/rtHz) for the plots
        D = [D; table(repmat(string(sc{i, 1}), numel(f), 1), repmat(raw, numel(f), 1), f, g, ein, eHyd, eSw, lskIn * s, q.r57 ./ g, ...
            sqrt(q.opamps.^2 + q.other_r.^2 + q.r53_r52.^2 + q.bias_r.^2 + q.switch_rd_rs.^2) ./ g, eAdc ./ g, ...
            'VariableNames', {'scenario', 'raw', 'freq', 'gain', 'e_total', 'e_hyd', 'e_switch', 'e_lsk170', 'e_r57', 'e_rest', 'e_adc'})]; %#ok<AGROW>
        % signal path: LTspice AC response at POT2 max for this Cpz, scaled by the noise-run gain ratio
        st = find([6.4e-9 8e-9 9.6e-9] == sc{i, 3}) * 2 - 1;
        qa = A(A.step == st, :); fa = min(max(af, qa.freq(1)), qa.freq(end));
        r0 = T(T.raw == 25 & abs(T.cpz - sc{i, 3}) < 1e-12 & T.swcase == 0 & T.r57s == 1, :);
        H = 10.^(interp1(qa.freq, qa.adc_dB, fa)/20) .* exp(1j*sign(fb).*interp1(qa.freq, unwrap(deg2rad(qa.adc_deg)), fa)) ...
            .* interp1(f, g, min(max(af, f(1)), f(end))) ./ interp1(r0.freq, r0.gain, min(max(af, f(1)), f(end)));
        sig = real(ifft(fft(w0) .* H));
        Sn = interp1(f, So, af, 'linear', 0); Sn(af < f(1)) = So(1);
        % thresholds: the noise is additive and the path linear, so EVM (linear power) = a / vpk^2 (ADC noise included;
        % the distortion floor, about -70 dB, is negligible against the targets). a is averaged over 24 noise realisations
        % at 30 dB above the in-band noise (one realisation gives only 60 points per group, +-0.6 dB).
        vref = nIn * 10^(30/20); y = zeros(24, 4);
        for j = 1:24
            [tn, yy] = adc_sim(tg, 2.5 + vref * sig + noiseRun(Sn, Nt, dt), adc); R = ofdm_demod(F, c, tn, yy, 0); y(j, :) = 10.^(R.evm/10);
        end
        aEvm = mean(y, 1) * vref^2; vmin = sqrt(aEvm ./ 10.^(req/10));
        % EVM vs level for the plot (one realisation per level), POT2 max and mid only
        if any(raw == [25 5000]) && any(strcmp(sc{i, 1}, {'cur_avg', 'f16_avg'}))
            lv = (0:1:60)'; vpk = nIn * 10.^(lv/20); vpk = vpk(vpk <= clip); ev = nan(numel(vpk), 4);
            for j = 1:numel(vpk)
                [tn, yy] = adc_sim(tg, 2.5 + vpk(j) * sig + noiseRun(Sn, Nt, dt), adc); R = ofdm_demod(F, c, tn, yy, 0); ev(j, :) = R.evm;
            end
            L = [L; table(repmat(string(sc{i, 1}), numel(vpk), 1), repmat(raw, numel(vpk), 1), vpk, ev(:, 1), ev(:, 2), ev(:, 3), ev(:, 4), ...
                10*log10(aEvm(1)./vpk.^2), 10*log10(aEvm(2)./vpk.^2), 10*log10(aEvm(3)./vpk.^2), 10*log10(aEvm(4)./vpk.^2), ...
                'VariableNames', {'scenario', 'raw', 'vin_pk_V', 'evm_4qam', 'evm_16qam', 'evm_64qam', 'evm_ook', 'fit_4qam', 'fit_16qam', 'fit_64qam', 'fit_ook'})]; %#ok<AGROW>
        end
        Q = [Q; table(string(sc{i, 1}), string(sc{i, 2}), raw, 20*log10(g85), 1e9*e85, 1e6*nIn, 1e3*nOutTot, 1e6*nOutIn, ...
            1e6*eAdc*sqrt(diff(c.band)) / g85, 1e6*clip, 1e6*vmin(1), 1e6*vmin(2), 1e6*vmin(3), 1e6*vmin(4), 20*log10(clip ./ vmin(3)), ...
            'VariableNames', {'scenario', 'description', 'raw', 'gain85_dB', 'ein85_nV', 'nin_band_uV', 'nout_total_mV', 'nout_band_uV', ...
            'nadc_in_band_uV', 'clip_uV', 'min_4qam_uV', 'min_16qam_uV', 'min_64qam_uV', 'min_ook_uV', 'range_64qam_dB'})]; %#ok<AGROW>
        fprintf('%-9s Raw %5d: G %.1f dB, ein(85k) %.2f nV/rtHz, in-band %.3f uV; ADC-in %.3f mV rms total; min EMF pk 4/16/64-QAM/OOK %s uV, clip %.1f uV\n', ...
            sc{i, 1}, raw, 20*log10(g85), 1e9*e85, 1e6*nIn, 1e3*nOutTot, mat2str(round(1e6*vmin, 2)), 1e6*clip);
    end
end
writetable(Q, fullfile(here, 'results', 'rx_noise_summary.csv'));
writetable(L, fullfile(here, 'results', 'rx_noise_evm.csv'));
writetable(D(D.freq >= 10e3 & D.freq <= 1e6, :), fullfile(here, 'results', 'rx_noise_density.csv'));

function n = noiseRun(Sn, Nt, dt)
%NOISERUN Gaussian noise with the one-sided PSD Sn (V^2/Hz) on the FFT grid of Nt samples, step dt.
n = real(ifft(fft(randn(Nt, 1)) .* sqrt(Sn / (2*dt))));
end
