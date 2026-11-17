function F = ofdm_frame(c)
%OFDM_FRAME Build the symbol table of one test frame: 2 QPSK preambles, then nSym symbols of each group.
% Each symbol is 1.5 ms of continuous sinusoids (CP = their continuation before the 1 ms useful part).
rng(c.seed);
K = numel(c.fk); nG = numel(c.groups);
nTot = c.nPre + nG * c.nSym;
A = zeros(nTot, K); grp = zeros(nTot, 1);
% preamble: QPSK with Newman phases (low PAPR), known at the receiver
k = (0:K-1); pre = exp(1j * pi * k.^2 / K) .* exp(1j*pi/4);
for s = 1:c.nPre, A(s, :) = pre; end
s = c.nPre;
for g = 1:nG
    for n = 1:c.nSym
        s = s + 1; grp(s) = g;
        if c.M(g) == 2   % OOK: on/off with random phase, unit average power
            on = rand(1, K) > 0.5; A(s, :) = sqrt(2) * on .* exp(2j*pi*rand(1, K));
        else
            A(s, :) = qammod(randi([0 c.M(g)-1], 1, K), c.M(g), 'UnitAveragePower', true);
        end
    end
end
F.A = A; F.grp = grp; F.nTot = nTot;
F.tStart = c.tLead + (0:nTot-1)' * c.Ts;      % start of each symbol (CP start)
F.tUse   = F.tStart + c.Tcp;                    % start of the useful part (phase reference)
F.tEnd   = F.tStart(end) + c.Ts + c.tTail;
% global scale so that the frame peak equals c.Vpk
t = (0:1e-7:F.tEnd)'; x = ofdm_wave(F, c, t, 1);
F.scale = c.Vpk / max(abs(x));
end
