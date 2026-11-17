* RX protection switch Q1/Q2 (KiCad: MMBFJ108), selectable model for the TX/RX isolation study.
* Included by tx_common.inc and rx_common.inc. Step swcase in a top-level .cir to change it.
*  swcase 0: MMBFJ108 typical, NO gate breakdown (legacy default, reproduces all earlier results)
*         1: MMBFJ108 typical (VGS(off) -4.5 V), gate breakdown at the 25 V datasheet minimum
*         2: MMBFJ108 worst (VGS(off) -10 V, datasheet limit), breakdown 25 V
*         3: 2SK209-BL typical (IDSS 10 mA, VGS(off) -0.95 V from the datasheet curve), breakdown 50 V (VGDS rating)
*         4: 2SK209 worst for turn-off (VGS(off) -1.5 V limit, IDSS 14 mA), breakdown 50 V
*         5: 2SK209-BL low end (IDSS 6 mA, VGS(off) -0.8 V: highest rDS(on) of the BL rank), breakdown 50 V
* J108: Beta/Vto/caps from models/JFET_switches.lib (rDS(on) ~7.6 ohm). 2SK209 (Toshiba datasheet 2014-03 / 2026-04):
*   Beta = IDSS/VGS(off)^2; Ciss 13 pF, Crss 3 pF at 10 V -> Cgs0 25p, Cgd0 9p (Pb 0.8, M 0.4); rDS(on) = 1/(2*Beta*|Vto|) + 2 ohm
*   -> about 49 ohm (typ), 33 ohm (case 4), 68 ohm (case 5).
* swBVx > 0 overrides the breakdown voltage (sensitivity runs).
* The SPICE JFET has no gate breakdown, so each gate junction gets a diode with BV = swBV (DQ1D/DQ1S, DQ2D/DQ2S).
.param swcase=0 swBVx=0
.param swVto  = table(swcase, 0,-4.499, 1,-4.499, 2,-10,  3,-0.95, 4,-1.5,  5,-0.8)
.param swBeta = table(swcase, 0,20m,    1,20m,    2,9m,   3,11.1m, 4,6.2m,  5,9.4m)
.param swCgs  = table(swcase, 0,47.7p,  1,47.7p,  2,47.7p, 3,25p,  4,25p,   5,25p)
.param swCgd  = table(swcase, 0,47.7p,  1,47.7p,  2,47.7p, 3,9p,   4,9p,    5,9p)
.param swM    = table(swcase, 0,.4283,  1,.4283,  2,.4283, 3,.4,   4,.4,    5,.4)
.param swPb   = table(swcase, 0,1,      1,1,      2,1,    3,0.8,   4,0.8,   5,0.8)
.param swLam  = table(swcase, 0,50m,    1,50m,    2,50m,  3,20m,   4,20m,   5,20m)
.param swIs   = table(swcase, 0,533.7f, 1,533.7f, 2,533.7f, 3,10f, 4,10f,   5,10f)
.param swBV   = if(swBVx>0, swBVx, table(swcase, 0,1k, 1,25, 2,25, 3,50, 4,50, 5,50))
.model RXSWJ NJF(Beta={swBeta} Vto={swVto} Betatce=-.5 Rd=1 Rs=1 Lambda={swLam} Is={swIs} Isr=5.174p Nr=2 Xti=3 Vtotc=-2.5m N=1 Cgd={swCgd} Cgs={swCgs} M={swM} Pb={swPb} Fc=.5)
.model RXSWBV D(Is=1f N=1 BV={swBV} Ibv=10u)
