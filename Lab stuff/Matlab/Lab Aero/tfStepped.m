%[text] # Transfer Function with a Stepped Sine
%[text] The circuit (amplifiers and capacitors) is powered by the Siglent SPD3303C in series mode, 10 V per channel for 20 V in total. Instead of a continuous sweep, the SDG1022X Plus outputs a sine that steps through log-spaced frequencies from 10 Hz to 1 MHz and stays at each one for a while. At every step the SDS812X HD records the generator signal on CH1 (input $x$) and the circuit output on CH2 (output $y$). Each step gives one point of the frequency response with a much higher SNR than the single sweep, for three reasons:
%[text] - each capture holds about `nCycles` periods of one frequency, and the estimate only keeps the component at exactly that frequency (lock-in style), so the noise at all other frequencies is rejected;
%[text] - the circuit is in steady state at each frequency: the script waits `settleCycles` periods after every frequency change. \
%[text] Both channels stay at a fixed `vDiv` (200 mV/div, ±0.8 V on screen, centred on 0 V) for the whole measurement, so the amplitude is never affected by clipping or by changes of scale. A step is flagged if a trace goes beyond the screen.
%[text] The points are then interpolated in two ways: a smooth curve through the points (`pchip`), and a transfer function $H(s)$ fitted with `tfest` (System Identification Toolbox).
%[text:tableOfContents]{"heading":"Contents"}
%%
%[text] ## Parameters
psuVoltage      = 10;      % V per channel (series mode: 2 x 10 V = 20 V)
psuCurrent      = 0.2;     % A, current limit per channel
genVpp          = 1;       % V peak-to-peak of the sine (open-circuit, LOAD HZ), same at every frequency
fStart          = 1;      % Hz, first frequency
fStop           = 1e6;     % Hz, last frequency
pointsPerDecade = 10;      % log-spaced frequencies per decade (10 Hz to 1 MHz: 51 points)
nCycles         = 20;      % minimum number of periods in each capture
settleCycles    = 10;      % periods to wait after each frequency change (at least minSettle)
minSettle       = 0.3;     % s, minimum wait after each frequency change
scopeDepth      = "100k";  % points per channel and capture (more points = less noise in the estimate)
vDiv            = 0.5;     % V/div of CH1 and CH2, fixed for the whole run (±0.8 V on screen, centred on 0 V)
maxPoles        = 6;       % highest number of poles tried by tfest
turnOffAtEnd    = true;    % switch the generator and the PSU off at the end
outFolder       = fullfile(pwd, "measurements");
%%
%[text] ## Connect to the instruments
%[text] `connectLab` is in the main MATLAB folder (`userpath`); it is added to the path only if MATLAB cannot find it. It reuses connections that are already open.
if isempty(which("connectLab"))
    addpath(userpath);
end
lab = connectLab(); %[output:8d2955dc]
psu = lab.psu;
awg = lab.awg;
sc  = lab.scope;
%%
%[text] ## Power the circuit (PSU in series mode)
%[text] The generator output is switched off first, so no signal reaches the circuit before it is powered. `OUTPut:TRACk 1` puts the SPD3303C in series mode; both channels are set to `psuVoltage` with the current limit `psuCurrent`. After the outputs are on, the voltage and current of both channels are read back.
writeline(awg, "C1:OUTP OFF");
psuSetup = ["OUTPut:TRACk 1", ...
    "CH1:CURRent " + psuCurrent, "CH2:CURRent " + psuCurrent, ...
    "CH1:VOLTage " + psuVoltage, "CH2:VOLTage " + psuVoltage, ...
    "OUTPut CH1,ON", "OUTPut CH2,ON"];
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
psuReadback = table(["CH1"; "CH2"], psuRead(:, 1), psuRead(:, 2), VariableNames=["Channel", "Voltage_V", "Current_A"]) %[output:110723ac]
%%
%[text] ## Generator: fixed sine at the first frequency
%[text] The sweep function is switched off; the generator outputs a plain sine of `genVpp` peak-to-peak with no offset, and only its frequency is changed from then on.
freqs = logspace(log10(fStart), log10(fStop), round(pointsPerDecade*log10(fStop/fStart)) + 1)';
nF = numel(freqs);
writeline(awg, "C1:SWWV STATE,OFF");
writeline(awg, "C1:OUTP LOAD,HZ");
writeline(awg, "C1:BSWV WVTP,SINE,FRQ," + sprintf("%.6g", freqs(1)) + ",AMP," + genVpp + ",OFST,0,PHSE,0");
writeline(awg, "C1:OUTP ON");
awgSettings = strtrim(writeread(awg, "C1:BSWV?")) %[output:34e7f91f]
%%
%[text] ## Oscilloscope: base settings
%[text] Both channels DC-coupled at `vDiv` with no offset; these vertical settings are not changed again during the run. Trigger on CH1 rising through 0 V. The memory depth is `scopeDepth`; at the highest frequencies the scope may use fewer points, limited by its maximum sample rate.
scopeSetup = [":TIMebase:DELay 0", ":ACQuire:MDEPth " + scopeDepth, ...
    ":TRIGger:TYPE EDGE", ":TRIGger:EDGE:SOURce C1", ":TRIGger:EDGE:SLOPe RISing", ":TRIGger:EDGE:LEVel 0", ...
    ":CHANnel1:SWITch ON", ":CHANnel1:COUPling DC", ":CHANnel1:SCALe " + vDiv, ":CHANnel1:OFFSet 0", ...
    ":CHANnel2:SWITch ON", ":CHANnel2:COUPling DC", ":CHANnel2:SCALe " + vDiv, ":CHANnel2:OFFSet 0"];
for cmd = scopeSetup
    writeline(sc, cmd);
end
pause(0.5)
disp("CH1: " + strtrim(writeread(sc, ":CHANnel1:SCALe?")) + " V/div, CH2: " + ... %[output:group:9cda5894] %[output:6b0fdf65]
    strtrim(writeread(sc, ":CHANnel2:SCALe?")) + " V/div") %[output:group:9cda5894] %[output:6b0fdf65]
%%
%[text] ## Stepped-sine measurement
%[text] For each frequency $f$ the script:
%[text] 1. sets the generator frequency and a timebase whose 10 divisions hold at least `nCycles` periods, then waits `settleCycles` periods;
%[text] 2. captures CH1 and CH2 in one acquisition;
%[text] 3. fits $v(t) = A\\cos(2\\pi f t) + B\\sin(2\\pi f t) + C$ to each channel by least squares. The phasor $V = A - jB$ is the amplitude and phase of the component at exactly $f$;
%[text] 4. flags the step as clipped if a trace reaches the edge of the screen (±4 divisions); the vertical scale is never changed. \
%[text] The response at that frequency is $H(f) = Y/X$. The fit residual $\\sigma$ (noise plus harmonics) gives the uncertainty of each phasor, $\\sigma\_V \\approx \\sigma\\sqrt{2/N}$ for $N$ samples, and from it the SNR of each channel and the uncertainty of $H$.
p = struct("nCycles", nCycles, "settleCycles", settleCycles, "minSettle", minSettle, "vDiv", vDiv, ...
    "tSteps", reshape([1; 2; 5]*10.^(-9:1), 1, []));
[Px, Py, sX, sY, nPts, fsUsed, cycles] = deal(nan(nF, 1));
status = strings(nF, 1);
tStartRun = tic;
for k = 1:nF %[output:group:6019fe1d]
    try
        r = measureStep(awg, sc, freqs(k), p);
        Px(k) = r.Px;  Py(k) = r.Py;  sX(k) = r.sX;  sY(k) = r.sY;
        nPts(k) = r.N;  fsUsed(k) = r.fs;  cycles(k) = r.cycles;
        status(k) = r.status;
    catch err
        status(k) = "error: " + err.message;
    end
    Hk = Py(k)/Px(k);
    disp(sprintf("%2d/%d  f = %10.2f Hz   |H| = %7.2f dB   phase = %7.1f°   SNR x/y = %3.0f/%3.0f dB   %s", ... %[output:33d21f3c]
        k, nF, freqs(k), 20*log10(abs(Hk)), angle(Hk)*180/pi, ... %[output:33d21f3c]
        20*log10(abs(Px(k))/sX(k)), 20*log10(abs(Py(k))/sY(k)), status(k))) %#ok<DSPSP> %[output:33d21f3c]
end %[output:group:6019fe1d]
writeline(sc, ":TRIGger:MODE AUTO");
disp(sprintf("Measurement took %.0f s", toc(tStartRun))) %#ok<DSPSP> %[output:82312716]
%%
%[text] ## Frequency response at the measured points
%[text] Magnitude in dB and phase in degrees (unwrapped across the points), with their uncertainties from the fit residuals. `SNRx_dB` and `SNRy_dB` are the signal-to-noise ratios of the input and output phasors.
H = Py./Px;
valid = isfinite(H);
relX = sX.*sqrt(2./nPts)./abs(Px);
relY = sY.*sqrt(2./nPts)./abs(Py);
relH = sqrt(relX.^2 + relY.^2);            % relative uncertainty of H
magdB = 20*log10(abs(H));
phDeg = nan(nF, 1);
phDeg(valid) = unwrap(angle(H(valid)))*180/pi;
results = table(freqs, magdB, phDeg, 20*log10(1 + relH), relH*180/pi, ... %[output:group:48a57f1b] %[output:98d5c9ed]
    -20*log10(relX), -20*log10(relY), cycles, nPts, fsUsed, status, ... %[output:98d5c9ed]
    VariableNames=["Frequency_Hz", "Mag_dB", "Phase_deg", "MagUnc_dB", "PhaseUnc_deg", ... %[output:98d5c9ed]
    "SNRx_dB", "SNRy_dB", "Cycles", "Samples", "SampleRate_Sa_s", "Status"]) %[output:group:48a57f1b] %[output:98d5c9ed]
%%
%[text] ## Interpolation between the points (pchip)
%[text] Shape-preserving cubic interpolation (`pchip`) of the magnitude in dB and of the unwrapped phase, against $\\log\_{10} f$. `Hinterp(f)` returns the interpolated complex response at any frequency in the measured range.
fv = freqs(valid);
fFine = logspace(log10(min(fv)), log10(max(fv)), 2000)';
magFine = pchip(log10(fv), magdB(valid), log10(fFine));
phFine = pchip(log10(fv), phDeg(valid), log10(fFine));
Hinterp = @(ff) 10.^(pchip(log10(fv), magdB(valid), log10(ff))/20) ...
    .*exp(1i*pchip(log10(fv), phDeg(valid), log10(ff))*pi/180);
tl = tiledlayout(2, 1, TileSpacing="compact"); %[output:8d600adf]
ax1 = nexttile; %[output:8d600adf]
errorbar(fv, magdB(valid), 20*log10(1 + relH(valid)), "o", MarkerSize=4) %[output:8d600adf]
hold on %[output:8d600adf]
plot(fFine, magFine, "-", LineWidth=1.2) %[output:8d600adf]
hold off %[output:8d600adf]
set(ax1, "XScale", "log") %[output:8d600adf]
grid on %[output:8d600adf]
ylabel("|H| (dB)") %[output:8d600adf]
legend(["Measured points", "pchip interpolation"], Location="best") %[output:8d600adf]
title("Stepped-sine frequency response, " + nnz(valid) + " points") %[output:8d600adf]
ax2 = nexttile; %[output:8d600adf]
errorbar(fv, phDeg(valid), relH(valid)*180/pi, "o", MarkerSize=4) %[output:8d600adf]
hold on %[output:8d600adf]
plot(fFine, phFine, "-", LineWidth=1.2) %[output:8d600adf]
hold off %[output:8d600adf]
set(ax2, "XScale", "log") %[output:8d600adf]
grid on %[output:8d600adf]
ylabel("Phase (°)") %[output:8d600adf]
xlabel(tl, "Frequency (Hz)") %[output:8d600adf]
linkaxes([ax1 ax2], "x") %[output:8d600adf]
xlim(ax1, [min(fv) max(fv)]) %[output:8d600adf]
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
disp(sprintf("Selected: %d poles, %d zeros, fit %.2f %% (best of all orders: %.2f %%)", ... %[output:group:3e0220cb] %[output:462856a8]
    orders(iSel, 1), orders(iSel, 2), orders(iSel, 3), best)) %#ok<DSPSP> %[output:group:3e0220cb] %[output:462856a8]
Hs %[output:89b3ca76]
%[text] Poles and zeros of $H(s)$ as natural frequencies in Hz with their damping ratio (damping 1 = real pole or zero; NaN for a zero at the origin):
pz = [pole(Hs); zero(Hs)];
pzTable = table([repmat("pole", numel(pole(Hs)), 1); repmat("zero", numel(zero(Hs)), 1)], pz, ... %[output:group:52c5340b] %[output:3dde9253]
    abs(pz)/(2*pi), -real(pz)./abs(pz), VariableNames=["Type", "Value_rad_s", "Frequency_Hz", "Damping"]) %[output:group:52c5340b] %[output:3dde9253]
%%
%[text] ## Comparison
%[text] Measured points, `pchip` interpolation and the `tfest` model. If a continuous-sweep result from `funcionTransferencia.m` exists in `outFolder`, the most recent one is drawn in grey for comparison. The model phase is shifted by whole turns to line up with the measured phase at the lowest frequency.
Hmod = squeeze(freqresp(Hs, 2*pi*fFine));
phMod = unwrap(angle(Hmod))*180/pi;
phMod = phMod - 360*round((phMod(1) - phFine(1))/360);
sweepFiles = dir(fullfile(outFolder, "funcionTransferencia_*.csv"));
tl = tiledlayout(2, 1, TileSpacing="compact"); %[output:02eeed41]
ax1 = nexttile; %[output:02eeed41]
hold on %[output:02eeed41]
if ~isempty(sweepFiles)
    [~, iNew] = max([sweepFiles.datenum]);
    sweep = readtable(fullfile(outFolder, sweepFiles(iNew).name));
    plot(sweep.Frequency_Hz, sweep.FFT_dB, Color=[0.7 0.7 0.7], LineWidth=1, DisplayName="Continuous sweep (FFT ratio)") %[output:02eeed41]
end
plot(fv, magdB(valid), "o", MarkerSize=4, DisplayName="Stepped sine") %[output:02eeed41]
plot(fFine, magFine, "-", DisplayName="pchip") %[output:02eeed41]
plot(fFine, 20*log10(abs(Hmod)), "--", LineWidth=1.5, ... %[output:02eeed41]
    DisplayName=sprintf("tfest: %d poles, %d zeros", orders(iSel, 1), orders(iSel, 2))) %[output:02eeed41]
