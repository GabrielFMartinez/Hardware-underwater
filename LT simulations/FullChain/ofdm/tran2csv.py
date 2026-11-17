#!/usr/bin/env python3
"""Export an LTspice transient .raw to CSV: time plus the listed vectors (exact names, case-insensitive).
Usage: tran2csv.py file.raw out.csv 'V(hy_a)' 'V(hy_b)' ... [--step=k]  (k: 0-based .step index; default: all points)"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); import ltraw
names, d, steps = ltraw.read(sys.argv[1])
low = {n.lower(): n for n in names}
args = [a for a in sys.argv[3:] if not a.startswith('--step=')]
st = [int(a[7:]) for a in sys.argv[3:] if a.startswith('--step=')]
cols = [low[a.lower()] for a in args]
t = [abs(x) for x in d[names[0]]]
a0, b0 = steps[st[0]] if st else (0, len(t))
with open(sys.argv[2], 'w') as f:
    f.write('time,' + ','.join(a for a in args) + '\n')
    for k in range(a0, b0):
        f.write('%.10g,' % t[k] + ','.join('%.8g' % d[cn][k] for cn in cols) + '\n')
print(len(t), 'points ->', sys.argv[2])
