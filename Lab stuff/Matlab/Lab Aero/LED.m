%[text] # LED I–V Sweep
%[text] Sweeps channel 2 from 0 to 20 V in 0.5 V steps of the Siglent SPD3303C. At every step the script waits `settleTime` and then reads the current with the Rigol DM858, wired in series as an ammeter. The SPD3303C cannot output negative voltages, so after the positive sweep the script pauses and asks you to swap the CH2 cables, then repeats the sweep, which is stored as 0 to −20 V. Both halves are combined into one I–V curve, plotted and saved to `measurements`.
%[text] **Wiring assumed:** PSU CH2 drives the LED branch, with the DM858 A and COM inputs in series in that branch. For the negative sweep, swap only the two CH2 leads at the PSU (+ and −) and leave the DM858 where it is; the meter then reads negative current by itself.
%[text] **Safety:** both outputs are switched OFF while you swap the cables and switched back ON when you click Continue. Current limits for both channels are set before any output is enabled.
%[text:tableOfContents]{"heading":"Contents"}
%%
%[text] ## Parameters
ch1Voltage    = 5;      % V, fixed CH1 voltage
ch1Current    = 0.1;    % A, CH1 current limit
vMin          = 0;      % V, CH2 sweep start (magnitude)
vMax          = 20;     % V, CH2 sweep end (magnitude)
vStep         = 0.5;    % V, CH2 sweep step
ch2Current    = 0.1;    % A, CH2 current limit (protects the LED)
settleTime    = 2;      % s, wait at each voltage step before measuring
dmmNplc       = 5;      % DMM integration time in power-line cycles: 0.4, 5 or 20 (slower = less noise)
sweepNegative = true;   % pause for the cable swap and run the negative sweep
negCurrentSign = 1;     % set to -1 if your swap makes the DMM read positive current on the negative sweep
turnOffAtEnd  = true;   % switch CH1 and CH2 off after the sweep
outFolder     = fullfile(pwd, "measurements");
%%
%[text] ## Connect to the instruments
%[text] `connectLab` is in the main MATLAB folder (`userpath`), which is on the path by default; it is added here only if MATLAB cannot find it. It opens all four instruments, or reuses connections that are already open, and prints their identification.
if isempty(which("connectLab"))
    addpath(userpath);
end
lab = connectLab(); %[output:09d5a933]
%%
%[text] ## Power supply: CH2 at 0 V
%[text] `OUTPut:TRACk 0` makes CH1 and CH2 independent (not series or parallel). The SPD3303C needs a short pause after each command.
psu = lab.psu;
psuSetup = ["OUTPut:TRACk 0", ...
    "CH2:CURRent " + ch2Current, "CH2:VOLTage " + vMin, ...
    "OUTPut CH1,OFF", "OUTPut CH2,ON"];
for cmd = psuSetup
    writeline(psu, cmd);
    pause(0.15)
end
pause(0.5)
%%
%[text] ## Multimeter: DC current (ammeter in series with the LED)
dmm = lab.dmm;
dmmSetup = ["*CLS", "CONFigure:CURRent:DC", "CURRent:DC:NPLC " + dmmNplc, ...
    "TRIGger:SOURce IMMediate", "TRIGger:COUNt 1", "SAMPle:COUNt 1"];
for cmd = dmmSetup
    writeline(dmm, cmd);
    pause(0.1)
end
dmm.Timeout = 10;
pause(1)                                  % let the meter settle on the new function
%%
%[text] ## Positive sweep: CH2 from 0 to 20 V
%[text] At each step CH2 is set, the script waits `settleTime`, then `READ?` triggers one DM858 reading (in A). The voltage the PSU actually delivers is also read back, which shows when CH2 hits its current limit.
vSet = vMin:vStep:vMax;
iPos = zeros(size(vSet));
vPosMeas = zeros(size(vSet));
for k = 1:numel(vSet) %[output:group:53e9306f]
    writeline(psu, "CH2:VOLTage " + vSet(k)); pause(0.1)
    pause(settleTime)
    iPos(k) = str2double(writeread(dmm, "READ?"));
    vPosMeas(k) = str2double(writeread(psu, "MEASure:VOLTage? CH2")); pause(0.1)
    fprintf("V = %+5.1f V (PSU %+7.3f V)   I = %+12.9f A\n", vSet(k), vPosMeas(k), iPos(k)) %[output:267b2394]
end %[output:group:53e9306f]
writeline(psu, "CH2:VOLTage " + vMin); pause(0.1)
%%
%[text] ## Swap the CH2 cables
%[text] Both outputs are switched OFF and a dialog asks you to swap the CH2 + and − leads. Click **Continue** to switch the outputs back on and run the negative sweep, or **Skip** to keep only the positive half.
if sweepNegative %[output:group:29232d73]
    writeline(psu, "OUTPut CH2,OFF"); pause(0.15)
    writeline(psu, "OUTPut CH1,OFF"); pause(0.15)
    answer = questdlg("Both PSU outputs are OFF." + newline + newline + ...
        "Swap the CH2 + and − leads at the power supply, then click Continue to run the negative sweep.", ...
        "Swap CH2 cables", "Continue", "Skip", "Continue");
    sweepNegative = strcmp(answer, "Continue");   % closing the dialog counts as Skip
    if sweepNegative
        writeline(psu, "CH2:VOLTage " + vMin); pause(0.15)
        writeline(psu, "OUTPut CH1,ON");       pause(0.15)
        writeline(psu, "OUTPut CH2,ON");       pause(0.5)
        disp("Cables swapped, outputs back ON. Starting negative sweep.") %[output:204d640f]
    else
        disp("Negative sweep skipped.")
    end
end %[output:group:29232d73]
%%
%[text] ## Negative sweep: CH2 from 0 to −20 V (cables swapped)
%[text] The PSU again steps from 0 to 20 V, but with the leads swapped the circuit sees 0 to −20 V, so the voltages are stored with a minus sign.
iNeg = [];
vNegMeas = [];
if sweepNegative %[output:group:90ed186d]
    iNeg = zeros(size(vSet));
    vNegMeas = zeros(size(vSet));
    for k = 1:numel(vSet)
        writeline(psu, "CH2:VOLTage " + vSet(k)); pause(0.1)
        pause(settleTime)
        iNeg(k) = negCurrentSign * str2double(writeread(dmm, "READ?"));
        vNegMeas(k) = -str2double(writeread(psu, "MEASure:VOLTage? CH2")); pause(0.1)
        fprintf("V = %+5.1f V (PSU %+7.3f V)   I = %+12.9f A\n", -vSet(k), vNegMeas(k), iNeg(k)) %[output:7a5cd81c]
    end
    writeline(psu, "CH2:VOLTage " + vMin); pause(0.1)