hold off %[output:02eeed41]
set(ax1, "XScale", "log") %[output:02eeed41]
grid on %[output:02eeed41]
box on %[output:02eeed41]
ylabel("|H| (dB)") %[output:02eeed41]
legend(Location="best") %[output:02eeed41]
title("Stepped sine: points, interpolation and model") %[output:02eeed41]
ax2 = nexttile; %[output:02eeed41]
hold on %[output:02eeed41]
if ~isempty(sweepFiles)
    fRef = max(min(fv), min(sweep.Frequency_Hz));   % a frequency covered by both measurements
    phSweep = sweep.FFT_deg - 360*round((interp1(sweep.Frequency_Hz, sweep.FFT_deg, fRef) ...
        - interp1(fv, phDeg(valid), fRef))/360);
    plot(sweep.Frequency_Hz, phSweep, Color=[0.7 0.7 0.7], LineWidth=1) %[output:02eeed41]
end
plot(fv, phDeg(valid), "o", MarkerSize=4) %[output:02eeed41]
plot(fFine, phFine, "-") %[output:02eeed41]
plot(fFine, phMod, "--", LineWidth=1.5) %[output:02eeed41]
hold off %[output:02eeed41]
set(ax2, "XScale", "log") %[output:02eeed41]
grid on %[output:02eeed41]
box on %[output:02eeed41]
ylabel("Phase (°)") %[output:02eeed41]
xlabel(tl, "Frequency (Hz)") %[output:02eeed41]
linkaxes([ax1 ax2], "x") %[output:02eeed41]
xlim(ax1, [min(fv) max(fv)]) %[output:02eeed41]
%%
%[text] ## Save the data
%[text] The `.mat` file holds the point table, the phasors, the interpolation, the model $H(s)$, the order search and the settings. The `.csv` file holds the point table.
if ~isfolder(outFolder)
    mkdir(outFolder);
end
stamp = string(datetime("now", Format="yyyyMMdd_HHmmss"));
info = struct("psuVoltage", psuVoltage, "psuCurrent", psuCurrent, "psuReadback", psuReadback, ...
    "genVpp", genVpp, "fStart", fStart, "fStop", fStop, "pointsPerDecade", pointsPerDecade, ...
    "nCycles", nCycles, "settleCycles", settleCycles, "minSettle", minSettle, "vDiv", vDiv, "scopeDepth", scopeDepth, ...
    "awgSettings", awgSettings);
interpolation = table(fFine, magFine, phFine, 20*log10(abs(Hmod)), phMod, ...
    VariableNames=["Frequency_Hz", "pchip_dB", "pchip_deg", "model_dB", "model_deg"]);
base = fullfile(outFolder, "funcionTransferenciaEscalonada_" + stamp);
save(base + ".mat", "results", "Px", "Py", "interpolation", "Hs", "orderTable", "pzTable", "info");
writetable(results, base + ".csv");
disp("Saved " + base + ".mat and .csv") %[output:51e67af5]
%%
%[text] ## Switch everything off
%[text] Runs only if `turnOffAtEnd` is true. The signal is removed before the power, the reverse of the start-up order. The PSU stays in series mode. The connections stay open in `lab`.
if turnOffAtEnd %[output:group:76e9b2d6]
    writeline(awg, "C1:OUTP OFF");
    pause(0.2)
    writeline(psu, "OUTPut CH2,OFF"); pause(0.15)
    writeline(psu, "OUTPut CH1,OFF"); pause(0.15)
    disp("Generator output and PSU outputs switched OFF") %[output:6e189ea8]
