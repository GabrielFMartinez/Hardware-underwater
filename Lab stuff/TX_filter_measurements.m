%[text] # Transfer Function with a Stepped Sine (three-rail supply)
%[text] The circuit is powered by the Siglent SPD3303C with its three outputs **independent**: CH1 = `vCH1` (1.5 V), CH2 = `vCH2` (3 V) and CH3 = 3.3 V (CH3 is fixed by its front-panel dial, so the script only switches it on and off). The SDG1022X Plus outputs the **same** sine on both channels, phase-locked, stepping through log-spaced frequencies:
%[text] - generator CH1 goes straight to oscilloscope CH1 and is the reference $x$;
%[text] - generator CH2 drives the circuit input, and the circuit output goes to oscilloscope CH2 ($y$).
%[text] - The circuit expects a purely positive signal (as from a DAC), so the sine is `genVpp` = 1 Vpp on a `genOffset` = 0.5 V DC level: it goes from 0 to 1 V. The DC level is set on the generator before its outputs are switched on, so the circuit never sees a negative voltage. \
%[text] Because the scope does not see the circuit input directly, $H = Y/X$ assumes both generator channels give the same amplitude and phase. Both are set identically, in phase-locked mode (`MODE PHASE-LOCKED`), so every frequency change restarts them together. Generator CH2 has a 50 Ω output impedance, so if the circuit input impedance is not much larger, the real circuit input is smaller than the reference.
%[text] As in `tfStepped.m`, each step gives one point of the frequency response: the capture holds about `nCycles` periods, the component at exactly that frequency is extracted by a least-squares sine fit (lock-in style), and the script waits `settleCycles` periods after each frequency change. The vertical scales stay fixed for the whole run; a step is flagged if a trace goes beyond the screen. Since the circuit runs from low-voltage rails, its output usually sits on a DC level: oscilloscope CH2 is centred on that level (`outDC`, measured automatically if `NaN`).
%[text] The points are then interpolated in two ways: a smooth curve through the points (`pchip`), and a transfer function $H(s)$ fitted with `tfest` (System Identification Toolbox).
%[text:tableOfContents]{"heading":"Contents"}
%%
%[text] ## Parameters
vCH1            = 1.5;     % V, PSU CH1
vCH2            = 3;       % V, PSU CH2
                           % PSU CH3 = 3.3 V, set by hand with the front-panel dial
psuCurrent      = 0.2;     % A, current limit of CH1 and CH2 (CH3 has a fixed 3.2 A limit)
genVpp          = 1;       % V peak-to-peak of the sine on both generator channels (open-circuit, LOAD HZ)
genOffset       = 0.5;     % V, DC offset of the sine: with genVpp = 1 the signal goes from 0 to 1 V (the circuit only accepts positive inputs)
fStart          = 1e2;       % Hz, first frequency
fStop           = 1e7;     % Hz, last frequency
pointsPerDecade = 10;      % log-spaced frequencies per decade (1 Hz to 1 MHz: 61 points)
nCycles         = 20;      % minimum number of periods in each capture
settleCycles    = 10;      % periods to wait after each frequency change (at least minSettle)
minSettle       = 0.3;     % s, minimum wait after each frequency change
scopeDepth      = "100k";  % points per channel and capture (more points = less noise in the estimate)
vDivX           = 0.5;     % V/div of scope CH1 (reference), fixed for the whole run (±2 V around genOffset)
vDivY           = 0.5;     % V/div of scope CH2 (circuit output), fixed for the whole run (±2 V around outDC)
outDC           = NaN;     % V, DC level of the circuit output; NaN = measure it before the run
maxPoles        = 6;       % highest number of poles tried by tfest
turnOffAtEnd    = true;    % switch the generator and the PSU off at the end
outFolder       = fullfile(pwd, "measurements");
%%
%[text] ## Connect to the instruments
%[text] `connectLab` is in the main MATLAB folder (`userpath`); it is added to the path only if MATLAB cannot find it. It reuses connections that are already open.
if isempty(which("connectLab"))
    addpath(userpath);
end
lab = connectLab(); %[output:84c699e4]
psu = lab.psu;
awg = lab.awg;
sc  = lab.scope;
%%
%[text] ## Power the circuit (PSU, three independent outputs)
%[text] Both generator outputs are switched off first, so no signal reaches the circuit before it is powered. `OUTPut:TRACk 0` makes CH1 and CH2 independent; they are set to `vCH1` and `vCH2` with the current limit `psuCurrent`, and CH3 (3.3 V from the dial) is switched on with them. The SPD3303C needs a short pause after each command. After the outputs are on, the voltage and current of CH1 and CH2 are read back (CH3 cannot be read over the interface). A warning is shown if a channel is more than 5 % below its set voltage, which usually means it has hit its current limit.
writeline(awg, "C1:OUTP OFF");
writeline(awg, "C2:OUTP OFF");
psuSetup = ["OUTPut:TRACk 0", ...
    "CH1:CURRent " + psuCurrent, "CH2:CURRent " + psuCurrent, ...
    "CH1:VOLTage " + vCH1, "CH2:VOLTage " + vCH2, ...
    "OUTPut CH1,ON", "OUTPut CH2,ON", "OUTPut CH3,ON"];
for cmd = psuSetup
    writeline(psu, cmd);
    pause(0.15)
end
pause(1)
psuRead = zeros(2, 2);
for ch = 1:2
    psuRead(ch, 1) = str2double(writeread(psu, "MEASure:VOLTage? CH" + ch)); pause(0.1)
    psuRead(ch, 2) = str2double(writeread(psu, "MEASure:CURRent? CH" + ch)); pause(0.1)