end %[output:group:90ed186d]
%%
%[text] ## Combine both halves
%[text] `V` holds the signed set voltages from −20 V to +20 V and `I` the measured currents, sorted by voltage. `Vmeas` is the voltage the PSU reported at each point.
V = [-vSet, vSet];
I = [iNeg, iPos];
Vmeas = [vNegMeas, vPosMeas];
if ~sweepNegative
    V = vSet;
end
[V, order] = sort(V);
I = I(order);
Vmeas = Vmeas(order);
disp(numel(V) + " points, I from " + sprintf("%.6f", min(I)) + " A to " + sprintf("%.6f", max(I)) + " A") %[output:4adf14cb]
%%
%[text] ## Plot the I–V curve
figure(1) %[output:696cc5f0]
yyaxis left %[output:696cc5f0]
plot(V, I*1e3, ".-", LineWidth=1.5, MarkerSize=12) %[output:696cc5f0]
ylabel("Current (mA)") %[output:696cc5f0]
yyaxis right %[output:696cc5f0]
Y = (diff(I)/vStep);
plot(V(2:end),Y*1e6) %[output:696cc5f0]
ylabel("Admitance (\mu S)") %[output:696cc5f0]
grid on %[output:696cc5f0]
xlabel("Voltage (V)") %[output:696cc5f0]
title("Circuit I–V curve " + " V swept ±" + vMax + " V in " + vStep + " V steps") %[output:696cc5f0]
fprintf("R at Vmin = %+5.1f,    R at Vmax = %+5.1f", 1/Y(1), 1/Y(end)) %[output:7cb2678c]
%%
%[text] ## Save the data
%[text] The sweep and all settings go into a timestamped `.mat` file, and the sweep alone into a `.csv` with columns set voltage (V), PSU-measured voltage (V) and current (A).
if ~isfolder(outFolder)
    mkdir(outFolder);
