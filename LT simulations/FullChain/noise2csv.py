#!/usr/bin/env python3
"""rx_noise.raw -> results/rx_noise.csv: per step and frequency, gain (ADCIN/EMF), total output/input noise and
output-noise groups (V/rtHz at ADCIN). 'opamps' = total minus the listed top-level devices (op-amp macromodel
noise is not listed per device by LTspice). Usage: python3 noise2csv.py rx_noise.raw results/rx_noise.csv"""
import sys, math, re, ltraw
names, d, steps = ltraw.read(sys.argv[1])
hdr = open(sys.argv[1].replace('.raw', '.log'), 'rb').read().decode('utf-16-le', 'ignore')
lab = re.findall(r'\.step\s+(.*)', hdr)
groups = {'lsk170': ['V(jq4)'], 'r57': ['V(r57)'], 'switch_rd_rs': ['V(jq1)', 'V(jq2)', 'V(dq1d)', 'V(dq1s)', 'V(dq2d)', 'V(dq2s)', 'V(jq3)'],
          'r53_r52': ['V(r53)', 'V(r52)'], 'bias_r': ['V(r28)', 'V(r29)', 'V(r54)', 'V(r55)', 'V(r56)', 'V(rtxa)', 'V(rtxb)', 'V(r31)', 'V(r32)', 'V(r33)']}
listed = [n for n in names if n.startswith('V(') and n not in ('V(onoise)', 'V(inoise)') and '.' not in n]
groups['other_r'] = [n for n in listed if not any(n in g for g in groups.values())]
with open(sys.argv[2], 'w') as f:
    f.write('step,raw,cpz,swcase,r57v,freq,gain,onoise,inoise,' + ','.join(groups) + ',opamps\n')
    for j, (a, b) in enumerate(steps):
        kv = dict(re.findall(r'(\w+)=(\S+)', lab[j]))
        for i in range(a, b):
            on = abs(d['V(onoise)'][i]); g = {k: math.sqrt(sum(abs(d[n][i])**2 for n in v)) for k, v in groups.items()}
            op = math.sqrt(max(on**2 - sum(sum(abs(d[n][i])**2 for n in v) for v in groups.values()), 0))
            f.write('%d,%s,%s,%s,%s,%.6g,%.6g,%.6g,%.6g,%s,%.6g\n' % (j + 1, kv.get('raw'), kv.get('cpz'), kv.get('swcase'), kv.get('r57v', '0.001'), abs(d['frequency'][i]),
                    abs(d['gain'][i]), on, abs(d['V(inoise)'][i]), ','.join('%.6g' % g[k] for k in groups), op))
