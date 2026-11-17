#!/usr/bin/env python3
"""Turn the full-swing TX transient results (tx_tran.out, whatif_tx_tran_L.out) into a heating table.
Usage: heat2csv.py out.csv file.out [file.out ...]
Per amplifier (OP3, OP4): P_tx = (p24_tot - p_hyd [- p_l]) / 2, which includes 0.35 W quiescent.
TDD 50 %: average = 0.5*(P_tx - Pq) + Pq with the +/-24 V rails left on during RX, or 0.5*P_tx with them off.
Junction: RthJA = 96.7 C/W (OPA551U/552U SOIC-8, TI datasheet), ambient 25 C."""
import sys, re
RTH, PQ, TA = 96.7, 0.35, 25.0
rows = []
for fn in sys.argv[2:]:
    t = open(fn).read()
    steps = [dict((k.lower(), float(v)) for k, v in re.findall(r'(\w+)=([-0-9.e+]+)', l)) for l in re.findall(r'^\.step (.*)$', t, re.M)]
    def m(name):
        b = re.search(r'Measurement: %s\n[^\n]*\n(.*?)(?:\n\n|\Z)' % name, t, re.S).group(1)
        return [float(l.split()[1]) for l in b.splitlines() if l.strip()]
    ipz, p24, phyd = m('ipz_pk'), m('p24_tot'), m('p_hyd')
    iamp = m('iamp_pk') if 'iamp_pk' in t else m('iop3_pk')
    pl = m('p_l') if 'Measurement: p_l\n' in t else [0.0] * len(p24)
    for s, a, b, c, d, e in zip(steps, ipz, iamp, p24, phyd, pl):
        ptx = (c - d - e) / 2
        on, off = 0.5 * (ptx - PQ) + PQ, 0.5 * ptx
        rows.append([s.get('lt', 0) * 1e6, s['fs'], s['cpz'] * 1e9, a * 1e3, b * 1e3, b * 500, c, d, e, ptx, on, off,
                     TA + RTH * ptx, TA + RTH * on, TA + RTH * off])
hdr = ('Lt_uH,freq,Cpz_nF,ihyd_pk_mA,iamp_pk_mA,isw_per_ch_mA,p24_W,p_hyd_W,p_L_W,pamp_tx_W,pamp_tdd50_railson_W,'
       'pamp_tdd50_railsoff_W,tj_longburst_C,tj_tdd50_railson_C,tj_tdd50_railsoff_C')
with open(sys.argv[1], 'w') as f:
    f.write(hdr + '\n')
    for r in rows: f.write(','.join(f'{x:.5g}' for x in r) + '\n')
print(len(rows), 'rows ->', sys.argv[1])
