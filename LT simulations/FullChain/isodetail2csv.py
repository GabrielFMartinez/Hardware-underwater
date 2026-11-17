#!/usr/bin/env python3
"""TX/RX isolation detail runs -> results/isod_*.csv (README "TX/RX isolation, detail"). Pure Python (no numpy).
  --pwl [trx_packet|trx_packet_late] : only write pwl/[late_]bp1_sw<swcase>.txt (input of the *_rx.cir run), then stop.
  tx_iso_grid  -> isod_tx_grid.csv (meas + THD from the raw), isod_vdg_wave.csv (Q1/Q2 voltages, 9.6 nF @ 80 kHz)
  tx_iso_clip  -> isod_tx_clip.csv
  tx_iso_ac    -> isod_tx_ac.csv (TX gain and TX->RX isolation vs f)
  rx_isolation_ac -> isod_rx_ac.csv (RX gain vs f)
  trx_packet + trx_packet_rx -> isod_packet.csv (meas + ADC settling), isod_packet_wave.csv (2 us min/max bins)
  trx_packet_late (+_rx) -> isod_packet_late.csv;  trx_packet_pot2_rx -> isod_pot2.csv, isod_pot2_wave.csv"""
import os, re, sys, math, cmath
import ltraw
here = os.path.dirname(os.path.abspath(__file__)); res = os.path.join(here, 'results')
def meas(fn):
    t = open(os.path.join(here, fn)).read()
    stp = [dict(kv.split('=') for kv in s.split()) for s in re.findall(r'^\.step (.*)$', t, re.M)]
    order, val = [], {}
    for blk in re.split(r'^Measurement: ', t, flags=re.M)[1:]:
        nm = blk.split()[0]; order.append(nm)
        for m in re.finditer(r'^\s+(\d+)\s+(\S+)', blk, re.M):
            v = m.group(2); mm = re.match(r'\(([-\d.e+]+)dB', v)
            val.setdefault(int(m.group(1)), {})[nm] = mm.group(1) if mm else v
    return stp, order, val
def raw(fn):
    names, d, steps = ltraw.read(os.path.join(here, fn))
    low = {n.lower(): n for n in names}
    return (lambda n: d[low[n.lower()]]), steps
def fmt(x): return '%.6g' % x if isinstance(x, float) else str(x)
def write(fn, hdr, rows):
    with open(os.path.join(res, fn), 'w') as f:
        f.write(','.join(hdr) + '\n')
        for r in rows: f.write(','.join(fmt(x) for x in r) + '\n')
def thd(t, v, fs, nh=9):
    """THD over the last whole periods: Fourier coefficients by trapezoid integration on the (non-uniform) samples."""
    n = int((t[-1] - t[0]) * fs) - 1; t0 = t[-1] - n / fs
    k0 = next(k for k in range(len(t)) if t[k] >= t0)
    amp = []
    for h in range(1, nh + 1):
        w = 2 * math.pi * h * fs; s = 0j
        for k in range(k0, len(t) - 1):
            dt = t[k + 1] - t[k]
            s += 0.5 * dt * (v[k] * cmath.exp(-1j * w * t[k]) + v[k + 1] * cmath.exp(-1j * w * t[k + 1]))
        amp.append(abs(s))
    return 100 * math.sqrt(sum(x * x for x in amp[1:])) / amp[0]
def bins(t, y, a, b, w, t0=0.0):
    acc = {}
    for k in range(a, b):
        if t[k] < t0: continue
        kb = int(t[k] / w); lo, hi = acc.get(kb, (y[k], y[k])); acc[kb] = (min(lo, y[k]), max(hi, y[k]))
    return [((kb + 0.5) * w, lo, hi) for kb, (lo, hi) in sorted(acc.items())]
# ---- PWL for step 2 of the packet run
if '--pwl' in sys.argv:
    base = sys.argv[sys.argv.index('--pwl') + 1] if len(sys.argv) > sys.argv.index('--pwl') + 1 else 'trx_packet'
    pre = 'late_' if base == 'trx_packet_late' else ''
    stp, _, _ = meas(base + '.out'); g, steps = raw(base + '.raw')
    t = [abs(x) for x in g('time')]; v = g('V(BP1)')
    os.makedirs(os.path.join(here, 'pwl'), exist_ok=True)
    for s, (a, b) in zip(stp, steps):
        with open(os.path.join(here, 'pwl', pre + 'bp1_sw%s.txt' % s['swcase']), 'w') as f:
            last = -1.0
            for k in range(a, b):
                if t[k] > last: f.write('%.9e %.7e\n' % (t[k], v[k])); last = t[k]
    print('pwl written'); sys.exit()
