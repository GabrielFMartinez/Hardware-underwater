# FullChain — TX and RX simulated from the KiCad schematic

The netlists are transcribed 1:1 from `Kicad/FullDesign` (KiCad SPICE export, 2026-11-12) and run with native LTspice 17.2.4 in batch mode. Plots are made with MATLAB. The earlier simulations in `../old/` are superseded and contain known errors.

**Current focus:** assemble and test the board as built against these simulations ([lab and designer checks](#lab-and-designer-checks)), then the [redesigns in the current PCB](#redesigns-in-current-pcb) (component values only).

## How to run
```bash
./run.sh tx_ac.cir                   # writes tx_ac.log / tx_ac.raw, prints the log
python3 parse_meas.py < tx_ac.out    # .meas table (one row per .step)
```
- Batch mode runs only the `.cir` netlists. On macOS, `LTspice -b` reads an `.asc` file as a plain netlist and fails ("Multiple instances of Flag").
- `run.sh` stops a run after 300 s. For long sweeps (packet and OFDM runs) call LTspice directly: `perl -e 'alarm 3000; exec @ARGV' /Applications/LTspice.app/Contents/MacOS/LTspice -b file.cir`.
- **Packet runs (TX + the whole RX chain)** do not solve in one netlist: the operating point needs source stepping and the transient stalls. They run in two exact steps, built by `make_trx.py`:
  1. `trx_front.inc`: TX, SW3, Q1/Q2/Q3, LSK170, OP6 (with its input clamps) and the first band-pass section, run with `startup` and 3 ms of settling;
  2. `rx_back.inc`: the rest of the chain, with V(BP1) of step 1 (an op-amp output) as a PWL source (`raw2pwl.py` or `isodetail2csv.py --pwl`, into `pwl/`). POT2's A-W resistance is V(RAWCTL), so it can be switched in time.
  
  ADC settling to 1 LSB at POT2 max is not quotable from these runs (a few LSB of ripple differ between near-identical cases); 4 LSB is.
- To check the schematics in the GUI:
  - Open `TX_full.asc`, press Run, then open View → SPICE Error Log. `hy_85k` for step 5 (8 nF, POT1 max) should read **27.99 dB**.
  - Open `RX_full.asc`, press Run. `adc_85k` for step 3 (8 nF, POT2 max) should read **83.69 dB**.

## Files
| Group | Files | What they do |
|---|---|---|
| Schematics | **`TX_full.asc`, `RX_full.asc`** | LTspice schematics for review and GUI runs. Every pin has a net label with its KiCad net name. Generated from `tx_ac.cir` / `rx_ac.cir` by `net2asc.py` and checked back 1:1 by `check_asc.py`. The hydrophone R(f) source `EPZ` is a directive line that connects by net name. `OPAMP5.asy`, `OPAMP6.asy`, `SW2.asy` and `models/` must sit next to them |
| Circuits | `tx_common.inc`, `rx_common.inc`, `rxsw.inc` | All TX / RX parts, with nets named as in KiCad. `rxsw.inc`: Q1/Q2 model with gate breakdown, chosen by `swcase` (0 J108 without breakdown = default, 1–2 J108, 3–5 2SK209-BL) |
| Hydrophone | `hyd_model.py` → `tx_hyd_ac.inc`, `rx_hyd_ac.inc`, `tx_hyd_tran.inc`, `results/hyd_model.csv` | C in series with R(f). Edit the fit in `hyd_model.py` and re-run it; do not edit the generated `.inc` files |
| Frequency response | `tx_ac.cir`, `rx_ac.cir` | AC sweeps, stepped over hydrophone 6.4 / 8 / 9.6 nF and the POT setting |
| DC | `tx_op.cir`, `rx_op.cir` | Operating points |
| Full swing | `tx_tran.cir` | 70 Vpp at 80 / 85 / 89 / 95 / 100 kHz × 6.4 / 8 / 9.6 nF: currents, ±24 V power, hydrophone power, amplifier heat |
| | `tx_tran_thd.cir` | THD at 85 kHz |
| | `tx_tran_limited.cir`, `tx_tran_j108wc.cir` + `tx_common_j108wc.inc` | Legacy, kept for reference: the sweep at about 45 Vpp; J108 worst case without breakdown (superseded by `rxsw.inc`) |
| Supply | `tx_supply_load.cir`, `supply_droop.cir`, `supply_headroom.cir`, `supply2csv.py` | ±24 V rail currents at 70 Vpp; averaged converter models for packet start/end; bridge swing vs rail droop (`dV` in `tx_common.inc`). See [±24 V supply](#24-v-supply) |
| Isolation | `tx_isolation.cir`, `tx_isolation_bv.cir`, `rx_isolation_ac.cir`, `rx_recovery.cir`, `iso2csv.py`, `recovery2csv.py` | Q1/Q2 options at 70 Vpp, J108 breakdown sweep, RX gain, linear RX recovery. See [TX/RX isolation](#txrx-isolation) |
| | `tx_iso_grid.cir`, `tx_iso_clip.cir`, `tx_iso_ac.cir`, `isodetail2csv.py` | 2SK209-BL: switch voltages over the TX grid and a fault case, TX gain and off-isolation |
| | `make_trx.py` → `trx_front.inc` / `rx_back.inc`; `trx_packet.cir` + `trx_packet_rx.cir`, `trx_packet_late*.cir`, `trx_packet_pot2_rx.cir` | One full packet with the RX chain and the switch edges (two-step runs, see "How to run"): first timing, SW3 held 0.5 ms, POT2 switched for TX |
| Thermal | `thermal_burst.cir`, `thermal_sens.cir`, `thermal_sens_c.cir` | RC model of OP3 + OP4 under 50 % TDD bursts, plus sensitivity checks |
| OFDM | `ofdm/` (MATLAB), `tx_ofdm_*.cir`, `rx_ofdm_*.cir`, `thermal_ofdm.cir` | OFDM signal checks with datasheet DAC/ADC models, see [OFDM signal check](#ofdm-signal-check). `ofdm/make_cases.m` regenerates the frame and all netlists |
| | `ofdm/make_mon_cases.m` → `trx_ofdm_mon_*.cir` (+ `_rx.cir`), `raw2pwl.py`, `ofdm/ofdm_mon_analyze.m` | OFDM frame through the TX monitor path (two-step run: `raw2pwl.py trx_ofdm_mon_<case>.raw 'V(bp1)' pwl/mon_<case>_bp1.txt` between the two), see [TX monitor](#tx-monitor-through-the-rx) |
| Noise | `rx_noise.cir`, `rx_noise_f16.cir` (R57 9.1k for comparison), `rx_noise_check.cir`, `noise2csv.py`, `ofdm/rx_noise_analyze.m` | RX noise and the smallest usable OFDM signal (best / average / worst), see [RX noise](#rx-noise). The hydrophone R(f) and the switch channels are added in MATLAB (noiseless in LTspice); `rx_noise_check.cir` confirms the hand addition to 0.01 % |
| | `rx_r57_ac.cir`, `rx_op6_loop.cir`, `rx_op6_cl.cir`, `rx_op6_step.cir`, `trx_packet_r57.cir` + `trx_packet_r57_rx.cir`, `r57_2csv.py` (`--packet` adds the packet runs) | R57 kept vs shorted: RX response, OP6 loop gain, packet with the ADA4807 differential clamps. See [R57 kept vs shorted](#r57-kept-vs-shorted) |
| Model checks | `modelcheck_*.cir` | Model validation against the datasheets |
| Parked | `whatif_tx_tran_L.cir`, `whatif_rx_ac_L.cir` | Future-PCB idea only, see [Ideas for a future PCB](#ideas-for-a-future-pcb-parked) |
| Tools | `run.sh`, `ltraw.py`, `parse_meas.py`, `raw2csv.py`, `heat2csv.py`, `thermal2csv.py` | Batch runner, .raw reader, .meas tables, CSV exports. The Tj columns in `tx_heat*.csv` use the single-device RθJA; use `tx_thermal*` for temperatures |
| Results | `results/*.png` with their `*.csv` and `plot_*.m` | `tx_ac`, `rx_ac`, `tx_heat`, `tx_thermal`, `ofdm_tx`, `ofdm_rx`, `supply`, `isolation`, `isolation_detail`, `isolation_pot2`, `ofdm_mon`, `rx_noise`, `r57`. White background and grid (`plot_style.m`). Bold solid = 8 nF, dashed = ±20 % (`plot_tol.m`) |

## Models
| Part | Model source | Simulated | Datasheet |
|---|---|---|---|
| LT6222 | LTspice built-in (LTC4.lib, LT6220) | GBW ≈ 62 MHz, SR 20.6 V/µs | 60 MHz, 20 V/µs |
| ADA4807-1 | LTspice built-in (ADA4807.lib) + differential input clamps added in `rx_common.inc` (`DOP6A–D`: two diodes each way, 12 µA at 1.2 V) | SR 200 V/µs | ~225 V/µs; clamps conduct above about 1.2 V, keep < 10 mA |
| OPA365 | TI PSpice SBOC133 (`models/OPA365.lib`) | SR 25.9 V/µs | 50 MHz, 25 V/µs |
| OPA551 | TI (`models/OPA551.lib`) | f(0 dB) 3.16 MHz, SR 15.1 V/µs | 3 MHz, 15 V/µs |
| OPA552 | TI TINA SBOM290 (`models/OPA552.lib`) | f(0 dB) 11.3 MHz, SR 24.3 V/µs | 12 MHz, 24 V/µs |
| MMBFJ108 (as built) | Fairchild-style J108, Beta raised to 20m (`rxsw.inc`, `swcase` 0 without / 1–2 with the 25 V breakdown) | rDS(on) 7.6 Ω | ≤ 8 Ω, VGS(off) −3…−10 V, gate rated 25 V |
| 2SK209-BL (fix 6) | Built from the Toshiba datasheet (`rxsw.inc`, `swcase` 3 typ / 4 worst VGS(off) / 5 low IDSS), 50 V gate breakdown | rDS(on) 33–68 Ω, Ciss ≈ 12 pF | IDSS 6–14 mA, VGS(off) −0.2…−1.5 V, VGDS −50 V |
| MMBFJ270 | Fairchild-style J270 | IDSS 5.5 mA | 2–15 mA |
| LSK170B | LTspice standard.jft (Linear Systems) | IDSS 8.8 mA | 6–12 mA |
| MAX14757 | Estimated (`models/MAX14757.sub`) | — | RON 5 Ω, CON 40 pF, COFF 35 pF |

TI's OPA552 PSpice download (SBOC034) and `../old/OPA55x.LIB` are the OPA551 model renamed. Use `models/OPA552.lib`.

**Hydrophone** (measured by the designer in water, 2026-11-16):
- **Measured:** C = **8 nF ±20 %**, in series with a resistive part of **60–160 Ω from 80 to 100 kHz** (largest at 86–92 kHz) and under 50 Ω elsewhere from 10 to 200 kHz.
- **Fit:** R(f) = 160 / (1 + (5.8·(f/89k − 89k/f))²) Ω. That is 63 / 125 / 160 / 56 Ω at 80 / 85 / 89 / 100 kHz, and about 0 Ω far from the band, which is conservative for heating.
- **AC sweeps:** R(f) is a frequency-table source `EPZ` in series with `CPZ`.
- **Single-tone transients:** R is a fixed `RPZ` = R(fs). A table source is inaccurate in transient.
- **Where it sits:** in the TX across HY_A–HY_B; in the RX in series with the AC source `VHYD`.

**Not modelled as circuits:** the DAC and ADC (behavioural datasheet models only, in the [OFDM check](#ofdm-signal-check)) and the supplies (ideal). The POTs are resistors plus a 50 Ω wiper. The SPICE JFET has no gate breakdown: Q1/Q2 get explicit breakdown diodes in `rxsw.inc`.

## Current board: rework and operating conditions
The fabricated PCB (`Kicad/FullDesign/FullDesign.kicad_pcb`, Gerbers in `Kicad/FullDesign/Gerbers/`) predates these fixes. Fixes 1–3, 5 and 7 are in the KiCad schematic (checked against a `kicad-cli` netlist export, 2026-11-17). Fixes 4 and 6 are not: the schematic and the BOM still list DAC1 as DAC8411 and Q1/Q2 as MMBFJ108. Apply all seven by hand when populating the board:

| # | Fix | Where | Why |
|---|---|---|---|
| 1 | **Short the R56/C55 node to +2V5_RX:** a wire from **C55 pad 1** to **C61 pad 1** (+2V5_RX), about 9 mm (R61's +2V5_RX pad, about 11.5 mm, also works). Keep C55. | OP6 area (ADA4807) | Without it OP6 has no input bias, sits at a rail, and the RX gives no signal (simulated: about −125 dB). |
| 2 | **R76 = 100 Ω** (not 100 kΩ) | ADC input RC, next to C77 | 100 kΩ with C77 = 3.3 nF cuts off at 482 Hz; 100 Ω moves it to 482 kHz. |
| 3 | **C72 = 27 pF** (not 68 pF) | POT2 / OP7 feedback | −0.65 dB at 85 kHz at max gain, instead of −1.8 dB. |
| 4 | **DAC1: fit an LTC2630A-LZ12 instead of the DAC8411** (same SC70-6 footprint and pin order, no wiring change) | DAC1 | The DAC8411 is slew-limited (0.7 V/µs) and fails 64-QAM; the LTC2630 meets every modulation at 1 MSPS ([OFDM check](#ofdm-signal-check)). Firmware changes below. |
| 5 | **DC4 (LMZ14201H, −24 V): RON and SS are swapped.** Two track cuts and two jumpers, see [Fix 5 step by step](#fix-5-step-by-step) below. **Do it before the first power-up.** | R21, C22, just below DC4 | As built, RON (pin 2) has only the 22 nF and no resistor, so the on-time is undefined. SS (pin 5, 7 V abs max) is pulled through 453 kΩ toward VIN, which is 36 V above the module's ground. The −24 V rail would not work and DC4 could be damaged. |
| 6 | **Q1, Q2: fit Toshiba 2SK209-BL instead of the MMBFJ108** (same SOT-23 footprint, no wiring change; DigiKey 2SK209-GR/BL(TE85L,F)) | RX switch, hydrophone side | The J108 gate is rated 25 V but sees 42 V reverse during TX at 70 Vpp: Q1 conducts, the TX swing collapses and the RX input is pulled to −17.6 V. The 2SK209-BL (50 V) stays off; cost +0.8 dB of RX noise (+1.3 dB with fix 7) ([RX noise](#rx-noise)). |
| 7 | **R57 = 0 Ω** (not 9.1 kΩ): a 0 Ω jumper on the same footprint | OP6 (ADA4807) −IN, to the R58/R59 node | R57 is in series with OP6−: its noise and the ADA4807 current noise go straight to the input. Shorted: RX noise −1.9 dB (2.89 → 2.32 nV/√Hz), OP6 phase margin 55° → 84°, RX response unchanged. The ADA4807 differential input clamps then take 2.3 mA for < 5 µs at the Q1/Q2 turn-on edge (limit 10 mA) ([R57 kept vs shorted](#r57-kept-vs-shorted)). |

**Check after assembly:**
- TP5 (AMP_1) should read about **2.46 V DC**. A reading near 0 V or 5 V means fix 1 is missing.
- With `/TX_EN` high: **+24V_TX ≈ +24.26 V** and **−24V_TX ≈ −23.9 V** (fix 5 first).

#### Fix 5 step by step
R21 (453 kΩ) and C22 (22 nF) are fitted on their own footprints as usual; only two tracks are changed (top side, below DC4).
1. Cut the track from **DC4 pin 2 (RON)** to **C22 pad 1**.
2. Cut the track from **DC4 pin 5 (SS)** to **R21 pad 2**.
3. Jumper **C22 pad 1 → DC4 pin 5** (about 6.5 mm).
4. Jumper **DC4 pin 2 → R21 pad 2** (about 4 mm). The two jumpers cross: use insulated wire. Pins are 1.27 mm apart: solder to the pin side of the cut track rather than the pin if easier.
5. Check before power: pin 1 ↔ pin 2 ≈ 453 kΩ, pin 2 ↔ pin 5 open, pin 5 ↔ pin 4 not shorted.
6. First power-up current-limited (12 V, about 0.5 A): −24V_TX ≈ −23.9 V, +24V_TX ≈ +24.26 V.

Result: 453 kΩ from +12V_TX to RON, 22 nF from SS to −24V_TX. In KiCad (next revision): R21 to DC4 pin 2, C22 to DC4 pin 5.

**LTC2630A-LZ12 firmware** (fix 4). Pins: 1 CS/LD (= SYNC), 2 SCK, 3 SDI (= DIN), 4 VCC (= AVDD/VREF), 5 GND, 6 VOUT.
- **Update rate:** 1 MSPS (750 kSPS minimum). With 24 bits per update that needs SCK ≥ 30 MHz (50 MHz max).
- **Clock edge:** data is clocked on the **rising** SCK edge (the DAC8411 used the falling edge).
- **Word:** 4-bit command + 4 don't-care + 12 data + 4 don't-care. Write and update with command `0011`.
- **Reference:** after every power-up send `0111` once (supply as reference, full scale = 3.3 V). Until then it uses its internal 2.5 V reference.
- **Code range:** keep the output below about 2.9 V. The reference is +3V3, but OP2 runs from +3V0_TX.

**TX at 70 Vpp** (basis: [TX heating](#tx-heating-at-70-vpp)):
- Fit a small aluminium heatsink (about 10 × 10 mm or larger) on top of **both OP3 and OP4** with thermally conductive adhesive. Keep it clear of pins, pads and nearby parts; the pins are at ±24 V.
- Put a small fan in the box, blowing across the board (about 1–2 m/s).
- Packets ≤ 500 ms at ≤ 50 % TX. The ±24 V rails stay on during RX.
- **TX/RX sequence (firmware)** ([detail](#detail-with-the-2sk209-bl-fitted)):
  1. **POT2 → code 0** (minimum gain; one I2C write, 73 µs at 400 kHz).
  2. RX_OFF_SW high (Q1/Q2 off), **≥ 1 ms before the first DAC sample** if the TX monitor must cover the start of the packet. 0.3 ms is enough otherwise.
  3. SW3 on → TX.
  4. **Keep SW3 on ≥ 0.5 ms after the last DAC sample**, then SW3 off. Opening it earlier leaves charge on the hydrophone that desensitises the RX for several ms.
  5. RX_OFF_SW low (Q1/Q2 on), 0.1 ms after SW3 off.
  6. **≥ 0.5 ms later: POT2 back to the RX setting.** Restoring it earlier clips the ADC on the switch transient.
  7. Use RX samples from about 0.6 ms after Q1/Q2 on.
- **TX monitor (intended):** with POT2 at code 0 the ADC records the TX leakage without clipping. Use it to check that each packet went out and met its OFDM EVM target ([TX monitor](#tx-monitor-through-the-rx)).
- **Never run a 70 Vpp sine without the heatsinks**, not even on the bench: the amplifiers go past thermal shutdown. Even with OFDM, as built they would sit at 120–127 °C.
- On the first runs, measure the OP3/OP4 case temperature (thermocouple or IR) on the longest packet. Their thermal flag pins (pin 8) are not connected; probe them if possible.
- Keep +5V_RX on whenever TX runs: it keeps the ADC input inside its rating during TX.

## Results
Values are 8 nF, with (6.4 nF / 9.6 nF) in brackets.

**TX** (`results/tx_ac.png`, `results/tx_heat.png`)
- **Reconstruction filter:** −3 dB at 157 kHz, −0.8 dB at 85 kHz.
- **Gain DAC → hydrophone, POT1 max:** **27.99 dB at 85 kHz** (28.01 / 27.97), 22.02 dB at POT1 mid. −3 dB at 262 kHz. The ±20 % tolerance changes the in-band gain by less than 0.05 dB.
- **Hydrophone impedance at 85 kHz:** 265 Ω ∠−62° (318 Ω ∠−67° / 231 Ω ∠−57°).
- **Bridge balance:** common mode is −18.8 dB below differential at 85 kHz.
- **Full swing** (DAC ±1.4 V, POT1 max, ideal DAC): 69.6 Vpp at 85 kHz (67.4–70.8 Vpp over 80–100 kHz), THD 0.225 %.
- **Hydrophone current at 85 kHz, full swing:** 132 mA peak (110 / 150 mA), delivering 1.07 W into the hydrophone (0.75 / 1.40 W).
- **SW3 (MAX14757) at 70 Vpp:** 56–82 mA per channel in band, against its 50 mA operating spec (100 mA absolute max).
- **RX switch Q1/Q2 during TX:** the J108 as built fails; the 2SK209-BL (fix 6) holds, see [TX/RX isolation](#txrx-isolation).

**RX** (`results/rx_ac.png`), with rework fix 1
- **Hydrophone → HY_A_RX:** −0.31 dB in band (−0.38 / −0.26 dB), a capacitive divider against the switch and JFET input capacitance. R(f) adds less than 0.02 dB. −1.2 dB at 100 Hz.
- **Gains at 85 kHz:** switch −0.3 dB, LSK170 +18.8 dB, OP6 +35.2 dB, POT2 stage +9 dB (mid) to +41 dB (max).
- **4×MFB band-pass:** peaks at 38 kHz (overall −3 dB from 25.9 to 57.4 kHz). It is −10.4 dB at 85 kHz and −12.6 dB at 90 kHz relative to its peak.
- **Total hydrophone → ADC, POT2 max:** **83.69 dB at 85 kHz** (83.62 / 83.74) and 97.86 dB peak at 38 kHz. POT2 mid gives 52.34 dB at 85 kHz.
- **Bias:** OP6 + input 2.51 V, AMP_1 2.46 V (2.44 V before fix 7). With the ±24 V rails off during RX the RX is unchanged (within 0.02 dB).

### TX heating at 70 Vpp
**Conditions** (designer, 2026-11-16):
- 70 Vpp required, 50 % TDD, packets 250–500 ms;
- heatsink and fan allowed;
- ±24 V rails on during RX;
- hydrophone always in water;
- box air expected well below 60 °C.

**Heat per amplifier while transmitting** (`tx_tran.cir`, including 0.35 W quiescent). Hand calc: P = (2/π)·Vs·I_peak − P_hyd/2 + 0.35 W, which matches the simulation within 0.1 W.

| Tone | 6.4 nF | 8 nF | 9.6 nF |
|---|---|---|---|
| 80 kHz | 1.82 W | 2.12 W | **2.38 W** (worst in band) |
| 85 kHz | 1.62 W | **1.79 W** (nominal) | 1.91 W |
| 89 kHz | 1.49 W | 1.60 W | 1.67 W |

**Thermal model** (`thermal_burst.cir`, `results/tx_thermal.png`): an RC analogue of OP3 + OP4.
- **From the TI SOIC-8 datasheet:** RθJC(top) 38.7, RθJB 38.2, RθJA 96.7 °C/W.
- **Estimated (all values in the netlist header):** heat capacities, board-to-air, heatsink and adhesive. OP3 and OP4 sit about 15 mm apart and share the board, so they heat each other. That is why the as-built case is hotter than the datasheet RθJA suggests.
- **Calibration:** one device in still air gives 99.7 °C/W.

**Peak junction temperature, 500 ms packets, 50 % TDD, 25 °C box air** (8 nF at 85 kHz / 9.6 nF at 80 kHz). Limits: 125 °C specified range, 150 °C absolute max, about 160 °C thermal shutdown.

| Configuration | Rails on during RX | Rails off during RX |
|---|---|---|
| As built | 189 / 236 °C | 167 / 214 °C |
| Fan only | 130 / 160 °C | 118 / 148 °C |
| Small heatsink, no fan | — | 91 / 112 °C |
| **Small heatsink + fan** | **77 / 93 °C (chosen)** | 74 / 90 °C |
| Medium heatsink, no fan | — | 84 / 104 °C |
| Medium heatsink + fan | 74 / 89 °C | 71 / 87 °C |

- **Packet length:** 250 ms packets are about 4–6 °C cooler. The board and heatsink see the average; within a packet the junction peaks 15–22 °C above it.
- **Box air:** the temperatures shift 1:1 with box air. For the chosen mode that is 92 / 108 °C at 40 °C and 112 / 128 °C at 60 °C.
- **Sensitivity** (chosen mode, 9.6 nF at 80 kHz): 93 °C nominal, 103 °C with board-to-air and heatsink-to-air both 50 % worse, and 88–95 °C for double or half the junction heat capacity.
  - With the pessimistic values it reaches 125 °C at about 47 °C box air and 138 °C at 60 °C, still below 150 °C.
  - Fan only (148 → 176 °C) depends too much on the estimates.
- **Verdict:** OK with a small heatsink on each amplifier plus a fan, even with the rails on. Not OK without a heatsink. A medium heatsink adds only about 4 °C of margin.
- **Rails off during RX** would save only about 3 °C with a heatsink. If it is ever used, turn TX_EN on and let ±24 V settle before the TX/RX sequence above, and off after it: the Q1/Q2 off-drive and SW3 run from the ±24 V rails.

### OFDM signal check
**Signal** (designer, 2026-11-16):
- OFDM with 4/16/64-QAM or OOK;
- 10 subcarriers 1 kHz apart at 78.7–87.7 kHz (band 78.2–88.2 kHz);
- 1 ms useful + 0.5 ms CP.

**Test frame:** 2 QPSK preambles, then 6 symbols of each modulation, with its peak scaled to 70 Vpp at the hydrophone (POT1 max). PAPR is about 10 dB, and the slew needed at the DAC inside a symbol is up to 0.74 V/µs.

**Pass mark:** hardware EVM 10 dB better than the SNR needed for BER 10⁻³ uncoded, i.e. −19.8 / −26.5 / −32.5 / −22.5 dB for 4-QAM / 16-QAM / 64-QAM / OOK.

**Models** (`ofdm/`):
- **DAC:** quantisation, zero-order hold, then a slew-limited first-order output amplifier fitted to the datasheet slew rate and settling time.
  - LTC2630A-LZ12: 12-bit, 1.0 V/µs, τ 0.54 µs.
  - DAC8411: 16-bit, 0.7 V/µs, τ 0.34 µs.
- **ADC121S101:** 500 kSPS, 12-bit over 0–5 V (bias 2.5 V = mid-scale), SNR 72.5 dB typ (70.8 dB min), THD −80 dB, aperture jitter 30 ps.
- **Demodulation:** a 1 ms window from mid-CP, with a per-subcarrier channel estimate from the preambles.

**TX, 64-QAM EVM at the DAC pin vs update rate** (`results/ofdm_dac_only.csv`). Slewing through the zero-order-hold steps dominates, so a faster update rate helps most.

| DAC model | 250 k | 500 k | 750 k | 1 M | 1.5 MSPS |
|---|---|---|---|---|---|
| DAC8411 typ / −20 % slew | −17.0 / −14.9 | −23.0 / −20.2 | −27.5 / −23.6 | −31.4 / −26.3 | −38.6 / −30.5 |
| LTC2630 typ / pessimistic (−20 % slew, +30 % τ) | −22.2 / −20.7 | −33.4 / −31.6 | −45.5 / −42.1 | **−56.7 / −51.0** | −79.3 / −68.9 |

**TX, full chain in LTspice, EVM at the hydrophone (dB)** (`results/ofdm_tx.png`):

| Source | 4-QAM | 16-QAM | 64-QAM | OOK |
|---|---|---|---|---|
| Ideal source (analog chain only) | −49.7 | −50.9 | −48.9 | −48.2 |
| **LTC2630 @ 1 MSPS** (same for 6.4 / 8 / 9.6 nF) | **−49.8** | **−51.2** | **−48.4** | **−46.8** |
| LTC2630 pessimistic @ 1 MSPS | −49.8 | −50.7 | −47.1 | −43.8 |
| DAC8411 @ 1 MSPS / 500 kSPS | −35.5 / −25.5 | −36.1 / −26.9 | −31.8 / −23.1 | −29.0 / −21.0 |
| Target | −19.8 | −26.5 | −32.5 | −22.5 |

- **Heat:** the hydrophone takes 0.12 W on average (a 70 Vpp sine: 1.07 W), and each amplifier dissipates 0.92–1.01 W while transmitting. Peak Tj (`thermal_ofdm.cir`, 50 % TDD, 500 ms, rails on, 25 °C box air) is 54–56 °C with heatsink + fan, and 120–127 °C as built.
- **SW3:** 64–75 mA per channel (accepted risk).
- **Spectrum:** abrupt symbol switching spreads energy to about −40 dB at ±10 kHz from the band. Tapering the symbol edges inside the CP would fix it in firmware.

**RX with the ADC model** (`results/ofdm_rx.png`). ADC-limited only; with the analog noise the RX needs far more signal, see [RX noise](#rx-noise).
- **Band response:** a 4.2 dB gain tilt across the band, absorbed by per-subcarrier equalisation. Group delay is 8–11 µs (CP 500 µs).
- **EVM near full scale:** −69 to −73 dB for all modulations and both POT2 settings (run-to-run spread); ±20 % C makes no difference.
- **How the level sweep is done:** it uses the frame filtered by the LTspice AC response. At POT2 max (85 µV EMF) the transient carries LTspice numerical noise (−50 to −55 dB), while the POT2 mid transient agrees with the AC method (−72.9 dB).

| POT2 | Clips at (EMF peak, ADC) | 64-QAM OK from | 4-QAM / OOK OK from |
|---|---|---|---|
| Mid | 4.6 mV | 38 µV (41 dB range) | 10–12 µV (51–53 dB) |
| Max | 0.12 mV | 0.85 µV (43 dB range) | 0.3–0.4 µV (50–52 dB) |

These thresholds ignore the analog noise and are superseded by [RX noise](#rx-noise).

**Verdict:**
- **LTC2630 at 1 MSPS:** every modulation passes with about 15 dB margin or more; the TX is then limited by the analog chain (about −48 dB).
- **ADC121S101 at 500 kSPS:** fine, and not the limit.
- **DAC8411:** fails 64-QAM at any practical rate.
- **Not covered:** the acoustic channel, MCU timing, and 3.3 V rail noise. With the LTC2630 in supply-as-reference mode, rail noise appears directly at the output.

### RX noise
`results/rx_noise.png`. Noise referred to the hydrophone EMF, then the OFDM level sweep repeated with that noise added at the ADC input (shaped to the LTspice output-noise PSD, 1 kHz–2 MHz, aliasing included) and the ADC121S101 model. Thresholds: EVM = a/V², with a averaged over 24 noise realisations (±0.5 dB between runs). Current board = rework fixes 1–7 (2SK209-BL, R57 = 0 Ω), 8 nF (Cpz ±20 %: ±0.05 dB).

| Case | 2SK209-BL rDS(on) | LSK170B | Input noise at 85 kHz | 64-QAM from (POT2 max / mid) |
|---|---|---|---|---|
| Best | 33 Ω | 0.90 nV/√Hz (datasheet typ, at 2 mA) | 2.14 nV/√Hz | 40 / 52 µV |
| **Average** | 49 Ω | 1.04 nV/√Hz (sqrt(8kT/3gm) at our 0.8 mA) | **2.32 nV/√Hz** (0.22 µV rms in band) | **45 / 56 µV** |
| Worst | 68 Ω | 1.9 nV/√Hz (datasheet max = vendor model) | 2.94 nV/√Hz | 57 / 66 µV |
| Fixes 1–6 only (R57 9.1k): best / average / worst | | | 2.75 / 2.89 / 3.41 nV/√Hz | 52 / 54 / 64 µV at POT2 max |
| Before fixes 6–7 (J108, R57 9.1k), average | 7.6 Ω | 1.04 | 2.65 nV/√Hz | 50 / 62 µV |

- **Average breakdown** (nV/√Hz): hydrophone R 1.45, switch channels 1.25, LSK170B 1.04, op-amps + rest 0.82. It is pre-OP7, so it does not depend on POT2. Op-amp noise is typical only (macromodels).
- **Fix 6 cost:** +0.8 dB with R57 fitted (2.65 → 2.89 nV/√Hz), +1.3 dB once fix 7 has removed the R57 noise.
- **At the ADC:** at POT2 max 26 mV rms wideband (mostly the band-pass peak at 38 kHz), 3.8 mV rms in band. At POT2 mid 0.7 mV rms. No headroom issue.

**Smallest usable signal, current board average** (EMF, OFDM peak, EVM targets with 10 dB margin):

| POT2 (gain at 85 kHz) | 4-QAM | 16-QAM | 64-QAM | OOK | Clips at | 64-QAM range |
|---|---|---|---|---|---|---|
| Max (83.7 dB) | 11 µV | 23 µV | 45 µV | 14 µV | 0.12 mV | **8.6 dB** |
| Raw 2k (60 dB) | 11 µV | 24 µV | 46 µV | 14 µV | 1.8 mV | 32 dB |
| Mid (52.4 dB) | 14 µV | 30 µV | 56 µV | 17 µV | 4.4 mV | 38 dB |
| Raw 9.9k (46.6 dB) | 22 µV | 45 µV | 88 µV | 27 µV | 5.0 mV (AMP_1) | 35 dB |

- **Analog-noise-limited:** 64-QAM needs 45 µV, against 0.85 µV in the ADC-only estimate (POT2 max, 34 dB worse) and 38 µV at mid (+3.4 dB).
- **Gain above about 60 dB buys nothing:** the analog noise already dominates the ADC noise (ADC referred to the input: 0.06 nV/√Hz at POT2 max, 2.0 at mid). POT2 max only removes headroom. A good setting is 52–60 dB: sensitivity within 2 dB of the floor, 64-QAM range 32–38 dB.
- **Not covered:** sea ambient noise and the hydrophone sensitivity (EMF per Pa), so these are electronic limits only.

#### R57 kept vs shorted
`results/r57.png` (`rx_r57_ac.cir`, `rx_op6_loop.cir` / `_cl` / `_step`, `trx_packet_r57.cir` + `_rx.cir`, `r57_2csv.py`). Adopted as [rework fix 7](#current-board-rework-and-operating-conditions).
- **Noise:** 2.32 nV/√Hz average (best 2.14, worst 2.94) instead of 2.89 (2.75–3.41), −1.9 dB. 64-QAM from 45 / 56 µV (POT2 max / mid) instead of 54 / 67 µV. R57 was the largest single source (1.45 nV/√Hz, plus the ADA4807 current noise through it).
- **RX response:** identical (≤ 0.007 dB, 70–100 kHz, both POT2 settings). DC: AMP_1 moves 13 mV.
- **OP6 stability:** better. R57 and the OP6− input capacitance make a pole near the crossover: phase margin 55° (1 pF at the pin) / 62° (5 pF) kept, 84° / 83° shorted. Closed-loop response and small-signal step identical.
- **Input protection:** the ADA4807 has differential input clamp diodes (conduct above about 1.2 V; datasheet: keep < 10 mA, add series input resistors if needed). The macromodel lacks them, so they were added for this check. In a 70 Vpp packet they conduct only at the Q1/Q2 turn-on edge, < 5 µs: **0.18 mA kept, 2.3 mA shorted**, both under 10 mA. Nothing flows during TX.
- **Recovery after Q1/Q2 on:** AMP_1 dips to 1.15 V instead of 1.3 V and settles 40–60 µs later. ADCIN at POT2 max within 1 % FS at +0.22 ms (kept +0.18 ms); at POT2 mid +0.15 ms (kept +0.09 ms). Both are well inside the 0.5 ms before POT2 is restored.
- **Verdict:** shorting R57 does not hurt the RX; it gives −1.9 dB noise and more phase margin, at the cost of 13× more (still small) clamp current at the switch edge. Adopted as fix 7; in KiCad and in all the simulations since 2026-11-17 ([simulation update](#simulation-update-for-fix-7-2026-11-17)).

### Simulation update for fix 7 (2026-11-17)
**KiCad check** (`kicad-cli sch export netlist`, compared with the committed schematic): the only change is R57 9.1k → 0 Ω (plus a text note). The schematic has fixes 1 (R56 to +2V5_RX), 2 (R76 100 Ω), 3 (C72 27 pF), 5 (R21 on DC4 RON pin 2, C22 on SS pin 5) and 7 (R57 0 Ω). Fixes 4 and 6 are not in it (DAC1 DAC8411, Q1/Q2 MMBFJ108), as agreed. The PCB file is unchanged (see [Settled decisions](#settled-decisions)).

**Changes to the simulations:**
- `rx_common.inc`: R57 = 1 mΩ (`.param R57v=1m`; LTspice rejects 0 Ω, and 1 mΩ is noise- and DC-negligible). The ADA4807 differential input clamps (`DOP6A–D`) are now part of the OP6 model, because without R57 they carry real current at the switch edges.
- Regenerated: `trx_front.inc` / `rx_back.inc` (`make_trx.py`), `RX_full.asc` (`net2asc.py`; `check_asc.py`: 0 differences).
- Comparison netlists step `R57v` (9.1k / 1m): `rx_noise_f16.cir` (was `rx_noise_r57.cir`), `rx_r57_ac.cir`, `trx_packet_r57.cir`.
- The TX-only netlists do not include the RX chain past the LSK170 and were not rerun.

**Rerun:** `rx_ac`, `rx_op`, `rx_isolation_ac`, `rx_isolation_noise`, `rx_noise*`, `rx_r57_ac`, `rx_recovery`, `rx_ofdm_*` (4), `trx_packet` (+ `_rx`), `trx_packet_late` (+ `_rx`), `trx_packet_pot2_rx`, `trx_packet_r57` (+ `_rx`), `trx_ofdm_mon_*` (3 × 2), `whatif_rx_ac_L`, then all their CSVs, MATLAB analyses and plots. No errors.

| Result | Before | After | |
|---|---|---|---|
| RX gain at 85 kHz, POT2 max / mid (8 nF) | 83.69 / 52.33 dB | 83.69 / 52.34 dB | same (≤ 0.01 dB everywhere) |
| AMP_1 bias | 2.444 V | 2.455 V | +11 mV (R57 no longer drops OP6's bias current) |
| Input noise at 85 kHz (average) | 2.89 nV/√Hz | 2.32 nV/√Hz | −1.9 dB, as predicted |
| OFDM RX, ADC-limited thresholds and headroom | | | identical |
| OFDM TX monitor EVM (LTC2630, 8 nF) | −38.9 dB (64-QAM) | −38.8 dB | same (±0.2 dB) |
| OP6 input current at the Q1/Q2 turn-on edge | 0.1 mA | 2.4 mA | < 10 mA datasheet limit; < 1 µs |
| OP6 differential input at that edge | 2.7 V (no clamp in the model) | 1.5 V (clamped) | |
| ADCIN after Q1/Q2 on (adopted sequence): within 1 % FS / 4 LSB | 0.11–0.18 / 0.15–0.6 ms | 0.14–0.22 / 0.18–0.27 ms | well inside the 0.5 ms before POT2 is restored |
| RX recovery (`rx_recovery.cir`), within 1 % FS | 0.17 ms | 0.17 ms | same |

**Verdict:** everything is consistent with the R57 study; no new issue. The figures in this README are updated to the new runs.

### ±24 V supply
Power path (KiCad): J4 +12 V → SW1 TPS22810 (on `/TX_EN`) → +12V_TX → **DC3 LMR64010** boost (L3 12 µH, D1 B130LAW) → +24V_TX, and **DC4 LMZ14201H** inverting module → −24V_TX. SW2 and VR3, also on `/TX_EN`, are on the 3.3 V side. Result plot: `results/supply.png`. DC4 is assumed reworked (fix 5).

**Load per rail at 70 Vpp sine** (`tx_supply_load.cir`; both rails are equal):

| | Average | Peak |
|---|---|---|
| In band, worst (9.6 nF, 80 kHz) | 117 mA | 177 mA |
| 100 kHz, 9.6 nF | 136 mA | 206 mA |
| OFDM (`tx_ofdm_ltc2630_1M_8n`) | about 41 mA | — |
| RX, rails on | about 15 mA | — |

**Capability, from the datasheets:**

| Part | Available | Worst need | Margin |
|---|---|---|---|
| DC3 LMR64010, 12 → 24.26 V, D ≈ 0.58 | 0.32 A at the 1.0 A min switch limit (spec'd for D ≤ 50 %), 0.55 A typical | 0.136 A | 2.3× (min) |
| DC4 LMZ14201H inverting, module input 36 V (≤ 42 V) | 0.33 A at the 1 A module rating, 0.5 A at the 1.5 A min current limit | 0.136 A | 2.4× (rated) |
| SW1 TPS22810 | 2 A continuous | 0.65 A (TX converters only) | 3× |
| J4 +12 V supply | — | 0.65 A in TX for the ±24 V alone, 0.07 A in RX, plus the 3.3 V / 5 V side | — |

**Packet start and end** (`supply_droop.cir`, averaged models). Neither TI part has an LTspice model, and both loops are internally compensated, so the loop crossover is swept from 3 to 30 kHz. Output capacitance is the estimated value left at 24 V DC bias: about 7 µF on +24 V and 30 µF on −24 V.
- **+24 V:** dips by 0.08–0.70 V at the packet start and recovers in under 1 ms. It overshoots by up to +0.7 V at the packet end.
- **−24 V:** moves by 0.16 V at most.
- **During the packet:** the rails regulate (ripple about 20 mV), so a 500 ms packet adds no further droop.
- **Bridge headroom** (`supply_headroom.cir`): the 70 Vpp swing does not change until both rails have dropped by about **3 V**. That is about 4× the worst dip.

**Verdict:** the ±24 V supply can deliver 70 Vpp with margin, once fix 5 is done. What is left:
- **DC3 temperature.** DC3 is a SOT-23 with θJA 265 °C/W. Its loss during TX is estimated at 0.15–0.3 W (not modelled), so the junction could sit 40–80 °C above the local board in steady state, about half that on average at 50 % TDD. Measure it; thermal shutdown would collapse the +24 V rail.
- **D1 B130LAW** is a 30 V part on a 24.3 V rail (24.7 V at the VFB tolerance, about 25 V in the packet-end overshoot). This is a small margin; watch for leakage when hot.
- **J4 supply:** must stay ≤ 14 V (LMR64010 VIN max; 14.5 V abs max) and deliver about 1 A.

### TX/RX isolation
During TX the RX switch Q1/Q2 is held off with its gates at −24 V (via Q3 MMBFJ270, R31–R33), while each hydrophone wire swings ±17.7 V. Plots: `results/isolation.png` (J108 vs 2SK209), `results/isolation_detail.png` (2SK209-BL in detail), `results/isolation_pot2.png`. Worst swing: 9.6 nF at 80 kHz.

**MMBFJ108 (as built) cannot do it.**
- At the positive peak its gate is reverse-biased by **42 V**, against a **25 V** rating (VDG, VGS, V(BR)GSS). At the negative peak only 6.4 V of gate drive is left, while VGS(off) can be −10 V; no gate voltage fixes both.
- At the 25 V rating: the gate bus rises from −24 V to −7.4 V, Q1 conducts **0.39 A**, the swing drops to **57–61 Vpp** with **11–16 % THD**, OP3 current-limits and the RX input is pulled to −17.6 V. It only works if every part's real breakdown is ≥ about 40 V (`tx_isolation_bv.cir`).

**Toshiba 2SK209-BL does it: [rework fix 6](#current-board-rework-and-operating-conditions).**
- Ratings: VGDS −50 V, VGS(off) −0.2…−1.5 V, IDSS 6–14 mA (BL), Ciss 13 pF. SC-59 = SOT-23 land pattern. NRND, in stock (DigiKey 2SK209-GR/BL(TE85L,F)).
- Pins: 2SK209 1 S / 2 D / 3 G, J108 1 D / 2 S / 3 G. On the existing footprint the 2SK209 drain lands on the hydrophone side, where the 42 V appears; the RX side sees 24 V. The channel is symmetric, so the D/S swap is harmless.
- Cost: rDS(on) 33–68 Ω per device, two in the hydrophone loop. Input noise 2.65 → 2.89 nV/√Hz at 85 kHz (**+0.8 dB** with R57 fitted, +1.3 dB with fix 7; +1.1 dB at 68 Ω), see [RX noise](#rx-noise).
- Q3 (MMBFJ270) is fine: VGS 27.3 V in TX against 30 V.
- The simulations keep `swcase` 0 as default so earlier results stay comparable; `swcase` 3 is the fitted 2SK209-BL.

#### Detail with the 2SK209-BL fitted
The three 2SK209 corners (typ, worst VGS(off), low IDSS) behave identically while off. Q1/Q2 drain = hydrophone side.

**Q1/Q2 voltages during TX** (`tx_iso_grid.cir`: POT1 max, 6.4 / 8 / 9.6 nF × 80 / 85 / 90 kHz, 68.5–70.7 Vpp):

| | Simulated | Rating / limit |
|---|---|---|
| VDG max (Q1 slightly above Q2) | **41.6–42.0 V** | VGDS 50 V |
| VDG, fault: DAC past the 2.9 V firmware limit, OP2 clipping, 80 Vpp (`tx_iso_clip.cir`) | 44.5 V | 50 V |
| VGS (RX side) | −24.3 V, steady | IGSS specified at 30 V |
| Off margin: gate minus the lower of D/S | ≤ −6.0 V (fault: −3.7 V) | must stay below VGS(off), ≥ −1.5 V: 4.5 V margin (fault 2.2 V) |
| Channel current / gate current | < 1 µA / 65 µA peak, capacitive (Cgd) | — |

**Gains against the J108:**
- TX small signal (`tx_iso_ac.cir`): identical within 0.01 dB (28.12 / 27.99 / 27.87 dB at 80 / 85 / 90 kHz, 8 nF).
- TX at 70 Vpp, all nine corners: 2SK209 **68.5–70.7 Vpp, THD 0.22 %**, OP3 0.11–0.16 A peak; J108 as built 59.6–60.9 Vpp, THD 11 %, 0.39 A.
- RX, switch on (`rx_isolation_ac.cir`, POT2 max): **+0.05 dB** from 1 to 150 kHz (lower capacitance), −0.15 to −0.36 dB at 1 MHz. In band (8 nF): 86.09 / 83.74 / 81.42 dB at 80 / 85 / 90 kHz, against 86.03 / 83.69 / 81.36 dB.

**RX path during a 70 Vpp packet** (`trx_packet*.cir`, 9.6 nF @ 80 kHz, full firmware sequence):
- TX → RX input coupling with the switch off: **−83 dB** at 85 kHz (J108: −65 dB small-signal, and it breaks down). At the RX input: 2.4 mV peak at 80 kHz, ±34 mV peaks including harmonics.
- **The RX saturates during TX, harmlessly.** LSK170 + OP6 take the leak close to OP6's rails (0.41–4.97 V) whatever POT2 is. At POT2 max the ADC input runs rail to rail (0.008–4.992 V), at POT2 mid 1.10–3.87 V, at POT2 code 0 1.79–3.15 V (the adopted setting).
- No part exceeds its rating:
  - ADC121S101 runs on +5V_RX like OP7, so ADCIN stays inside 0…5 V (abs max −0.3…5.3 V). The 28 mA peak in R76 charges C77, not the ADC pin.
  - LSK170 (Q4): VGS −2.8…+0.27 V, VGD ≥ −7.3 V (BVGSS 40 V), gate current ≤ 1.1 mA peak, mostly capacitive (IG(F) 10 mA).
  - OP6 (ADA4807) +IN dips to **−0.84…−0.93 V for < 1 µs** when Q1/Q2 turn back on (the gate step kicks the LSK170 gate, PRE_A drops, C54 passes it on). That exceeds the −0.2 V voltage rating; the input ESD and differential clamps conduct **up to 2.4 mA** (datasheet: keep it below 10 mA) and hold the differential input at 1.5 V. Before fix 7 (R57 9.1k) it was 0.1–0.2 mA. The J108 does it worse (−2.2 V, 5.5 mA).
  - The band-pass stages do not saturate (RX_FIL 1.36–3.33 V).
- **Q1/Q2 turn-off edge:** HY_A_RX steps to −2.4 V and the LSK170 is cut off for about 0.8 ms, before TX starts.
- **Why SW3 is held 0.5 ms after TX:**
  - When the DAC stops, the TX coupling C36/R41 (τ = 0.1 ms, × 28 bridge gain) leaves a −0.8 V tail on the hydrophone.
  - Opened 0.1 ms after TX, SW3 traps −0.33 V on it, which drains through R28 with τ ≈ 3.7 ms and biases the LSK170 toward cut-off: −28 dB at 0.3 ms, −2.0 dB at 1.3 ms, −1.0 dB at 3.3 ms after Q1/Q2 on, while ADCIN already looks settled.
  - Held 0.5 ms (`trx_packet_late.cir`): the LSK170 gain is within 0.1 dB at once; ADCIN is within 4 LSB 0.18–0.27 ms and within 1 % FS 0.14–0.22 ms after Q1/Q2 on (before fix 7: 0.15–0.6 / 0.11–0.18 ms).

**POT2 (AD5245) turned down for TX** (`trx_packet_pot2_rx.cir`, SW3 held 0.5 ms):

| POT2 during the packet | ADC during TX | ADC incl. switch edges | Full gain + within 4 LSB after Q1/Q2 on |
|---|---|---|---|
| max | 0.008–4.99 V (clipped) | 0.008–4.99 V | 0.27 ms |
| code 0 throughout | 1.79–3.15 V | 0.80–3.79 V | (stays at low gain) |
| code 0 for TX, max again at Q1/Q2 on | 1.79–3.15 V | clips again just after the restore | 0.27 ms |
| **code 0 for TX, max again 0.5 ms after Q1/Q2 on (adopted)** | 1.79–3.15 V | 0.80–3.79 V | 0.18 ms |

- **Range:** code 255 gives OP7 41 dB, code 0 3.3 dB. The SD (shutdown) bit would give 0 dB (A open, W shorted to B) and keep the stored code.
- **Switching time:** one I2C write is about 29 SCL periods: **73 µs at 400 kHz** (290 µs at 100 kHz), plus 2 µs of wiper settling. The gain network is AC-coupled to +2V5_RX, so a code change causes no DC step.
- **Effect:** only the OP7/ADC swing shrinks; OP6 still saturates and the recovery time is set by the front end. Adopted so the ADC does not clip and works as a TX monitor.

#### TX monitor through the RX
With POT2 at code 0 during TX the ADC records the TX leakage. Sine, 70.5 Vpp, 9.6 nF @ 80 kHz (`trx_packet_pot2_rx.cir`, harmonics over 5.0–5.5 ms):

| Node | 80 kHz amplitude | THD (mostly 2nd harmonic) |
|---|---|---|
| Hydrophone (what TX sends) | 35.2 V peak | 0.22 % |
| HY_A_RX (leak through the off Q2) | 2.4 mV peak | 118 % |
| AMP_1 (OP6 out, close to its rails) | 1.18 V peak | 135 % |
| RX_FIL (after the band-pass) | 0.46 V peak | 5.7 % |
| ADCIN, POT2 code 0 | **0.67 V peak**, 1.79–3.15 V | 5.5 % |

- **It checks:** that the packet went out, its timing, frequency and amplitude, and (OFDM, below) its EVM down to −40 dB.
- **It cannot check sine THD:** the leak passes through the junction capacitance of the off 2SK209, which changes strongly with the 6–42 V across it. That makes a 2nd harmonic as large as the fundamental at the RX input; the band-pass leaves 5.5 % at the ADC.
- **Amplitude is relative:** it scales with the 2SK209 capacitances (part-to-part spread unknown), the LSK170 gain and the RX filter tilt. Record a reference on a known-good board.
- **Blind start:** the Q1/Q2 turn-off edge cuts the LSK170 off for about 0.8 ms. With Q1/Q2 off only 0.3 ms before TX, the monitor sees nothing for the first 0.25 ms of TX and full amplitude only after 0.75 ms; turning them off ≥ 1 ms before TX covers the whole packet.

**OFDM through the monitor** (`results/ofdm_mon.png`; `ofdm/make_mon_cases.m` → `trx_ofdm_mon_*.cir` → `ofdm/ofdm_mon_analyze.m`). The [OFDM check](#ofdm-signal-check) frame at 70 Vpp peak: DAC model → TX chain → off 2SK209-BL → RX chain → POT2 code 0 → ADC121S101 model → demodulation with a per-subcarrier preamble equaliser. Firmware sequence with Q1/Q2 off 1 ms before the first symbol. A good TX (LTC2630 @ 1 MSPS) and a deliberately poor one (DAC8411 @ 500 kSPS).

| EVM (dB): TX truth at the hydrophone / seen at the ADC | 4-QAM | 16-QAM | 64-QAM | OOK |
|---|---|---|---|---|
| LTC2630 @ 1 MSPS, 8 nF | −49.8 / **−39.0** | −51.2 / **−39.6** | −48.4 / **−38.8** | −46.8 / **−38.3** |
| LTC2630 @ 1 MSPS, 9.6 nF | −49.8 / −39.2 | −51.2 / −39.7 | −48.4 / −38.9 | −46.8 / −38.3 |
| DAC8411 @ 500 kSPS, 8 nF (poor TX) | −25.5 / **−24.6** | −26.9 / **−26.0** | −23.1 / **−22.3** | −21.0 / **−20.2** |
| Path floor (ADC symbols vs hydrophone symbols), all cases | −40.0 | −40.5 | −40.1 | −40.0 |
| Link target | −19.8 | −26.5 | −32.5 | −22.5 |

- **It works as an OFDM TX check.** The monitor's own floor is **−40 dB**, 7.5 dB better than the strictest target (64-QAM, −32.5 dB). A poor TX reads within 1 dB of its true EVM, symbol by symbol; a good TX (−47 to −51 dB) reads −38 to −40 dB, the monitor floor.
- **ADC:** 1.91–3.03 V during the frame (1.1 Vpp, about 22 % of full scale), no clipping.
- **Path across the band:** −34.3 dB at 78.7 kHz to −36.7 dB at 87.7 kHz (2.4 dB tilt, removed by the equaliser); group delay 8.8–10.5 µs against the 500 µs CP. The same with 8 and 9.6 nF.
- **The floor** comes from OP6 touching its upper rail on the frame peaks (AMP_1 0.43–4.96 V) and the nonlinear switch capacitance. Their 2nd-order products land outside the band (0–10 kHz and 157–175 kHz, about −35 dB); what falls in band is about −40 dB.
- Needs the per-board amplitude reference and the preambles, as in the normal RX.

## Settled decisions
| Decision | Date |
|---|---|
| OP6 bias, R76 = 100 Ω, C72 = 27 pF: fixed in KiCad and in these simulations; rework on the current board (above) | 2026-11-12 |
| Hydrophone model from measurement: 8 nF ±20 % + R(f), in water | 2026-11-16 |
| OP4 stays OPA551: its noise gain is 2, and the OPA552 needs ≥ 5 to be stable | 2026-11-12 |
| TX at 70 Vpp, 50 % TDD, ≤ 500 ms packets, small heatsinks on OP3/OP4 plus a fan, ±24 V rails on during RX | 2026-11-16 |
| SW3 above its 50 mA operating spec at 70 Vpp: accepted risk on this board; watch for SW3 failures in tests | 2026-11-16 |
| PCB file kept matching the fabricated board. It still has R76 = 100k, C72 = 68p and C55/R56 on their own net. Run "Update PCB from Schematic" at the start of the next revision | 2026-11-16 |
| DAC1 changed from DAC8411 to LTC2630A-LZ12 on the current PCB (rework fix 4), run at 1 MSPS | 2026-11-16 |
| Q1/Q2 changed from MMBFJ108 to 2SK209-BL on the current PCB (rework fix 6), accepting +0.8 dB of RX noise (+1.3 dB with fix 7; simulated 2026-11-17) | 2026-11-16 |
| TX/RX sequence: SW3 held ≥ 0.5 ms after TX; POT2 at code 0 during TX (restored ≥ 0.5 ms after Q1/Q2 on), so the ADC does not clip and works as a TX monitor | 2026-11-17 |
| R57 shorted (0 Ω) on the current PCB (rework fix 7): −1.9 dB RX noise, more OP6 phase margin; ADA4807 clamp current 2.3 mA at the switch edge accepted | 2026-11-17 |

## Lab and designer checks
Checks to do on the assembled PCBs (some with the designer). They are measurements, not design work.
- OP3/OP4 case temperature on the longest packet
- box air temperature in water
- ±24 V rails on the longest packet (dip at packet start, see [±24 V supply](#24-v-supply)) and the DC3 (LMR64010) case temperature
- −24V_TX after fix 5
- after fix 6, with the TX/RX sequence: the RX gain in the first ms after TX (a weak tone)
- the TX monitor: ADC level during TX (simulated 0.67 V peak for an 80 kHz sine), its spread between boards, a reference recording, and the OFDM EVM it reads for a good TX (simulated about −39 dB)
- the J4 supply: ≤ 14 V and about 1 A
- ±24 V settling after `/TX_EN` (only if the rails are ever switched off)
- the thermal flag pins
- the LTC2630 firmware (above) and the MCU's SPI rate (≥ 30 MHz at 1 MSPS)
- whether the hydrophone spread is unit-to-unit and whether it includes the cable (raw points would replace the fit in `hyd_model.py`)
- the GUI check of `TX_full.asc` / `RX_full.asc` (see "How to run")

## Redesigns in current PCB
To be done after the PCB has been assembled and tested as it is. **Component values only:** the filter architecture (4× MFB band-pass on the LT6222, the OP7/POT2 gain stage) and the PCB stay as they are; only resistor and capacitor values change.

1. **RX band-pass for 80–90 kHz, plus the RX gain budget.** The band-pass now peaks at 38 kHz and is −10.4 dB at 85 kHz relative to its peak. About 98 dB maximum gain, with 54 dB fixed before the filter. Inputs from [RX noise](#rx-noise): above about 60 dB at 85 kHz the gain only costs headroom; the 38 kHz band-pass peak dominates the wideband noise at the ADC. Do not start until asked.

## Ideas for a future PCB (parked)
These are only for a new board revision and are not pursued for the current one.
- **Parallel tuning inductor across the hydrophone** (J1 side of SW3), about **560 µH**: low-loss ferrite, ≥ 0.25 A, self-resonance well above 200 kHz. It cancels the hydrophone's reactive current.
  - **TX** (`whatif_tx_tran_L.cir`, 70 Vpp, 80–90 kHz, ±20 %):
    - 0.54–0.94 W per amplifier even continuously, against 1.49–2.38 W without it;
    - SW3 ≤ 47 mA per channel;
    - inductor loss 40–60 mW;
    - 438 µH is nearly as good, and better at 95–100 kHz.
  - **RX** (`whatif_rx_ac_L.cir`): +5 to +7.5 dB at 85 kHz, +3 to +12 dB over 80–90 kHz, −71 dB at 1 kHz, and up to +21 dB at 72–78 kHz with 9.6 nF. Design it together with the RX filter and the TX/RX isolation.
- **A faster TX DAC with its own reference matched to the OP2 rail.** The LTC2630 still has the +3V3 reference vs +3V0 rail mismatch and only 1.0 V/µs.
- **A proper TX/RX switch for the RX path:** a high-voltage analog switch with a guaranteed off-state (e.g. a second MAX14757-class part), instead of discrete JFETs.
- **DDPAK (KTW) package for OP3/OP4** (RθJA 22.7 °C/W), with a new footprint.
- **Connect the OP3/OP4 thermal flag pins** (pin 8) to the MCU.