end
psuReadback = table(["CH1"; "CH2"], [vCH1; vCH2], psuRead(:, 1), psuRead(:, 2), ... %[output:group:05a90a13] %[output:963ce2e4]
    VariableNames=["Channel", "Set_V", "Voltage_V", "Current_A"]) %[output:group:05a90a13] %[output:963ce2e4]
low = psuRead(:, 1) < 0.95*[vCH1; vCH2];
if any(low)
    warning("PSU %s below its set voltage: check the circuit or raise psuCurrent.", ...
        strjoin(psuReadback.Channel(low), " and "))
end
%%
%[text] ## Generator: same sine on both channels, phase-locked
%[text] The sweep function is switched off on both channels; each outputs a plain sine of `genVpp` peak-to-peak with offset `genOffset`, and only the frequency is changed from then on. `MODE PHASE-LOCKED` locks the phase of the two channels, so they restart together whenever a frequency is changed.
freqs = logspace(log10(fStart), log10(fStop), round(pointsPerDecade*log10(fStop/fStart)) + 1)';
nF = numel(freqs);
writeline(awg, "MODE PHASE-LOCKED");
for ch = ["C1", "C2"]
    writeline(awg, ch + ":SWWV STATE,OFF");
    writeline(awg, ch + ":OUTP LOAD,HZ");
    writeline(awg, ch + ":BSWV WVTP,SINE,FRQ," + sprintf("%.6g", freqs(1)) + ",AMP," + genVpp + ...
        ",OFST," + genOffset + ",PHSE,0");
end
writeline(awg, "C1:OUTP ON");
writeline(awg, "C2:OUTP ON");
awgMode = strtrim(writeread(awg, "MODE?")) %[output:4ee2bd79]
awgSettings = [strtrim(writeread(awg, "C1:BSWV?")); strtrim(writeread(awg, "C2:BSWV?"))] %[output:38975f3b]
%%
%[text] ## Oscilloscope: base settings
%[text] Both channels DC-coupled. CH1 (reference) at `vDivX`, centred on `genOffset`; trigger on CH1 rising through `genOffset`. The memory depth is `scopeDepth`; at the highest frequencies the scope may use fewer points, limited by its maximum sample rate.
%[text] If `outDC` is `NaN`, the DC level of the circuit output is measured first: CH2 at 1 V/div with no offset (±4 V on screen), the generator at 1 kHz, one capture, and `outDC` is the mean of CH2. CH2 is then set to `vDivY` and centred on `outDC`. Neither channel's vertical settings are changed again during the run. (The scope offset is the opposite of the voltage at the centre of the screen.)
scopeSetup = [":TIMebase:DELay 0", ":ACQuire:MDEPth " + scopeDepth, ...
    ":TRIGger:TYPE EDGE", ":TRIGger:EDGE:SOURce C1", ":TRIGger:EDGE:SLOPe RISing", ":TRIGger:EDGE:LEVel " + genOffset, ...
    ":CHANnel1:SWITch ON", ":CHANnel1:COUPling DC", ":CHANnel1:SCALe " + vDivX, ":CHANnel1:OFFSet " + (-genOffset), ...
    ":CHANnel2:SWITch ON", ":CHANnel2:COUPling DC"];
for cmd = scopeSetup
    writeline(sc, cmd);
end
if isnan(outDC)
    writeline(sc, ":CHANnel2:SCALe 1");
    writeline(sc, ":CHANnel2:OFFSet 0");
    writeline(sc, ":TIMebase:SCALe 0.001");
    writeline(awg, "C1:BSWV FRQ,1000");
    writeline(awg, "C2:BSWV FRQ,1000");
    pause(1)
    [~, ~, y0] = captureBoth(sc, 0.01);
    outDC = mean(y0);
    writeline(sc, ":TRIGger:MODE AUTO");
end
writeline(sc, ":CHANnel2:SCALe " + vDivY);
writeline(sc, ":CHANnel2:OFFSet " + sprintf("%.4g", -outDC));
pause(0.5)
disp(sprintf("Circuit output DC level: %.3f V", outDC)) %#ok<DSPSP> %[output:1d16ccb6]
disp("CH1: " + strtrim(writeread(sc, ":CHANnel1:SCALe?")) + " V/div, offset " + strtrim(writeread(sc, ":CHANnel1:OFFSet?")) + " V;  " + ... %[output:group:00c60b0a] %[output:5454d8c3]
    "CH2: " + strtrim(writeread(sc, ":CHANnel2:SCALe?")) + " V/div, offset " + strtrim(writeread(sc, ":CHANnel2:OFFSet?")) + " V") %[output:group:00c60b0a] %[output:5454d8c3]
%%
%[text] ## Stepped-sine measurement
%[text] For each frequency $f$ the script:
%[text] 1. sets the frequency of both generator channels and a timebase whose 10 divisions hold at least `nCycles` periods, then waits `settleCycles` periods;
%[text] 2. captures CH1 and CH2 in one acquisition;
%[text] 3. fits $v(t) = A\\cos(2\\pi f t) + B\\sin(2\\pi f t) + C$ to each channel by least squares. The phasor $V = A - jB$ is the amplitude and phase of the component at exactly $f$, and $C$ is the DC level;
%[text] 4. flags the step as clipped if a trace reaches the edge of the screen (±4 divisions around its centre); the vertical scale is never changed. \
%[text] The response at that frequency is $H(f) = Y/X$. The fit residual $\\sigma$ (noise plus harmonics) gives the uncertainty of each phasor, $\\sigma\_V \\approx \\sigma\\sqrt{2/N}$ for $N$ samples, and from it the SNR of each channel and the uncertainty of $H$. The DC level of the output at each step is kept as well, to spot a bias point that drifts.
p = struct("nCycles", nCycles, "settleCycles", settleCycles, "minSettle", minSettle, ...
    "vDiv", [vDivX, vDivY], "centre", [genOffset, outDC], ...
    "tSteps", reshape([1; 2; 5]*10.^(-9:1), 1, []));