# ---- TX grid
stp, order, val = meas('tx_iso_grid.out'); g, steps = raw('tx_iso_grid.raw')
t = [abs(x) for x in g('time')]; A, B = g('V(HY_A)'), g('V(HY_B)'); rows = []; wave = []
for i, (s, (a, b)) in enumerate(zip(stp, steps), 1):
    fs = float(s['fs']); hy = [A[k] - B[k] for k in range(a, b)]
    rows.append([s['swcase'], s['cpz'], s['fs']] + [val[i][n] for n in order] + ['%.3f' % thd(t[a:b], hy, fs)])
    if s['cpz'] == '9.6e-09' and s['fs'] == '80000' and s['swcase'] in ('1', '3'):
        tend = t[b - 1]
        for k in range(a, b, 2):
            if t[k] < tend - 2 / fs: continue
            wave.append([s['swcase'], '%.4f' % ((t[k] - tend + 2 / fs) * 1e6), A[k], B[k], A[k] - g('V(Q2G)')[k], B[k] - g('V(Q1G)')[k],
                         g('V(Q2G)')[k] - g('V(HY_A_RX)')[k], g('V(Q1G)')[k] - g('V(HY_B_RX)')[k], g('V(Q2G)')[k], g('V(HY_A_RX)')[k]])
write('isod_tx_grid.csv', ['swcase', 'cpz', 'fs'] + order + ['thd_pct'], rows)
write('isod_vdg_wave.csv', ['swcase', 't_us', 'hya', 'hyb', 'vdg2', 'vdg1', 'vgs2', 'vgs1', 'vg2', 'rxin'], wave)
# ---- TX clip
stp, order, val = meas('tx_iso_clip.out')
write('isod_tx_clip.csv', list(stp[0]) + order, [list(s.values()) + [val[i][n] for n in order] for i, s in enumerate(stp, 1)])
# ---- TX AC and RX AC curves
for src, out, sigs in (('tx_iso_ac', 'isod_tx_ac.csv', (('hy', 'V(HY_A)', 'V(HY_B)'), ('iso', 'V(HY_A_RX)', None))),
                       ('rx_isolation_ac', 'isod_rx_ac.csv', (('adc', 'V(ADCIN)', None), ('rxin', 'V(HY_A_RX)', None)))):
    stp, _, _ = meas(src + '.out'); g, steps = raw(src + '.raw'); rows = []
    for s, (a, b) in zip(stp, steps):
        f = g('frequency'); cols = {}
        for nm, p, q in sigs:
            cols[nm] = [g(p)[k] - (g(q)[k] if q else 0) for k in range(a, b)]
        if 'iso' in cols: cols['iso'] = [x / y for x, y in zip(cols['iso'], cols['hy'])]
        for j, k in enumerate(range(a, b)):
            rows.append([s['swcase'], s['cpz'], '%.6g' % abs(f[k])] + ['%.4f' % (20 * math.log10(abs(cols[c][j]))) for c in cols])
    write(out, ['swcase', 'cpz', 'f_hz'] + ['%s_db' % c for c in cols], rows)
