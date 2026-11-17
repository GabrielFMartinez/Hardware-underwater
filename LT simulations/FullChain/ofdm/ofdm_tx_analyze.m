%OFDM_TX_ANALYZE Demodulate the full-chain TX OFDM runs (tx_ofdm_*.cir) and write the result CSVs.
here = fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(here, 'ofdm'));
load(fullfile(here, 'ofdm', 'frame.mat'), 'F', 'c');
cases = {'ideal_8n', 'Ideal source (8 nF)';  'ltc2630_1M_8n', 'LTC2630 @ 1 MSPS (8 nF)';
         'ltc2630_1M_6n4', 'LTC2630 @ 1 MSPS (6.4 nF)'; 'ltc2630_1M_9n6', 'LTC2630 @ 1 MSPS (9.6 nF)';
         'ltc2630pess_1M_8n', 'LTC2630 pessimistic @ 1 MSPS (8 nF)'; 'dac8411_1M_8n', 'DAC8411 @ 1 MSPS (8 nF)';
         'dac8411_500k_8n', 'DAC8411 @ 500 kSPS (8 nF)'};
dt = 0.2e-6; tg = (0:dt:F.tEnd - 1e-6)';
E = table(); S = table(); K = table(); P = [];
for i = 1:size(cases, 1)
    n = cases{i, 1}; raw = fullfile(here, ['tx_ofdm_' n '.raw']); csv = fullfile(here, 'ofdm', ['tx_' n '.csv']);
    system(sprintf('python3 "%s" "%s" "%s" "V(dac)" "V(hy_a)" "V(hy_b)" "I(cpz)"', fullfile(here, 'ofdm', 'tran2csv.py'), raw, csv));
    W = readtable(csv, 'VariableNamingRule', 'modify'); W = W(:, 1:5); W.Properties.VariableNames = {'t', 'dac', 'hya', 'hyb', 'ipz'};
    [~, iu] = unique(W.t); W = W(iu, :);
    yd = interp1(W.t, W.dac, tg); yh = interp1(W.t, W.hya - W.hyb, tg);
    Rd = ofdm_demod(F, c, tg, yd, 0); Rh = ofdm_demod(F, c, tg, yh, 0);
    E = [E; table(string(n), string(cases{i, 2}), Rd.evm(1), Rd.evm(2), Rd.evm(3), Rd.evm(4), Rh.evm(1), Rh.evm(2), Rh.evm(3), Rh.evm(4), ...
        'VariableNames', {'run', 'description', 'dac_4qam', 'dac_16qam', 'dac_64qam', 'dac_ook', 'hyd_4qam', 'hyd_16qam', 'hyd_64qam', 'hyd_ook'})]; %#ok<AGROW>
    for g = 1:4
        S = [S; table(repmat(string(n), numel(c.fk), 1), repmat(string(c.groups{g}), numel(c.fk), 1), c.fk.'/1e3, Rh.evmSub(g, :).', ...
            'VariableNames', {'run', 'group', 'f_kHz', 'evm_dB'})]; %#ok<AGROW>
        m = find(F.grp == g); z = Rh.Zeq(m, :); a = F.A(m, :);
        K = [K; table(repmat(string(n), numel(z), 1), repmat(string(c.groups{g}), numel(z), 1), real(z(:)), imag(z(:)), real(a(:)), imag(a(:)), ...
            'VariableNames', {'run', 'group', 'rx_re', 'rx_im', 'tx_re', 'tx_im'})]; %#ok<AGROW>
    end
    seg = tg > F.tStart(1) & tg < F.tStart(end) + c.Ts;
    [pxx, fp] = pwelch(yh(seg) - mean(yh(seg)), hann(2^15), 2^14, 2^15, 1/dt);
    P = [P, 10*log10(pxx)]; %#ok<AGROW>
    fprintf('%-20s EVM at DAC %s dB, at hydrophone %s dB\n', n, mat2str(round(Rd.evm, 1)), mat2str(round(Rh.evm, 1)));
end
writetable(E, fullfile(here, 'results', 'ofdm_tx_evm.csv'));
writetable(S, fullfile(here, 'results', 'ofdm_tx_evm_subcarrier.csv'));
writetable(K, fullfile(here, 'results', 'ofdm_tx_constellation.csv'));
Pt = array2table([fp P], 'VariableNames', [{'freq'}, cases(:, 1).']);
writetable(Pt(fp <= 2.5e6, :), fullfile(here, 'results', 'ofdm_tx_psd.csv'));
