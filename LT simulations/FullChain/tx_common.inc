* ===== TX stage, transcribed 1:1 from Kicad/FullDesign (KiCad SPICE export, 2026-11-12) =====
* Ideal sources: DAC1 output, supply rails. POT1 = rheostat A-W ({Rpot} + 50 ohm wiper).
* Hydrophone (Cpz + R) is NOT in this file: include tx_hyd_ac.inc (AC, R(f) table) or tx_hyd_tran.inc (tone, R(fs)).
.lib "/Users/gabrielmartinez/Library/Application Support/LTspice/lib/sub/LTC4.lib"
.lib "/Users/gabrielmartinez/Library/Application Support/LTspice/lib/cmp/standard.jft"
.lib models/OPA551.lib
.lib models/OPA552.lib
.lib models/JFET_switches.lib
.include rxsw.inc
.lib models/MAX14757.sub
* --- supplies ---
V3V0 +3V0_TX 0 3.0
V1V5 +1V5_TX 0 1.5
* rails: +/-24 V minus a symmetric droop dV (default 0; supply_headroom.cir steps it)
.param dV=0
VP24 +24V_TX 0 {24-dV}
VN24 -24V_TX 0 {-24+dV}
V5RX +5V_RX 0 5
* --- OP2 (LT6222 quad, LT6220 subckt: IN+ IN- V+ V- OUT), supply +3V0_TX ---
R36 DAC OP2D+ 1m
XOP2D OP2D+ DAC_B +3V0_TX 0 DAC_B LT6220
R37 DAC_B C32P2 820
C32 OP2C- C32P2 470p
R38 C32P2 OP2C+ 27k
C33 OP2C+ 0 47p
XOP2C OP2C+ OP2C- +3V0_TX 0 OP2C- LT6220
R39 OP2C- C34P2 1.2k
C34 DAC_F C34P2 470p
R40 C34P2 OP2B+ 15k
C35 OP2B+ 0 47p
XOP2B OP2B+ DAC_F +3V0_TX 0 DAC_F LT6220
C36 DAC_F C36P2 10n
R41 C36P2 POT1_A 10k
R42 OP2A+ +1V5_TX 10k
XOP2A OP2A+ POT1_A +3V0_TX 0 POT1_W LT6220
C38 POT1_A POT1_W 10p
RPOT1 POT1_A POT1_W {Rpot+50}
R98 POT1_W S_TX 1m
* --- power bridge: OP3 = OPA552, OP4 = OPA551 (+IN -IN +V -V OUT FLG) ---
RC44 S_TX C44P2 1m  ; part C44 (value 0, 0R jumper) modelled as a short
R43 C44P2 OP3- 2.49k
R45 OP3- AMP_B_TX 68k
C45 C45P1 OP3- 4.7p
R44 C45P1 AMP_B_TX 1m
R46 AMP_A_TX OP3+ 68k
R47 OP3+ C46P1 2.49k
R87 +1V5_TX C46P1 1m
C46 C46P1 0 100n
XOP3 OP3+ OP3- +24V_TX -24V_TX C45P1 FLG3 OPA552
RFLG3 FLG3 0 1Meg
R49 OP4- AMP_A_TX 33k
R50 OP4- AMP_B_TX 33k
C51 C51P1 OP4- 10p
R48 C51P1 AMP_A_TX 1m
R51 OP4+ 0 15k
XOP4 OP4+ OP4- +24V_TX -24V_TX C51P1 FLG4 OPA551
RFLG4 FLG4 0 1Meg
* --- SW3 MAX14757: two channels in parallel per leg, ON during TX ---
XSW3a AMP_B_TX HY_B MAX14757_ON
XSW3b AMP_B_TX HY_B MAX14757_ON
XSW3c AMP_A_TX HY_A MAX14757_ON
XSW3d AMP_A_TX HY_A MAX14757_ON
* --- hydrophone connector J1 bias resistors (hydrophone itself: tx_hyd_*.inc) ---
R28 HY_A 0 390k
R29 HY_B 0 390k
* --- RX protection switch (OFF during TX: RX_OFF_SW = 3.3 V) ---
VRXOFF RX_OFF_SW 0 3.3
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
* RX preamp input JFET (load on HY_A_RX)
JQ4 PRE_A HY_A_RX Q4S LSK170B
R52 Q4S 0 470
C53 Q4S 0 2.2u
R53 +5V_RX PRE_A 1k
.options plotwinsize=0