# ---- packet (front run: swcase steps; RX run: sel x Raw steps, sel inner)
lsb = 5 / 4096
def packet(base, T_ON, out, waves):
    stp1, order1, val1 = meas(base + '.out'); g1, st1 = raw(base + '.raw'); t1 = [abs(x) for x in g1('time')]
    stp2, order2, val2 = meas(base + '_rx.out'); g2, st2 = raw(base + '_rx.raw'); t2 = [abs(x) for x in g2('time')]
    front = {s['swcase']: (i, ab) for i, (s, ab) in enumerate(zip(stp1, st1), 1)}
    rows, wave = [], []
    for j, (s, (a, b)) in enumerate(zip(stp2, st2), 1):
        sw, rw = s['sel'], s['raw']; i1, (a1, b1) = front[sw]
        v = g2('V(ADCIN)'); late = [v[k] for k in range(a, b) if t2[k] > 11.5e-3]; vf = sum(late) / len(late); st = []
        for tol in (lsb, 4 * lsb, 0.05):
            last = T_ON
            for k in range(a, b):
                if t2[k] > T_ON and abs(v[k] - vf) > tol: last = t2[k]
            st.append('%.3f' % ((last - T_ON) * 1e3))
        # LSK170 drain current (5 V - PRE_A)/R53 and its gain change 10*log10(Id/Id_idle) (gm ~ sqrt(Id)) after Q1/Q2 on
        pre = g1('V(PRE_A)'); idle = [5 - pre[k] for k in range(a1, b1) if 2.9e-3 < t1[k] < 3.1e-3]; id0 = sum(idle) / len(idle)
        def gdb(dt):
            k = next(k for k in range(a1, b1) if t1[k] >= T_ON + dt); i = 5 - pre[k]
            return '%.2f' % (10 * math.log10(i / id0)) if i > 0 else '-inf'
        rows.append([sw, rw] + [val1[i1][n] for n in order1] + [val2[j][n] for n in order2] + st + [gdb(x) for x in (0.3e-3, 1.3e-3, 3.3e-3)])
        if waves and sw in ('1', '3'):
            for nm in ('V(ADCIN)', 'V(RX_AMP)'):
                for tb, lo, hi in bins(t2, g2(nm), a, b, 2e-6, 2.5e-3): wave.append([sw, rw, nm[2:-1], '%.4f' % (tb * 1e3), lo, hi])
            if rw == '25':
                hyd = [x - y for x, y in zip(g1('V(HY_A)'), g1('V(HY_B)'))]
                for nm, y in (('HY_A_RX', g1('V(HY_A_RX)')), ('PRE_A', g1('V(PRE_A)')), ('OP6+', g1('V(OP6+)')), ('AMP_1', g1('V(AMP_1)')), ('HY', hyd)):
                    for tb, lo, hi in bins(t1, y, a1, b1, 2e-6, 2.5e-3): wave.append([sw, 'any', nm, '%.4f' % (tb * 1e3), lo, hi])
    write(out, ['swcase', 'raw'] + order1 + order2 + ['settle_ms_1lsb', 'settle_ms_4lsb', 'settle_ms_1pctFS', 'lsk170_db_0p3ms', 'lsk170_db_1p3ms', 'lsk170_db_3p3ms'], rows)
    if waves: write('isod_packet_wave.csv', ['swcase', 'raw', 'signal', 'time_ms', 'vmin', 'vmax'], wave)
packet('trx_packet', 5.7e-3, 'isod_packet.csv', True)
packet('trx_packet_late', 6.1e-3, 'isod_packet_late.csv', False)
# ---- POT2 switched to min for TX (trx_packet_pot2_rx.cir, late timing: Q1/Q2 on at 6.1 ms)
stp, order, val = meas('trx_packet_pot2_rx.out'); g, steps = raw('trx_packet_pot2_rx.raw'); t = [abs(x) for x in g('time')]
v, rc = g('V(ADCIN)'), g('V(RAWCTL)'); rows, wave = [], []
for i, (s, (a, b)) in enumerate(zip(stp, steps), 1):
    st = []
    for tol in (4 * lsb, 0.05):
        last = 6.1e-3
        for k in range(a, b):
            if t[k] > 6.1e-3 and abs(v[k] - 2.5) > tol: last = t[k]
        st.append('%.3f' % ((last - 6.1e-3) * 1e3))
    rows.append([s['mode']] + [val[i][n] for n in order] + st)
    gdb = [20 * math.log10((4700 + 10e3 + 50 + 82) / (x + 25 + 82)) for x in rc[a:b]]  # OP7 gain (R75 + RAB + RW + R74) / (RAW + R74)
    acc = {}
    for j, k in enumerate(range(a, b)):
        if t[k] < 2.8e-3: continue
        kb = int(t[k] / 2e-6); lo, hi, gg = acc.get(kb, (v[k], v[k], gdb[j])); acc[kb] = (min(lo, v[k]), max(hi, v[k]), gg)
    for kb, (lo, hi, gg) in sorted(acc.items()): wave.append([s['mode'], '%.4f' % ((kb + 0.5) * 2e-3), lo, hi, '%.2f' % gg])
write('isod_pot2.csv', ['mode'] + order + ['settle_ms_4lsb', 'settle_ms_1pctFS'], rows)
write('isod_pot2_wave.csv', ['mode', 'time_ms', 'vmin', 'vmax', 'pot2_gain_db'], wave)
print('ok')