[Px, Py, sX, sY, dcY, nPts, fsUsed, cycles] = deal(nan(nF, 1));
status = strings(nF, 1);
tStartRun = tic;
for k = 1:nF %[output:group:142efee8]
    try
        r = measureStep(awg, sc, freqs(k), p);
        Px(k) = r.Px;  Py(k) = r.Py;  sX(k) = r.sX;  sY(k) = r.sY;  dcY(k) = r.dcY;
        nPts(k) = r.N;  fsUsed(k) = r.fs;  cycles(k) = r.cycles;
        status(k) = r.status;
    catch err
        status(k) = "error: " + err.message;
    end
    Hk = Py(k)/Px(k);
    disp(sprintf("%2d/%d  f = %10.2f Hz   |H| = %7.2f dB   phase = %7.1f°   SNR x/y = %3.0f/%3.0f dB   out DC = %6.3f V   %s", ... %[output:37d634e6]
        k, nF, freqs(k), 20*log10(abs(Hk)), angle(Hk)*180/pi, ... %[output:37d634e6]
        20*log10(abs(Px(k))/sX(k)), 20*log10(abs(Py(k))/sY(k)), dcY(k), status(k))) %#ok<DSPSP> %[output:37d634e6]
end %[output:group:142efee8]
writeline(sc, ":TRIGger:MODE AUTO");
disp(sprintf("Measurement took %.0f s", toc(tStartRun))) %#ok<DSPSP> %[output:1d0e5c6a]
%%
%[text] ## Frequency response at the measured points
%[text] Magnitude in dB and phase in degrees (unwrapped across the points), with their uncertainties from the fit residuals. `SNRx_dB` and `SNRy_dB` are the signal-to-noise ratios of the reference and output phasors; `OutDC_V` is the DC level of the output at each step.
H = Py./Px;
valid = isfinite(H);
relX = sX.*sqrt(2./nPts)./abs(Px);
relY = sY.*sqrt(2./nPts)./abs(Py);
relH = sqrt(relX.^2 + relY.^2);            % relative uncertainty of H
magdB = 20*log10(abs(H));
phDeg = nan(nF, 1);
phDeg(valid) = unwrap(angle(H(valid)))*180/pi;
results = table(freqs, magdB, phDeg, 20*log10(1 + relH), relH*180/pi, ... %[output:group:9be31536] %[output:799419d7]
    -20*log10(relX), -20*log10(relY), dcY, cycles, nPts, fsUsed, status, ... %[output:799419d7]
    VariableNames=["Frequency_Hz", "Mag_dB", "Phase_deg", "MagUnc_dB", "PhaseUnc_deg", ... %[output:799419d7]
    "SNRx_dB", "SNRy_dB", "OutDC_V", "Cycles", "Samples", "SampleRate_Sa_s", "Status"]) %[output:group:9be31536] %[output:799419d7]
%%
%[text] ## Interpolation between the points (pchip)
%[text] Shape-preserving cubic interpolation (`pchip`) of the magnitude in dB and of the unwrapped phase, against $\\log\_{10} f$. `Hinterp(f)` returns the interpolated complex response at any frequency in the measured range.
fv = freqs(valid);
fFine = logspace(log10(min(fv)), log10(max(fv)), 2000)';
magFine = pchip(log10(fv), magdB(valid), log10(fFine));
phFine = pchip(log10(fv), phDeg(valid), log10(fFine));
Hinterp = @(ff) 10.^(pchip(log10(fv), magdB(valid), log10(ff))/20) ...
    .*exp(1i*pchip(log10(fv), phDeg(valid), log10(ff))*pi/180);
tl = tiledlayout(2, 1, TileSpacing="compact");
ax1 = nexttile;
errorbar(fv, magdB(valid), 20*log10(1 + relH(valid)), "o", MarkerSize=4)
hold on
plot(fFine, magFine, "-", LineWidth=1.2)
hold off
set(ax1, "XScale", "log")
grid on
ylabel("|H| (dB)")
legend(["Measured points", "pchip interpolation"], Location="best")
title("Stepped-sine frequency response, " + nnz(valid) + " points")
ax2 = nexttile;
errorbar(fv, phDeg(valid), relH(valid)*180/pi, "o", MarkerSize=4)
hold on
plot(fFine, phFine, "-", LineWidth=1.2)
hold off
set(ax2, "XScale", "log")
grid on
ylabel("Phase (°)")
xlabel(tl, "Frequency (Hz)")
linkaxes([ax1 ax2], "x")
xlim(ax1, [min(fv) max(fv)])
%%
%[text] ## Transfer function H(s) with System Identification (tfest)
%[text] The measured points go into an `idfrd` object (frequency response data, continuous time) and `tfest` fits transfer functions with 1 to `maxPoles` poles and 0 to the same number of zeros, enforcing stability. The selected model is the simplest one (fewest poles, then fewest zeros) whose fit is within 1 percentage point of the best fit.
G = idfrd(H(valid), 2*pi*fv, 0);
opt = tfestOptions(EnforceStability=true, Display="off");
orders = zeros(0, 3);
models = {};
warnState = warning("off", "all");         % orders above the true one give "lower order than requested" warnings
for np = 1:maxPoles
    for nz = 0:np
        m = tfest(G, np, nz, opt);
        orders(end+1, :) = [np, nz, m.Report.Fit.FitPercent]; %#ok<SAGROW>
        models{end+1} = m; %#ok<SAGROW>
    end
