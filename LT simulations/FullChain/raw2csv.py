#!/usr/bin/env python3
"""Export selected signals from an LTspice AC .raw to CSV (freq, step, then mag_dB/phase_deg per expression).
Usage: raw2csv.py file.raw out.csv name=expr [name=expr ...]   expr uses V(node) and A-B differences, e.g. hy=V(hy_a)-V(hy_b)"""
import sys, re, cmath, math
sys.path.insert(0, '.'); import ltraw
names, d, steps = ltraw.read(sys.argv[1])
low = {n.lower(): n for n in names}
exprs = [a.split('=', 1) for a in sys.argv[3:]]
def ev(e, k):
    e2 = re.sub(r'([VI]\([^)]+\))', lambda m: f"d[low['{m.group(1).lower()}']][{k}]", e)
    return eval(e2)
with open(sys.argv[2], 'w') as f:
    f.write('freq,step,' + ','.join(f'{n}_dB,{n}_deg' for n, _ in exprs) + '\n')
    for s, (a, b) in enumerate(steps, 1):
        for k in range(a, b):
            row = [abs(d[names[0]][k].real), s]
            for _, e in exprs:
                z = ev(e, k); row += [20 * math.log10(abs(z) + 1e-30), math.degrees(cmath.phase(z))]
            f.write(','.join(f'{x:.6g}' for x in row) + '\n')
print('steps:', len(steps))
