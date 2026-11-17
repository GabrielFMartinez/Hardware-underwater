function c = ofdm_cfg()
%OFDM_CFG Signal and hardware parameters for the OFDM TX/RX checks (designer's spec, 2026-11-16).
c.fk     = (78.7:1:87.7) * 1e3;   % 10 subcarriers, 1 kHz apart
c.Tu     = 1e-3;                  % useful symbol
c.Tcp    = 0.5e-3;                % cyclic prefix
c.Ts     = c.Tu + c.Tcp;          % 1.5 ms symbol
c.band   = [78.2e3 88.2e3];
c.nPre   = 2;                     % known QPSK preamble symbols (channel estimate)
c.groups = {'4-QAM', '16-QAM', '64-QAM', 'OOK'};
c.M      = [4 16 64 2];
c.nSym   = 6;                     % data symbols per group
c.tLead  = 0.5e-3;                % silence before the frame
c.tTail  = 0.5e-3;
c.seed   = 1;
% TX scaling: DAC mid-point and the peak deviation that gives 70 Vpp at the hydrophone (POT1 max)
c.Vmid   = 1.5;  c.Vpk = 1.4;
% sample rates (MCU off-board via J2; both within the parts' limits)
c.fsDAC  = 500e3;  c.fsADC = 500e3;
% SNR needed for BER 1e-3, uncoded (AWGN). The hardware should stay >= 10 dB better than this.
c.snrReq = [9.8 16.5 22.5 12.5];
end