end
warning(warnState);
orderTable = array2table(orders, VariableNames=["Poles", "Zeros", "FitPercent"]);
best = max(orders(:, 3));
iSel = find(orders(:, 3) >= best - 1, 1);  % orders are listed from simplest to most complex
Hs = models{iSel};
disp(sprintf("Selected: %d poles, %d zeros, fit %.2f %% (best of all orders: %.2f %%)", ... %[output:group:3f9aac10] %[output:02248958]
    orders(iSel, 1), orders(iSel, 2), orders(iSel, 3), best)) %#ok<DSPSP> %[output:group:3f9aac10] %[output:02248958]
Hs %[output:18c42549]
%[text] Poles and zeros of $H(s)$ as natural frequencies in Hz with their damping ratio (damping 1 = real pole or zero; NaN for a zero at the origin):
pz = [pole(Hs); zero(Hs)];
pzTable = table([repmat("pole", numel(pole(Hs)), 1); repmat("zero", numel(zero(Hs)), 1)], pz, ... %[output:group:104305a7] %[output:88501c4c]
    abs(pz)/(2*pi), -real(pz)./abs(pz), VariableNames=["Type", "Value_rad_s", "Frequency_Hz", "Damping"]) %[output:group:104305a7] %[output:88501c4c]
%%
%[text] ## Comparison
%[text] Measured points, `pchip` interpolation and the `tfest` model. The model phase is shifted by whole turns to line up with the measured phase at the lowest frequency.
Hmod = squeeze(freqresp(Hs, 2*pi*fFine));
phMod = unwrap(angle(Hmod))*180/pi;
phMod = phMod - 360*round((phMod(1) - phFine(1))/360);
tl = tiledlayout(2, 1, TileSpacing="compact");
ax1 = nexttile;
hold on
plot(fv, magdB(valid), "o", MarkerSize=4, DisplayName="Stepped sine")
plot(fFine, magFine, "-", DisplayName="pchip")
plot(fFine, 20*log10(abs(Hmod)), "--", LineWidth=1.5, ...
    DisplayName=sprintf("tfest: %d poles, %d zeros", orders(iSel, 1), orders(iSel, 2)))
hold off
set(ax1, "XScale", "log")
grid on
box on
ylabel("|H| (dB)")
legend(Location="best")
title("Stepped sine: points, interpolation and model")
ax2 = nexttile;
hold on
plot(fv, phDeg(valid), "o", MarkerSize=4)
plot(fFine, phFine, "-")
plot(fFine, phMod, "--", LineWidth=1.5)
hold off
set(ax2, "XScale", "log")
grid on
box on
ylabel("Phase (°)")
xlabel(tl, "Frequency (Hz)")
linkaxes([ax1 ax2], "x")
xlim(ax1, [min(fv) max(fv)])
%%
%[text] ## Save the data
%[text] The `.mat` file holds the point table, the phasors, the interpolation, the model $H(s)$, the order search and the settings. The `.csv` file holds the point table.
if ~isfolder(outFolder)
    mkdir(outFolder);
end
stamp = string(datetime("now", Format="yyyyMMdd_HHmmss"));
info = struct("vCH1", vCH1, "vCH2", vCH2, "vCH3", 3.3, "psuCurrent", psuCurrent, "psuReadback", psuReadback, ...
    "genVpp", genVpp, "genOffset", genOffset, "fStart", fStart, "fStop", fStop, "pointsPerDecade", pointsPerDecade, ...
    "nCycles", nCycles, "settleCycles", settleCycles, "minSettle", minSettle, ...
    "vDivX", vDivX, "vDivY", vDivY, "outDC", outDC, "scopeDepth", scopeDepth, ...
    "awgMode", awgMode, "awgSettings", awgSettings);
interpolation = table(fFine, magFine, phFine, 20*log10(abs(Hmod)), phMod, ...
    VariableNames=["Frequency_Hz", "pchip_dB", "pchip_deg", "model_dB", "model_deg"]);
base = fullfile(outFolder, "funcionTransferenciaEscalonadaTPU_" + stamp);
save(base + ".mat", "results", "Px", "Py", "interpolation", "Hs", "orderTable", "pzTable", "info");
writetable(results, base + ".csv");
disp("Saved " + base + ".mat and .csv") %[output:603812eb]
%%
%[text] ## Switch everything off
%[text] Runs only if `turnOffAtEnd` is true. The signal is removed before the power, the reverse of the start-up order: both generator outputs first, then PSU CH3, CH2 and CH1. The connections stay open in `lab`.
if turnOffAtEnd %[output:group:4c9f01d7]
    writeline(awg, "C2:OUTP OFF");
    writeline(awg, "C1:OUTP OFF");
    pause(0.2)
    writeline(psu, "OUTPut CH3,OFF"); pause(0.15)
    writeline(psu, "OUTPut CH2,OFF"); pause(0.15)
    writeline(psu, "OUTPut CH1,OFF"); pause(0.15)
    disp("Generator outputs and PSU outputs CH1-CH3 switched OFF") %[output:66046814]
