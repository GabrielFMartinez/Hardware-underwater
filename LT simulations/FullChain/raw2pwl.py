#!/usr/bin/env python3
"""Write one vector of one .step of an LTspice .raw as a PWL text file (time value), dropping repeated time points.
Usage: raw2pwl.py file.raw 'V(bp1)' out.txt [step index, default 0]"""
import sys, ltraw
names, d, steps = ltraw.read(sys.argv[1]); low = {n.lower(): n for n in names}
a, b = steps[int(sys.argv[4]) if len(sys.argv) > 4 else 0]
t = [abs(x) for x in d[names[0]]]; v = d[low[sys.argv[2].lower()]]
with open(sys.argv[3], 'w') as f:
    last = -1.0
    for k in range(a, b):
        if t[k] > last: f.write('%.9e %.7e\n' % (t[k], v[k])); last = t[k]
print(sys.argv[3], 'written')
