#!/usr/bin/env python3
"""Export an LTspice transient .raw to CSV: time plus the listed vectors (exact names, case-insensitive).
Usage: tran2csv.py file.raw out.csv 'V(hy_a)' 'V(hy_b)' ..."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); import ltraw
names, d, steps = ltraw.read(sys.argv[1])
low = {n.lower(): n for n in names}
cols = [low[a.lower()] for a in sys.argv[3:]]
t = [abs(x) for x in d[names[0]]]
with open(sys.argv[2], 'w') as f:
    f.write('time,' + ','.join(a for a in sys.argv[3:]) + '\n')
    for k in range(len(t)):
        f.write('%.10g,' % t[k] + ','.join('%.8g' % d[cn][k] for cn in cols) + '\n')
print(len(t), 'points ->', sys.argv[2])