end %[output:group:4c9f01d7]
%%
%[text] ## Local functions
function r = measureStep(awg, sc, f, p)
%MEASURESTEP One stepped-sine point: set f on both generator channels, wait, capture and fit.
%   The vertical scales are fixed (p.vDiv, centred on p.centre); a channel whose trace reaches
%   the edge of the screen (±4 div around its centre) is reported as clipped in r.status.
    writeline(awg, "C1:BSWV FRQ," + sprintf("%.6g", f));
    writeline(awg, "C2:BSWV FRQ," + sprintf("%.6g", f));
    tDiv = p.tSteps(find(10*p.tSteps >= p.nCycles/f, 1));
    writeline(sc, ":TIMebase:SCALe " + sprintf("%g", tDiv));
    pause(max(p.settleCycles/f, p.minSettle))
    [t, x, y] = captureBoth(sc, 10*tDiv);
    [r.Px, ~, r.sX] = sineFit(t, x, f);
    [r.Py, r.dcY, r.sY] = sineFit(t, y, f);
    clipped = ["CH1", "CH2"];
    clipped = clipped([max(abs(x - p.centre(1))), max(abs(y - p.centre(2)))] >= 3.98*p.vDiv);
    if isempty(clipped)
        r.status = "ok";
    else
        r.status = "clipped " + strjoin(clipped, " and ");
    end
    r.N = numel(t);
    r.fs = 1/(t(2) - t(1));
    r.cycles = f*(t(end) - t(1));
end
function [P, dc, sigma] = sineFit(t, v, f)
%SINEFIT Least-squares fit v = A cos(wt) + B sin(wt) + C; returns phasor A - jB, C and residual std.
    w = 2*pi*f;
    M = [cos(w*t), sin(w*t), ones(size(t))];
    c = M\v;
    P = c(1) - 1i*c(2);
    dc = c(3);
    sigma = std(v - M*c);
end
function [t, x, y] = captureBoth(sc, window)
%CAPTUREBOTH Single acquisition; returns time (s), CH1 and CH2 (V) from the same acquisition.
    sc.Timeout = 30;
    writeline(sc, ":TRIGger:MODE SINGle");
    pause(0.1)
    t0 = tic;
    while strtrim(writeread(sc, ":TRIGger:STATus?")) ~= "Stop"
        if toc(t0) > 3*window + 3
            writeline(sc, ":TRIGger:MODE AUTO");
            error("captureBoth:noTrigger", "Scope did not trigger. Check that generator CH1 reaches scope CH1.");
        end
        pause(0.05)
    end
    [t, x] = readScopeChannel(sc, 1);
    [~, y] = readScopeChannel(sc, 2);
