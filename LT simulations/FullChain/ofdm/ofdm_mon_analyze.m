%OFDM_MON_ANALYZE OFDM frame through the TX monitor path (trx_ofdm_mon_*.cir): TX -> off RX switch -> RX chain,
% POT2 code 0 -> ADC121S101 model. Compares what the ADC sees with what actually reaches the hydrophone.
%   TX EVM      : hydrophone voltage vs the ideal symbols (the truth)
%   monitor EVM : ADC samples vs the ideal symbols (what the firmware would measure)
%   path EVM    : ADC symbols vs hydrophone symbols (error added by the monitor path itself; its detection floor)
% Each is equalised per subcarrier with its own preamble channel estimate (as a receiver would).
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c'); rng(3);
cases = {'ltc2630_1M_8n', 'LTC2630 @ 1 MSPS, 8 nF'; 'ltc2630_1M_9n6', 'LTC2630 @ 1 MSPS, 9.6 nF';
         'dac8411_500k_8n', 'DAC8411 @ 500 kSPS, 8 nF (poor TX)'};
t0 = 3.5e-3;                                           % frame start in the netlists (write_mon_case.m)
adcT = struct('fs', c.fsADC, 'VA', 5, 'bits', 12, 'snr', 72.5, 'thd', -80, 'jitter', 30e-12);
dt = 0.2e-6; tr = (0:dt:F.tEnd - 1e-6)';               % time relative to the frame start
tw = (2.8e-3:10e-6:F.tEnd + t0 + 1.1e-3)';             % envelope bins (absolute time)
E = table(); K = table(); G = table(); S = table(); W = table(); P = [];
py = fullfile(here, 'ofdm', 'tran2csv.py');
for i = 1:size(cases, 1)
    n = cases{i, 1};
    cf = fullfile(here, 'ofdm', ['mon_' n '_front.csv']); cb = fullfile(here, 'ofdm', ['mon_' n '_back.csv']);
    system(sprintf('python3 "%s" "%s" "%s" "V(hy_a)" "V(hy_b)" "V(hy_a_rx)" "V(amp_1)" --step=0', py, fullfile(here, ['trx_ofdm_mon_' n '.raw']), cf));
    system(sprintf('python3 "%s" "%s" "%s" "V(adcin)"', py, fullfile(here, ['trx_ofdm_mon_' n '_rx.raw']), cb));
    A = readtable(cf); A.Properties.VariableNames = {'t', 'hya', 'hyb', 'rxin', 'amp1'}; [~, iu] = unique(A.t); A = A(iu, :);
    B = readtable(cb); B.Properties.VariableNames = {'t', 'adc'}; [~, iu] = unique(B.t); B = B(iu, :);
    yh = interp1(A.t, A.hya - A.hyb, tr + t0); va = interp1(B.t, B.adc, tr + t0);
    Rh = ofdm_demod(F, c, tr, yh, 0);
    [tn, ys] = adc_sim(tr, va, adcT); Rm = ofdm_demod(F, c, tn, ys, 0);
    % path EVM: monitor symbols against the hydrophone symbols
    evp = zeros(1, 4); evh = Rh.evm; evm = Rm.evm;
    for g = 1:4
        m = F.grp == g; e = Rm.Zeq(m, :) - Rh.Zeq(m, :); a = F.A(m, :);
        evp(g) = 10*log10(mean(abs(e(:)).^2) / mean(abs(a(:)).^2));
    end
    fr = tr > F.tStart(1) & tr < F.tStart(end) + c.Ts;
    seg = A.t > t0 & A.t < t0 + F.tEnd; segb = B.t > t0 & B.t < t0 + F.tEnd;
    E = [E; table(string(n), string(cases{i, 2}), evh(1), evh(2), evh(3), evh(4), evm(1), evm(2), evm(3), evm(4), evp(1), evp(2), evp(3), evp(4), ...
        max(abs(yh(fr))), min(A.rxin(seg)), max(A.rxin(seg)), min(A.amp1(seg)), max(A.amp1(seg)), min(B.adc(segb)), max(B.adc(segb)), ...
        'VariableNames', {'run', 'description', 'tx_4qam', 'tx_16qam', 'tx_64qam', 'tx_ook', 'mon_4qam', 'mon_16qam', 'mon_64qam', 'mon_ook', ...
        'path_4qam', 'path_16qam', 'path_64qam', 'path_ook', 'hyd_pk_V', 'rxin_min_V', 'rxin_max_V', 'amp1_min_V', 'amp1_max_V', 'adc_min_V', 'adc_max_V'})]; %#ok<AGROW>
    % monitor path gain across the band: ADC / hydrophone, per subcarrier (from the preambles)
    Hp = Rm.H ./ Rh.H; ph = unwrap(angle(Hp)); gd = -gradient(ph) ./ (2*pi*gradient(c.fk));
    G = [G; table(repmat(string(n), numel(c.fk), 1), c.fk.'/1e3, 20*log10(abs(Hp)).', rad2deg(ph).', 1e6*gd.', ...
        'VariableNames', {'run', 'f_kHz', 'gain_dB', 'phase_deg', 'gdelay_us'})]; %#ok<AGROW>
    % per-symbol EVM: TX truth vs monitor
    for s = c.nPre + 1:F.nTot
        a = F.A(s, :); p = mean(abs(a).^2);
        S = [S; table(string(n), s - c.nPre, string(c.groups{F.grp(s)}), 10*log10(mean(abs(Rh.Zeq(s, :) - a).^2) / p), ...
            10*log10(mean(abs(Rm.Zeq(s, :) - a).^2) / p), 'VariableNames', {'run', 'symbol', 'group', 'evm_tx_dB', 'evm_mon_dB'})]; %#ok<AGROW>
    end
    for g = 1:4
        m = find(F.grp == g); z = Rm.Zeq(m, :); zh = Rh.Zeq(m, :); a = F.A(m, :);
        K = [K; table(repmat(string(n), numel(z), 1), repmat(string(c.groups{g}), numel(z), 1), real(z(:)), imag(z(:)), real(zh(:)), imag(zh(:)), real(a(:)), imag(a(:)), ...
            'VariableNames', {'run', 'group', 'mon_re', 'mon_im', 'tx_re', 'tx_im', 'ideal_re', 'ideal_im'})]; %#ok<AGROW>
    end
    % ADC envelope over the packet (10 us bins)
    kb = discretize(B.t, tw); ok = ~isnan(kb);
    lo = accumarray(kb(ok), B.adc(ok), [numel(tw) - 1, 1], @min, NaN); hi = accumarray(kb(ok), B.adc(ok), [numel(tw) - 1, 1], @max, NaN);
    W = [W; table(repmat(string(n), numel(lo), 1), 1e3*(tw(1:end-1) + 5e-6), lo, hi, 'VariableNames', {'run', 'time_ms', 'adc_min', 'adc_max'})]; %#ok<AGROW>
    % spectra (relative): ADC samples and hydrophone voltage, frame only
    sn = tn > F.tStart(1) & tn < F.tStart(end) + c.Ts;
    [pa, fa] = pwelch(ys(sn) - mean(ys(sn)), hann(4096), 2048, 4096, c.fsADC);
    ph_ = pwelch(interp1(tr, yh, tn(sn)) - mean(yh(fr)), hann(4096), 2048, 4096, c.fsADC);
    P = [P, 10*log10(pa / max(pa)), 10*log10(ph_ / max(ph_))]; %#ok<AGROW>
    fprintf('%-16s TX EVM %s | monitor %s | path %s dB; ADC %.3f..%.3f V, AMP_1 %.3f..%.3f V\n', n, mat2str(round(evh, 1)), ...
        mat2str(round(evm, 1)), mat2str(round(evp, 1)), E.adc_min_V(end), E.adc_max_V(end), E.amp1_min_V(end), E.amp1_max_V(end));
end
writetable(E, fullfile(here, 'results', 'ofdm_mon_evm.csv'));
writetable(K, fullfile(here, 'results', 'ofdm_mon_constellation.csv'));
writetable(G, fullfile(here, 'results', 'ofdm_mon_gain.csv'));
writetable(S, fullfile(here, 'results', 'ofdm_mon_symbol.csv'));
writetable(W, fullfile(here, 'results', 'ofdm_mon_wave.csv'));
vn = {'freq'}; for i = 1:size(cases, 1), vn = [vn, {[cases{i, 1} '_adc'], [cases{i, 1} '_hyd']}]; end %#ok<AGROW>
writetable(array2table([fa P], 'VariableNames', vn), fullfile(here, 'results', 'ofdm_mon_psd.csv'));
