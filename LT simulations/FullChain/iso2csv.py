#!/usr/bin/env python3
"""tx_isolation.out / tx_isolation_bv.out / rx_isolation_ac.out -> results/isolation_*.csv (.meas tables + THD)."""
import os, re
here = os.path.dirname(os.path.abspath(__file__))
def meas(fn, out):
    t = open(os.path.join(here, fn)).read()
    stp = re.findall(r'^\.step (.*)$', t, re.M); res = {}; order = []
    for blk in re.split(r'^Measurement: ', t, flags=re.M)[1:]:
        nm = blk.split()[0]; order.append(nm)
        for m in re.finditer(r'^\s+(\d+)\s+(\S+)', blk, re.M):
            v = m.group(2); mm = re.match(r'\(([-\d.e+]+)dB', v)
            res.setdefault(int(m.group(1)), {})[nm] = mm.group(1) if mm else v
    thd = re.findall(r'Total Harmonic Distortion:\s+([-\d.e+]+)%', t)
    keys = [kv.split('=')[0] for kv in stp[0].split()]
    with open(os.path.join(here, 'results', out), 'w') as f:
        f.write(','.join(keys + order + (['thd_pct'] if thd else [])) + '\n')
        for i, s in enumerate(stp, 1):
            f.write(','.join([kv.split('=')[1] for kv in s.split()] + [res[i][n] for n in order] + ([thd[i - 1]] if thd else [])) + '\n')
meas('tx_isolation.out', 'isolation_tx.csv')
meas('tx_isolation_bv.out', 'isolation_j108_bv.csv')
meas('rx_isolation_ac.out', 'isolation_rx_ac.csv')
print('ok')