end
function [t, v] = readScopeChannel(sc, ch)
%READSCOPECHANNEL Read one channel of the last acquisition in volts, with its time axis in s.
%   Samples are 16-bit codes: V = code*Vdiv/codesPerDiv - offset. The scale and offset are
%   queried from the channel, so they include the probe attenuation. Long records are read
%   in blocks of at most :WAVeform:MAXPoint? points.
    writeline(sc, ":WAVeform:SOURce C" + ch);
    writeline(sc, ":WAVeform:WIDTh WORD");
    writeline(sc, ":WAVeform:STARt 0");
    writeline(sc, ":WAVeform:POINt 0");
    writeline(sc, ":WAVeform:PREamble?");
    pre = readbinblock(sc, "uint8");
    flush(sc);
    pre = uint8(pre(:)');
    nPts = double(typecast(pre(0x74+1:0x74+4), "int32"));
    codePerDiv = double(typecast(pre(0xA4+1:0xA4+4), "single"));
    dt = double(typecast(pre(0xB0+1:0xB0+4), "single"));
    vDiv = str2double(writeread(sc, ":CHANnel" + ch + ":SCALe?"));
    vOffset = str2double(writeread(sc, ":CHANnel" + ch + ":OFFSet?"));
    tDiv = str2double(writeread(sc, ":TIMebase:SCALe?"));
    tDelay = str2double(writeread(sc, ":TIMebase:DELay?"));
    maxPts = str2double(writeread(sc, ":WAVeform:MAXPoint?"));
    codes = zeros(nPts, 1);
    nRead = 0;
    while nRead < nPts
        nBlock = min(maxPts, nPts - nRead);
        writeline(sc, ":WAVeform:STARt " + nRead);
        writeline(sc, ":WAVeform:POINt " + nBlock);
        writeline(sc, ":WAVeform:DATA?");
        block = readbinblock(sc, "int16");
        flush(sc);
        if isempty(block)
            break
        end
        codes(nRead + (1:numel(block))) = block;
        nRead = nRead + numel(block);
    end
    codes = codes(1:nRead);
    writeline(sc, ":WAVeform:STARt 0");
    writeline(sc, ":WAVeform:POINt 0");
    v = codes*vDiv/codePerDiv - vOffset;
    t = -tDelay - 5*tDiv + (0:nRead - 1)'*dt;
end

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"onright"}
%---
%[output:84c699e4]
%   data: {"dataType":"text","outputData":{"text":"dmm    OK   Rigol Technologies,DM858,DM8A280400267,00.01.00.00.22\nawg    OK   Siglent Technologies,SDG1022X Plus,SDG1PA0C900951,V1P.1.1.1.42R2\nscope  OK   Siglent Technologies,SDS812X HD,SDS08A0X904829,4.8.12.1.1.6.5\npsu    OK   Siglent Technologies,SPD3303C,SPD3EGGQ901407,1.02.01.02.03,V2.0\n","truncated":false}}
%---
%[output:963ce2e4]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Channel","Set_V","Voltage_V","Current_A"],"columns":4,"dataTypes":["string","double","double","double"],"header":"2×4 table","name":"psuReadback","rows":2,"type":"table","value":[["\"CH1\"","1.5000","1.5000","0.0100"],["\"CH2\"","3","3.0100","0.0100"]]}}
%---
%[output:4ee2bd79]
%   data: {"dataType":"textualVariable","outputData":{"name":"awgMode","value":"\"MODE PHASE-LOCKED\""}}
%---
%[output:38975f3b]
%   data: {"dataType":"matrix","outputData":{"columns":1,"header":"2×1 string array","name":"awgSettings","rows":2,"type":"string","value":[["C1:BSWV WVTP,SINE,FRQ,100HZ,PERI,0.01S,AMP,1V,AMPVRMS,0.3535Vrms,AMPDBM,0dBm,MAX_OUTPUT_AMP,20V,OFST,0.5V,HLEV,1V,LLEV,0V,PHSE,0,DLY,0S"],["C2:BSWV WVTP,SINE,FRQ,100HZ,PERI,0.01S,AMP,1V,AMPVRMS,0.3535Vrms,AMPDBM,1.4013e-45dBm,MAX_OUTPUT_AMP,20V,OFST,0.5V,HLEV,1V,LLEV,0V,PHSE,0,DLY,0S"]]}}
%---
%[output:1d16ccb6]
%   data: {"dataType":"text","outputData":{"text":"Circuit output DC level: 1.628 V\n","truncated":false}}
%---
%[output:5454d8c3]
%   data: {"dataType":"text","outputData":{"text":"CH1: 5.00E-01 V\/div, offset -5.00E-01 V;  CH2: 5.00E-01 V\/div, offset -1.62E+00 V\n","truncated":false}}
%---
%[output:37d634e6]
%   data: {"dataType":"text","outputData":{"text":" 1\/51  f =     100.00 Hz   |H| =  -72.23 dB   phase =  -171.9°   SNR x\/y =  49\/-30 dB   out DC =  1.715 V   ok\n 2\/51  f =     125.89 Hz   |H| =  -82.05 dB   phase =    -3.5°   SNR x\/y =  49\/-39 dB   out DC =  1.738 V   ok\n 3\/51  f =     158.49 Hz   |H| =  -80.21 dB   phase =   150.5°   SNR x\/y =  49\/-36 dB   out DC =  1.749 V   ok\n 4\/51  f =     199.53 Hz   |H| =  -82.70 dB   phase =    92.0°   SNR x\/y =  49\/-39 dB   out DC =  1.754 V   ok\n 5\/51  f =     251.19 Hz   |H| =  -83.61 dB   phase =   164.7°   SNR x\/y =  49\/-40 dB   out DC =  1.755 V   ok\n 6\/51  f =     316.23 Hz   |H| =  -80.64 dB   phase =    83.1°   SNR x\/y =  49\/-36 dB   out DC =  1.756 V   ok\n 7\/51  f =     398.11 Hz   |H| =  -74.15 dB   phase =    80.0°   SNR x\/y =  49\/-30 dB   out DC =  1.756 V   ok\n 8\/51  f =     501.19 Hz   |H| =  -74.85 dB   phase =    78.5°   SNR x\/y =  49\/-31 dB   out DC =  1.756 V   ok\n 9\/51  f =     630.96 Hz   |H| =  -72.96 dB   phase =    93.9°   SNR x\/y =  49\/-29 dB   out DC =  1.757 V   ok\n10\/51  f =     794.33 Hz   |H| =  -70.88 dB   phase =    96.3°   SNR x\/y =  49\/-27 dB   out DC =  1.756 V   ok\n11\/51  f =    1000.00 Hz   |H| =  -66.52 dB   phase =    83.2°   SNR x\/y =  49\/-22 dB   out DC =  1.757 V   ok\n12\/51  f =    1258.93 Hz   |H| =  -68.00 dB   phase =    84.3°   SNR x\/y =  49\/-24 dB   out DC =  1.757 V   ok\n13\/51  f =    1584.89 Hz   |H| =  -64.38 dB   phase =    68.5°   SNR x\/y =  49\/-20 dB   out DC =  1.758 V   ok\n14\/51  f =    1995.26 Hz   |H| =  -62.57 dB   phase =    62.0°   SNR x\/y =  49\/-19 dB   out DC =  1.757 V   ok\n15\/51  f =    2511.89 Hz   |H| =  -60.28 dB   phase =    63.7°   SNR x\/y =  49\/-16 dB   out DC =  1.757 V   ok\n16\/51  f =    3162.28 Hz   |H| =  -59.72 dB   phase =    60.0°   SNR x\/y =  49\/-16 dB   out DC =  1.758 V   ok\n17\/51  f =    3981.07 Hz   |H| =  -58.60 dB   phase =    52.4°   SNR x\/y =  49\/-15 dB   out DC =  1.757 V   ok\n18\/51  f =    5011.87 Hz   |H| =  -56.94 dB   phase =    50.8°   SNR x\/y =  49\/-13 dB   out DC =  1.757 V   ok\n19\/51  f =    6309.57 Hz   |H| =  -55.94 dB   phase =    44.5°   SNR x\/y =  49\/-12 dB   out DC =  1.757 V   ok\n20\/51  f =    7943.28 Hz   |H| =  -55.17 dB   phase =    39.5°   SNR x\/y =  49\/-11 dB   out DC =  1.757 V   ok\n21\/51  f =   10000.00 Hz   |H| =  -54.55 dB   phase =    36.2°   SNR x\/y =  49\/-10 dB   out DC =  1.756 V   ok\n22\/51  f =   12589.25 Hz   |H| =  -53.96 dB   phase =    30.6°   SNR x\/y =  49\/-10 dB   out DC =  1.756 V   ok\n23\/51  f =   15848.93 Hz   |H| =  -53.62 dB   phase =    30.1°   SNR x\/y =  49\/-10 dB   out DC =  1.757 V   ok\n24\/51  f =   19952.62 Hz   |H| =  -53.34 dB   phase =    28.7°   SNR x\/y =  49\/ -9 dB   out DC =  1.757 V   ok\n25\/51  f =   25118.86 Hz   |H| =  -53.19 dB   phase =    28.2°   SNR x\/y =  49\/-10 dB   out DC =  1.757 V   ok\n26\/51  f =   31622.78 Hz   |H| =  -52.47 dB   phase =    28.4°   SNR x\/y =  49\/ -8 dB   out DC =  1.757 V   ok\n27\/51  f =   39810.72 Hz   |H| =  -51.68 dB   phase =    28.5°   SNR x\/y =  49\/ -7 dB   out DC =  1.757 V   ok\n28\/51  f =   50118.72 Hz   |H| =  -50.75 dB   phase =    31.8°   SNR x\/y =  49\/ -7 dB   out DC =  1.757 V   ok\n29\/51  f =   63095.73 Hz   |H| =  -49.49 dB   phase =    33.9°   SNR x\/y =  49\/ -6 dB   out DC =  1.757 V   ok\n30\/51  f =   79432.82 Hz   |H| =  -47.73 dB   phase =    30.8°   SNR x\/y =  49\/ -4 dB   out DC =  1.757 V   ok\n31\/51  f =  100000.00 Hz   |H| =  -44.64 dB   phase =    25.4°   SNR x\/y =  49\/ -2 dB   out DC =  1.758 V   ok\n32\/51  f =  125892.54 Hz   |H| =  -38.11 dB   phase =   -17.2°   SNR x\/y =  49\/  7 dB   out DC =  1.757 V   ok\n33\/51  f =  158489.32 Hz   |H| =  -47.40 dB   phase =   -87.0°   SNR x\/y =  49\/ -2 dB   out DC =  1.756 V   ok\n34\/51  f =  199526.23 Hz   |H| =  -54.56 dB   phase =  -116.6°   SNR x\/y =  49\/ -9 dB   out DC =  1.754 V   ok\n35\/51  f =  251188.64 Hz   |H| =  -58.57 dB   phase =  -178.7°   SNR x\/y =  49\/-13 dB   out DC =  1.750 V   ok\n36\/51  f =  316227.77 Hz   |H| =  -55.19 dB   phase =   147.8°   SNR x\/y =  49\/-10 dB   out DC =  1.740 V   ok\n37\/51  f =  398107.17 Hz   |H| =  -42.78 dB   phase =   151.2°   SNR x\/y =  49\/  2 dB   out DC =  1.727 V   ok\n38\/51  f =  501187.23 Hz   |H| =  -40.08 dB   phase =   101.7°   SNR x\/y =  49\/  5 dB   out DC =  1.724 V   ok\n39\/51  f =  630957.34 Hz   |H| =  -38.68 dB   phase =   104.9°   SNR x\/y =  49\/  6 dB   out DC =  1.732 V   ok\n40\/51  f =  794328.23 Hz   |H| =  -36.21 dB   phase =    78.5°   SNR x\/y =  49\/  9 dB   out DC =  1.739 V   ok\n41\/51  f = 1000000.00 Hz   |H| =  -36.08 dB   phase =    71.5°   SNR x\/y =  49\/ 10 dB   out DC =  1.744 V   ok\n42\/51  f = 1258925.41 Hz   |H| =  -34.60 dB   phase =    68.6°   SNR x\/y =  49\/ 11 dB   out DC =  1.744 V   ok\n43\/51  f = 1584893.19 Hz   |H| =  -32.34 dB   phase =    64.3°   SNR x\/y =  49\/ 12 dB   out DC =  1.739 V   ok\n44\/51  f = 1995262.31 Hz   |H| =  -29.82 dB   phase =    57.5°   SNR x\/y =  49\/ 15 dB   out DC =  1.729 V   ok\n45\/51  f = 2511886.43 Hz   |H| =  -31.92 dB   phase =    25.6°   SNR x\/y =  49\/ 12 dB   out DC =  1.709 V   ok\n46\/51  f = 3162277.66 Hz   |H| =  -25.09 dB   phase =   -23.2°   SNR x\/y =  49\/  8 dB   out DC =  1.678 V   ok\n47\/51  f = 3981071.71 Hz   |H| =  -45.68 dB   phase =   109.1°   SNR x\/y =  49\/ -1 dB   out DC =  1.613 V   ok\n48\/51  f = 5011872.34 Hz   |H| =  -43.81 dB   phase =    96.1°   SNR x\/y =  49\/ -1 dB   out DC =  1.652 V   ok\n49\/51  f = 6309573.44 Hz   |H| =  -41.44 dB   phase =   141.8°   SNR x\/y =  48\/  4 dB   out DC =  1.705 V   ok\n50\/51  f = 7943282.35 Hz   |H| =  -27.73 dB   phase =   119.8°   SNR x\/y =  48\/ 17 dB   out DC =  1.740 V   ok\n51\/51  f = 10000000.00 Hz   |H| =  -21.59 dB   phase =    54.9°   SNR x\/y =  49\/ 25 dB   out DC =  1.760 V   ok\n","truncated":false}}
%---
%[output:1d0e5c6a]
%   data: {"dataType":"text","outputData":{"text":"Measurement took 36 s\n","truncated":false}}
%---
%[output:799419d7]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Frequency_Hz","Mag_dB","Phase_deg","MagUnc_dB","PhaseUnc_deg","SNRx_dB","SNRy_dB","OutDC_V","Cycles","Samples","SampleRate_Sa_s","Status"],"columns":12,"dataTypes":["double","double","double","double","double","double","double","double","double","double","double","string"],"header":"51×12 table","name":"results","rows":51,"type":"table","value":[["100","-72.2318","-171.9388","1.1047","7.7705","95.8876","17.3535","1.7147","19.9998","100000","5.0000e+05","\"ok\""],["125.8925","-82.0488","-3.4523","2.7765","21.5804","95.8515","8.4812","1.7382","25.1783","100000","5.0000e+05","\"ok\""],["158.4893","-80.2112","150.5422","2.0640","15.3690","95.8679","11.4296","1.7490","31.6975","100000","5.0000e+05","\"ok\""],["199.5262","-82.6992","91.9713","3.0101","23.7310","95.8249","7.6561","1.7536","39.9048","100000","5.0000e+05","\"ok\""],["251.1886","-83.6125","164.7025","3.1654","25.1926","95.8253","7.1370","1.7550","25.1186","100000","1.0000e+06","\"ok\""],["316.2278","-80.6359","83.0543","2.1771","16.3209","95.9249","10.9076","1.7558","31.6225","100000","1.0000e+06","\"ok\""],["398.1072","-74.1481","79.9765","1.1054","7.7761","95.8184","17.3472","1.7559","39.8103","100000","1.0000e+06","\"ok\""],["501.1872","-74.8518","78.5119","1.2927","9.1947","95.9199","15.8917","1.7563","25.0591","100000","2.0000e+06","\"ok\""],["630.9573","-72.9648","93.9282","0.9858","6.8862","95.8514","18.4029","1.7569","31.5476","100000","2.0000e+06","\"ok\""],["794.3282","-70.8788","96.2921","0.8104","5.6029","95.7694","20.1942","1.7564","39.7160","100000","2.0000e+06","\"ok\""],["1000","-66.5200","83.2350","0.4966","3.3716","95.9118","24.6058","1.7568","19.9998","100000","5.0000e+06","\"ok\""],["1.2589e+03","-67.9978","84.3105","0.5769","3.9346","95.8492","23.2645","1.7569","25.1783","100000","5.0000e+06","\"ok\""],["1.5849e+03","-64.3757","68.4990","0.3917","2.6430","95.9227","26.7206","1.7577","31.6975","100000","5.0000e+06","\"ok\""],["1.9953e+03","-62.5733","61.9966","0.3352","2.2547","95.9328","28.1008","1.7572","39.9048","100000","5.0000e+06","\"ok\""]]}}
%---
%[output:02248958]
%   data: {"dataType":"text","outputData":{"text":"Selected: 6 poles, 6 zeros, fit 80.26 % (best of all orders: 80.26 %)\n","truncated":false}}
%---
%[output:18c42549]
%   data: {"dataType":"text","outputData":{"text":"\nHs =\n \n  0.04477 s^6 + 4.155e05 s^5 + 9.025e13 s^4 + 1.738e20 s^3 + 3.918e28 s^2 - 1.678e34 s + 4.536e40\n  -----------------------------------------------------------------------------------------------\n      s^6 + 3.109e07 s^5 + 3.934e15 s^4 + 5.689e22 s^3 + 1.652e30 s^2 + 1.583e37 s + 3.571e43\n \nContinuous-time identified transfer function.\n\nParameterization:\n   Number of poles: 6   Number of zeros: 6\n   Number of free coefficients: 13\n   Use \"tfdata\", \"getpvec\", \"getcov\" for parameters and their uncertainties.\n\nStatus:                                              \nEstimated using TFEST on frequency response data \"G\".\nFit to estimation data: 80.26% (stability enforced)  \nFPE: 1.78e-05, MSE: 1.057e-05                        \n \n<a href=\"matlab:if exist('Hs','var'), if isa(Hs,'idtf'), disp(' '); disp(get(Hs)), else disp(' '); disp('Unable to display properties for variable Hs because it is no longer a\/an idtf object.');, end, else matlab.graphics.internal.getForDisplay('Hs'), end\">Model Properties<\/a>\n","truncated":false}}
%---
%[output:88501c4c]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Type","Value_rad_s","Frequency_Hz","Damping"],"columns":4,"dataTypes":["string","double","double","double"],"header":"12×4 table","name":"pzTable","rows":12,"type":"table","value":[["\"pole\"","-8.7702e+06 + 5.5994e+07i","9.0204e+06","0.1547"],["\"pole\"","-8.7702e+06 - 5.5994e+07i","9.0204e+06","0.1547"],["\"pole\"","-1.2087e+06 + 2.0740e+07i","3.3065e+06","0.0582"],["\"pole\"","-1.2087e+06 - 2.0740e+07i","3.3065e+06","0.0582"],["\"pole\"","-7.8550e+06 + 0.0000e+00i","1.2502e+06","1"],["\"pole\"","-3.2790e+06 + 0.0000e+00i","5.2187e+05","1"],["\"zero\"","-5.6264e+06 + 3.7263e+07i","5.9979e+06","0.1493"],["\"zero\"","-5.6264e+06 - 3.7263e+07i","5.9979e+06","0.1493"],["\"zero\"","7.6878e+05 + 2.4808e+07i","3.9502e+06","-0.0310"],["\"zero\"","7.6878e+05 - 2.4808e+07i","3.9502e+06","-0.0310"],["\"zero\"","2.1735e+05 + 1.0540e+06i","1.7128e+05","-0.2020"],["\"zero\"","2.1735e+05 - 1.0540e+06i","1.7128e+05","-0.2020"]]}}
%---
%[output:603812eb]
%   data: {"dataType":"text","outputData":{"text":"Saved C:\\Users\\Lab\\Desktop\\SubSensors\\measurements\\funcionTransferenciaEscalonadaTPU_20261214_153452.mat and .csv\n","truncated":false}}
%---
%[output:66046814]
%   data: {"dataType":"text","outputData":{"text":"Generator outputs and PSU outputs CH1-CH3 switched OFF\n","truncated":false}}
%---
