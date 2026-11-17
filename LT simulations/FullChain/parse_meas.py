#!/usr/bin/env python3
"""Parse an LTspice .log (UTF-8 text on stdin) into a table: one row per .step, one column per .meas."""
import sys, re
t = sys.stdin.read()
steps = re.findall(r'^\.step (.*)$', t, re.M)
res, order = {}, []
for blk in re.split(r'^Measurement: ', t, flags=re.M)[1:]:
    name = blk.split()[0]; order.append(name)
    for m in re.finditer(r'^\s+(\d+)\s+(\S.*)$', blk, re.M):
        cols = m.group(2).split('\t')
        v = cols[0].strip()
        mm = re.match(r'\(([-\d.e+]+)dB,([-\d.e+]+)°\)', v)
        v = f"{float(mm.group(1)):.2f}dB/{float(mm.group(2)):.0f}°" if mm else (f"{float(v):.4g}" if re.match(r'^[-\d.e+]+$', v) else v)
        res.setdefault(int(m.group(1)), {})[name] = v
if not steps:  # single run: "name: expr=VALUE ..."
    for m in re.finditer(r'^(\w+): .*?=\s*(\(?[-\d.e+]+(?:dB,[-\d.e+]+°\))?)', t, re.M):
        print(f"{m.group(1):14s} {m.group(2)}")
    sys.exit()
cols = [c for c in sys.argv[1:]] or order
print('step'.ljust(26) + ''.join(c[:16].ljust(17) for c in cols))
for i, s in enumerate(steps, 1):
    print(s.replace('rpot','Rpot').replace('cpz','Cpz')[:25].ljust(26) + ''.join(res.get(i, {}).get(c, '-').ljust(17) for c in cols))
