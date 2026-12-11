# General instructions

This repository contains all the hardware design files related to the underwater electronics being developed for smartboxes, positioning, and sonar applications.

## Kicad/
KiCad design files for the PCB.

- `FullDesign/` — Full KiCad project (schematic, PCB layout, project file). Includes automatic backups in `FullDesign-backups/`.
- `extraSymbols.kicad_sym` — Custom symbol library with components not available in the default KiCad libraries.

## Datasheets/
Datasheets for the custom components added to the `extraSymbols` library. Includes:

| File | Component |
|------|-----------|
| `622012fc.pdf` | 622012FC |
| `AD8031_8032.pdf` | AD8031 / AD8032 op-amps |
| `B130LAW.pdf` | B130LAW Schottky diode |
| `J109-D.PDF` | J109 JFET |
| `LSK170SeriesDSRevA22.pdf` | LSK170 JFET |
| `MAX14756-MAX14758.pdf` | MAX14756/57/58 analog switches |
| `MMBFJ270-D.PDF` | MMBFJ270 JFET |
| `PMEG6010CEH.pdf` | PMEG6010CEH Schottky diode |
| `SS26FL-D.PDF` | SS26FL Schottky diode |
| `ad5245.pdf` | AD5245 digital potentiometer |
| `adc121s101.pdf` | ADC121S101 ADC |
| `dac8411.pdf` | DAC8411 DAC |
| `lmz14201h.pdf` | LMZ14201H power module |
| `tps22918.pdf` | TPS22918 load switch |
| `tps62120.pdf` | TPS62120 buck converter |

All other datasheets are available from KiCad.

## LT simulations/
LTspice circuit simulations and the SPICE model libraries they depend on.

| File | Description |
|------|-------------|
| `Rx filter.asc` | Full receiver simulation including filters, preamplification, and amplification until the ADC |
| `Tx filter.asc` | Transmitter filter simulation |
| `LT Rx connection.cir` | Simulaation for the connection to Rx using transistors |
| `TX power.cir` | Simulation of the tx power amplification |
| `OPA551.LIB` | SPICE model for OPA551 op-amp |
| `OPA55x.LIB` | SPICE model for OPA552 op-amp |

## BOM.xlsx

Bill of Materials for all ICs in the full design. It contains, name, quantity, price, where is it use, and link to buy in mouser.

## System overview and verified state

Summary consolidated from `LT simulations/FullChain/README.md` (which remains the authoritative detail document), the repo tree and git history.

One PCB handles both directions of the acoustic link to a hydrophone; the MCU is off-board via J2.

- **TX:** DAC1 → OP2 → reconstruction filter → bridge power amps OP3/OP4 on the ±24 V_TX rails → SW3 (MAX14757) → hydrophone. TX gain set by POT1. Target: 70 Vpp at 80–100 kHz.
- **RX:** hydrophone → Q1/Q2 JFET T/R switch → LSK170 → OP6 (ADA4807) → 4× MFB band-pass (LT6222) → OP7 + POT2 gain stage → R76/C77 → ADC121S101 (500 kSPS, 12-bit, 0–5 V). RX bias 2.5 V (AMP_1 ≈ 2.46 V).
- **Power:** J4 +12 V → SW1 (TPS22918, on /TX_EN) → +12V_TX → DC3 (LMR64010 boost) +24V_TX and DC4 (LMZ14201H, inverting) −24V_TX; separate 3.3 V / 5 V side feeds RX and ADC.

**Signal (OFDM, see `LT simulations/FullChain/ofdm/ofdm_cfg.m`):** 10 subcarriers at 78.7–87.7 kHz (1 kHz apart), 1 ms useful symbol + 0.5 ms cyclic prefix, 4/16/64-QAM + OOK, peak scaled to 70 Vpp at the hydrophone (PAPR ≈ 10 dB). Pass mark: hardware EVM ≥ 10 dB better than the SNR needed for BER 10⁻³ uncoded, i.e. −19.8 / −26.5 / −32.5 / −22.5 dB for 4/16/64-QAM / OOK.

**Verified results (LTspice FullChain + MATLAB, 8 nF hydrophone):**

