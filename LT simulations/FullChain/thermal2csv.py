#!/usr/bin/env python3
"""Export thermal_burst / thermal_sens results to CSV for plot_tx_thermal.m.
Writes results/tx_thermal_peaks.csv (one row per case/burst/power), results/tx_thermal_sens.csv and
results/tx_thermal_wave.csv (Tj(t) of OP3 over the last 4 s, 500 ms bursts)."""
import re, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import ltraw
CASES = {1: 'As built, rails on in RX', 2: 'As built, TX_EN off in RX', 3: 'Fan only', 4: 'Small heatsink',
         5: 'Small heatsink + fan', 6: 'Medium heatsink', 7: 'Medium heatsink + fan',
         8: 'Fan only, rails on', 9: 'Small heatsink + fan, rails on', 10: 'Medium heatsink + fan, rails on'}
def meas(fn):
    t = open(fn).read()
    steps = [dict((k.lower(), float(v)) for k, v in re.findall(r'(\w+)=([-0-9.e+]+)', l)) for l in re.findall(r'^\.step (.*)$', t, re.M)]
    out = {}
    for name in re.findall(r'^Measurement: (\w+)$', t, re.M):
        b = re.search(r'Measurement: %s\n[^\n]*\n(.*?)(?:\n\n|\Z)' % name, t, re.S).group(1)
        out[name] = [float(l.split()[1]) for l in b.splitlines() if l.strip()]
    return steps, out
steps, m = meas('thermal_burst.out')
with open('results/tx_thermal_peaks.csv', 'w') as f:
    f.write('cfg,description,Ton_s,Ptx_W,tj_pk_C,tj_avg_C,tj_min_C,tboard_local_C,tboard_whole_C\n')
    for i, s in enumerate(steps):
        f.write(f"{int(s['case'])},\"{CASES[int(s['case'])]}\",{s['ton']:g},{s['ptx']:g},{m['tj_pk'][i]:.4g},{m['tj_avg'][i]:.4g},"
                f"{m['tj_min'][i]:.4g},{m['tb_avg'][i]:.4g},{m['tg_avg'][i]:.4g}\n")
with open('results/tx_thermal_sens.csv', 'w') as f:
    f.write('cfg,description,kB,kHS,kC,tj_pk_C,tj_avg_C\n')
    for fn in ('thermal_sens.out', 'thermal_sens_c.out'):
        st, mm = meas(fn)
        for i, s in enumerate(st):
            f.write(f"{int(s['case'])},\"{CASES[int(s['case'])]}\",{s.get('kb', 1):g},{s.get('khs', 1):g},{s.get('kc', 1):g},"
                    f"{mm['tj_pk'][i]:.4g},{mm['tj_avg'][i]:.4g}\n")
names, d, rng = ltraw.read('thermal_burst.raw')
L = {n.lower(): n for n in names}; tname = names[0]
with open('results/tx_thermal_wave.csv', 'w') as f:
    f.write('cfg,Ptx_W,time_s,tj_C\n')
    for i, s in enumerate(steps):
        if s['ton'] != 0.5: continue
        a, b = rng[i]
        for k in range(a, b):
            tt = abs(d[tname][k].real if hasattr(d[tname][k], 'real') else d[tname][k])
            if tt >= 20:
                v = d[L['v(j3)']][k]; v = v.real if hasattr(v, 'real') else v
                f.write(f"{int(s['case'])},{s['ptx']:g},{tt - 20:.5g},{v:.5g}\n")
print('written: results/tx_thermal_peaks.csv, tx_thermal_sens.csv, tx_thermal_wave.csv')
