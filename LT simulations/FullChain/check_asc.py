#!/usr/bin/env python3
"""Round-trip check: rebuild the netlist from an .asc (symbol pins + net labels) and compare with the source netlist."""
import sys, re, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from net2asc import asy_pins, lines_of, SUB
asc, net = sys.argv[1], sys.argv[2]
flags, syms, cur = {}, [], None
for l in open(asc, encoding='latin-1'):
    t = l.split()
    if not t: continue
    if t[0] == 'FLAG': flags[(int(t[1]), int(t[2]))] = t[3]
    elif t[0] == 'SYMBOL': cur = {'sym': t[1], 'x': int(t[2]), 'y': int(t[3]), 'a': {}}; syms.append(cur)
    elif t[0] == 'SYMATTR' and cur: cur['a'][t[1]] = l.split(None, 2)[2].strip() if len(t) > 2 else ''
got = {}
for s in syms:
    pins = asy_pins(s['sym'])
    nodes = [flags.get((s['x'] + px, s['y'] + py), '<UNCONNECTED>') for px, py in pins]
    name = s['a']['InstName']; val = s['a'].get('Value', '')
    if s['sym'] in ('OPAMP5', 'OPAMP6', 'SW2') or s['sym'].startswith('Opamps'): name = 'X' + name
    if s['sym'].endswith('LT6222'): val = 'LT6220'
    if s['sym'].endswith('ADA4807-1'): val = 'ADA4807'
    got[name.upper()] = ([n.upper() for n in nodes], val)
want = {}; elines = []
for l in lines_of(net):
    s = l.split(';')[0].strip()
    if not s or s[0] in '*.': continue
    t = s.split(); k = t[0][0].upper()
    if k in 'RCV': want[t[0].upper()] = ([n.upper() for n in t[1:3]], ' '.join(t[3:]))
    elif k == 'D': want[t[0].upper()] = ([n.upper() for n in t[1:3]], t[3])
    elif k == 'J': want[t[0].upper()] = ([n.upper() for n in t[1:4]], t[4])
    elif k == 'X': want[t[0].upper()] = ([n.upper() for n in t[1:-1]], t[-1])
    elif k == 'E': elines.append(s)
bad = 0
txt = open(asc, encoding='latin-1').read().replace('\\n', '\n')
for e in elines:
    if e not in txt: print('MISSING directive element in .asc:', e[:60]); bad += 1
for k in sorted(set(want) | set(got)):
    if k not in got: print('MISSING in .asc:', k); bad += 1
    elif k not in want: print('EXTRA in .asc:', k); bad += 1
    elif got[k] != want[k]: print('MISMATCH', k, want[k], '->', got[k]); bad += 1
print(f'{asc}: {len(want) + len(elines)} elements in netlist, {len(got)} drawn + {len(elines)} as directive line in .asc, {bad} differences')