end %[output:group:76e9b2d6]
%%
%[text] ## Local functions
function r = measureStep(awg, sc, f, p)
%MEASURESTEP One stepped-sine point: set f, wait, capture and fit both channels.
%   The vertical scale is fixed (p.vDiv, no offset); a channel whose trace reaches the edge of
%   the screen (±4 div) is reported as clipped in r.status.
    writeline(awg, "C1:BSWV FRQ," + sprintf("%.6g", f));
    tDiv = p.tSteps(find(10*p.tSteps >= p.nCycles/f, 1));
    writeline(sc, ":TIMebase:SCALe " + sprintf("%g", tDiv));
    pause(max(p.settleCycles/f, p.minSettle))
    [t, x, y] = captureBoth(sc, 10*tDiv);
    [r.Px, ~, r.sX] = sineFit(t, x, f);
    [r.Py, ~, r.sY] = sineFit(t, y, f);
    clipped = ["CH1", "CH2"];
    clipped = clipped([max(abs(x)), max(abs(y))] >= 3.98*p.vDiv);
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
            error("captureBoth:noTrigger", "Scope did not trigger. Check that the generator signal reaches CH1.");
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
%[output:8d2955dc]
%   data: {"dataType":"text","outputData":{"text":"dmm    OK   Rigol Technologies,DM858,DM8A280400267,00.01.00.00.22\nawg    OK   Siglent Technologies,SDG1022X Plus,SDG1PA0C900951,V1P.1.1.1.42R2\nscope  OK   Siglent Technologies,SDS812X HD,SDS08A0X904829,4.8.12.1.1.6.5\npsu    OK   Siglent Technologies,SPD3303C,SPD3EGGQ901407,1.02.01.02.03,V2.0\n","truncated":false}}
%---
%[output:110723ac]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Channel","Voltage_V","Current_A"],"columns":3,"dataTypes":["string","double","double"],"header":"2×3 table","name":"psuReadback","rows":2,"type":"table","value":[["\"CH1\"","9.9900","0.0100"],["\"CH2\"","10.0100","0"]]}}
%---
%[output:34e7f91f]
%   data: {"dataType":"textualVariable","outputData":{"name":"awgSettings","value":"\"C1:BSWV WVTP,SINE,FRQ,1HZ,PERI,1S,AMP,1V,AMPVRMS,0.3535Vrms,AMPDBM,0dBm,MAX_OUTPUT_AMP,20V,OFST,0V,HLEV,0.5V,LLEV,-0.5V,PHSE,0,DLY,0S\""}}
%---
%[output:6b0fdf65]
%   data: {"dataType":"text","outputData":{"text":"CH1: 5.00E-01 V\/div, CH2: 5.00E-01 V\/div\n","truncated":false}}
%---
%[output:33d21f3c]
%   data: {"dataType":"text","outputData":{"text":" 1\/61  f =       1.00 Hz   |H| =  -14.79 dB   phase =  -116.0°   SNR x\/y =  44\/-22 dB   clipped CH2\n 2\/61  f =       1.26 Hz   |H| =   -5.07 dB   phase =   177.0°   SNR x\/y =  44\/-12 dB   clipped CH2\n 3\/61  f =       1.58 Hz   |H| =  -29.84 dB   phase =     0.8°   SNR x\/y =  45\/-37 dB   clipped CH2\n 4\/61  f =       2.00 Hz   |H| =  -37.65 dB   phase =    -6.6°   SNR x\/y =  45\/-45 dB   clipped CH2\n 5\/61  f =       2.51 Hz   |H| =  -21.54 dB   phase =   122.3°   SNR x\/y =  45\/-29 dB   clipped CH2\n 6\/61  f =       3.16 Hz   |H| =  -24.31 dB   phase =   132.1°   SNR x\/y =  45\/-32 dB   clipped CH2\n 7\/61  f =       3.98 Hz   |H| =  -21.12 dB   phase =  -121.4°   SNR x\/y =  44\/-29 dB   clipped CH2\n 8\/61  f =       5.01 Hz   |H| =  -12.25 dB   phase =   -93.0°   SNR x\/y =  45\/-20 dB   clipped CH2\n 9\/61  f =       6.31 Hz   |H| =  -29.04 dB   phase =   -24.1°   SNR x\/y =  45\/-37 dB   clipped CH2\n10\/61  f =       7.94 Hz   |H| =  -22.31 dB   phase =   -87.8°   SNR x\/y =  45\/-30 dB   clipped CH2\n11\/61  f =      10.00 Hz   |H| =  -35.24 dB   phase =    38.6°   SNR x\/y =  45\/-43 dB   clipped CH2\n12\/61  f =      12.59 Hz   |H| =  -24.29 dB   phase =    34.1°   SNR x\/y =  45\/-33 dB   clipped CH2\n13\/61  f =      15.85 Hz   |H| =  -27.05 dB   phase =   -37.1°   SNR x\/y =  45\/-35 dB   clipped CH2\n14\/61  f =      19.95 Hz   |H| =  -25.29 dB   phase =    34.0°   SNR x\/y =  45\/-33 dB   clipped CH2\n15\/61  f =      25.12 Hz   |H| =  -17.59 dB   phase =     4.1°   SNR x\/y =  45\/-27 dB   clipped CH2\n16\/61  f =      31.62 Hz   |H| =  -22.28 dB   phase =   -73.4°   SNR x\/y =  45\/-31 dB   clipped CH2\n17\/61  f =      39.81 Hz   |H| =  -32.08 dB   phase =   102.8°   SNR x\/y =  45\/-40 dB   clipped CH2\n18\/61  f =      50.12 Hz   |H| =  -53.52 dB   phase =  -137.9°   SNR x\/y =  45\/-12 dB   ok\n19\/61  f =      63.10 Hz   |H| =  -22.16 dB   phase =  -139.3°   SNR x\/y =  45\/-31 dB   clipped CH2\n20\/61  f =      79.43 Hz   |H| =  -82.68 dB   phase =  -136.8°   SNR x\/y =  45\/-41 dB   ok\n21\/61  f =     100.00 Hz   |H| =  -57.38 dB   phase =   -32.2°   SNR x\/y =  45\/-16 dB   ok\n22\/61  f =     125.89 Hz   |H| =  -76.30 dB   phase =    21.5°   SNR x\/y =  45\/-34 dB   ok\n23\/61  f =     158.49 Hz   |H| =  -76.53 dB   phase =    39.0°   SNR x\/y =  45\/-34 dB   ok\n24\/61  f =     199.53 Hz   |H| =  -67.31 dB   phase =  -149.9°   SNR x\/y =  45\/-25 dB   ok\n25\/61  f =     251.19 Hz   |H| =  -73.65 dB   phase =   122.9°   SNR x\/y =  45\/-32 dB   ok\n26\/61  f =     316.23 Hz   |H| =  -74.24 dB   phase =    82.7°   SNR x\/y =  45\/-32 dB   ok\n27\/61  f =     398.11 Hz   |H| = -289.05 dB   phase =    90.3°   SNR x\/y =  45\/  3 dB   clipped CH2\n28\/61  f =     501.19 Hz   |H| =  -70.03 dB   phase =    25.0°   SNR x\/y =  44\/-28 dB   ok\n29\/61  f =     630.96 Hz   |H| =  -74.30 dB   phase =    36.1°   SNR x\/y =  44\/-33 dB   ok\n30\/61  f =     794.33 Hz   |H| = -293.90 dB   phase =   -91.9°   SNR x\/y =  44\/  2 dB   clipped CH2\n31\/61  f =    1000.00 Hz   |H| =  -68.74 dB   phase =    60.5°   SNR x\/y =  44\/-27 dB   ok\n32\/61  f =    1258.93 Hz   |H| =  -65.45 dB   phase =    54.5°   SNR x\/y =  44\/-24 dB   ok\n33\/61  f =    1584.89 Hz   |H| =  -63.43 dB   phase =    62.4°   SNR x\/y =  43\/-22 dB   ok\n34\/61  f =    1995.26 Hz   |H| =  -67.66 dB   phase =    42.7°   SNR x\/y =  42\/-26 dB   ok\n35\/61  f =    2511.89 Hz   |H| = -289.51 dB   phase =  -100.1°   SNR x\/y =  42\/  3 dB   clipped CH2\n36\/61  f =    3162.28 Hz   |H| =  -63.18 dB   phase =    72.7°   SNR x\/y =  41\/-22 dB   ok\n37\/61  f =    3981.07 Hz   |H| =  -63.71 dB   phase =    85.3°   SNR x\/y =  40\/-23 dB   ok\n38\/61  f =    5011.87 Hz   |H| = -297.35 dB   phase =    90.2°   SNR x\/y =  39\/  1 dB   clipped CH2\n39\/61  f =    6309.57 Hz   |H| =  -60.55 dB   phase =    77.7°   SNR x\/y =  38\/-21 dB   ok\n40\/61  f =    7943.28 Hz   |H| =  -56.57 dB   phase =    89.3°   SNR x\/y =  37\/-19 dB   ok\n41\/61  f =   10000.00 Hz   |H| =  -54.65 dB   phase =    86.7°   SNR x\/y =  37\/-18 dB   ok\n42\/61  f =   12589.25 Hz   |H| =  -53.19 dB   phase =    82.2°   SNR x\/y =  36\/-17 dB   ok\n43\/61  f =   15848.93 Hz   |H| = -295.12 dB   phase =  -125.8°   SNR x\/y =  36\/ -0 dB   clipped CH2\n44\/61  f =   19952.62 Hz   |H| =  -48.52 dB   phase =    85.4°   SNR x\/y =  35\/-16 dB   ok\n45\/61  f =   25118.86 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n46\/61  f =   31622.78 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n47\/61  f =   39810.72 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n48\/61  f =   50118.72 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n49\/61  f =   63095.73 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n50\/61  f =   79432.82 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n51\/61  f =  100000.00 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n52\/61  f =  125892.54 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n53\/61  f =  158489.32 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n54\/61  f =  199526.23 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n55\/61  f =  251188.64 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n56\/61  f =  316227.77 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n57\/61  f =  398107.17 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n58\/61  f =  501187.23 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n59\/61  f =  630957.34 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n60\/61  f =  794328.23 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n61\/61  f = 1000000.00 Hz   |H| =     NaN dB   phase =     NaN°   SNR x\/y = NaN\/NaN dB   error: Scope did not trigger. Check that the generator signal reaches CH1.\n","truncated":false}}
%---
%[output:82312716]
%   data: {"dataType":"text","outputData":{"text":"Measurement took 273 s\n","truncated":false}}
%---
%[output:98d5c9ed]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Frequency_Hz","Mag_dB","Phase_deg","MagUnc_dB","PhaseUnc_deg","SNRx_dB","SNRy_dB","Cycles","Samples","SampleRate_Sa_s","Status"],"columns":11,"dataTypes":["double","double","double","double","double","double","double","double","double","double","string"],"header":"61×11 table","name":"results","rows":61,"type":"table","value":[["1","-14.7883","-116.0155","0.4859","3.2968","90.4975","24.8007","19.9998","100000","5.0000e+03","\"clipped CH2\""],["1.2589","-5.0741","-183.0132","0.1597","1.0634","91.1475","34.6287","25.1783","100000","5.0000e+03","\"clipped CH2\""],["1.5849","-29.8364","-359.2371","2.4703","18.8483","91.6400","9.6570","31.6975","100000","5.0000e+03","\"clipped CH2\""],["1.9953","-37.6500","-366.6015","5.2173","47.1736","91.6058","1.6885","39.9048","100000","5.0000e+03","\"clipped CH2\""],["2.5119","-21.5392","-237.6776","1.0347","7.2484","91.6114","17.9576","25.1186","100000","1.0000e+04","\"clipped CH2\""],["3.1623","-24.3147","-227.9063","1.4530","10.4328","91.7767","14.7945","31.6225","100000","1.0000e+04","\"clipped CH2\""],["3.9811","-21.1165","-121.4297","0.9933","6.9414","91.4022","18.3335","39.8103","100000","1.0000e+04","\"clipped CH2\""],["5.0119","-12.2541","-93.0441","0.3593","2.4200","91.7558","27.4863","25.0591","100000","2.0000e+04","\"clipped CH2\""],["6.3096","-29.0394","-24.0778","2.3566","17.8580","91.7343","10.1258","31.5476","100000","2.0000e+04","\"clipped CH2\""],["7.9433","-22.3129","-87.7705","1.2092","8.5583","91.6088","16.5147","39.7160","100000","2.0000e+04","\"clipped CH2\""],["10","-35.2431","38.6347","4.2417","36.0744","91.9533","4.0185","19.9998","100000","5.0000e+04","\"clipped CH2\""],["12.5893","-24.2886","34.0550","1.5417","11.1277","91.8127","14.2343","25.1783","100000","5.0000e+04","\"clipped CH2\""],["15.8489","-27.0480","-37.0878","1.9231","14.1996","91.8328","12.1169","31.6975","100000","5.0000e+04","\"clipped CH2\""],["19.9526","-25.2854","34.0448","1.6014","11.6002","91.8468","13.8732","39.9048","100000","5.0000e+04","\"clipped CH2\""]]}}
%---
%[output:8d600adf]
%   data: {"dataType":"image","outputData":{"dataUri":"data:image\/png;base64,iVBORw0KGgoAAAANSUhEUgAAAREAAACkCAYAAACw5Br8AAAAAXNSR0IArs4c6QAAIABJREFUeF7tfQucTVX7\/0MjdxlmmBm3QZH0S0gkoouQ6M37U0Yql6RS+SMhkoqE8EeqIZTk0rwvvVRedBnlWi6plLtxm8GMJvfByO\/zXadnt2bN3ufsfc4+M+fMrP35+Jhzzrp+11rf\/aznedazily5cuUK6UcjoBHQCPiJQBFNIn4ip7NpBDQCAgFNInoiaAQ0AgEhoEkkIPh0Zo2ARkCTiJ4DGgGNQEAIaBIJCD6dWSOgEdAkoueARkAjEBACmkQCgk9n1ghoBDSJ6DmgEdAIBISAJpGA4NOZNQIaAU0ieg5oBDQCASGgSSQg+HRmjYBGQJOIngMaAY1AQAjkKYksWrSIhg0bJhocFxdHc+bMoeuuu0583rBhAx04cIAefvjhgDoUaGa0o1u3bjR\/\/nxq1qyZ7eLGjRsn+jBr1iyqUKGC7XxWCc+fP09Dhw6lZcuW5cIq4MJ1ASGBAOYMxldeB2jY7t27qWfPntSxY0caMmSIK23l+YTC3nzzTSpZsqTXcp2sxzwjEQbmrbfeojp16lDv3r2pevXqokOHDx8WoD333HNhSyKujLRUSDAmkttt1OX5jwCPL0pQSQTkkpiYSH379nWNRJy0lNtmdz3mGYnwG14F5vfffxeEsm3bNtFP\/P78888bb2F8N3bsWEEu3LnWrVtTcnIypaamCrYGEeHBm\/vUqVPi79WrV+d4g8tvdrlM\/C1LSKgfA2glichpGzRoYEgesiSya9cuIc28\/PLL4ne0k\/vAUhd+xyOXwQOtYoI+VqpUiTZt2iSIF28vtI\/JmLGT22zVJ9QhS1pIN23aNGMi8zipbeP+3X333TRp0iRTSZL7xFLmli1bcpRtNTnVcW3cuDGNHDmSXnvtNdFXb+Ml4yfPMYwhzyd+m3M9GA88jBd\/37VrV\/rqq6\/EXJTnqVU+de7wXPT1lvcmZcr4m5GItzXA9TIJoX3q+mBJZOrUqUJyVsezYsWKudYj8DMrk+vLcxKRO8aNUCeX2YLEgKODkFgwyUAcGGxMXCzQTp06CRLZvHmzWBAMBks7DBoWNS9yuUwWHRksMxKR29mmTRsBNrY8DDJvZ7h8ngRyf06cOGFIXdxmHlh58qmSiNouVTxdunSpsWBRnizZyXm9kYicT20b8GNyZfLivstSJhY1xgHPE088QU8\/\/bQhYaqExaTJ+XlcgYOvOYC3pDoG6ouKiVQeZ367ym3hfnP9MpZVq1Y1+oM5ZzWPVEy4b2b\/o+6FCxeKBYz\/WRLhlwe+B5kxvnIZKlbyGsCLVsYN+XiO8otZJhFf48lYyVt8XoOylJJnJILGy2xm9iYwmxgMLN4SjRo1yrE45IXEby55QfJEmTJlCo0ePdoYFLlMpDd7E3sjEVWy4L6pJMLShzxh1bczTyhVl2JGIrLORSVeeSFDt2TVJ28k4q1tM2fONPbv6sLCosNiUPsgj88rr7xCr776qlgP6p5c7QuPDy8iszlgNgaqPksuJz4+Pgcm8m+dO3fOoYOQy2FShESkShqqHgyf0S5vOgdvc4\/nArb8L7zwglcS4UUsY\/ziiy\/Ss88+myMfz713332X3n\/\/fQN\/kCHrY9TxVNULsnRkti7ylETQAzNxWX47M1GwyMksjLc6D7YZgN5IBGIxfjcrU51cvhSrKhEyUVi9ObEQZBJZvHixeKPLj6pkxm++SETGUS4L7UlJScmhsJMJxhuJeGsbfmMSg6TA0ob6dlaVyrwwIK1hYZjts60I0Wy8VNEa\/eEx8EYiPPeY6MxIxOzNi\/FTsQaZqNstHgOz7ak8PjLRmEmPss7QmyRitgZUyQ\/1eiMRq\/FUSURVBcgCAP7OcxJhQGXNNIuTZpKImSjnlERUSUQuUxZ55QkDxuUFh\/\/VtxBPLCYAeZHJ2yWVRNS3fQ42kT74IhFvyi8rPYfcJ36jeJOS1MlvNenkxcDWNs4r98PMEiETJo+rKolYYaSOAV5Gsr7HqSRiRSJcv6yrYrJ2YpFTdV1cLuYQtiKTJ0\/O1VVVL6KOeyCSiF0SMVsvMlnmGYmo5iwrPYG6rzPTX0RHRwvRmX+TdSKq0tFNnYj6ppP7AHFf3c6YLVSZMJ3qROQJa1cnwnUwLvKeVtUjeWubrAtQJRH1zSXjwmnNtgMq0chSipVkp0pSZumY8EFucCmwqxMxIxFV1yHPAbktcjpV\/2ClaLXSEXkjUSYRszXgVCdil0TkdqpbH\/Qtz0hEFYlkEV7+zUxUVK0zZlp0eVGVLVtWTByZLb1ZZ1SNuF3rjCzW2d3O4E1tZQExk7pkha\/61lPfbHasM5CMeEuGMWBLFyv3fFlnQN4qieCznE\/dnrG0J1uovEmY+M2uNU0eA26DlVVMtrLIbVTf7urLQrXOyNKBbAWzsoQEg0SsLEnAQ95yc1vVl463lwLKYB8l7hMr1vGbOr55RiJWIqmT772J8E6daZzUG+5pfel5gt0\/qzeu2\/Xmdz9VYvzwww9p+PDhPh27nODg1IfDSdn+pg0bEsEESUhIEP2EgnXixIk5+qxJxHoK5Nfikt\/gVlKIvxPXLF9+9VNtC+bimDFj6PHHHzc8st3qZ4EiESvrgFN3cTvgQmwfNGgQvfTSSyL5G2+8IUjEzL18wQ9H6eDv5+n22pHU4trydorXaTQCGoEAEHAsiTB5mHnTyftYN8kEdWKfJ+\/HIZVgfy+TxqHMLINA1u7NpDV7\/qBl\/RoGAI\/vrPlNWvldv2+EdIqCjoAjEoFEACsEtM++XHuxH4RSxo3DaCCRBQsW5HBvb968Of1Zq5UgjfgSZ2n+90fpwIXS9N49RYwx+y4tgqpXKEE1ip\/xOY77r4o3CCgiY4dIr36nfkb5637aIyQeEFZ2VF0a3vhCrrrMylYTuVm\/nfrs1O8TNJ0gZBGAFQX\/8uJxRCJ50SCrva5KIlE3tqKrqzekR+oXo6TxQ+iBNI9fh\/w8WeZl+ulynPgKxBCRsVP8U5+L1W+nP0tVFL+BCLKjrqerD67N8R3S4DtOw59r7Fssijt2MYK4HE99nrrMyi6zZnyO7\/8sFeV3\/SV2LDW6o9Zv1he7\/Ucb9RO+CDRt2pQmTJiQJ0TimERksyJMqOyiCx9+M89LN4ZB3c70HPYWrSzagm6vXZ6OHDlM\/9rdiVIjYujp0sOF5FGr7vU0MmsWnU7+gE5ccy193WWl0JFgi7No9S\/UMvYyHfw9y9CZYLHdfvF7ioiuIZr7zU+H6XDZ+vRozZPi89q9f9CXu89T6\/LHRJ3p7\/SmBmXO5era50VuoS9ueEnUj3ZMWLKJBj94S46yWXpp1qypaNOCH9JE+aoElZJVOkf9yX9UNupH+tkbM6n78USqc3EvxV4+KtqSdlUMHbr2H7S37sP0SP0I8d3Y785Q1apVKKFJrNH\/dzpFG21HWeh\/q2uOUXb6AYEB2lj0XIboq37CD4GNGzcSHCzdVCl4Q8ERibDOA1sJdmyRvRBhylu3bp2teAVOhsZMsdr8seFUpkwZqnk5xfBSHLO5uFi8Q9rWFItz3IoU2nToLoqIjqdeladRyagqYsEiDS+Q5PU\/UmL6QIrL9ixEOw\/K+\/h8Q0pp2EcQRtNyJ2nYxz\/Qx8eeFNnxe1pEDEWnbchVHH7rW2kStb7tZkEifacupydPzaWOZ\/9rmhZfHszMMm0fysJTrFI84Vb2tXsyqfEFz2lofkCuxav\/D319V+JfuBylapElCPqjNXsyhU6pabk\/aPjOZ4w6OjdYJ9JgmwYs9ZN\/CKg6Lzs6MLy8Js+cR4MeaSf+BftxRCJYzDhEhcNU0HXA3CTbwtXf3Wy8bA1ihu04favQhyybPJAadhlIcXUaGAQCScNsgciL\/FJ6ilg4WIwLHvjaWDDjVuyn2Oxj9FgHT1CiuZ9voKSU4uJ3tvigbKRLaBJD1SuUpH4LfhOL8Y7z6+mR00ki38ZT19CXt44VRIO8IKyIqe1zEQIW+i9VO9LJe4YJYvnn9O9pVMS\/qdGFn0Q5+zIv0a5i11K5qMpU+vau1Kt5LCWllDDqh5QB0kSbUA\/aBB1Np3e2UuLxATmIpV\/9xaK\/IFLkW73hR2r1eQJVjyxB1d\/ZT6mj7qSs7cmUOjbT1Lr10fpDtP1ABt1zYwzdc2Osm0Mc1LKysrIoLS2NYmNjqUSJEqZ12VmgZhn9WehmdZmVsys1k+pXJNp5MoKStmaIsWWp2sxwgDI++SKZNn\/+IT3QdzhBog22cSFsSMRqhiUtT6b+0z6lAX26i60DXLDxDw+kDjyQOvA3yODmiz\/TP858YRQ3+9pXaOOp8iLNkLbxIh0GB29qz4B58kKqwe\/8GWnwGemg1MUDgpG3AGb5UE5s9lGqUuwslTmXRucr3yjqZ+kI\/\/tTv4cUYujZhTuMdnsmZZZoJ7YqmUmjKPt4itj6NR6xQLQ5\/Z2e4rtd7SZTq2Y3076dO6jkgqep8oufUtFS1+SAHf1J3pFBDSpH0LZj2RQRESHK9vV4rGZZObCx+51atprPrBwzpaJKft4WPlv2ut0a69NdQC4H+fDZzkJnNwSzuuRy+reKFeS392wJmrLa85KQX2QsMQInzBvkxdaUzxBByS6n8TVW\/vwe9iQiOxhh8gwePJiwJ9RP4UVAVSr6Wui88OWtGyRLPKxLMnvr86LlfPgM6dTOQuc82ekpQqr89fN51D9uN11M3eV5Ae7JFNtkPEijPpk3PUy9i\/Q3CALSCSRP1hP23PMarWw1Q7zkgr01dUwichQys2nq6yi021Pb7EAUtNJVqlRxuypdXhggoCoV5YUOKQu6q+i0jfRIyS1UVGiSiLCtxXaOFyu2e9BDFYuOp\/0Nn6SuPXsKCUN96\/OibZ+SSO1ScoZ3QLk\/NxpAr1zuYrrQ8fuU5EY5EGUdF77EVhjb5D+pKF1btw4dvlCcJu2uSD3\/915qclUKpU\/vQWt6rBdbZVkyQV7oCf8c25KKDvtOuCmElCQSjDkEZSziX3AIO9n6Ix+\/l3UiZqEGzY65B6O9uszQRkB+qcBUzwt9yJr7cuiieMFCAY6tRUSleCofVZkqVKpMX6\/ZRFWzU4UkcPmPNLpy6QKxLklWNoNY8DQdH0vXdHqBDl4oSQs3HKLHm1amiid309mNi2nji2k5FjHn6RKfRQefqUm1kq4I6QWEgW0QP6xz69IwilpXJfoyJfuv7Uw8dYm\/QDSiHiV3WEC9enTNMSCsJxzw35Y06MYFQk84PaFeUActXyURs4C0+A6BgviYOjxTcczayu3d6mi2k0jtVgizeIrfIRbiAavzo60XQZ2bfhWunp\/BYrx0PIVafHCbUBxj6zD\/+zRLJTm2L1jUeLD4IJ1gsatvfW4crGtDvruPaPRvQvnOujNfC73XvtEUnbqO1vZYJ\/RF7HLASnJ8Rv0eA0GaQTL8ucv7tSjqyfeoXJu+uXD69qsvqep7bejf3X4QesJgP45IRG4ML3b5igcMIAIk2wlzDwmkRo0aIj0e5GEpBH9zMB9IKa1atbJ0e+dJA+kEW5jHHnssKPZxTCyeIMEye5odrpLD6eX3dRoYp7fffpvatm3r18EyjJW3a0Hga1SqVCm\/yua5yfNh9uzZxpUf\/d5ZRcPXd6LsUT\/TksOl\/17oDaMpaWs67Tt+hqZ0uc5YsHhRwBLS+voo6tIwmqhfWUq\/4Z\/UYNi8XOvx9OLRdHrJGPqo+6\/iBeNRxnoW\/qPzbqDoEauoWN0WufL9\/mZ7ykrdQ8ndvxV58HA+Lsfb4j8+sB4Vq3s7Rfb1hDyUn8M\/b6Ci4++k44PWO7r2xF+y8YtErEy5\/ph4QUYyibDEgbgb7HeCU7uIHCZHdWdfFZ40ODEJfczAgQNdJxG8zfD2gnUCIicGOxhmM5AIYsFWq1bNOEKO\/iE+5n333Zfv12kESiK+JmkgBKWSCCLSYz7guTK7N9Gx3TTjrqUUVy6COtYrQ6mnsmnZb2eMz2Zt4zRPft2JKLIKFXnKY9GSnyvvJRBlHqEiw77N\/dvYO4hqN6UiD03I\/duLtYga3E9FHpnqCxbT373Vu2LhLLp3y5jQJhH0ircicoxRf+7KcItE5s6dS9nZ2dSrVy9XSYQVc6z9XvpMwxwab79mgEUmkAjIEk+fPn2ELw4WVunSpcUbWo5SJnsHm4Xz5yjgKAuLCeXMmzfPKJclQUgGX3zxBe3du1eQFYL5qhdmceAdlFO\/fv0cR9zx4sCCPXLkiJAqWY8Fx0RWwnNbEb4Q9UECRV3fffed6CvmEL6DWRJ1jBgxgvr37y9i4jr1guaXCubDLbd4RPnjo9tQ9qVLdLHnBxQTE2PpJ2I1lpmJT9D5NR9T3EfncyVJfbQklajfmioMXZ7rN0gLeCpN8lh65Af5Iocup5L1W3udQsDx2LFjudrtrU0pXy2kqz\/oGfokgp57i2YlI+Ptng2VRDDx\/NnOBEuxim0MCAQPlHQgEfhkQFx1e1sDElmxYgUh9B0WFXRBOPDYpEkTSk9PNyDFtoalPoT0K1KkCNWuXVtEA+M4FihH3nbgN0SnYnKSSQQFo0x8x39z+dgeLlmyREhGKEOWFJFW9iaG9IjxxPYThALdFt8XBKdEXPFw9OhR0Tc+CwWfHnZYxClttBlxaJHGH72WqhNhnUZEs4fpcuexXp3NrFbz+e3JlDbqTqFTkS0oSL+vSxGK7jeHyrbukSt7+vSe4ugFlKfyw22KHfWNTxKxcpLz1qbMT14VPkEhvZ3xSp0Of5RJBFlDSbGK9rA2HftUJhHZ9u6wu16TM4lgIYEE+E2KTHiDQz8kR4qX3\/DqxVHIg7tn8Db3JYnwglUj2aP8AQMG0J49eww9l7rlUE92s94DpMckxoTUoUMHyszMFATBuhE5P5OIfIGSv5KIfG4EC93OgvVFImoZvJCtygaBgEhU8vFGAHbnk7cymLxCkkQw4BB1oX\/w9dgNBaCSiGzilWOWmLm9y9JQsCQR1AGzmUf6OCqcefB3MMxmTCIgBBwvwAKC5ICA1Fh0\/MgKVs6D+0asImpBwrh48SLt3LnT2IqwxMDbC1ZksyTCdclHG\/CdGrHLX0nEG4nIEeOdKOvV+YA+OXnrW81pqzL4ezMJBWVZ5bMiF19ryq40g6MLKVvXCD8Rf6Q5J+1AWseK1fwISuStU8E08cr1gkDgxQg3b7e3MfKChQQCQpDJld\/usk4EeSBhwLEOXrp8ihqBl++\/\/36xnWCphR0AV61aZVyo3rJlS3E7nUwianBkNR9IDdsm6Cx4oas6ESZ++WVgphMxIxG+UEm+PiFQSYQXbPTE3yjjcnG\/tjPAGtJMZJdRFPnQK8a08CVRWJEIFjmOGoB8fD3ezvyYtQnlofyNGzYI6SskSYQ7nZfhEfOLRGQ\/EbSBtzHcHu0n4tGJ2A1U5WvBuPG7qhM5uXwanZj9fC69hNO64CsCJSj0H\/xg2wAi8UYGZjoTJyTirZ0oG7oYuU1Ij7Zu3nc09EnE6SAEK31eSSLBan+4lxvqJOLWgsXCxCMThp2yzRY6yoKHbNyobwIafqtyUOfc1PLUbuLy0JZEAur9X9f74WIhFsvV6w0hnmu390BRLnz5VUkECx0PTLC+QgF4Q8vM0mKHDMzSWG1DzOr3tp2xIrFCQSJQ1skR2+X7SbEvDhW398K3BMO\/xyqJYEGxH0cgJKLqP1jfUfbu3hT9VG6vUUaS47OwmZfzWZmF1RHwRiJmxMblD9oVS0MSFxdsSUQGiwMx863m\/viJBNvtPZSWl9kWQvUDsWqvr3T4\/ZtvvhEesm4+dl3e2SHNXxd\/1e0dTl1le79r6sfhpH8gkcw32xMUtIgkR78fptT+1\/l0GFOdwi7tXEPpo9v8XY6TRihpz6+ZR5mJfXKUxd898nM1mvzBJ4WHRNg3BM5Ioej2HsA4ByVrMPUQssnYzcb7IhE3XN7RXiYR4fZe5jxdSezmcUmPDDDy+d4NnrL6zieq3Ywo8zBdGXuH77I3\/ZuufDL473Rcjhtt4jZwm+Div3kx0aIX6J7NNV313PY2FxybeN2cWChLDgWg+hw4OTsTLLd3t\/vrrTwsgM8++4ySk5OFkxgfKZDve8V3IFvV1XzkyJHCZb179+7CvR354dOjxneRJRGYfOHyzu7nuI8XbvfIx\/Ww6zqXA58Vdll\/77336Ntvv83l8i673LNeC9\/BrIu2yzFpVJd3mJ3hkMYetKw3g+kYV5XAT2X79u3CpG0Wu0Z2e29QPYrSB9UTb+rsspVN3cedjK9wVe87k0q26E6GRGFxwI7LxQli0Ya\/0plJD97aYOX2jjxmbYCLPw7gdf+5WmiSiHqBtK8BYK9BK7d39SRwIKd4rZzN4AIcyo\/sd8DbOhw0BGZwOIPbOd7SfG0ovoOrOxYTbgRENDf8jUUHQgCJjB8\/Xlw5auZAppIIx3Jhpy4cdpR9VeDCjnLY6QwkgLR86lqWHDGeDRs2FC7taBsfogT+7KUKL9zIyMhcMXrZW5W3M40aNcqlN0M7QHLcN3aYk30hZJ1Ig7JZhrt6dtmYgBSr6INsaTn91fuU\/l4fU1d4eb6pviJ2zMJyfl+xYVVvXPYRgU4kJKO9u7kYzSYAynfb7R0gh\/Ijn6tQRX6Qxw033EC\/\/vqrcEDjR93OIB0WO5OIfNBO3Z6oJMIu76rLPaQFvhme68WbX5YUzFze0Va4vPMFZ0xOaB87mJkdGDQjESYzlljhdQsJSz3\/Y0UitTcnmp5d8Xc+yJaWtNHt6FLqTlsOY7KviB2zsJP2qSZkfN5e8nrqv+ZCaJKIHUnETnhEM0c1s9Ofbri9m8WndDJIwU4rH+iykkT4ABzaAqnjwQcfpC+\/\/NJYqCqJOJFErEiEvWZZEmEcZKIzc3n3JYmwVCJLNzjcZ1cSQf12SaT6f4fZ9gy1M86yNcQJGcgL3Y5Z2E5bOI3sBMdSz77GT9GTM1aEJomonZMnva9rNZ0A4yRtQXI2U3UiLI6a6URkL1EzSYR1IrKvDXC1I4ng4B7yYbHK+gt8h+0OTuLySWJZN8OkL78kVJ0IH\/lHW0BQCCSFGDDoD3QxOPCHkA5WOhGzk8hWkkjc3ATDqcvXtsDOnDvx4UA6+dlkIX1g8cJ0bMdhjImjUr85Il+F7uOp\/AOD7VRJvtotkxmTyMH2b1Kv0YmaRGwhLGnjg3kAz25bAk3ny4Jhp3xfJlw7ZdhNE0wrkd02mL3Y+LqEShNvo+inZlLZu5\/wuRjt1Cf7ioAM7J4Mhu4EOhQmH7v50CZfJHLy8yl04oP\/J9z6+ZwQTu8yBiF9dgYd1JKInalnP40mEftYWaVkKah99+dp0G8DbC90OzXzm\/58wrvibh67ZHBu63\/p6BvtaVfbyVRnhbttYmJDDNh7fvBs31IfW6BJxM6Aynt0Zl18l5cM7KSdOm3eIMAkMuqZx6nFxlE0ruUXlPh8e1cqFzcqjo+ljNimFJW20XbZuPmw+qSGlHJdZ4rfvdh2PjuN5rIPDtwq6vjs1kl0a8vb8nQdBOQnEkqSCMLp8eVV+BsXGOmn8CGAMI0IjTC58UWKvniM1vZYL+K\/VLnqD8rIyKDy5cs7Do8IFA9cKEMLk3+hwQdHUsyp3XT0YoRRdo3iZyyB5nwTf0kQUdEOHzlsKx8XCP2QVbvlsq+u2ZAu7t9Ki9ok0dWly9D0l58JTZ2IW9YZN6c2wuvJt96BPPQNeG4iHH5lYQ48d+5f9GXRxjS18iAqeu4ERWTsoBI7lvrVmeyounSmxYsUkbFT5P\/05HP0j2um0Z+lKnotW863+NKr4t6bGZdup\/dj+rvapul\/vifuWwaxdYqdL8pG8KxpvVuIF2uwn4AkkWA3zm758v27dvPodKGLgHyHMrcSWwnEb5Hv\/VF7YJWv+U3XkjdpwQ4S36VFiGQtY7ON5GiTr7L9zRdom0AieUEgaGeBIBE7gOs04YUAQlKCNNTLnHz1wt98vsrF7\/6W7W++YLbJTtl20zgiETvbGbnivHK7tdtZnS68EFBvf7Pben\/z2Snf37L9zRfMNtkp204aRyRip8BQSANfiaSkJBGY+IknnqCaNT1RqfSjEdAIuI9AgSSRlStXEq4dwAGwjz\/+mHr06EH55VHr\/pDpEjUCoYVAWJGIelYDUMou4bx9mjFjBrVv315cR2n36orQGhbdGo1A+CAQNiTCl10DWsS9gJQhh1lEnAu+VQ3\/48wGbpLTJBI+k1G3NDwRCAsS4TMa7dq1o1GjRol4GfKF3xx\/g2NbIGgNjtAjVitIBIe5ypUrF54jpFutEQhxBMKCRBhDSB6IwyqTCAfVkQMaYRuDLQ2C34BscH2jfjQCGoHgIFAgSSQvTi4GZzh0qRqB8EMg7Elk3bp1pG5n5Ltcw29IdIs1AuGFQFiTiJViVZtzw2sS6taGNwJhTSKyidfpxc\/hPWy69RqB0EEgrEgkdGDTLdEIaAQYAU0iei5oBDQCASGgSSQg+HRmjYBGwG8SMbv2AXDqk7t6UmkEChcCjkmEyUO+E4Yhk2+602RSuCaS7m3hRcARiTi5IkCfWSm8k0r3vHAh4IhEAA1fgaheilS4YNO91QhoBPyyzkASwS1ljz\/+uLhzBo92MdeTyRcCiEV68PfzdHvtSBHyUD\/uIpDf+GpJxN3x1KUpCMgTfO3eTFqz5w9a1q+hxsklBEIBX8ck4lLfXS1GR3t3FU7XCuN7UYa0jTfKRPRz3AMTaPR11xoZxgV5wzdko73L2xlf2OeVYlW9d8ZXu\/TveYOAfOdKw6sO07tnxoh7UfpGT6ZjFz3XL+AuGNzlwve55E3LCkYtjG\/NjLWUdP5lgW3M1dnif9yJE9L3zoSaiZfbM2HCBHHDvH5CBwG+c+Wf85uI298iKsVT1vZk+rnC7bSj80dCR4ItzqLVv9A7naLJI5pnCb0JFoH6OXR65r0lZu220xc7+eQ0f5aKImB7oe5ddPL+MaJRuMQcRPK\/l\/rRoEfaiX\/BfvzezrjlbKYGGpJdiVwBAAAWrElEQVSvpZAtQHJ9Y8eOFdHK8PD32i8l2FPFv\/I3Pn8bXUpPoerT99OCH9IEMSze1lyQStyr34j\/eV+PGphY8F1Ckxjjc6C6FFX5aKaM9FdBKec7lJllKJFZB9Tt1liv34E0zXQbaj4Vk1ofPUixl4\/R6g4L6NH7muXAd87FW+mPThMpJat00HVQfpOIf1MqZy52Ttu8ebMRNxUmZIQ17NSpEw0dOpQSEhKoTp06xKEPUcIbb7xBEydOpAoVKmgScWMgAijD12KMGxZJ2c8vpyXn6gopA+khZUxJbiRqvbrqDdTnmtGUFhEjSGNI25pC+TpuxX7xN1tzkA+338mLVF18VpYfdYGaEZSdhW4Gk1w2SBK38P044jYjKX5fsyeTpifUM77rt+A38Tcu5gLRcHvQX37UfComVy5n0\/6uxSh1bKbQMaFu4Iu\/2\/80isp8P5eOD1pP+6+KF7gF0yqWrySCSO3p6ekEEnnppZfENQ+9e\/emIUOGCNMxfkf4w1atWgn\/lFmzZomrH5hckCZcJZGsrCxKS0uj2NhYvy6YDmDdB5RVbveSn\/\/w+oallz0Lp8WCtByLAx+6xGcRXSE62O\/vhQOpBM\/BzCxxby0\/+P6pShPpquiaYpGoi4+lFzNpBd9hofZvFSvw3nu2BE1ZfTQXQfla6N7KHtSoCKXu20Vr3h5Oxa5coqblToqmZ6enmGKdGhFD1SNL0LqKbenuuGxKXrtJ5LFKj0I4DxeItJuLN6C5t835a\/sXSZ3e2SoI+siRw\/T29s409t7vBekyicgkFdAkUDLnG4lgGwPl69NPP00jRowwSIQlDjkQc+fOnWnx4sUighkekEjz5s3FloZJBFucBx54wE1sgloWFuPRo0epcuXKYXUnTtLWdNp+IIPqxJUXE5QnJhbhQ7N3UFy5CIqIiKCHTn9KXfeNp1uqfU1Na5QRE33Q3dUEpg8m\/kytr4+iLg2jCeWNW5FCnUruoD6Zs8TvqaeyaXex2rT32s5Up0Ej6vLNI0QHt1JaVGNq\/PJCogpVaUPKGUNaaRZfRuRDWdUiSxJ\/5jY1LfcHDd\/5TC5i8rbQ8RvIa3NsB2o\/+C3rsmuUoelrbvW0OyJG\/F8k0qOb21+sBq0\/F0tnqzSmGxs3oQbVytF7iR9Q19OLqXGpE8b8Sj2dTRRZlY5XaUFtuvehP8+dpH9\/vZVKnj5MLaLO0+4DqfTjoTNULfuIwBfP+mta07zS\/6TYshEGtug\/npqXD9Bjjz0mzrEVWEkE25gxY8YIpzVIH0wc8t9OSQRlATj9BA+BZb+dEQscz4zv\/xATuvqlQzQ8cxLFpm\/OVfGshm\/Tfy7eJCZ64yolqG\/Tvx3NUA7KQxkd65WhJxcfFWnwN75H+U\/eWj7H502H7vLauaHXzaTMivVz1IWyGn10L8WVjaAtj62ksYs20vWXdlPb4ruo9qX9lHpVDK0\/H0s7r+9ObWPPUVyNeHrlkx+p4YWf6emrVhr9GltrIqVUui1X2ffPuUkQQJFh34q2oR\/oE9qOutNOZwvMuG\/oF55R90QZfeH+3n99GaO\/aj4zTJBGLofrh7Xrt2XvUMMuAymuToMcW6lgzI58kUT4DpnU1FSjT4hMNmXKFBo9erRf25m5c+fSLbfcEgyMdJlEYl+\/+UiW2Bbs27mDtk\/oQY0vbBPY4I29vPQ9NDOrOTWoGUW16l5vSB3zv0+jWpXKGtKBNzCx2PA2rV6hJD34P+XF4sNn1qVAosB2oefp+bT6dGX6skp3Q1R\/8uSHdHrJGDr4ejrtO35aSEkQ7eusGEAHN62mr7p+bVwOju1M\/1bQwcQKXcLxcyTquKWqZ6s08atDQpqa+KBnq3V60XA6\/dmkXGXX3ziO9n65iL66dy4ltG1ilAWJS+4HypD7Bky4Lq4fdan9V\/PJmDBGZnguWbWGBr37GQ3o050GPxj8NeE3icgndmFFwVUOvC1xEihZvdWusChWw0knAn0A77eHrLlPbAtAHDeXmC10FFis+B8LkU20vEDxWVYqBsLIHadvFaI7l41tEBzZ+HPtRd2o0ekNtOCBb6hVs5uFLqTL+7Wo0oBFlBp\/L83+dj\/VrxFFj95W7S9iShOEBYUuHvnSbSx0uS4uO+mJfYbFCGVXSBhDp1oPFAQil+Wrn3Yv+PZnnuS1ntAvEmECgfQAfQV0G8OHD6elS5cSR1\/3FSyZr7+8cuUKlS1blmbPni0kib179wrLDOqoXbu2KBNl4XdIKXhwSTcUsXjyGjBfkyNcfndq8oQiL2Jqe6EQrP7OftFNlOFZfOctFyMvULdwURef\/BkKRFiDil\/bhCp0H0\/p03sKJS29\/ptf1gmzssu06EYVuo2h49N7ConM37LdwsOsnLxeE36RCKSHV199lV555RU6ceKEQSJY+Pw9zK9WjxylHekgfWBrA8Xp1KlTtYk3mDPsr8XPB+JkE6Ns5ZBNnqs3\/EgJ\/7lTKA5lnwQ3pYxAuyxLS2w+hrTUt9IkITVBqvDXOmFWNtrbucG6oFs+\/MElLEgEHeOF36tXL0pKShJWlmeffVaYZmGidfKg07g\/F1silOGPiTfcrDNO8HEzLawaq3emiwV1dsV0mrLhJO3KJIqqGEkZV1Wk2mUu0daU3+m6MheoJh2j2Oxj1ORQkiCQOU1meJzEykWIxQOiCaWHrROw+vCD7zwWjMiAmspl\/6PKWUqf3oOi+31Anx4p7UrZATXMJPOmTZsM60xenLL3SxLhdqteq7InqRNgWA\/Spk0bw1JT0K0zFy5cED4yuHS8ePHiTuDyOy0Uo7A8JKYPzGHu9FYgyCPu5tsprWk\/Wna0PPW4uWSet9tJh1UrD1sw3MDbqmwn7XOa1p92w8gAFUNeeXEHRCJOATFLzw5lkD5UJSt+g47Fjp9IuFlnsPU7duwYxcTEBN3ZDEpCWCu6xF+gEtM7CstDpRGrhL8F3rDzv\/c4X8G\/wvCtqOHxvcAixJucnZZgVXikfrE8abe\/88vMyuEW3mZl+9tOO\/n8afd\/\/vMfGjZsWOEgEZZA+ByMfCl3QfdYtTOB3EgjK1DZg\/Sj22YLM6yVlSPYVhY3+qXLsEYgbHQiLCVAGbpt2zbq1q0bObmFDgQCd3Z1z2Zl4oU7\/I8\/\/iiQq1u3rmDZcD47Y8c6ok4TJwfEoAx8dqHnjEZs9lHqtedV4Vrdu8jzVOKG1sIk6\/nnMXGamRztmiH1gg4tBMKCRGTrDOCzOhxnBa3ZCWA+sQvxDYQBYuKI8qgPCtyffvpJFHnTTTcJk2+4kgjIYFdqJtWvSLTzZAQlbc3weWLVKoKVFbHIFoV7fhhGHc+uoHEtv6CNp8oHZFHwx28hFJZYYWp32JAIEwdMvLCsQCJBgCD5hK1bkweghMsBPG\/SgiwdRFzJpgfOLqdTRcvQmlNRdKlyPcouEkHwykxK8Thw4YG0gJOh8iOnkQ+kqYfE2I+j6fhYihn2OZVqdJ\/w7Qj2qU63xl2X4x8CYUEi6Bo3lLcwIBNsaYKhEWYTcKgfwIOSct\/xM4IAsPA3Hc6ipN5\/HwEHbnCpbjXvDq\/WkV+q3k\/vxo8UBAJzKty0QRzTt3fONatgcq006Vcc+zIOiUEZCj8QKFJTR90p8sRN2S1+R\/umdLnOv9mpc4UFAmFl4s0rRO2QSH4dwMPBKJhO8Y+fqtlH6HJkDfEdDl7h4f+LrXqLep6aTy83TKLN5yqKcxsgCvmQ2pUXawm\/jCqDPxGHu1L\/PZFiN043DnqhXJgbu1y9hR498JZBSH3retLzobYfdx2hXsvbUNqIXTkOuwUybv6YHAOpz628handYWPiZbd1dZAbNGgg4n5481h1OjG8bWcmLNlEk2fOo\/4P3yP+BfNhUykkDTgv4XP6eU+NOMeReGkiNT76eY4m9GvxPdWqVEZYQr5a+ik9ur4nfdDg\/9OVenfRndWK0Kr92ZS4EfEu\/j4QBsljaVo3gxwgbbSLGEtFK1QRUg5IArE8Bt1dVRynp98P08lFI+jsukW0o9FzdNeA8XTpeAqlD6pH60rcSjFDPg3Y2Yo75Y\/JMZhjYrfswtTusDDxyv4ciPPBVhbVZGt3gH2lk+tDWta7rNh7kT75Ipk2f\/4hPdB3eFBDwVlFx4J\/Bc6VHHymppAeLvb5hO66q6X4LnX6E5S9\/SsqUa8lVXpurpEG5y04GpVqHZGjf8Vd9sQcBYnATwMPe4rCoqIeSFu27L8099gzBpxuuX37Gh\/9e2ghEBY6Edk6s2rVKhF9jJ3F7JydAeSyJCNLL1YxVtUDeHc89Iw4pdnqmmNCFzN3ylg6FNNK6ALwuHlREkfHYsLIWDmLvlu+zDgKj\/rMTrVCOpFDATpZ1CpBWJ1TYTOsfFz+rvPfUc1LB2hV\/BMBW2NCa3no1thBICxIhE\/xIrpYo0aNxJmX8ePH05YtW2jhwoU+tzOBHsAbOH4WrS3b1ggF96\/dnQS2vEjhSIU3vRvBfeHBCSlEjo6FenA69EhsS7pw90B6rEMzUb96qpUHXD7JytYReH76Co\/oj5+GXfKxMxnN0hQmU6m\/GLmZzx+8w4JEAJIqjcDNFo8\/1hl\/DuBF3\/aQCBVQ83IKDejxEP3jqZeoy9qnRRtiR6ygkg3udWTO9Ob8hVOsrT5PyHUMHsGEQRDeYmdYLWp\/JofdyekP+dgtO5jtttsGf9IVpnaHDYn4M5BWefw9gDcvow7FlzhLSz5KpHONegmF4+DMadQyNYnSY5uJY+ByDEqr+lXTLJSWiCIljo7\/fpiOj24jJA8cg0+495YcplJesN5OtdpJ4yaeuqzCjUChM\/EGegAvaXky9Z\/2KVWqdSP1uq+piFGJB2bSzzsspthrrzfMq+rUgql01JcZxtd3nfuWbrq0g65J\/9kIiCtih0ZWFYSEaw1ASqiD6ync01X3PhQRCBsTr9XlVWYmXjmUony+xs0DeABu3LbSRuzK4+M6UlzqGor76C8brMlo84nVxqUyKHHnQ4ZeBVIHIniBNLYVr09LqvbNEXqfo5YHMoEKk8kxEJzcyluY8A4bE698P4w\/A+30AJ7dy6tkfQDcvUs1vp++uXumcT+KeuERTLHVJzUUSlk57J8dfYc\/\/eY8hWmPHghObuUtTHiHhU5EVqr641RmJsW0bt2apk+fLsIkuhVj9VLabjr0fB1CcF08f1tPPD4XON2KAD14cDx+ePc7jZvEEFw4mApKtxaHLkcjoCIQFiSCRqOhq1evdhwKUe5wMK\/R5MNuuLSocdaP9HK92bT96uuNqwbh0ckRvuSrCJ1E7NbTVyMQigiENInIjmBW4Dlxe3fzGs3+\/ftT06ZNjWbhANyYzcUpvsQZGnbw5RyOYZwIt6fjnlicmn2kvudmsbx6srOzKSMjg8qXLx\/0yGZu9km32000fZflD95HjhyhwYMH++Vu4btFuVPkW3hEt67RRPgBALZx48ZcvbtY\/Xbx3dUH11J2VF060+JFKnoug4qeO0F\/lqqY4\/+IjB1UYsdSfzDUeTQCIYcAXqgTJkygqlWrBr1t+UIibl6jCYRAJPhn9kAawbWC3W6NEbFEV5+s7HGV\/+szrhl8tKbnAmb9aAQKCgIgj7wgEODlmETUKzDteKiqJt7XXnuNRo4cKZSo\/Ph7jaadQfd24ZHblyvZaY9OoxEoSAg4IhEmg4SEBBEbVT0D4w8wgV6j6U+dOo9GQCPgHgKOSEQ17crbEif378rNV0lEVt5yjFWkl83CvqQftAsXau3cuVNcuVmzpudiZv1oBDQC7iMQMIkMHTqUWDJxv3n+lbhy5UqqWLEigdg+\/vhj6tGjh7jPVz8aAY2A+wiEFYmoUgvgkOOSsIQyY8YMat++PVWrVk3cBIZI8v44xbkPty5RI1DwEHBMInydgxUUTvxEnMDJCl3kmTNnjpAyZJ3Mrl27jKjziD4P4sAVlZpEnKCs02oEnCPgiEScF+9ODkggM2fOpHbt2tGoUaNEACT5rl5EgYcehM\/XbN++nW644QaKj48XJIIb9sqVK+dOY3QpGgGNQA4EwoJEuMWQPDiKGpOIHJqRDwViG4MtTWRkpCCbDh066GHXCGgEgoRAgSQR9WrOIGGni9UIaAT8cTbLT9TMJJF169aJ2\/fk7Yy\/5ub87JuuWyMQrgiEtSRipVjV5txwnY663eGIQFiTCABnE68cMS0cB0K3WSMQrgiEFYmEK8i63RqBgoyAJpGCPLq6bxqBPEBAk0gegKyr0AgUZAQ0iRTk0dV90wjkAQKaRPIAZF2FRqAgI6BJpCCPru6bRiAPENAkkgcg6yo0AgUZAU0iBXl0dd80AnmAgCaRPABZV6ERKMgIaBIpyKOr+6YRyAMENInkAchmVeAu4sTERNPagxXYKZ+6GtRqceyBw0EgDu8LL7xgBK2SK+Yg4zgeMWTIEJ9tMoui5zNTIU2gSSSfBh4kgiszcAJZHxj0bxDU2wbcJBG0COUhSp4eI+\/jo0nEv\/kbcC5NIoFByJJF8+bNReQ6XvRuSSIoT70iJbAWF9zcmkTyaWztkAiL1HfccQe9\/vrrJJ9UlgNUowtm12jIWyZcv4FwkXL8FY4Ex0GcrER+uRz1tDTe1vi9T58+9Oyzzxpoqu1R73HmLRsyoB1du3Y1yMAXIeB3NbaMrzxq31T8uOFq\/5COMdMSo\/li0SQS4iSCBYZn1qxZRsR6TOxp06blCFjds2dPeu6554yFiIWNBc75mAgQwJqDONkhEbUc9cZ5\/szlYqGpeTjIttw+9GHhwoWifYifq27tfJGs2eIOZDvDJAdClXUmZmSVT1MmZKvVJJJPQ+NrkaBZPLHlt7TZd0grL8oTJ04QSOWtt94SNxXKojn+tksivPjlcpBfbvu2bdtyKTPVfL7e5urit+ojD5WVxCRfcGY1rPKFaGp5jI0scXBbQCw67KaWRPKJLsyrtbLOyOK02QS2etvKb0yQCMqXpRd18WMh+pJEZGKS7+3hLQzKx1Udal0yiWDbggvOvFlFVNLwJlFYkavT7Yw8KqpkJ\/9mpnsJqYkUAo3Rkkg+DYITSUR+C3p72zIBbdmyxdgqyItflgjsksiwYcNMEWKdhl0SkRWgZgXKbZs6dapXy5WVpOLPdkbdnqltc2oazqfplK\/VahLJJ\/gDIRErCwR3RZYUZBKR67RLIqy3sLpB0Kwup5II2s2SFAgT7VQVrfIwuUUiVnoQLYk4WxSaRJzh5Vpqf0nESk8hL2YnOhEzfQsrF63e7LLUAJ2It+0MyrLTV37jly1blnD5GF9QZga4N52IExOvnXZpnYjvKa9JxDdGQUkRyARW9\/Bmb2ZVn8EmTbaioFPQVcjKRNbTyMpHK0sLK1t9SSIgETPrjBlBqW30ZlIN1DrjTQ8iD7i2zvie\/ppEfGMUlBSBkAgapPo5jB07NoefhZoG5IG3\/OnTpw0PTNV3A2XAhRyPbOZUlcCyD4gdEkF5al1m0fnNyMYK\/ED8RODT4u1Oabl\/vixLQZkcYVaoJpEwG7BAmmuHuAIpP9C8vqwyea2r0B6r9kZUk4g9nApEqlAnEbRPlYK8Aa+enXF7kPTZGXuIahKxh1OBSBWqJOJEF6IOhHyK181B0qd47aOpScQ+VjqlRkAjYIKAJhE9LTQCGoGAENAkEhB8OrNGQCOgSUTPAY2ARiAgBDSJBASfzqwR0AhoEtFzQCOgEQgIAU0iAcGnM2sENAKaRPQc0AhoBAJCQJNIQPDpzBoBjYAmET0HNAIagYAQ0CQSEHw6s0ZAI\/B\/zQrB9G5\/v\/4AAAAASUVORK5CYII=","height":164,"width":273}}
%---
%[output:462856a8]
%   data: {"dataType":"text","outputData":{"text":"Selected: 6 poles, 6 zeros, fit 61.04 % (best of all orders: 61.04 %)\n","truncated":false}}
%---
%[output:89b3ca76]
%   data: {"dataType":"text","outputData":{"text":"\nHs =\n \n  -0.003858 s^6 + 2.192 s^5 + 204.3 s^4 - 1.078e04 s^3 + 1.46e05 s^2 - 7.295e06 s - 1.598e07\n  ------------------------------------------------------------------------------------------\n      s^6 + 20.95 s^5 + 2.894e04 s^4 + 3.53e04 s^3 + 3.01e07 s^2 + 1.425e07 s + 1.809e09\n \nContinuous-time identified transfer function.\n\nParameterization:\n   Number of poles: 6   Number of zeros: 6\n   Number of free coefficients: 13\n   Use \"tfdata\", \"getpvec\", \"getcov\" for parameters and their uncertainties.\n\nStatus:                                              \nEstimated using TFEST on frequency response data \"G\".\nFit to estimation data: 61.04% (stability enforced)  \nFPE: 0.002916, MSE: 0.001586                         \n \n<a href=\"matlab:if exist('Hs','var'), if isa(Hs,'idtf'), disp(' '); disp(get(Hs)), else disp(' '); disp('Unable to display properties for variable Hs because it is no longer a\/an idtf object.');, end, else matlab.graphics.internal.getForDisplay('Hs'), end\">Model Properties<\/a>\n","truncated":false}}
%---
%[output:3dde9253]
%   data: {"dataType":"tabular","outputData":{"columnNames":["Type","Value_rad_s","Frequency_Hz","Damping"],"columns":4,"dataTypes":["string","double","double","double"],"header":"12×4 table","name":"pzTable","rows":12,"type":"table","value":[["\"pole\"","-1.0244e+01 + 1.6656e+02i","26.5594","0.0614"],["\"pole\"","-1.0244e+01 - 1.6656e+02i","26.5594","0.0614"],["\"pole\"","-0.0000 +31.8481i","5.0688","7.8594e-09"],["\"pole\"","-0.0000 -31.8481i","5.0688","7.8594e-09"],["\"pole\"","-0.2288 + 7.9989i","1.2736","0.0286"],["\"pole\"","-0.2288 - 7.9989i","1.2736","0.0286"],["\"zero\"","6.4391e+02 + 0.0000e+00i","102.4821","-1"],["\"zero\"","-1.1754e+02 + 0.0000e+00i","18.7078","1"],["\"zero\"","40.9948 + 0.0000i","6.5245","-1"],["\"zero\"","1.5052 +25.2326i","4.0230","-0.0595"],["\"zero\"","1.5052 -25.2326i","4.0230","-0.0595"],["\"zero\"","-2.0899 + 0.0000i","0.3326","1"]]}}
%---
%[output:02eeed41]
%   data: {"dataType":"image","outputData":{"dataUri":"data:image\/png;base64,iVBORw0KGgoAAAANSUhEUgAAAREAAACkCAYAAACw5Br8AAAAAXNSR0IArs4c6QAAIABJREFUeF7tfQl4VEUW7sm+k02SwLAKCBLHBRhBZAkuAwqK4wa4gIiKPFF0XBGHRXFFVECfgjKIowKjjKOiAwMKjgpkRBYVlE2JRPYYIPtC8t5fmdNWKvd239t9u9Md6n4fH+nuWk79VfXfU6dOnQqrra2tJf1oBDQCGgEvEQjTJOIlcjqbRkAjIBDQJKIHgkZAI+ATAppEfIJPZ9YIaAQ0iegxoBHQCPiEgCYRn+DTmTUCGgFNInoMaAQ0Aj4hoEnEJ\/h0Zo2ARkCTiB4DGgGNgE8IaBLxCT6dWSOgEdAkoseARkAj4BMCmkR8gk9n1ghoBDSJ6DGgEdAI+ISA30ikrKyMHnroIfrwww+FgJdddhk99dRTFBcXJz6\/+OKLNHDgQOrUqZNPDfA185IlS2jOnDm0YMECy7KsX7+errvuOnr77bepV69evorgWP6dO3fS6NGj6c4776Rhw4Z5LNfXPnj66acJWMyfP5\/S0tLc1gfZVqxYQePHj\/colxMJePyhLHncGZUty2YXQydktVKGnfZYKc9TGqv1IZ3fSASTc\/HixWKA7dixQ0y6J598Ugxubyaup0Z7+3swyeJtG7zJF8h2\/\/rrrzRmzBhBuA8++KA34trOY3USNIZsthtDRFbb403ZRnms1udXEsFbau7cuQ3e1vwWZ8HxNj\/ttNPEINuyZYv4mt\/wnHbs2LGiLDz4GwOR3xg5OTm0Zs0a2rdvXz1thweHWibKYNlatmxJnN9IE+E6ULaRXJAzPT1dvP2HDx9On3zyiWgDy4g8cnvPOuss11vbnTbjrt0oU20bk7P8Fr388suFJognKSlJYMr1M6m76wMu092glDURLvMvf\/mLaCMwQxksh6qRfvDBBzRx4kRRPGup+BsyHz9+XHyP9jz66KM0efJkVz956meWW50E+CyPMfTRXXfd1UBbvuWWW2jcuHH1tDkeL0ayGuFrpJXJZXA\/QCs36yOUIfdz\/\/79BSbNmjVroFnxCwHte+yxx0Q69MPmzZvFSkAed\/L4l9sDWdzVx33D\/Sjj7DdNRAZNHZDyW7BVq1YuIKF2YnDx8qKgoEBoMDwpkQ8DT5683bt3F6Bi8rK2I08gszLlAf711183WM6og3D27Nku1Z0njJEcsvwAnpcXqkwsr9GSSCYREKbcbiZcfqvLZMSEhuUM18dtk2Ux0gZlQli5cqWlJZ4RiXBfyb+hblkTkWWW28OTWu4PJkajfr744otNy8XE4QmKMYD+a9eunUsT5nGk4qkuZ8zaocqq4iuTL9q7aNEiMU7z8\/PFmABxeioDdWPS4gXH5TMObBbA9zw+VNKWxyfqw1hy1y\/u6jMb\/8DZbySivi1lNpRJRAWfO\/HZZ58VwMm2B1n1vPLKK+ut\/3nSl5aW0gUXXEDPPfccIc2AAQPol19+ER2INwwm77Zt2+iBBx4Qb+jVq1fTP\/7xDzHgfve737n6vrKykubNm0dr166l3r1702233UbR0dHid+SfPn06PfLII5ScnCzKRpoRI0bU++3gwYP1ykZdn376qatus7e8XH7Xrl2pqKiInnnmGcLfwJHrxmeWE2UNHjzY1e7zzz9fyA8Z0FY8XAbkVNuNQY4B26FDB4\/ysdzIw1ju3btXyHXrrbcKzOXy8faU65bzoQ\/wGS+MkSNH0htvvCGKZ7y577gv5fb27dtXTAr0g4qFUVmM4+7du0UdyNe6det6ssn19ejRo95vyMPt+vOf\/0wfffSRKb5GfcsYswZw1VVXmfYRcIQ2wS8Ld8sLdWlqRhQoU11Wct5Zs2aJ\/jOqD+MHtiz+jechtG+8rPxGIgyirJHIGoWqbaigg1Xbtm1ri0TA7MXFxZSbm2s2P\/X3GoGQQKBnz55iWdevXz+hQThBIuqLl7UYzEV3JMJLPF7WM4C8JPQ7iaBCZq42bdqIt7aZyq\/uKKh2A0+aCJgWmsOMGTPqaRUhMWq0kBqB\/yGAlyAmNbRCaFiYM3jk5Zm6nJF3GH3RRHiOyvWpmojcUX4zrKqkwUYtVofs2kTY8MbGOHmt17x583o7QGhgsG296tmhEbCDAL88Me5Vm5aZTcQKiYScTUTd2ZD9ROTfsGxhA5nZ7oxq8YfGwmXIuyKoA+t6TSJ2hqxOG2wIMIm8\/vrrtHTpUjGmrezO8A6jO+Mp2mpkYsD3sm+XWh9rJgHdnXGiY9xtgxo5BQWrE5gdLFSDtLxdbLUckHF8fLzYfn711VfFLoCs\/lotJ5TTQduFTQ0PjPPygxfXnj17XG4D+A3b\/ffccw\/df\/\/9DZpt96VkFX+WUXVYDLVxHBCbiLeD8WQjERDIvffeSw8\/\/LDLexZvDd6atIqjr56oVusJ1nSyByrGUF5eXgMPXncY4Y2MLU3Y2Dx54hphYAf\/hQsXiu1euZ6ThkRUpzEG0y5rWx2Icn1mjlBG4GPLN5gfaAz8mA14VdXEZ3bSmzZtmlg3sxMWW+CxFQwDM9RhWNeff\/552rp1q9ji5u12+IPgbY03IU88bAHKxxXYSU2eVEZvedWhST32ADm3b99Oo0aNEs2FrwS28ZHv8ccfF5P8tddeE6o7tAJWzdkHAnnYDwKyoL1GjlRIJ7\/hnSYRlPfyyy\/T559\/Lvrgs88+c2k0IAMj\/KEJys51qjOiSnJNnkRURyh5gsoDx0kykd\/QqO+JJ56gmTNnNnhLGIG\/bNmyYOYQGjJkiEs+M\/WWJwZUcBjHgAcmJZzKMAGhucBpD39jkuKMCs4l8XIGJALPT\/iHgDCg3WDNi8GrkggM1Wo9sM6\/+eabrjczy7lhwwbT809GZ2WQDw\/qxETEzgMmHd7GnTt3Fn44IBNuH3w93nvvPZo0aZJYjkFuyA+\/Hm4Ll8k7e6oWob7s2DYHImIvaCYoszLkAYTyQBzcD4WFhWIXBfWa4X\/ppZcK\/x0es4y\/TN7ymaImTSLoXKtrbCM1zdvZDFABPNyp2VWYB1HRmtep+lAexWb3F\/4hN0+v72oPJ6ZgfjDR3WkiwBwDFROWJzwP2D\/96U+0atUql82D1WgjEsFbntVzJgEzElHrweT6+OOPG+RnD1loBaomgjapXsvdunUThIFJl5mZSd9++y1lZGQI+41VGwXIE\/VxW1SyMiIRJ5czqmYjkxRrUCr+IBEQDxOFTHyQH5gwUQI3LnPChAkEfxFvHrxU8C8QT1DbROTJxW7D+A7qNjxEL80soz2bvqR5KzfTGRG7KKOqnO7d0SJkd2fMbCJoM+wiRpoIlitsOPWGRFA2SILfsEb1QBOB5gAtB6eu5Tcp95GqEciDlzULLgferfD4XL58ufDGRbkbN24UWWRfIaMJxtquHU3EXyQiE5g\/NJHrr7\/eo00G2MLBMjExsR5fgEDgwRwIIrFNIvLuAd4+WNfed999Yq0tr2WdZED57AGTyMBOKXReRjhtbzOQ1rwxgm4bRLQmN4PuW3Q4ZEkEbTPbnVFtDGwTkTVDJhGo+7AXwGEJmgqWM0aaiKpJXHjhhcItWrWJQO2WbRNwN8cRAtkeoGoi6ha\/fIKbT3dDdmgVsjMVbyHKdhs+qAd8YCvBeGCbiBpigpd+rE35wybCpCT3FR\/mxPIUuMj4e2sTeeGFFwjOX2ZPTEwMVVRUuH7GGMGD8zn4d9555wUkVIUtEuGBDC0Abwz5wA7eUBho8Bj1FL\/BLsEYLWduaVtCHQfeQFuKYumrm4upqCCD9kd8Rx\/FPhLSJGIXm5MtvZWdk0DHLvG2D8za4qtN5Ps3H6clLz9LOWMeopyb\/R96wRaJsFo6ZcoUoWap6qb6u7fgqvmMDKtPXt2DEhISaGtsF\/p0aDwlt46mktSV9Mru5zWJOAV8EJZjhURUbSQImyFEsuIn0rn4Oyr88TtK7T5I\/JNtgHHZOQ2aht+\/+HAJzVu1hR69aTClH9tFLaeu9isEIUEiQEA2YPHOz76pA6gguSPdNncFTR6cTdWH99CELyo0ifh1yOjC\/Y0Aj\/V5tw2k7JbJVN7yLEo8tJXKvniLknJuEpsI5Vs\/o7Jta+oRRNnWNeJ7LPH59Ht2+Q8U2bwdGRGOU+0IGRIxazBYd9VTt9OwcffRsY4XBmXYQqc6S5dzciDAJPLyjdl08YMv03cfJtCyu\/a6bfzDB8+kwr9PEwSDJf6946+jmS++TT06ZFHR6oWUeu0Uv4Fnm0Tk6FBGUhlt9flNeklDgXaCJxhjn9ppv7wtKhuq2ZU6EDFp3fmrcFvsbPfbab9O+5vWPXd8LXXvSLRv+xm0esGEetCEx7cSmje0DDx3bOgiljp4sMQvWjuCeg+4mmqOZQeXJuKPDsaA5a1LlC9bvGXLu5nHqmyE8ieJeFqLOoGN7MiE8mSbE3xkAhXY2gqJONFeXYYxAjym\/zp5KHW\/aCgdPVooljMlyxdS6jVTKDIrlko23U8RkWMoum2feksVXuIfqF1FZyWkUFj12dT8jrrIaP56GlUT4beu7AbMZ0U4vB\/8ARDCjs+UAAjZYzUQJCITiNFa1KnOMfKLQNncRmh52MZFlDDZPRy+AEau4HBrl5242IWdt3BlTYfrkLcq5YNh6slPOHthi\/aGG24Q8siu99idk2OaBlo7dao\/Gqsc7otZfWKoz5DhlDRglFiSFL4zlVKvmSo+H183gCKih1DyoDkNxMQSv2vtQxSVdgUl9Xne782wRSKyNEYHw9Q3qTvp+W2HPXU87EaM5RL+Zt8ETAK4aJt5rPqbRNhYJa8pQSr+MlbJ\/hXyJGcfENkpS3biwkRWHbCAK2t5TFBG7uVwn0c8Cuy6qR7BrB2qnsq8nAGJIMyg6noPXxX0G7t2q16Zfh\/ZIVyBPKbZphGZ0VYYVbGEAaGEpa2imNZXUVznuxu09Ocd6ynxhxGUcM4Miml9td+R8IpEzLZyvdniBTnIJCKfYmW\/E5yvwKCUnZLYV4UBhzMTYqTivIWT53bYWCVbt7kj\/Wms4skLN29MbrQJyxngIJ\/5ANHAm1R2S2c\/CZyDkV3Yoa1AQ+A4pqgD+XGuBrFf2fXaaDkjO5tBc5Q1EZyrkb1mQR58mI5HsNZGrM9l13Lmr381dRar\/Ho01UZnUszv66Keyc++HzdQyq4bKan3Ioo6xf\/3InlFIhCY1Vv2RDRamliBzSkSges0BircqZ0kETZW4S3Aj780EXeHyZhEjNzDzVzBPWki3B6V\/I3c2jmtem4HmohKIkx2rIlYGQc6zW8IMIng0F6XLl3o8OHDhBcCPFT5ict\/msIrD1DJqQ2XK999uZDOb7Yw+EkEjTE6fGS0eyC7bKuu8SqJeLucwdu1urqabr75ZkdJBO2EsSqua45rbQpNxF\/GKtn2gLqZENk7GFqH\/JZnOwkmsuoKjuPnbBNh3PmKDtW9XL6Lht3a2SZi5IrvThPhE8TyTp6Re7omDmMEeF5hTGdnZ4uI8llZWRQbG+vKcGL\/P6ni24kU\/8fvGxSSv\/WflPbLRNqRsSj43N790ekyibCGg0NgwWRYhVy8hOG1qT+w8LZMMy9OvcviLaKNm8+K23vF3nfFDk3KRZ8Ttnvlp2z7C7R73Swq7hKEJII3Et5gHFjGHdRWQwGoJCK\/9cxukpOXK\/42rDbucLJWuyYRaziFSiorJFJTmk9HV\/UNPRKRlzBGsT\/9FZTIXedrEgmVqaHltIqAPKbPPvts2r9\/P7Vo0aLecgZl\/fpBe8MdmONfjqDc3PXCJhKIC+e9NqzK9hAZHCeNmlZA1yRiBSWdJpQQsKKJoD3QRIy2eUEi7\/1rPXUeEuQkEiydokkkWHpCy+EUAnZIJCq9l9BG5Afk8so\/8ilnZBMnEdnvQPYhCFa3d6cGiBPlGJ1bsXpE3on6dRn+RcDqcgaGVTwyibCtZOrbYXTd3W8H93LGFxjhDCW7rsO4yhGu+Pb2YNud8aW9TufVh9+cRjS4yrNDIlUF64VxlR8mkbEvhtG9jzZhElG7DKAhhirf+emN27uRxyoAPVGaH1wjRJImIr5Vve054IDo9GvWrBGkKocU5BCBfGMgHJFwgz2ODcAHY\/LkycJ\/hJ2\/3F2pELSAaMEEAlY8VpHOyFek9ugGKvvvjXTZo2EiFEBQG1ad7G8+h4PrNL11ezfyWMV+edn2WU6K6mhZcZ0n1Dv7wGTKB9jg8g43fpybwXUDeMyuiuCI7HwgziyQsaMN0IX5BQHZYxVLfbMnunAFwXO1qPPbVBOdJZLhu8JvnqbLHw1z3OnSTA6vd2ecQk8OBaBGO7dzdsbIYzUUNRE5MjnIA3ezbNu2zXXdAHBXlzNIBxdznJ9hTcTsSgWn+k2X4z8ErHisovaqI+upauNoiumzkqDViu92v0h5X70UvCSiuj97gpG3e83c3tWTwFy+N8uZphCUyEwT4QucgDcuSDK6b0YmEaMTvfJVDJ76Tf\/euAhYtYmIF4riK8I+IrCJBMrdotE0EbNDXsEYTyRQQ0q1ifAgUK+SxLJPvSpC1UTcXakQqPboerxDwOoWL0pXfUXwedMvrWjMtNzgJBErmoiVI99Gjmp8QEsOZnOyub0DF6OLluwMRb3Vawet4Exrl0TYV4R3ZrZF3E0j75wVnCSiQi6r3whm0xhPU3I20yTSGCMo+Oq0s5yRfUVgI0FsVU0iNvu0KZGIzabr5E0UATskwjuQaZf\/RPi7Yu9S+iFxRkADlvtkE9GaSBMdxbpZjYqAneUMhwRA0Oaw5K1C7m0REzSJ2OnBpqSJwJ6xevVqwi3ybH8CFoj0jhsHPT2erpWQ47f6EiTIiWUX2uIuWJWntjbl3+2QCKLsVR2fRlEpY6nq6Fyi6rNpR8sHNYnYGSAM+IQJE8QN6Pfff3\/ADEp25LSSVr5D1pv7ZDmYs1l0ORwpYP8RXwIWOUUisgzetNcKpqGYRh7T3bt3pyNHjlBKSkqDUACnHNtFO\/\/9Fp13STHBuPrTlnep9tgZVJDUh26ePjdg88DWcsap3RknOxa3n4M4cnNzXcUGan\/cyXagLBAhgj4hejr+h2aBHSpEepPd3uHzIe9wYUds3LhxdPvtt4s4s8jPviVs8MYkRZBns61f3tVR3eUhF4c55BCLBQUFrl0kdfuZL3rnYNJGcWdYCwGp4T5luPCrYTORxihUJL7HBWV4uGzIAEe73bt3i6DVcvhI9ZoM5OPjBE73n1PlGe1eGpU9skUhbSmOo57nx9CQc4nmLQ+jrzZX08D0ItreZhDNmDFDvFj9\/dgiEX8L4235IBL8A5HMmlV\/a8vT9YNDZrc2rdZTXmR0lx+\/eypDzm+kiSBeqXzdAvvXbNiwocFlVu40EZSNs0lwRIOmYhQUGvfRqO7yiNEKEgM58LUT8FM5cOAAdevWrYFs55xzDm3atMkV\/d0MXF7KcNR+szt3kB+TCmeEoEVx9Hss77gNXAdkVD2g+ejAunXr6nn9ejvWApGPSQQkgBsMzJ7kXZ+In3B9bFZcPh0oa0XFaxZSu3POp9jsnIAQCOpvEiTCIButJZ\/I\/MZtv+MOU7PHU17kc5cfv3sqQ85vRCI9evRwvXlZTrxJMYFHjx4tNAv2zeGI8EbLGXW5wBMT3sF4VP8STo\/f+OY9jgo\/ePBgKiwsFNdRsFYgy4a\/WXPypInw8srsuhFZTtmmw\/WxpsZXY8hLJI5Mj3NV8lUboaKJWNGoAxlE3Gye2CIRK8sZuSIrIDjJ7EYk8s2SQo9VnDks1TCNL3m5QE9lyHVb0USMBOU3Mq4WMLtqU55QIBn1yIHZtRN2NBFVNrVO9XdZGzLa6VOJzoxoZOIw0kRwbw8bpr25G8njAHI4gR3DKqpu7CDitkjEYawcL84u+I4L4GOB\/KbFzgku7FqxYoVQwWW7A6oAOUO9Z7sDayJwhYctRb2MisVytzuj2kSMPIg92URQzyuvvCLsErDn4IGmgIutcOYHGoGsJbnbnTF6YUGDULUffIdHvqSLrwllrNLT011aG75rSpqIj0POkeyaRByBMfQL8be7vNXo\/6GPpO8tCLWXYUiRiBoqAN0lv6WxKzF9+vSAbW35PlyCpwR\/k0jwtDT4JdEk4qc+YlUcxS9YsECoxXKYRdzght2JtWvXahLxUx\/oYgODgCYRP+DMQXgGDRpEU6dOrbdNCdLgSGDszwB\/i549e\/pBEl2kRsD\/CCDsZSg5TYbUcsbI1wG7B9imBNHceOON1KxZs3qOZ\/7vcl2DRsB5BPASDJSzmK\/SNykSgSaCC71xg7p+NAKhjAA8TQPhbeoERiFPIvJyRg7y7AQ4ugyNgEbAMwIhTSKqYRXXTsA+0lgBkjzDrVNoBJoeAiFNIugO3uI1OsDV9LpLt0gjEHwIhBSJBB98WiKNgEZAk4geAxoBjYBPCGgS8Qk+nVkjoBHwmkTMAqcE+uSu7kKNgEagcRGwTSJMHkZxIuRTmZpMGrdjde0agUAhYItE1Dtg3QmpT20Gqgt1PRqBxkXAFolAVI576Uu08MZtsq5dI6ARcBIBWyQCTQRBbxBcBssaPL169XJSHl1WE0QA1xpUH8qj2Oz+FJed0wRb2LhNamx8bZGI1kQad7CEYu3yAC\/f+hmVbVtDLaeuDsWmBKXMwYCvbRJxCkl1d4dD1slh8eQlk5xeDW\/H0d6dkk2X4wwCfC9K6jVTXAUiQnlU87Z0JLmjM5WcxKUwvqePHENpxUsp6pSetOerEoFv0EZ7l5cznvrOk2FVDqgrl8UBhC+\/\/HLiKwxOO+004sN1SPvEE0\/QzJkzRfBdo3tnPMmmfw8MAnwvypaiWPpgcq2odNl\/icq3HKUDlVGUFV0l7k3B7\/qxjwDwjcyKpdanx1LLNKLuHUncO7NuRXFw3zvj1BavGm0cELIWgvggsLUw0fTv318YdHGdJA7XyfejsDx33HEH4bYw\/QQPAul7PqPwygO0r3g59bhwrBCsNm8u5f9cTc2bXS\/eluVb11D+f5ZSyQ2vUvX6JVR1eE+d3eTUng0++7tlav1W67MitzdpUL+7fM2bVVGL6Pl0MOMxOlhed0nVGaWz6Ov\/fycRiCRnzEOUc3PdlSD+fLxezvjibKZG8uZo5WiofJwfJIKj\/oh8jntDcEIXD0iELz1iOWDsHTlypD+x0mVbRWDDUqotzKewU3tSwtHnqKa4msrOnE21G5ZS+A\/vU3zvUyg8MZIqUwZSReYoov+lR\/HIU\/tjrviOelz12+fd6yns9kUNJZDqog5ujPxqOjefRf2or8fVrnaYli2VYyq3VI7lNEr9ar4w4BjzmcC2NOF6CutxlcAXuCX+MYs2bTtALZMGUfqxXX63QXlNIlbHk5V0TBa4oQ3Blh9++GHXLW1WSeSNN94gXPSkn8AiUGfY2yO0CmgQ+Bx5\/KDYiSnZOJMoYjMlnb+ISnM\/ociMtlS+b5dIGxn7HZVtnyWErYnOopq8cooZcC+Fx7eiyrwvqOzDpylhxKTfGnP4FKLUVuKOFa4Pf3NdMNoWfbOKMh5Z2QAAWSakK1z1GqVedIuQUf4cd\/lvb+3CubdQZGQUJeaMEmmMyi7buoZody4h34nSfCFbyZI7Ke6yByk8IVLIUb3jCzrxSy5F9RomPlcd2kOVn7xFCcPmUHTbPuK7ys2LqWLTEpGvpiy\/Lt32L4kK8wUmopzDe+owGTaHIpu3o5rSfDqx7SUKaz2F4lp0pLIv3hJp8FtBh86U9stEOt52BqUXFovv\/LkrFhQkAm0CyxWEg0NsSW+WM6HmIVteXk779++nFi1aNLioObA0YK82TMDCH7+j1O6DKLLogGvrVky0Na9TUs5NlHrtFDHIj67qSzXHzqCEbve6BjHS4EE6QSBIt\/xOosjNDQQBoXAaQS47E8XF1Zj8uC4Sk7jN\/\/3JlU+QhTJhkAayxZ6VTMcO\/UBxsbFUsnyhkJGfirwvxZ9RzdsJMoiIb0Ul\/10lykrq9yBFndKrjhyVsgv\/Pk3IEt7sCJVsut8USG4Ht8UsodV0yI+0iWf9jYpW\/9YWlgc2ppmTr6N7H32benTIqpfGXm9bS90oJKLeQgYCwQPysGtYDbXI2NwtoUgimEjFP\/9A5S3PotitH4k3LLZrqwrWU\/WRXKrI+0I0D0sVkENS70UUVttwEKtXP6JcTOqEcy8S+TGBi9YsJOzq4A0qEw0mD4gEthNoLNHtf9vlUScVysLEisyKoYrS96kmKpMiiw6K8iIz2rlmCDQblAuS4Lc+0qAdZhMW30Puql\/fFyQS13kCVf60i44tmy\/kTvjDDSKvqD+jrYs0kefYx4+LNCw7CDHylJ6uNHK+qF7DxcsmcfsKqvh0pgsTyKsSGxP01tgu4npTvFizy39oupqIeqs9jKbYbZHtJfL5HDm9rHWEKolY43j\/piooKKDNmxtqAEa1Jhz8jsJ+zKXi88ZQLP1KqYeWUFbC1yJpBaVROaVTTUm1+FyVmEHHqRMVxedQyu5PqCoxk0oyz6hXbPXhPErZtUr8VvH7IZTxz3uotv254nJqbAMnrpsv6pI\/Hxh4HyVkllCz2l0UXXJQ2AMqEzOpOLGLKDvjRB7llf6Rkk8UUVTxQSrJ+j3FhG+j5LDP6ceEhwRRRH\/7IaXs+oQOn32dqA8PPod\/Oocizr2Wjna8SNRdWlZKFZc\/JggnvXQptUwLo215vSgr5oQouzTr90KW6G3TqexYPyo6c5SQu2LZMxQz5AEq6TKImuf9hw7+8LUgvFZ9r6KjHS8U9SNN6jVTKaLntXQi9+8iDcpM63EpVZ45hKK\/WSaWJsfztonvOF3hO1NFvqQBo4R2gTTN71hQD1cQdEFyR7pt7gqaPDibepya1SCN06OqUTQRJxuhScQ7NNlJqSTrDJct43je9+Lv2K79xQXfsr0j4cC3lJJ9JpVH\/kzxR94UE7iititRTRbV5EwX6TEhEtbNF5MFy5UTuUsouaaYwoc\/S6WlpS5BkVZ+sOMWHx8vJgUmEEgIxBJdcsj1GZO6rLRMTChOXzHnaqpOzKSqnHEVvBXSAAARhUlEQVRU89W7lJq0nioiKokqBwmCiPtpOdVGLafq\/Sl0sPYPFHP+dWK3I37ta1TY\/UZKuWgMlfznb5RcU0SFF00U9YEIUD\/acqRZB4roOUy0o33mavE9ygaBxP74L4pL\/g+Fnf5\/6KcjXV2EiLZHFR+q9xltxXcgEJRxtMOF9era37K3gMMsH5OtWdlqONA63D6kZu2y6fQbJLuSd0PFYy6vSUQ+sQunMNUo6rFmhxKEKok05nJG9XJkWwYbGuFVmpQzqp6949i\/ptftqrRuR2WtHqDmHS+hX5+6RNgRsBSR34z+umBaXQahHq4bSwYsRyp+eUkYNcXyYu9SYTdJOGcGVSdl0eHlr1DqqWcIo6oVGeU0KLts50SKadtHlA2jcNn3iynhrL\/5xWjJpBseHi6WM8nJyfVsZ5h\/MjHzdAIZb9q0SdzVPHjw4IAcS\/GKRJhAENcU269wLJs0aRJ98MEHYks2kMGSQ5VEHOJQ28WwoZENi\/hc+M4011obBYJUYIxkVRkq\/fG1I6h03XcU1\/nueuq0PInZWGpbKBsZ3E1+NizWVH5EFXvfFZM9Ku0KRwyLatkxra+myLShYtdJNtLaaIrfkgZ6TnhFIrJhFOtqJhGQy7Rp02jKlCnCvhGIJ9CABaJN\/qwDkyG6fQeiyC11BtFDe+oZGVG30XcRsT2oel+Ki0BkY6E\/5bVTtrzzIwyjBsZHO+XJablsGH+BG0jEaMfG2\/KdzBfoOeEViaDB2EXZt2+fuCzqnXfeoXHjxtH48eOF+oRdlkA9gQYsUO1ysh55+YLJVbH\/L2IShMf\/jmDgLFr9OiUNuMnl2wDtBBMwLru\/ECMyvReVf+d\/K78TbTZa8qjGR2\/r8WfZ3spklC\/Qc8JrEoHwZofonATEU1mBBsyTPFZ\/D5RNRCaQ0g1v0YnKZcIYGpV6hUurMLL6C\/fzrjkNdgICJbdVHI3SGS15nJLbii3FF9nVvN7IHeg54ROJOAmWp7LMTvEGGjBPclr9XXbaguOWlZgQVtLI9cv2D7Zr1B49g2JPH0ZRGe2ErYCXJUaTw5+T0SpOTqXzZjI6Vbcv5Xgjd6DnREiQCGwwZqd4Aw2YpwFhZaJb2R1RY26YxY1wVx8bA2PadxS7CdGtrzJ0\/vLUJv17aCEQ6DnhNYnweRfsxGzZskV4yPnrFjp2i3d3ijcY3N6tBIhh7SD+vGzhyMQ2CVj42RuTXa7rzonkCW0B\/ycPGSOMenjgHVl9oEL8LW\/NyuQDeVBHbfQKsVMRzMbA0JqmwS1tSJCIvDsDOM20BKegBih8zy7KNDrFi0BFQ4cOdapK2+VUbf+CiresotRrp7ryln3xZp0rdWG+y+cCaRADorL0fZEu4vgB8T+7WONvTPaCpesp6rTzxWG1ovcep\/jOKRTZ4qggBfkB8cRAw2h7OxnVB98GOIYlXrBIHNIq37+TUse+Zrt9nAHq9YEDBygzMzOk7jw+meTesGGDONEeqBerV5qIvLzAFi9PcAQIkgMGeT1SlYzuSOT7Nx+nJS8\/S1nnX0EDx012qkrjcoyOnfMx9sJ8ijizD0VmxlJEyWaqicqiKsqmE+\/NJBwj5yPusQcXUvQfulBJ++fE6VVxDH7DuxR28QSRDvE34vKfpvCDX1PlqWOoNjqLIvKXUWTxFqpMHUgVXeo8EMPWvSTqgmNV7KGF4rvyjFFU\/t5yV31RP86n2MTtVHLqc3Timy8pLLWVOF6vn6aNAE60w+0iqEkEXcAqEy9hQCZ86Mfp4M1myxkcLvriwyU0b9UWevSmwZRc8IPhUXAnhox6nBxHw+P6XO86io6dD7hY42BXeFwrcaRbLFf2p1CzUeuECGXbX6ATW1+i4pUHxBHvxJybqHjN6+KIN46By5+bT7ibqn79p8gnliGrNlPlsXJKve1Vkadq\/RJKunISxfWpO+hVe3QDlf33RqF1RGTfIWSo\/XkuwZBK7Yf6xavSCVx1Gc4j8P7779PEiRODn0Scb7p5iUaG1afHXklRP2+k7W0G1juxCNsBHicji6teniCHkg1vUslXb1HSBYPE8XGQRuXu4npbp3AVT7m+lyATLDswseNPe7JuV6TXMFM3bEZC9gBlZye2keA31W8B9aWPGS\/IB\/UlnD3DcUOqN7sFgRwrZnWdTHKHhE0EHQXDKthOfThKmdMeq+op3s4\/rxBEgdgJnw6NF2Ikt46mmsI8uualMIo5vs7nyOJsKIWBE8FpsMtRvOl+qv6fcRN1sjEUhkucYhVHv5u3E8ZQfmDLYI2CjaZhHXq5jSdi1bFJ3obl+uBVybEpnPaqPJkmY6iSX0iQiKwZIGwhYqBiCWMUN9VfHSHHTnj\/imJKqs2oV9UdG7pQ+O63LcdSULdK5c+I91AbuZmiO9QFxUHsBxGpS4kBYTRhrZKBEU7eODb5Up+\/+kqXG1gEQoZE+IzMypUrac+ePcLVXQ025G\/o5NgJD5+bQL0v7EPHk3vQorHnUY8xp9AF91RaOnxl5rfBEbpwmKvk65kUVjWIki+d5DqxaubVqbbbGzLwBbtA1+eLrDqv8wiEBInwKV4ES+7WrZsIA\/DMM8\/Qxo0bafHixSIqu9PLGTOoYVhd9dTtNLRfD+o48HoRx+KJzG9E8nEvvSy8M93Fl2R7B\/tgIEIXyEEsVRIiXTEv4zo9SceXzXctVdhe4e2E1csC5yePuxJPJrxDgkTQWbLWAW2E7SOB2lbiASMD1mb5RHHe46NFN9DPa0uo39XPUZ+XXm\/gUq5qHrCt4FAaP9jhEDaMtn3EITUcf9e2hTp0TqbJGFiaM67NG7xDhkSCAWDIoALGmsHLd\/6Jrpj8MrXsdERsc7JXJwfgeX92X9q38xTTZiTE7qOLxu6mzrcONg1F5wmDz2ccpM+fPSiSweirPsmto+jM4Wl05rBU06LWzT5EiVlRlNQyipIyoygyNsy0PE\/y6N9PDgQ0idjsZ3eAlXz1ptAwEDAYEbvlADyfzO1AP63aLmrDrkpJecsGNd\/2cSxF7F5UL9CuHfGW3bWXvllS6DZL3\/syqe\/9maZpeGlmlgAENGR2azti6bRNHIGQIRE1DAD3i7+2eM363R1gHICn6thckZ2jeuNvcXdHWT5FpQ6lyt0lXgfbYW3DExmo8ttRU4\/trXRpH7W1RD+tKaJt7x+lo3mVgoDa9k4M2LSwI3fAhLJQ0ckkd0iQiHrdpYU+bJDELBaJ3Qu93QEmR6PCDgsOu0E7YaOoCMqzP8XyNrDcCExsLFFY2\/AniXiDr7\/ynEyT0V8Y2inXG7xDhkR8DYPo1IXengBT\/SashN331Mkgjry1JXTdu6fSl88dFEsWLCnc2TY8lal\/1wg4hYCnOeFUPVyOVwfwkBmCIqK0t6EQnb7Q290pXlxdiPMmONcCLUT9bBfUd677mfZ+WV4v26CZLajr1Ul2i\/Jb+ufa7nAtgfAHjLj8pLSJpphmEdR3kuc4uEf3VlKKgVHYb4Lrgn1GIKhP8aoXcRu11opNxB8Xeg8cOJDwL1BPyf4aqiyupY3PV1BiTQb1fKXYVtXV1dVUWFhIzZo1o5iYGFt5rSTeNvZUj8m6zv3RNE3phjTa82qK2zLc5c+bWnczXUKLut0kfhLbEIUlVFJEciVFnrXfbfnAuK6McI9t8ZTA33h7qt\/b372Re8WKFYR\/gXK38FoT8RYUo3y+XOiN8AO4vzc3N9dJkZp0WYn\/OyJQHHbItJ3pNe2pU\/UAiqqNp2a1WfWJoKbuiMGS+NtM899SUncC2d3zWsIVpj93qr6A+lfc5XV+X+vvVjmculUND+n6R36dRq1a1d1n7M8nICQiX3RlFP2Mj\/p7c6E3wAGR4J9+NAIagToEQB6BIBDUZZtEdu7cSaNHjxbXReDxRmVy8kJvPWg0AhqBxkXAFomwRjFixAhxaheE4m0kM3mLV7aj2L3Qu3Hh07VrBDQCtkhE1SBAKo8\/\/jiNGjWKOnXqFDRoQi5cqLV9+3a65ZZbqH379kEjmxZEI9DUEPCZRBA0mTWTYAHn3\/\/+N6Wnpwtie+utt+imm24KqaDCwYKjlkMjYAWBkCIRORgSaz5yhDW2z8ybN48uueQSat26tQhYe9lllwUsNIEV0HUajUBTQsA2iYwZM0bcM2P2WPET8QZANugi74IFC4SWIdtkduzY4Yo6j+jzII7mzZtrEvEGbJ1HI2ADAVskYqNcR5NCA3n11Vdp0KBBNHXqVBEACSQiX6AFOwjff7N161bq2rUrtWvXTpDIsGHDhFOXfjQCGgHnEQgJEuFmQ\/PgKGpMInJoRmhJcMPHMgZLmtTUVEE2gwcPdh45XaJGQCMgEGiSJOL0vTd6rGgENALmCIQ8iaxdu5ZwH7C8nAmm7WY9+DQCTR2BkCYRM8NqXFxcU+833T6NQNAgENIkAhR5i9foTE7QoKwF0Qg0YQRCikSacD\/opmkEQhYBTSIh23VacI1AcCCgSSQ4+kFLoREIWQQ0iYRs12nBNQLBgYAmkeDoBy2FRiBkEdAkErJdpwXXCAQHAppEgqMftBQagZBFQJNIyHadFlwjEBwIaBIJjn7QUmgEQhYBTSIh23VacI1AcCCgSaSR+gE3AM6dW3fRuPr4K7BTIzXVr9XK17Ei+Pd9993nClolV8xBxnE8wsqtjUZR9PzakBAuXJNII3UeSATXbuAEsj4w6F0nqLcNOEkikAjlIUqe7iP3\/aNJxLvx63MuTSK+QciaRe\/evUXkOp70TmkiKE+9IsU3iZtubk0ijdS3VkiEVep+\/frRY489RvJJZTlANZpgdImYvGQaO3asCBcpx1\/hSHAcxMlM5ZfLUU9L8+2Ft956K40fP96FpiqPu\/uXIcfw4cNdZOCJEPC7GuXOUx61bSp+LLjaPjkEp9YYjSeLJpEgJxFMMDzz5893RazHwJ4zZ069gNW4lfDOO+90TURMfExwzsdEgADWHMTJComo5fClY0wS\/JnLxURT83CQbVk+tGHx4sVCPsTPVZd2nkjWaHL7spxhkgOhyjYTI7JqpCETtNVqEmmkrvE0SSAWD2z5LW30HdLKk7KgoEBcdfrss8+Kmwpl1Rx\/WyURnvxyOcgvy47I\/+oSQs3n6W2uTn6zNnJXmWlM8q2KZt0KjUw1rHJ5jI2scbAsyKPDbmpNpJHowrhas90ZWZ02GsBmb1v5jQkSQfmy9qJOfkwcT5qITExpaWmuhvASBuXjqg61LplEsNOEC87c7YqopOFOozAjV7vLGblXVM1O\/s3I9hJUAykIhNGaSCN1gh1NRH4LunvbMgFt3LjRtVSQJ796xYYVEpk4caIhQrwNbZVEZAOoUYGybLNnz3a7c2WmqXiznFGXZ6psdreGG2k4NWq1mkQaCX5fSMRsB4KbImsKMonIdfqiiciQGdVlVxNBeaxJgTAhp2polet0ikTM7CBaE7E3KTSJ2MPLsdTekoiZnUKezHZsIkb2FjYumr3ZZa0BNhF3yxmUZaWt\/MZPSkoiXD7GF5QZAe7OJmJni9eKXNom4nnIaxLxjJFfUvgygNU1vNGbWbVn8JYm76KgUbBV4GFnKrbTyMZHs50WNrZ60kRAIka7M0YEpcrobkvV190Zd3YQucP17ozn4a9JxDNGfknhC4lAINXP4cknn6znZ6GmAXngLV9UVOQiDdV3A2XgRkE88g6GagSWfUCskAjKU+syis5vRDZm4PviJwKfFnd3Ssvt87Sz5JfBEWKFahIJsQ7zRVwrxOVL+b7m9bQrE2hbhfZYtdajmkSs4dQkUgU7iUA+VQtyB7x6dsbpTtJnZ6whqknEGk5NIlWwkogdW4jaEfIpXic7SZ\/itY6mJhHrWOmUGgGNgAECmkT0sNAIaAR8QkCTiE\/w6cwaAY2AJhE9BjQCGgGfENAk4hN8OrNGQCOgSUSPAY2ARsAnBDSJ+ASfzqwR0AhoEtFjQCOgEfAJAU0iPsGnM2sENAKaRPQY0AhoBHxCQJOIT\/DpzBoBjcD\/A6ksqqc96ODFAAAAAElFTkSuQmCC","height":164,"width":273}}
%---
%[output:51e67af5]
%   data: {"dataType":"text","outputData":{"text":"Saved C:\\Users\\Lab\\Documents\\MATLAB\\measurements\\funcionTransferenciaEscalonada_20261130_182146.mat and .csv\n","truncated":false}}
%---
%[output:6e189ea8]
%   data: {"dataType":"text","outputData":{"text":"Generator output and PSU outputs switched OFF\n","truncated":false}}
%---
