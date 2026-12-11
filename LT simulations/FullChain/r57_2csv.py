#!/usr/bin/env python3
"""R57 9.1k ("kept", before fix 7) vs 1m ("shorted", fix 7) (README "RX noise"): rx_op6_loop/cl/step.raw, rx_r57_ac.raw, trx_packet_r57*.raw -> results/r57_*.csv.
Pure Python (no numpy). Prints phase margin, crossover, closed-loop peaking and step overshoot per step."""
import math, cmath, re, sys, ltraw
def labels(raw):
    log = open(raw.replace('.raw', '.log'), 'rb').read().decode('utf-16-le', 'ignore')
    return [dict(re.findall(r'(\w+)=(\S+)', l)) for l in re.findall(r'\.step\s+(.*)', log)]
def ph(z): return math.degrees(cmath.phase(z))
R = 'results/'
# loop gain
n, d, s = ltraw.read('rx_op6_loop.raw'); lab = labels('rx_op6_loop.raw')
with open(R + 'r57_loop.csv', 'w') as f:
    f.write('r57,cst,freq,T_dB,T_deg\n')
    for j, (a, b) in enumerate(s):
        prev = None; pm = fc = None; uph = 0; last = None
        for i in range(a, b):
            fr = abs(d['frequency'][i]); T = -d['V(outi)'][i] / d['V(amp_1)'][i]
            p = ph(T)
            if last is not None:
                while p - last > 180: p -= 360
                while p - last < -180: p += 360
            last = p
            m = 20 * math.log10(abs(T))
            if prev and prev[1] > 0 >= m and fc is None:
                fc = prev[0] + (fr - prev[0]) * prev[1] / (prev[1] - m); pm = 180 + prev[2]
            prev = (fr, m, p)
            f.write('%s,%s,%.6g,%.5g,%.5g\n' % (lab[j]['r57'], lab[j]['cst'], fr, m, p))
        print('loop  r57=%-8s cst=%s  crossover %.2f MHz  phase margin %.1f deg' % (lab[j]['r57'], lab[j]['cst'], fc / 1e6, pm))
# closed loop PRE_A -> AMP_1
n, d, s = ltraw.read('rx_op6_cl.raw'); lab = labels('rx_op6_cl.raw')
with open(R + 'r57_cl.csv', 'w') as f:
    f.write('r57,cst,freq,G_dB,G_deg\n')
    for j, (a, b) in enumerate(s):
        g = [(abs(d['frequency'][i]), d['V(amp_1)'][i] / d['V(pre_a)'][i]) for i in range(a, b)]
        g85 = min(g, key=lambda x: abs(x[0] - 85e3))[1]
        pk = max(g, key=lambda x: abs(x[1]) if x[0] > 1e5 else 0)
        bw = next(fr for fr, z in g if fr > 85e3 and abs(z) < abs(g85) / math.sqrt(2))
        for fr, z in g: f.write('%s,%s,%.6g,%.5g,%.5g\n' % (lab[j]['r57'], lab[j]['cst'], fr, 20 * math.log10(abs(z)), ph(z)))
        print('cl    r57=%-8s cst=%s  gain 85k %.2f dB / %.1f deg, max above 100k %.2f dB at %.0f kHz, -3 dB at %.0f kHz' % (
            lab[j]['r57'], lab[j]['cst'], 20 * math.log10(abs(g85)), ph(g85), 20 * math.log10(abs(pk[1])), pk[0] / 1e3, bw / 1e3))
# step
n, d, s = ltraw.read('rx_op6_step.raw'); lab = labels('rx_op6_step.raw')
with open(R + 'r57_step.csv', 'w') as f:
    f.write('r57,cst,time_us,amp1_mV\n')
    for j, (a, b) in enumerate(s):
        t = [abs(x) for x in d['time'][a:b]]; v = d['V(amp_1)'][a:b]
        v0 = sum(v[k] for k in range(len(t)) if 15e-6 < t[k] < 20e-6) / max(1, sum(1 for x in t if 15e-6 < x < 20e-6))
        dv = [(t[k], (v[k] - v0) * 1e3) for k in range(len(t)) if t[k] > 19e-6]
        fin = sum(x for tt, x in dv if 30e-6 < tt < 31e-6) / max(1, sum(1 for tt, x in dv if 30e-6 < tt < 31e-6))
        ext = min(x for tt, x in dv) if fin < 0 else max(x for tt, x in dv)
        for tt, x in dv: f.write('%s,%s,%.5g,%.5g\n' % (lab[j]['r57'], lab[j]['cst'], tt * 1e6 - 20, x))
        print('step  r57=%-8s cst=%s  final %.2f mV, peak %.2f mV, overshoot %.1f %%' % (lab[j]['r57'], lab[j]['cst'], fin, ext, 100 * (ext / fin - 1)))