| Metric | Value |
|---|---|
| TX gain DAC → hydrophone @ 85 kHz, POT1 max | 27.99 dB |
| TX full swing (DAC ±1.4 V, ideal DAC) | 69.6 Vpp @ 85 kHz, THD 0.225 % |
| Power delivered to hydrophone @ full swing | 1.07 W (132 mA peak) |
| RX gain hydrophone → ADC @ 85 kHz | 83.69 dB (POT2 max) / 52.34 dB (mid) |
| RX input noise @ 85 kHz | 2.32 nV/√Hz average (2.14–2.94 best/worst) |
| Smallest usable 64-QAM signal (EMF) | 45 µV at POT2 max, 56 µV at mid |
| TX monitor through the RX (POT2 code 0 during TX) | EVM floor −40 dB; confirms packet presence, timing, amplitude, EVM |
| Thermal @ 70 Vpp, 500 ms packets, 50 % TDD | heatsink on OP3/OP4 + fan → Tj 77–93 °C; as built 189–236 °C (not allowed) |

**Rework of the fabricated PCB — 7 fixes** (fixes 1, 2, 3, 5, 7 are already in the KiCad schematic; fixes 4 and 6 are applied by hand at assembly; step-by-step incl. the fix-5 track cuts in the FullChain README):

| # | Fix | Why |
|---|---|---|
| 1 | Short C55 pad 1 to +2V5_RX (e.g. C61 pad 1) | OP6 input bias; without it the RX gives ≈ −125 dB |
| 2 | R76 = 100 Ω (not 100 kΩ) | ADC input RC cutoff 482 Hz → 482 kHz |
| 3 | C72 = 27 pF (not 68 pF) | −0.65 dB instead of −1.8 dB @ 85 kHz at POT2 max |
| 4 | DAC1: fit LTC2630A-LZ12 instead of DAC8411, run at 1 MSPS | DAC8411 is slew-limited (0.7 V/µs) and fails 64-QAM; firmware: rising-edge SCK ≥ 30 MHz, command 0011, send 0111 once after power-up, keep output < 2.9 V |
| 5 | DC4 (LMZ14201H): RON and SS tracks swapped — 2 track cuts + 2 jumpers, before first power-up | As built the −24 V rail does not work and SS (7 V abs max) is pulled toward VIN |
| 6 | Q1/Q2: fit Toshiba 2SK209-BL instead of MMBFJ108 | J108 gate sees 42 V reverse during TX vs a 25 V rating; the 2SK209-BL (50 V) holds |
| 7 | R57 = 0 Ω | −1.9 dB RX noise and OP6 phase margin 55° → 84° |

**TX/RX operating sequence (firmware):** POT2 → code 0 → RX_OFF_SW high ≥ 1 ms before the first DAC sample → SW3 on → hold SW3 ≥ 0.5 ms after the last sample → RX_OFF_SW low 0.1 ms later → restore POT2 ≥ 0.5 ms after Q1/Q2 on → use RX samples from ≈ 0.6 ms after Q1/Q2 on. Never run a 70 Vpp tone without heatsinks on OP3/OP4.

**Simulation flow:** the FullChain netlists are transcribed 1:1 from the KiCad schematic (`net2asc.py` → `TX_full.asc` / `RX_full.asc`, verified by `check_asc.py`; `make_trx.py` builds the two-step packet runs). Run LTspice 17.2.4 in batch mode on `.cir` files only (`run.sh`; on macOS `-b` does not accept `.asc`). Python tools (`ltraw.py`, `parse_meas.py`, `*2csv.py`) export CSVs; MATLAB (`results/plot_*.m`, `ofdm/*.m`) produces the plots in `results/`. `LT simulations/old/` is archived and superseded (contains known errors — do not use for design decisions).

**Open items:** the lab/designer check list (temperatures, rails, TX-monitor reference, J4 ≤ 14 V and ≈ 1 A, …), ±24 V supply margins (DC3 case temperature, D1 margin), redesign #1 (move the RX band-pass from its 38 kHz peak to 80–90 kHz and rework the gain budget — not started), and parked future-PCB ideas (560 µH parallel tuning inductor across the hydrophone, faster TX DAC, proper HV T/R switch, DDPAK package for OP3/OP4, thermal-flag pins to the MCU). Full detail, results tables and settled decisions: `LT simulations/FullChain/README.md`.