end
stamp = string(datetime("now", Format="yyyyMMdd_HHmmss"));
sweep = table(V', Vmeas', I', VariableNames=["Voltage_V", "PSU_Voltage_V", "Current_A"]);
info = struct("ch1Voltage", ch1Voltage, "ch1Current", ch1Current, "ch1Vmeas", ch1Vmeas, ... %[output:group:50008dee] %[output:9f6c004b]
    "vMin", vMin, "vMax", vMax, "vStep", vStep, "ch2Current", ch2Current, ... %[output:9f6c004b]
    "settleTime", settleTime, "dmmNplc", dmmNplc, "sweepNegative", sweepNegative, ... %[output:9f6c004b]
    "negCurrentSign", negCurrentSign); %[output:group:50008dee] %[output:9f6c004b]
matFile = fullfile(outFolder, "ledIV_" + stamp + ".mat");
csvFile = fullfile(outFolder, "ledIV_" + stamp + ".csv");
save(matFile, "sweep", "info");
writetable(sweep, csvFile);
disp("Saved " + matFile + newline + "Saved " + csvFile)
%%
%[text] ## Switch the outputs off
%[text] Runs only if `turnOffAtEnd` is true. The connections stay open in `lab` for further commands.
if turnOffAtEnd
    writeline(psu, "OUTPut CH2,OFF"); pause(0.15)
    writeline(psu, "OUTPut CH1,OFF"); pause(0.15)
    disp("PSU CH1 and CH2 outputs switched OFF")
end

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"onright"}
%---
%[output:09d5a933]
%   data: {"dataType":"text","outputData":{"text":"dmm    OK   Rigol Technologies,DM858,DM8A280400267,00.01.00.00.22\nawg    OK   Siglent Technologies,SDG1022X Plus,SDG1PA0C900951,V1P.1.1.1.42R2\nscope  OK   Siglent Technologies,SDS812X HD,SDS08A0X904829,4.8.12.1.1.6.5\npsu    OK   Siglent Technologies,SPD3303C,SPD3EGGQ901407,1.02.01.02.03,V2.0\n","truncated":false}}
%---
%[output:267b2394]
%   data: {"dataType":"text","outputData":{"text":"V =  +0.0 V (PSU  +0.000 V)   I = -0.000000275 A\nV =  +0.5 V (PSU  +0.510 V)   I = +0.000082445 A\nV =  +1.0 V (PSU  +1.010 V)   I = +0.000165115 A\nV =  +1.5 V (PSU  +1.520 V)   I = +0.000247814 A\nV =  +2.0 V (PSU  +2.010 V)   I = +0.000330509 A\nV =  +2.5 V (PSU  +2.500 V)   I = +0.000413149 A\nV =  +3.0 V (PSU  +3.010 V)   I = +0.000497090 A\nV =  +3.5 V (PSU  +3.500 V)   I = +0.000656493 A\nV =  +4.0 V (PSU  +4.010 V)   I = +0.000850226 A\nV =  +4.5 V (PSU  +4.500 V)   I = +0.001047742 A\nV =  +5.0 V (PSU  +5.010 V)   I = +0.001433999 A\nV =  +5.5 V (PSU  +5.510 V)   I = +0.001664077 A\nV =  +6.0 V (PSU  +6.010 V)   I = +0.001895184 A\nV =  +6.5 V (PSU  +6.510 V)   I = +0.002126444 A\nV =  +7.0 V (PSU  +7.020 V)   I = +0.002358087 A\nV =  +7.5 V (PSU  +7.510 V)   I = +0.002589837 A\nV =  +8.0 V (PSU  +8.000 V)   I = +0.002821882 A\nV =  +8.5 V (PSU  +8.510 V)   I = +0.003054464 A\nV =  +9.0 V (PSU  +9.000 V)   I = +0.003286319 A\nV =  +9.5 V (PSU  +9.510 V)   I = +0.003519013 A\nV = +10.0 V (PSU +10.010 V)   I = +0.003751696 A\nV = +10.5 V (PSU +10.510 V)   I = +0.003984817 A\nV = +11.0 V (PSU +11.010 V)   I = +0.004217796 A\nV = +11.5 V (PSU +11.500 V)   I = +0.004450929 A\nV = +12.0 V (PSU +12.010 V)   I = +0.004683881 A\nV = +12.5 V (PSU +12.500 V)   I = +0.004917447 A\nV = +13.0 V (PSU +13.010 V)   I = +0.005151151 A\nV = +13.5 V (PSU +13.500 V)   I = +0.005384743 A\nV = +14.0 V (PSU +14.010 V)   I = +0.005618742 A\nV = +14.5 V (PSU +14.500 V)   I = +0.005852634 A\nV = +15.0 V (PSU +15.010 V)   I = +0.006087312 A\nV = +15.5 V (PSU +15.510 V)   I = +0.006321828 A\nV = +16.0 V (PSU +16.020 V)   I = +0.006556487 A\nV = +16.5 V (PSU +16.510 V)   I = +0.006791254 A\nV = +17.0 V (PSU +17.000 V)   I = +0.007026321 A\nV = +17.5 V (PSU +17.510 V)   I = +0.007261677 A\nV = +18.0 V (PSU +18.000 V)   I = +0.007496907 A\nV = +18.5 V (PSU +18.510 V)   I = +0.007732219 A\nV = +19.0 V (PSU +19.000 V)   I = +0.007967633 A\nV = +19.5 V (PSU +19.510 V)   I = +0.008203631 A\nV = +20.0 V (PSU +20.010 V)   I = +0.008439592 A\n","truncated":false}}
%---
%[output:204d640f]
%   data: {"dataType":"text","outputData":{"text":"Cables swapped, outputs back ON. Starting negative sweep.\n","truncated":false}}
%---
%[output:7a5cd81c]
%   data: {"dataType":"text","outputData":{"text":"V =  -0.0 V (PSU  -0.000 V)   I = +0.000000304 A\nV =  -0.5 V (PSU  -0.510 V)   I = -0.000082492 A\nV =  -1.0 V (PSU  -1.010 V)   I = -0.000165217 A\nV =  -1.5 V (PSU  -1.520 V)   I = -0.000247978 A\nV =  -2.0 V (PSU  -2.010 V)   I = -0.000330711 A\nV =  -2.5 V (PSU  -2.500 V)   I = -0.000413369 A\nV =  -3.0 V (PSU  -3.010 V)   I = -0.000496016 A\nV =  -3.5 V (PSU  -3.500 V)   I = -0.000578566 A\nV =  -4.0 V (PSU  -4.010 V)   I = -0.000661261 A\nV =  -4.5 V (PSU  -4.500 V)   I = -0.000743903 A\nV =  -5.0 V (PSU  -5.010 V)   I = -0.000826595 A\nV =  -5.5 V (PSU  -5.510 V)   I = -0.000909194 A\nV =  -6.0 V (PSU  -6.010 V)   I = -0.000991975 A\nV =  -6.5 V (PSU  -6.510 V)   I = -0.001074700 A\nV =  -7.0 V (PSU  -7.020 V)   I = -0.001223469 A\nV =  -7.5 V (PSU  -7.510 V)   I = -0.001311041 A\nV =  -8.0 V (PSU  -8.000 V)   I = -0.001398526 A\nV =  -8.5 V (PSU  -8.510 V)   I = -0.001486148 A\nV =  -9.0 V (PSU  -9.000 V)   I = -0.001573557 A\nV =  -9.5 V (PSU  -9.510 V)   I = -0.001661156 A\nV = -10.0 V (PSU -10.010 V)   I = -0.001748667 A\nV = -10.5 V (PSU -10.510 V)   I = -0.001836557 A\nV = -11.0 V (PSU -11.010 V)   I = -0.001924193 A\nV = -11.5 V (PSU -11.520 V)   I = -0.002011824 A\nV = -12.0 V (PSU -12.010 V)   I = -0.002099593 A\nV = -12.5 V (PSU -12.500 V)   I = -0.002187216 A\nV = -13.0 V (PSU -13.010 V)   I = -0.002274975 A\nV = -13.5 V (PSU -13.500 V)   I = -0.002362660 A\nV = -14.0 V (PSU -14.010 V)   I = -0.002450529 A\nV = -14.5 V (PSU -14.500 V)   I = -0.002538347 A\nV = -15.0 V (PSU -15.010 V)   I = -0.002626587 A\nV = -15.5 V (PSU -15.510 V)   I = -0.002714759 A\nV = -16.0 V (PSU -16.000 V)   I = -0.002802983 A\nV = -16.5 V (PSU -16.510 V)   I = -0.002891300 A\nV = -17.0 V (PSU -17.000 V)   I = -0.002979668 A\nV = -17.5 V (PSU -17.510 V)   I = -0.003068090 A\nV = -18.0 V (PSU -18.000 V)   I = -0.003156449 A\nV = -18.5 V (PSU -18.510 V)   I = -0.003244800 A\nV = -19.0 V (PSU -19.000 V)   I = -0.003333163 A\nV = -19.5 V (PSU -19.510 V)   I = -0.003421865 A\nV = -20.0 V (PSU -20.010 V)   I = -0.003510614 A\n","truncated":false}}
%---
%[output:4adf14cb]
%   data: {"dataType":"text","outputData":{"text":"82 points, I from -0.003511 A to 0.008440 A\n","truncated":false}}
%---
%[output:696cc5f0]
%   data: {"dataType":"image","outputData":{"dataUri":"data:image\/png;base64,iVBORw0KGgoAAAANSUhEUgAAAREAAACkCAYAAACw5Br8AAAAAXNSR0IArs4c6QAAIABJREFUeF7tXQ10VdWV3mAw4TckkJBEBLUQRahgnSr+DaBQaCvYoYYfZ42ICEhRRkVFpBVsGxUVZKxWLSIy0yIYp62gU6lSYWwV1xodUBEExgLSBAIEEQxJjTJrX9zP\/U7uz7n3nnPffTfnrsUi773zs\/c++3x3n33O2bvV8ePHj4N5jASMBIwEAkqglQGRgJIz1YwEjAQsCRgQMYpgJGAkEEoCrS6++OLj1dXVViP9+\/eHJUuWQGFhIRw7dgzuvPNO6\/v7778f2rZtG6ojXtmu7UcffRSGDx8OvXv3TutHlo66ujqYNGkS9OjRI43e7du3w8SJE2HkyJEwa9YsZTzobmjDhg1w9dVXw3333Qdjx45Ndbdy5UqYPXs2LF++HAYOHKibDF\/tO42hVyPEE5YrKyuDpUuXpvSA5IC\/4Rja6aKTTObPnw+rV69Oaw\/bIZ246aab0mTrRSf+TvqI7eLjNg6cLyf6\/dLuRSPytmbNGrjxxhu9iir7vdWKFSuOk5I6CV1Zbw4NoSB\/8YtfNBtsPmgyYGZHf5wnnZtc7UCRFHj37t0psNc9NrLtu42hWxvihMYxxJcaggXyiy+GcePGwbBhw6y\/ETjFl4Hdi8LppSLLj1M55HPFihWW\/F955RVHvcX6nBenl7BK2olnOxmF5dutfqv6+vrjdgyKFsCmTZusN+PUqVPhySeftP7HwURB4WcRafF7fIugsLF9btVgWfo8evRoy1KgR0R2WUsE69u9vTkdaGGJjx39nD6uzDQ4NPCDBw+GdevWwbnnnms127p169SbUuyXv5Wc3qh2tPE3qZeSEF1kWZIs+QTv3r27Jfu3337bAm36TCBN44yfuWUq8ox9EB+8jtvbmcbH6+1NL5SDBw9aOkflncbSDlzdrA074ELaLr\/8cli4cGEza4jGRdTFPXv2WLprZ9FQWbSs3Cxgv7QjLXbjjGOF40oWEo0NATGOER8b6vfTTz+1vl+\/fn0zvp3mtqinjj4RNxAhoXBUxgHnApUFEZykq1atUmKJiG8fEqATMjvRP2rUqDTQE9uhQTzvvPNSoMHbQiHztyafPOXl5Y5vVHFwRFB0m4TieD3yyCMpEOdjQ290VCqcnEQPvu2\/9a1vpcZQlAFNGOKZgIOWWzKWiBeI0PihHOze9G59iBanW1k7EMEXIZeHnc6IIO4G6vQbTV5xmcbH2g\/tbuMs6p1Yls8z8WXSpUuXNHcAjS\/KBH9zAkvs0zeI0FvBC2kzASJkQtLbW3yT8YFzo18UvhOI8DcQKeZDDz1kdeP2BpUxc7ENERQ5MIhWFV+ri5YO55UsP7Qk0JocNGgQ3HbbbZZV8s4776SBudtLwk1BRb8Wf6PxMeD+Hk4\/WbkiEMgAA\/I+Y8YMV3+eHYiQzoiWGbfS\/YAIB0yyEpyWoXxJ40W72ziL9Il8ch0lmsgCRT65fGnuuFmWNJaBQcTLtNYBItdffz1MmzbNWjOLDykkHzw00WhJJU46N\/qDgAifqEibuJQjM5Po5kuFZsywL0iOCE442d3Wu9wJiU1wMKF20GRfu3atZbqjUnXs2BE2b95svfkXL16cWpoSCfQGxc\/8beQHRKgtN0uEgIbLxQ+IcHquu+46mD59uu0ygy8H6CXgpqtBQUQcU1m\/nxftpFv4kqJHXLqQjoj6QOVxroiWpggiBKZcb52Wob59IqIlwpGMC04HiMjsEvG3NyK\/06Rz87UEARHknRSlqKgorV8vv4wbiJAikC9KZleGm9IcXBGEiDa0QEgRnd78nC7xraYSRMicd9qZ8fKJEJ0kf\/JV8V0eN15kQcSPT8QPiHDd8aKdtyuOs+h8dvML2em\/E9DR+Di9+Bx3Z5wcblyJeae0pqJJy3+jtxitp\/Ezd7Sq8omQgLn5LOvEE+nnirVt27aUUxn9QU6Dwx1evN+gPhHkhyuKm\/UiWlbiW99J4cg3guPG+XLyiSAIodVCMvHjE7EDSyeZcd7RX0P0uDkqeVtuzmsnx6rdJoC46cCXeCgDWgriEs5OZ1AP7JYOoixkaXcbZ9HfJuMTQUuD+4LoiISd\/8TJYEg7J8LfBE6OVXFSOnlwudLiWw+fTp06WY5IEUTIaYfLFPFchJvF4PQGpwkks2Rwol8cVG7VOIGInaedvyXxfAc+srszIiiSxeDEt+i1F8vzLXDRsUZ+DG4C2+3O4ITG5RCCD2+f9y2OoZtPBHkhuRBfXA9lJxfW5f4CkQYVlojXS0q0ODnfXrooSzvS4DbO4rIQy6OT32l3Bn\/HJS2BHZ0Tw+85\/W6OYW0nVl\/dchAW\/3kPPD2hL7Q\/OceS\/xPrP4a7Xthh\/f3c5HNgaJ8uTvPBfB8zCbiZxjEjNbHkHKr6KRx6bq7FX7sLx0LJrSusv7+o+xv8bc5F0HRgN+SWXwylc\/4LWrfrBF\/Wfwo1ld+Dxm1\/gZyuPeCUyjfgpMJTrDpBXs5OgtUCIgQWw\/oUpkDkveqjcPvzH8Kyif3gvT1HmwFMYkc+IYwZEMnsQDZuewtqFlRA6cwqyOna3QKNwgkLocPAH8LeheMg99SzIf\/7N1ugkT\/yFut7BJ3Gjz+wwIbKFFTcHX8QQQtkR229Rehr2+pSIILAQp+PNn4BE5a+Dw9edSZ8s6xDZkfH9G4kkAUSQGuj+mcjoHjaUxaI8L85oBBwFN\/wKwtQ2g34DiBwHN3wn3B49cMpK0Uly1osEVq6iCCyvfYzWFBxFuw70gijHtsIlVf2MksalaNp2kq0BGjZgkzS0oSDS275BZb1Ub\/xj1B880qoXTQ2ZZUgiNQtuzVtSaNKWLECkd11DYBO1tb1B1TxZ9oxEsg6CZTkNlnXEXKKTkvRzkEAvyTro235wJRV0iJAxG05gwAy\/dkt8PZLyyBv66qsG3hDsJGAKglcU3oIpgwbAMXTl6aAhPs3sB\/0ceBTdO2CNP9IopczXo7VP+\/4BEb98n\/h8SuLoGfuUVXjEVk7u3btgq1bt1onQXNyTuxGZdtjeIjHiOXvWAu5L\/wYSue9Bm37DraI4pZIq7yOaf6OII5VlZxGtpwhPwlu8Ra0bwO\/nzYgzalKILLqR+fCJb06q+QxkrYaGhqgpqYGSktLIS8vL5I+VXdieFAt0WDtHdu8DmrmDUkDEWxJZouXb\/3yLV6+9RuMKuda2kDEL6EGRPxKTH35KEAEJ8ihqnvSTHWVnETBg0p67dpyAhHd\/QZt34BIUMkJ9ZKgvFHwoHuCRMGDIpVxbEa3jFTTb0BEkUSToLxR8EATpGj6Uug4+FpF0v+6mSh4UE600KABkYASNsuZgIJTWC2KCXhk3TOw\/7GJYEDEeeAMiARUagMiAQWnsFoUIHLouXvgUNU8KKiYBwVjTtwDUflEwYNKeo1PRKE0DYgoFGbApqKYgAZEvAfHWCLeMrItYUAkoOAUVosSRNAfgksa1U8UPKimWWzvow+3QvW8IXDej59NnRPR3WeY9o1jNYz0WN0kKG8UPKA\/BP0iBkTsFQ9PbuOhS\/y\/R2EePDquT+zPTRkQMSCSkkCUIJLXdzCUzXtNkfS\/biYKHpQT\/VWDHEB4H3ULh+jqUkm7BkSUiBEgm5WXRBAFD2imN2xeBwZEvlY8BA98yAIRVXLjjy+0rJK4PgZEFI1MFBNQEamOzUTBA4EI3lDt8cu\/KmcpCh5UEu1kfVAfCB4IInF+DIgoGp1sU147tqPggUAE+z+j6rgi6WffcsbL+kCOjE\/Ep3qY3RmfAtNQPAoQ2f2j0y3Km\/bvbLEg4mV9oHxKm\/bC\/0wtNbszfvTcgIgfaekpGzWI4HKGB95RwVUUPIShUxZA5tXNhytmLzIg4kfYBkT8SEtP2Sgm4EcVraztXdzmbWkg4gUguHyZNfx0+EG7rbahAPSMunOrGMOkdsFVzQoUz3zeCgRNj\/GJKBqZKCagIlIdm4mCBw4iPOiOKt6i4MEvrV7+DwQPjKNDOzCZPrFK4MFjkxDPPEYJgYkBEb8a4VA+jsrrlzXdPKAfBH0ieFIVD521BBCRsT7EA2VOIGKljagcDl\/WH07LLxMk74yTbmBb+5+ZCRgtHnPXuD0H\/v12KLjiZjAg4nemGRAJLDECEQQPjNyl4yavbiD0w7wMgNht39qBiBjVHUMidrioInDeGT98eJU1IOIlIcnf46S8kiQ3K6abBz45kg4iMgDidKTdDkRwiXH0japU1jsaPLJCKJGVikDNZPHk9R9h9cctIDGTHtJhQCTojBPq6Z6Aish0bUY3DzQ50KFaPXeI5WBVHQ5ANw9e4+DX\/2HXnhOIYPKpL+o+TkuXebzhiPKUETxbHvlA7LLqGceqlzb4\/D3TyuuTXNviunlIOoiEsT74gFC4BO4zQgvjyJ+WWMmneLT3TpdPUgoiaNnsXTAWSmautPL2ohVS+\/j1UPaTl63P4u+elgimxByz+N1mCqcjGbfZ4lUBA+Ha0A0iFNUMT6riydU2RacpDwegmwcnCcsAiOzxdZKTmDKCp8HUlXdGBAnKqEdJwqVBhMBj4oWlVtpL\/nz29ya4btlmeGVLHagEEwMi4QBARW3dEzBpIEJLF5S90+U5\/M3v8XUvx2qb7n205p2h5QxaOZhpr+Nlk6x8vvgQeKGvxHE5g3lyH3j5r\/DTK3tB+5PdkzAtfHUn\/PMFpdCtY25oHTYgElqEoRvQDSJoptMhM9zi\/Xz\/TuXhAHTzQEL2sjwIPPj5D9kBctri5Ye\/+BkOvsWrIu+MXXv03cm9L2zm3DWOVdmR9SgXlfIqIjcjPpGkgIgsgAQNKJTpw2Z+dcyAiF+JOZQ3IOItSLQ+cILg7gwHFO+a8iV0j4MsgMj6P+w4SzSIYD7dHzy+Ebq2bwOrpg9QsowhIZrljPxE0VVS9wTkSxjagVAdDkAnD7IAEtQCoXFNHIgQcBz67HOLx3uv7AU3DDpVuR4bEFEuUt8N6pyASAzuyOCDYRG5k9U3oS4VdPHgBiDkOMX\/VUQgSwSIcOAY1qcQnp7QF+5+YQd8t18RDO3TReWYp9oyIKJFrL4a1TUBiQi+rUsgovomr2oeZA6PhVm6xHU5w52rSGPrdvlQOmcN5JZf0IzkZj4R3J2ZsWIrPDLurLTlysyqrQZEMvAG9IUCIQurnoAiORxE+MEzlTFFVPLgtXzxu3UrOzxxtEQ4qIhH320dqwgkox7bCNtr61NLmO21nxkQMSAiOw9sy+ENXjrqrmuiqAIRGQBRbYFkg0\/E7g6P1O7ME+s\/hrte2JFSjCB+EX5IDRvqXdwuzTlrljOh5qeSyqomoBMxHET4jd62fQcroR8bUcGDDICEdZ66MawLYFUIWfrEqltnCChL36z2vTuD1s2Epe\/Dg1edCd8s69CsCwMiKoY4XBsqJqAbBRiQiF\/\/Fz+Ho\/5E7TA8yPg\/ghwe88tXHEBE9IlwHgrG3JM6wYrfu1oiTndnRCtCRkjorL39+Q9h2cR+tlvDBkRkpKi3TJgJKENZXEHECzyQN13+Dzu5xQFERLp4RDP6jXwjjiBCfpHKK3sp2ZHxWhIZEJGZhnrL6AQRu+ULX96o4swvD15LFwIQXf6PbAERt\/FxBRG7XRoVg20HUAQii8acCRXndVPRTaRtNDY0Qs3evVDSrRvktY1vtjI3oWjl4eBuqLnpDCiYsxby+g6yyNj\/r72g7T9eAx1+eOJyl9RzcHd6sS49AOi7g7ugqakJDuzfD50LCiAvL89KTSHu\/vDvKn+9zsp7S09Z097U39U5JYCfx59fAj0K2qa+x\/pOD94Hsnuaap3rUHmxXR3hI71kjMuYQy8ugq7XPOhVFKTCI6L1gLsy4k1ez9Y9CpCTdUh5YergGoHI5EtOgSmXdg\/bReT1GxsbYf\/+\/VBUVAS5ueEvJEbOAABo5WHb69Bq0Qg4fvPLAOWXWuy1engEQN1ugMIeJ\/7nz8FdmRBB8z679Gz+HdLr9djUO96lB7QSQBC\/S3u69IRW214H2PBrLTFovcjG35UGahaXIERAEJ8ItoUPnnZF\/8ikZ96HJdf2SzlZCUR+e0N\/uOD0fBleY1Wm4VgD7N23D0pLSiA3LztBRCcPDZvXw6HKy6Fo0f9BTvFXE\/Pgbjj0xHVWXBF8RIshVU4YaV6O3t70XUP7bnDgwAEo6toVcvOaW4Qf1zXA9Ge3QPXhxlSrNTklaT2g\/wMt4kzpIckqE5YIF0TolBFeuyl+Z7C4xStuExufiF+Jqi\/v15\/ghwJdh8tEGtx48PJ\/UN6X8d9OBxU\/fKooG0fHqhtfjj4RnPR41P2OEacrvWjnRIwBERXqF64NnSCi666MDIh47b6IeV\/CSTF8bS8QsYs2hsGDmg7sTkslwXdU7AIsh6f0RAueW7x\/eH+\/cp+IHfEGRFQNafB2kggiMtaHzoNjQUbDDUQo8nqb7v2AQhZSJLL8799sRTyzC6rMgy8HoSmQJSIefeeNBPGJeBFuQMRLQvp\/1wkiuuKHuFkieGvDK2xhlFu3siPoBCJoWex7eBy0OfVsaPxwgwUiGO0drRCVKSNk6aRyUsfe\/TYapLwBkSBSU1snSSDyeW4BjHl6S9r2LZdWlIfH\/I6SE4jgMgafNqf2BQrarCNlhF96bW\/x\/uatGrh16AmPudtjYqx+LR2dE9BrHFT9rpMHHtVMFb127XxUexRqampg6u\/2QvWnTc2KxM3\/YceDHYjgMqau6h7odssKqH\/3lUhAhPtUcssvhuJpi2HvgjFQPO2ptJAAtpaIifbuX811TkD\/1ASroYMH3ILFSYHLGbxoh3dndDxezlPsM87WB5eJU96ZQ8\/NTRMdTuyiaUtgb+V3lC9nCEBO6tIdCq64JQVgh19aBPUb\/5jyxyBBno5Vk3dGTuV1TEC5ntWVUs0DAghOCAQR3QDi5vsgAImj\/8Nu9OzyzvByeH5DzEGTe+rZoNKxym\/rNh3YkwIRXD7x5FaeIKJOPb1bMj4RbxnpLqEaRBA8cBmD0ct0PV67L9lkgZCMvLZ4RRBRnTKC6MAdnS8O7oHCirnwyUsPQ9cJC6CmcgSIaSOMY1WRdquegIrI8tWMah54TFVfhEgW9gKQbPB\/yPpEJEWivJh4alUMA2AsEYUiVz0BFZIm3ZRKHujWbkHFPOVJu5Pk\/4g7iMgoj7FEZKQkUUblBJToTksRlTx4meRBGfCyPso65cCU8zvDlMt6W7d4s\/HRJTu\/srAOti2ogNKZVdZuDE8qjsm96TEg4leyDuVVTkBFJPluRiUPOg6XeQEILl823HautcVbWlpqQMS3BnxdgXZn6PQr\/SIeuXddzjhFfXf6PgS9VlXjWA0rwfD1VYII+kPanj1Y2VJGBkDw+Po\/dM8zIBJeFcAulio2KxVj1e24O9FGuWi8En774cWAiB9p6SmrCkRUBmH28n+IzlNVPOiRsFyrcVnOoNVx+MWFqXwzTkm9MxLZzE6UBkTkFExnKVUTUNVSRtb6uKRX55RYVPGgU85ebccFRJBOuvD3Zf1hi2yzO+M1eiF+T4LyquJBxdauDIDYHR5TxUMIVQhdNU4gIsNMoBOr5hZvc9EmQXlV8cAz3ckoIZXhsU69bt86Xd9XxYMfulWXTQyIqI727iVos5w5ISE88nxk3TIr6XXUj6oJGCSKu5flgbKQOTymioeoZc\/7iwuIOIVHlEqjiQzp2oVxGhwDIickg2\/xhs3r4Iyq45HrsYoJGMSpKgsgMsGDVPAQueCFDuMAIuREpTglbjJxXc7oivZuR5ABkRNSwbc4TkS8b6Iy0bXMxFAxAf1OAFkAkb08p4IHGVnpLONXhjpocdritevLM3kVJfXmlY1PpLkoVSgvvcWxdZ5uUoeS2LWpggeaAF6WlNfWLdHn9\/q+Ch6ikrdTP3EAEaQNt3gbP\/4ASm5d4SoSc2JVkcaoUF5SHiRJx50TL1ZV8CCzvetlfRBw4P\/4z8+jggc\/\/ekoGwcQccvFK+0T0SEctzbNcgas2BvoWMXYG2SNRDkOKiYgXv3HLHBOjmEZAJFduuiypqKUuV1fcQARPzJwtUR4rhg8pTr\/n8rhhuUfwINXnZlKOuWnMwMi7tKiCYjJnFCRdMbh0DUB3c6IyACIjPPUTYoqgFCVTgdtJzEgQgDSvXMuXHtxd3jk1V2waNyZ8B9v1sBr2+rg6Ql9wRx7\/1pNVCgvTcCOgydYwXy8\/ApBldSpngoenLZ33QBEZutWllcVPMj2paucHYjweKfYb7sLx6Z8FXzpgSETKZVE2Lwz6BMRQzJi39LLGb7FW3vk8xSIHG38AnQk+jbLGYCPKlpZvhBMH0kRwaLcoQk7AckxbOcURhAZ8PM3m807v45Tr4kblgev9qP43Q5EuJOTQKPjZZOgoOJu0JF3Bvuo\/tkIKyjzoRcfhg4XVUCHgT9M9YX90uO6nJlZtRX2fNIItwztCUte\/xvM+d4ZMPapd+GSb+QrT2jV0kFEPF+BgBL1Dk3YCSjy4HUCFQEkjP9D15IsCqBw60NmOUPA0enySVryzvAt3k\/XLknt0kjd4hWZo8jv9L2YQ1eVwFs6iIi5anFZUDBmLnQcfK0qEXu2ExZEOA\/VJ5V4Jo4K6\/9oqSDCrYScrt1TFgMFDsJo7MU3r4TaRWNT2fDw9GndslvhlMo3gAcUclIKWgq1G\/AdaNd\/eCo4Uf2mNXDkT0vS2jFbvJ5TS65A2Akobo0iiOiMkK5jAhIP8PMtrgCCfaMF4nf7VmYkwo6DTB+6y9iljKA+xWBBHFBUggj2J1oj5B8pnvm8tbTxXM6YY+\/+VCWs8opbo15bpf6okysdhgdcunR8dT5s\/t0TcGPf3zpmnkNKdCxjiMMwPMhJSX8pp5QRImDQRI91Gk30ifQubg83DDpVu+T4cmZg\/ifwee3OVJ9tir2z8QUhUKXTMqzyijdf6W0U5Q5NEB74ydM5W6dZwzC1+GHH4VDtSBU7CsJDEN3RWcfOJ+J2DF2XY1XMLyNaJ7QsiuWx977v\/Bscqpqnc5wy0jaCFjof7R78jftA6G0U5R0arwnIHaXEA7+y\/2TtLfB27gD4Vf6ENBbDnED1O1BePPhtLxPl7UAEgaL+zZVp5FCAIJV5Z9xOqlLnfBsZv4vUJ4IX+u56YYdFy3OTz4GhfbqkhCJaIlxa3CpROahOEzpIH6i8R48chc4FnSEnJweaandZW7X44N\/8sfsevxOdqLhDI1pLOcwqa6rdCfyzDN1Yx+1pamqCske2Q86Rvan0l9THRx9ubVa15qRu1nfnNW6C6pwSuKfwDgtI6NG5dLHjI6kgIjO2Kssou4Cn8jzIe9VH4fbnP4RlE\/vBe3uOwuI\/70k7sNbSd2fsFADfSEfXLVOpG65t7a47BgXvroS8voOhoGIu1MwbAqvbD5fqn4DjRVZe99LFgIjU0Ggv5HlORJVPBK0QOumKB9YmLH0\/7fi8ARHtY92sA3F5gksT8mvsLx0I5+x5AUaVLvdFWJRLFwMivoZGqjBZIF0nLoR9Cyqg6cDuZvV8nVgd9dhGUBUKgMcmsYuaRiCyaMyZUHHeCRM5m57Ghkao2bsXSrp1g7y2\/m6eRslnzeG\/p7ob\/cTGZrso6NfABy2LK+rXSINIaX4uzBzaE8afXxIlO836ypZxcBNS09b\/hv0\/vQxK572WuoyZUaF6dB6ZT0QWRCZfcgpMubR7nGVmS1tjYyPs378fioqKIDc3Nxb01xxutOjACU5\/T\/3NltTfdkQSiNBvbjst2O7cK86Asvxcq484PHEcB99y2fY6tFo0IuMgEjo8om\/GPSrILmd+e0N\/uOD0fNXda2+v4VgD7N23D0pLSiA3L7MTipYpo5\/YZAEGTXACEjdhcBDhOy24TEErsUdhWyjNPxnQosH\/4\/bEaRyCyqZh83o4VHl5RkFESXhEtyRWQSKbGcdqUJVyr+e17eq3VwQRBIqimg3wq04T4OXTp8Ks4afD+G9ndpkiy4fZnZGVlHs5JbszTl3gAbTv9itK256VJZu2eAvat4HfTxuQFpPEOFZlpQhpfgy31AryLZ4oicmw5+64CS7odNg6z9I04w9QfukIv81ktLwBEXXi1xYeUddxeAMizoNvt4tiZ4H4UR9xFwXbK24HUD13MMBHb1lNZYtjj\/NtQMSPFriXDR1PxKl5vNU754UdsGr6AOjWUd3a34BIusS9rtH7URUEDGoP\/3ZanuAE5CAS5WlZP\/y4lTUgokaSdvd0nFoOdOxdPG2qgmwDIiekKBsFXUbmImBg2243ZzmI4EnZqMMzyvDkVcaAiJeE5H7H28K1T0yBomsXeIYOiGyL14v0lggiqp2iKOMwh70MiHhpaTS\/ywQlioIS3OI9+kaVSRkRhbCxD9k3oOplCgb2odQKXpaGlyw4iODR90yk8vSi0et32XHwaieTv8cBRJSkjMBdGHwWVJxl\/U9bvhMvLNMSGiDplojOZYoqhecgkom8Nyr4MCCiQor+2rBdzogAQk1SBPgh5YXKgSRJIFJb33wQgm7F2u2i6IgIRtYUOVYNiPibSCpLZ9ISkQkF4Hl3xmsLlx8aM7szX6vOR7VHoaamxjr2PubpLa6RvWQUzm0XRaZ+kDLcEsnG7V0\/y8og8omqjhOI8GPoFEtEJ00U7IhHdrfzkzSzRLxAxOv3oExlmyUSxdmNoLIMWs+ASFDJqa3nFNmMUjhgb7WPXw9lP3nZc+ckKGVOJ1alo727hUXkd2BaWvKqODtFgyoLr8dBJBvPiCTZEuHR2lvldYSayu+lIrmrGHu7NiiaGlk99JknzsJ6tj4RXLL84PGNVrt0PN3uO5XEx80S4YezssEpqmIsCERyjuzLyjMiSQeRw6sftrLb4YMggukc+FJDhQ6IbfAlVOt2+VA6Zw1gVHn+uJ4T4eEMsZKunDPYdlxARAQMcmKGOWYe5uyGDsVwatOASJTSdu7LbjmDkzkTICIjkRZ92CyKw15hz27IDKKqMtb26OpHrTixBUOvV9XbsaouAAAI7klEQVRspO0kYYvXLu9MJpYzsgPX4kBEpV+DCxlvwE45vzNMuaw35OXFN7KZm2IkYQImgQe7vDP8LguOoW7Hqp2eNG57C2oqhwMua3gmvRYDIqr9GuJJUbwBi1u8paWlBkRkX2EayiUBRGS2eMUsdBpEaTVJwPFl\/WHrs93WciJBRKVT1M8NWAMiulRZvt0kg4i8FMKV5MBBOWbwMl6HiyrS0mdSL4kCEZVO0SA3YA2IhFNeFbUNiISTotP5ENzeTRyIROEU9TMcSVBew4OfEddXNpPH3pEr8eg7LmEaP\/4gGSCi0imq+k6KmYD6JpWflpMwDpkGEVHeYoQz0S8S2+WMSr8GF4quOylJUF7Dgx+40lc2biDCOUVAOfKnJfHenXlsfB+4+BudgW69hjnsJesUVaEOZgKqkGL4NpIwDnEGEbsRip0lEl6NTkT34nFEozjwlQTlNTyo0L7wbRgQCSBDnORB421Qd5k+Wm4mYICB11AlCeNgQMSnYgQBENVOUZ8k2xZPgvIaHlRoQvg2DIj4lCGCyICfv+lYK0q\/hk\/S04qbCRhGeurqJmEcDIgE0AcEEfHcRyb8GgFIT1VJgvIaHsJogLq6BkQCyJLCAGBVXVuwAcjyVcVMQF\/i0lY4CeNgQCSgesQlnkhA8qVTRgRtP4p6SZiASeDBgEhAbTcgElBwCqslYQImgQcDIgGV2oBIQMEprJaECZgEHgyIBFRqAyIBBaewWhImYBJ4MCDioNSU+OqVLXVWid7F7WDV9AFAuWsMiChEg4BNJWECJoEHGRCxu2lLQZud8tNgkm4M8Ny47S8gJqAKqDJWtciOvWO+mglL34cHrzoTvlnWoRnNBkTCDKOaukmYgEngQQZEeGIpCiLUddoSaFs+EJzy0+DlObzSX3LrCrBLTBVUiyIDEa\/MeQZEgg6hunpJmIBJ4EEGRPiok4WRP\/IW6+u6Zbdat2x5fpp25wxLSzPBo8e3btcplBJFBiJe6ScIRGZf2hEuLW0KxVQmKjc1NcHatWvhrLPOgp49e2aChNB9Gh5Ci1BJA10P74DWT\/0LyKYyRUuEAjcf27bBNrVE\/vdvTkt4xaPHn1R4Sii6IwMRTiUubUY9thEqr+wFQ\/t0sX7CE6vTn90Cb7+0DPK2rgrFlKlsJJDNErim9BBMGTYAiqcvhZyi01xZ4VHgMamUU36arAQRTMW59M0aSwDPTT4nBRb4mZysQ8oL4YZBp6aEhECyZ88eaF1\/IJt1wNBuJBBKAiW5TdC9e\/c0AKEUltgwRXrnFghZE075aRKznEEBIGigf2TSM+\/Dkmv72TpZQ42AqWwk0AIkgABSV3UPdLtlBXCfhlt+mqx3rIpbvDpTcrYAHTIstmAJ8K1aLgayUPgWL89Pw+tRKoiwTlXsPyM+kRY8\/oZ1I4HESSCjILJhwwa4+uqrLaGWlZXB0qVLoXfv3tZn\/tt9990HY8eOjbXwkd5nn30W7r\/\/fmjbtm1W8rBy5UqYPXu2Rfvy5cth4MCBsZY5J66urg5mzpwJd911V9bpENI+adIk2LRpk8US1\/dsmAcZAxFx0FGBV6xYAUuWLLEESQqBf997772wYMECKCwsjKVS0+QbOXJkCkQ4f9nAw\/bt21Ny3rZtWzNAjKXgvyIKaZ84caL1iV5E2ST\/+fPnw2mnnWa9KImXhx56CMrLy7NiHmQMRESlFJUYBYuAgm\/1O++8E8aPHx\/LNyO+KXbt2mWx88Ybb6RABL\/PFh6QdgRCov\/YsWPN3upxBREEi8WLF8OIESNg3rx58MADD1iWSLbJn+SLsid9x++yQYdiAyKoxDt37oRZs2ZZCkBLAxQkCvWiiy6K9ZKGT0IEvmzjgcufzGsci2xZ0uBL6I477kgDkWzTIdR1J4swzvMgFiAi+hOybQKKb3IDItHbLUkAEXGJny3zIDIQITNt9erVaU5U\/gYk1YurKerEgxOIZIMpSjLP1uUM0W8HItkkf26BkO8vrvNAfEVEBiJ27yZUXHzEnZdscorZTUK0RLKNh2x2rNIygC9nskn+KPtly5bBnDlzUjt7yFO28JAxECEvdHV1dQpf+vfvbzlTEYn51lY2bDeKPhFkKht5wC1ecbs9+sWJ\/x5FSyRb5M+tW8416Xw26FDGQMS\/mpgaRgJGAnGUgAGROI6KoclIIIskYEAkiwbLkGokEEcJGBCJ46gYmowEskgCBkSyaLAMqUYCcZSAAZE4jspXJxf5liWRabcLIbLADymtWrUqdRI4KlZpyxK37u++++7UKVI7Hg4ePAjr16+3TiqbJzslYEAkpuNGW3\/icX+7reQ4gQjSXVlZCRMmTLCic9ldWRB5wENhgwYNypoj9jFVmYyRZUAkY6L37licbPxyFt5p4WcI+A1iskRGjx6dut06derU1L0kCr+AFPAzOLw9LI9neCi0gVNfdgDGLQsvHrC+02ErbwmZEnGQgAGROIyCAw3i0oWfKsVlAF5\/xyvjeEgP3\/h4SEy8wMiXM2J74lF3jGmB9ak9JAtBBOPe0tKKrAvqSyRdtCrceKDj3dx6oXgyMR4WQ5ogAQMiMVYJ0fJwuulMF\/7orgiPB+LmE+G+EwyIw4MqiX4VMcyBGIAJxWgHBm48cNGbJU2MFdGDNAMiMR87nFz4TJ482Yp+RdfzxWWC090XEUSwvSeffDLFNS2DsJwTUOBvFPGMKvIrCvSdXXQx\/M2JBwMiMVc+SfIMiEgKKlPF6CYngsiaNWvSfBSi5eBlifBboXQ\/idrwskQo1oubHJyWJU48GBDJlFap7deAiFp5Km+Nx9\/ksTd5GD1Zn4jd1XLyeyAAyPhE0GeBYMWdrl5g4MQD1TM+EeVqE2mDBkQiFXewznDSYhwWHsgaW\/LanUGnKFoYuBuDuy0zZsywHLAU0wWDGldVVaXi11J76DRFQNm4caPt7ozdUoY4wzbszn048YD1zO5MML2ISy0DInEZiZjRQX4Mv4fAglgVxqkas8H3SY4BEZ8CS2pxMb4LP3fil2c\/loWT5eK3T1M+cxIwIJI52ZuejQQSIYH\/B\/TQ0BkAAlOwAAAAAElFTkSuQmCC","height":164,"width":273}}
%---
%[output:7cb2678c]
%   data: {"dataType":"text","outputData":{"text":"R at Vmin = +5633.9,    R at Vmax = +2119.0","truncated":false}}
%---
%[output:9f6c004b]
%   data: {"dataType":"error","outputData":{"errorType":"runtime","text":"Unrecognized function or variable 'ch1Vmeas'."}}
%---
