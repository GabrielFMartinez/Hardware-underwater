#!/usr/bin/env python3
"""rx_recovery.raw -> results/rx_recovery.csv (ADCIN vs time, 5 us bins of the max |deviation|) and
results/rx_recovery_summary.csv (time after the TX leak ends until ADCIN stays within 1 LSB / 4 LSB / 1 % FS of 2.5 V)."""
import os, ltraw
here = os.path.dirname(os.path.abspath(__file__))
names, d, steps = ltraw.read(os.path.join(here, 'rx_recovery.raw'))
low = {n.lower(): n for n in names}
t = [abs(x) for x in d[names[0]]]; v = d[low['v(adcin)']]
runs = [(a, r) for a in ('6m', '50m') for r in ('max', 'mid')]  # .step order: Raw inner (25, 5k), Aleak outer
lsb = 5 / 4096; tols = [('1lsb', lsb), ('4lsb', 4 * lsb), ('1pctFS', 0.05)]
with open(os.path.join(here, 'results', 'rx_recovery.csv'), 'w') as f, \
     open(os.path.join(here, 'results', 'rx_recovery_summary.csv'), 'w') as g:
    f.write('leak,pot2,time_ms,adcin_dev_max\n')
    g.write('leak,pot2,' + ','.join('settle_ms_' + n for n, _ in tols) + '\n')
    for (a, b), (lk, pot) in zip(steps, runs):
        vf = sum(v[k] for k in range(a, b) if t[k] > 28e-3) / max(1, sum(1 for k in range(a, b) if t[k] > 28e-3))
        res = []
        for n, tol in tols:
            last = 2e-3
            for k in range(a, b):
                if t[k] > 2e-3 and abs(v[k] - vf) > tol: last = t[k]
            res.append('%.3f' % ((last - 2e-3) * 1e3))
        g.write(f'{lk},{pot},' + ','.join(res) + '\n')
        acc = {}
        for k in range(a, b):
            key = int(t[k] / 5e-6); acc[key] = max(acc.get(key, 0), abs(v[k] - vf))
        for key in sorted(acc): f.write('%s,%s,%.4f,%.6g\n' % (lk, pot, (key + 0.5) * 5e-3, acc[key]))
print(open(os.path.join(here, 'results', 'rx_recovery_summary.csv')).read())
