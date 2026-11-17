%OFDM_RX_ANALYZE RX OFDM runs (rx_ofdm_*.cir) through the ADC121S101 model; EVM vs hydrophone level.
% ADC-limited only: the analog front-end noise is not modelled yet (README open item "RX noise analysis").
% The LTspice transients give the stage headroom (clipping) and a cross-check of gain and EVM. The level sweep
% uses the same frame filtered by the LTspice AC response (rx_ac.csv), because at POT2 max the hydrophone EMF is
% only ~0.1 mV and the transient carries LTspice numerical noise (EVM floor about -50 dB, not a circuit effect).
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c'); rng(2);
cases = {'potmid_8n', 3.8e-3, 'POT2 mid (8 nF)', 4; 'potmax_8n', 85e-6, 'POT2 max (8 nF)', 3;
         'potmax_6n4', 85e-6, 'POT2 max (6.4 nF)', 1; 'potmax_9n6', 85e-6, 'POT2 max (9.6 nF)', 5};   % last column: rx_ac.csv step
A = readtable(fullfile(here, 'results', 'rx_ac.csv'));
adcT = struct('fs', c.fsADC, 'VA', 5, 'bits', 12, 'snr', 72.5, 'thd', -80, 'jitter', 30e-12);   % typical
adcM = adcT; adcM.snr = 70.8;                                                                 % datasheet minimum SNR
swing = 2.39;           % ADA4807 (AMP_1) linear deviation from its 2.44 V bias on the 0..5 V rail
dt = 0.2e-6; tg = (0:dt:F.tEnd - 1e-6)';
L = table(); E = table(); K = table(); P = [];
gdB = (-100:1:6)';
for i = 1:size(cases, 1)
    n = cases{i, 1}; raw = fullfile(here, ['rx_ofdm_' n '.raw']); csv = fullfile(here, 'ofdm', ['rx_' n '.csv']);
    system(sprintf('python3 "%s" "%s" "%s" "V(adcin)" "V(amp_1)"', fullfile(here, 'ofdm', 'tran2csv.py'), raw, csv));
    W = readtable(csv); W = W(:, 1:3); W.Properties.VariableNames = {'t', 'adc', 'amp1'}; [~, iu] = unique(W.t); W = W(iu, :);
    va = interp1(W.t, W.adc, tg); v1 = interp1(W.t, W.amp1, tg);
    seg = tg > F.tStart(1);
    vb = mean(va(seg)); b1 = mean(v1(seg));
    pkA = max(abs(va(seg) - vb)); pk1 = max(abs(v1(seg) - b1));
    gClipADC = 20*log10(min(vb, 5 - vb) / pkA); gClip1 = 20*log10(swing / pk1);
    [~, ySp] = adc_sim(tg, va, adcT); tn = (0:1/adcT.fs:tg(end))'; Rsp = ofdm_demod(F, c, tn, ySp, 0);   % LTspice transient + ADC
    % linear model: the same frame through the AC response hydrophone -> ADCIN
    q = A(A.step == cases{i, 4}, :); N = numel(tg); fb = (0:N-1)'/(N*dt); fb(fb > 1/(2*dt)) = fb(fb > 1/(2*dt)) - 1/dt;
    af = min(max(abs(fb), q.freq(1)), q.freq(end));
    Hf = 10.^(interp1(q.freq, q.adc_dB, af)/20) .* exp(1j*sign(fb).*interp1(q.freq, unwrap(deg2rad(q.adc_deg)), af));
    va = real(ifft(fft(ofdm_wave(F, c, tg) / c.Vpk * cases{i, 2}) .* Hf)) + vb;
    for j = 1:numel(gdB)
        g = 10^(gdB(j)/20); vs = vb + g * (va - vb);
        [tn, yT] = adc_sim(tg, vs, adcT); RT = ofdm_demod(F, c, tn, yT, 0);
        [~, yM] = adc_sim(tg, vs, adcM);  RM = ofdm_demod(F, c, tn, yM, 0);
        L = [L; table(string(n), cases{i, 2} * g, gdB(j), RT.evm(1), RT.evm(2), RT.evm(3), RT.evm(4), RM.evm(3), ...
            'VariableNames', {'run', 'vin_pk_V', 'rel_dB', 'evm_4qam', 'evm_16qam', 'evm_64qam', 'evm_ook', 'evm_64qam_snrmin'})]; %#ok<AGROW>
    end
    [tn, y0] = adc_sim(tg, va, adcT); R0 = ofdm_demod(F, c, tn, y0, 0);
    E = [E; table(string(n), string(cases{i, 3}), cases{i, 2}, vb, pkA, pk1, gClipADC, gClip1, R0.evm(1), R0.evm(2), R0.evm(3), R0.evm(4), Rsp.evm(3), ...
        'VariableNames', {'run', 'description', 'vin_pk_V', 'adc_bias_V', 'adc_pk_dev_V', 'amp1_pk_dev_V', 'headroom_adc_dB', 'headroom_amp1_dB', ...
        'evm_4qam', 'evm_16qam', 'evm_64qam', 'evm_ook', 'evm_64qam_ltspice_tran'})]; %#ok<AGROW>
    for g = 1:4
        mm = find(F.grp == g); z = R0.Zeq(mm, :); a = F.A(mm, :);
        K = [K; table(repmat(string(n), numel(z), 1), repmat(string(c.groups{g}), numel(z), 1), real(z(:)), imag(z(:)), real(a(:)), imag(a(:)), ...
            'VariableNames', {'run', 'group', 'rx_re', 'rx_im', 'tx_re', 'tx_im'})]; %#ok<AGROW>
    end
    [pxx, fp] = pwelch(y0(tn > F.tStart(1)) - vb, hann(4096), 2048, 4096, c.fsADC); P = [P, 10*log10(pxx)]; %#ok<AGROW>
    fprintf('%-11s ADC bias %.3f V, peak dev %.3f V (headroom %.1f dB), AMP_1 peak dev %.3f V (headroom %.1f dB), EVM %s dB (LTspice transient: 64-QAM %.1f dB)\n', ...
        n, vb, pkA, gClipADC, pk1, gClip1, mat2str(round(R0.evm, 1)), Rsp.evm(3));
end
writetable(L, fullfile(here, 'results', 'ofdm_rx_evm_vs_level.csv'));
writetable(E, fullfile(here, 'results', 'ofdm_rx_summary.csv'));
writetable(K, fullfile(here, 'results', 'ofdm_rx_constellation.csv'));
writetable(array2table([fp P], 'VariableNames', [{'freq'}, cases(:, 1).']), fullfile(here, 'results', 'ofdm_rx_psd.csv'));
