* ===== RX stage, transcribed 1:1 from Kicad/FullDesign (KiCad SPICE export, 2026-11-12; R57 = 0 ohm 2026-11-17) =====
* Hydrophone is NOT in this file: include rx_hyd_ac.inc (AC) or define VHYD + CPZ + RPZ in the .cir (transients). TX side OFF.
* POT2 = two fixed resistors (A-W = {Raw}, W-B = 10k-{Raw}) + 50 ohm wiper. ADC not modelled (R76/C77 kept).
.lib "/Users/gabrielmartinez/Library/Application Support/LTspice/lib/sub/LTC4.lib"
.lib "/Users/gabrielmartinez/Library/Application Support/LTspice/lib/sub/ADA4807.lib"
.lib "/Users/gabrielmartinez/Library/Application Support/LTspice/lib/cmp/standard.jft"
.lib models/OPA365.lib
.lib models/JFET_switches.lib
.include rxsw.inc
.lib models/MAX14757.sub
V5RX +5V_RX 0 5
V2V5 +2V5_RX 0 2.5
VN24 -24V_TX 0 -24
* --- hydrophone ---
* (hydrophone source + model: include rx_hyd_ac.inc for AC, or a tone/OFDM source for transients, in the top-level .cir)
R28 HY_A 0 390k
R29 HY_B 0 390k
* --- TX switch SW3 OFF (two parallel channels per leg), TX amplifier side unpowered ---
XSW3a AMP_B_TX HY_B MAX14757_OFF
XSW3b AMP_B_TX HY_B MAX14757_OFF
XSW3c AMP_A_TX HY_A MAX14757_OFF
XSW3d AMP_A_TX HY_A MAX14757_OFF
RTXA AMP_A_TX 0 1G
RTXB AMP_B_TX 0 1G
* --- RX protection switch ON (RX_OFF_SW = 0 V) ---
VRXOFF RX_OFF_SW 0 0
JQ3 0 RX_OFF_SW Q3S MMBFJ270
R33 -24V_TX Q3S 10k
R31 Q2G Q3S 1k
R32 Q3S Q1G 1k
* Q1/Q2 = MMBFJ108 in KiCad; model selected by swcase in rxsw.inc (default: J108 typical, no breakdown)
JQ1 HY_B_RX Q1G HY_B RXSWJ
JQ2 HY_A_RX Q2G HY_A RXSWJ
* gate-junction breakdown of Q1/Q2 (part of the device model, not KiCad parts)
DQ1D Q1G HY_B_RX RXSWBV
DQ1S Q1G HY_B RXSWBV
DQ2D Q2G HY_A_RX RXSWBV
DQ2S Q2G HY_A RXSWBV
R55 HY_B_RX 0 1m
R54 HY_A_RX 0 10Meg
* --- LN preamp: LSK170B common source ---
JQ4 PRE_A HY_A_RX Q4S LSK170B
R52 Q4S 0 470
C53 Q4S 0 2.2u
R53 +5V_RX PRE_A 1k
* --- LN amplifier OP6 = ADA4807-1 (+IN -IN V+ V- OUT DIS); R56/C55 to +2V5_RX (KiCad fix 2026-11-12) ---
C54 PRE_A OP6+ 6.8n
R56 +2V5_RX OP6+ 10k
C55 +2V5_RX 0 100n
XOP6 OP6+ OP6- +5V_RX 0 AMP_1 +5V_RX ADA4807
* ADA4807 differential input clamps (part of the device model, not KiCad parts; the macromodel lacks them).
* Datasheet: they start to conduct above about 1.2 V differential (keep < 10 mA): two diodes in series each way.
DOP6A OP6+ OP6CA ADA4807CL
DOP6B OP6CA OP6- ADA4807CL
DOP6C OP6- OP6CB ADA4807CL
DOP6D OP6CB OP6+ ADA4807CL
.model ADA4807CL D(Is=1f N=1 Rs=5)
* R57 = 0 ohm in KiCad (rework fix 7, 2026-11-17); LTspice needs R > 0, so 1 mohm. R57v can be stepped (9.1k = before fix 7).
.param R57v=1m
R57 OP6- C57P2 {R57v}
R58 AMP_1 C57P2 47k
C57 AMP_1 C57P2 6.8p
R59 C57P2 C58P1 820
C58 C58P1 0 100n
* --- 4x MFB band-pass, OP5 = LT6222 (LT6220: IN+ IN- V+ V- OUT) ---
R60 AMP_1 C59P1 390
R61 C59P1 +2V5_RX 3.3k
C60 C59P1 OP5D- 5.1n
C59 C59P1 BP1 5.1n
R62 BP1 OP5D- 1.2k
XOP5D +2V5_RX OP5D- +5V_RX 0 BP1 LT6220
R63 BP1 C63P1 1k
R64 C63P1 +2V5_RX 820
C64 C63P1 OP5A- 5.1n
C63 C63P1 BP2 5.1n
R65 BP2 OP5A- 3.9k
XOP5A +2V5_RX OP5A- +5V_RX 0 BP2 LT6220
R69 BP2 C69P1 330
R70 C69P1 +2V5_RX 330
C70 C69P1 OP5B- 5.1n
C69 C69P1 BP3 5.1n
R71 BP3 OP5B- 1.2k
XOP5B +2V5_RX OP5B- +5V_RX 0 BP3 LT6220
R66 BP3 C66P1 820
R67 C66P1 +2V5_RX 1.5k
C67 C66P1 OP5C- 5.1n
C66 C66P1 RX_FIL 5.1n
R68 RX_FIL OP5C- 1.8k
XOP5C +2V5_RX OP5C- +5V_RX 0 RX_FIL LT6220
* --- adaptive gain OP7 = OPA365 (+IN -IN +V -V OUT) with POT2 ---
C65 RX_FIL OP7+ 6.8n
R72 OP7+ +2V5_RX 10k
XOP7 OP7+ OP7- +5V_RX 0 RX_AMP OPA365
R73 OP7- POT2_W 10k
R74 POT2_A +2V5_RX 82
RPAW POT2_A POT2_W {Raw+25}
RPWB POT2_W POT2_B {10k-Raw+25}
R75 RX_AMP POT2_B 4.7k
C72 RX_AMP POT2_W 27p
* --- ADC input RC (ADC itself not modelled) ---
R76 RX_AMP ADCIN 100
C77 ADCIN 0 3.3n
.options plotwinsize=0