# RX response hydrophone -> ADC
n, d, s = ltraw.read('rx_r57_ac.raw'); lab = labels('rx_r57_ac.raw')
with open(R + 'r57_ac.csv', 'w') as f:
    f.write('r57v,raw,freq,adc_dB,adc_deg\n')
    for j, (a, b) in enumerate(s):
        for i in range(a, b):
            z = d['V(adcin)'][i]; f.write('%s,%s,%.6g,%.6g,%.6g\n' % (lab[j]['r57v'], lab[j]['raw'], abs(d['frequency'][i]), 20 * math.log10(abs(z)), ph(z)))
# TX packet with the OP6 differential clamps (trx_packet_r57.cir + _rx.cir): waves (2 us min/max bins) and ADC settling
if len(sys.argv) > 1 and sys.argv[1] == '--pwl':
    # write pwl/r57{kept,short}_bp1_sw3.txt from trx_packet_r57.raw (input of trx_packet_r57_rx.cir), then stop
    n1, d1, s1 = ltraw.read('trx_packet_r57.raw'); lab1 = labels('trx_packet_r57.raw'); t1 = [abs(x) for x in d1['time']]
    for j, (a, b) in enumerate(s1):
        if lab1[j]['swcase'] != '3': continue
        fn = 'pwl/r57%s_bp1_sw3.txt' % ('short' if float(lab1[j]['r57v']) < 1 else 'kept')
        with open(fn, 'w') as f:
            last = -1.0
            for k in range(a, b):
                if t1[k] > last: f.write('%.9e %.7e\n' % (t1[k], d1['V(bp1)'][k])); last = t1[k]
        print(fn, 'written')
    sys.exit()
if len(sys.argv) > 1 and sys.argv[1] == '--packet':
    T_ON = 6.1e-3; lsb = 5 / 4096
    def bins(t, v, a, b, w, t0):
        out, cur, lo, hi = [], None, 0, 0
        for k in range(a, b):
            if t[k] < t0: continue
            bk = int((t[k] - t0) / w)
            if bk != cur:
                if cur is not None: out.append((t0 + (cur + 0.5) * w, lo, hi))
                cur, lo, hi = bk, v[k], v[k]
            else: lo, hi = min(lo, v[k]), max(hi, v[k])
        out.append((t0 + (cur + 0.5) * w, lo, hi)); return out
    n1, d1, s1 = ltraw.read('trx_packet_r57.raw'); lab1 = labels('trx_packet_r57.raw'); t1 = [abs(x) for x in d1['time']]
    n2, d2, s2 = ltraw.read('trx_packet_r57_rx.raw'); lab2 = labels('trx_packet_r57_rx.raw'); t2 = [abs(x) for x in d2['time']]
    with open(R + 'r57_packet_wave.csv', 'w') as f:
        f.write('r57,swcase,raw,signal,time_ms,vmin,vmax\n')
        for j, (a, b) in enumerate(s1):
            r57 = 'shorted' if float(lab1[j]['r57v']) < 1 else 'kept'
            sig = {'AMP_1': d1['V(amp_1)'], 'OP6+': d1['V(op6+)'], 'OP6diff': [x - y for x, y in zip(d1['V(op6+)'], d1['V(op6-)'])],
                   'Iclamp_mA': [1e3 * (x - y) for x, y in zip(d1['I(Dop6a)'], d1['I(Dop6c)'])], 'C58P1': d1['V(c58p1)']}
            for nm, v in sig.items():
                for tb, lo, hi in bins(t1, v, a, b, 2e-6, 3e-3): f.write('%s,%s,any,%s,%.4f,%.6g,%.6g\n' % (r57, lab1[j]['swcase'], nm, tb * 1e3, lo, hi))
        rows = []
        for j, (a, b) in enumerate(s2):
            r57 = 'shorted' if lab2[j]['sel'] == '1' else 'kept'; v = d2['V(adcin)']
            for tb, lo, hi in bins(t2, v, a, b, 2e-6, 3e-3): f.write('%s,3,%s,ADCIN,%.4f,%.6g,%.6g\n' % (r57, lab2[j]['raw'], tb * 1e3, lo, hi))
            late = [v[k] for k in range(a, b) if t2[k] > 11.5e-3]; vf = sum(late) / len(late); st = []
            for tol in (4 * lsb, 0.05):
                last = T_ON
                for k in range(a, b):
                    if t2[k] > T_ON and abs(v[k] - vf) > tol: last = t2[k]
                st.append((last - T_ON) * 1e3)
            rows.append((r57, lab2[j]['raw'], st[0], st[1]))
            print('packet R57 %-7s Raw %-5s ADCIN within 4 LSB %.3f ms, within 1 %% FS %.3f ms after Q1/Q2 on' % (r57, lab2[j]['raw'], st[0], st[1]))
    with open(R + 'r57_packet_settle.csv', 'w') as f:
        f.write('r57,raw,settle_ms_4lsb,settle_ms_1pctFS\n')
        for r in rows: f.write('%s,%s,%.4f,%.4f\n' % r)
