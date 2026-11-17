#!/usr/bin/env python3
"""supply_droop.raw -> results/supply_droop.csv: rail voltages per step, averaged over 10 us bins (removes the
load ripple at 2*fs, which is reported separately in supply_droop.out).
supply_headroom.out -> results/supply_headroom.csv; tx_supply_load.out -> results/supply_load.csv."""
import os, re, ltraw
here = os.path.dirname(os.path.abspath(__file__))
names, d, steps = ltraw.read(os.path.join(here, 'supply_droop.raw'))
runs = [(l, fc) for fc in (3, 10, 30) for l in (1, 2)]  # .step order: load inner, fc outer
t = [abs(x) for x in d[names[0]]]
low = {n.lower(): n for n in names}
vp, vn, v12 = d[low['v(p24)']], d[low['v(n24)']], d[low['v(p12)']]
with open(os.path.join(here, 'results', 'supply_droop.csv'), 'w') as f:
    f.write('load,fc_kHz,time_ms,v_p24,v_n24,v_p12\n')
    for (a, b), (l, fc) in zip(steps, runs):
        acc = {}
        for k in range(a, b):
            key = int(t[k] / 10e-6)
            s = acc.setdefault(key, [0, 0, 0, 0]); s[0] += vp[k]; s[1] += vn[k]; s[2] += v12[k]; s[3] += 1
        for key in sorted(acc):
            s = acc[key]
            f.write('%d,%d,%.3f,%.5f,%.5f,%.5f\n' % (l, fc, (key + 0.5) * 0.01, s[0] / s[3], s[1] / s[3], s[2] / s[3]))
def meas(fn, out):
    t = open(os.path.join(here, fn)).read()
    stp = re.findall(r'^\.step (.*)$', t, re.M); res = {}; order = []
    for blk in re.split(r'^Measurement: ', t, flags=re.M)[1:]:
        nm = blk.split()[0]; order.append(nm)
        for m in re.finditer(r'^\s+(\d+)\s+([-\d.e+]+)', blk, re.M): res.setdefault(int(m.group(1)), {})[nm] = m.group(2)
    keys = [kv.split('=')[0] for kv in stp[0].split()]
    with open(os.path.join(here, 'results', out), 'w') as f:
        f.write(','.join(keys + order) + '\n')
        for i, s in enumerate(stp, 1):
            f.write(','.join([kv.split('=')[1] for kv in s.split()] + [res[i][n] for n in order]) + '\n')
meas('supply_headroom.out', 'supply_headroom.csv')
meas('tx_supply_load.out', 'supply_load.csv')
print('ok')
