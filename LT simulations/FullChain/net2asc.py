#!/usr/bin/env python3
"""Build an LTspice .asc schematic from a SPICE netlist (+ .include files).
Every pin gets a net-label FLAG with the net name, so the drawing can be checked against KiCad net by net.
Usage: net2asc.py top.cir out.asc"""
import sys, os, re
LIB = os.path.expanduser('~/Library/Application Support/LTspice/lib/sym')
HERE = os.path.dirname(os.path.abspath(__file__))
def asy_pins(sym):
    for p in (os.path.join(HERE, sym + '.asy'), os.path.join(LIB, sym.replace('\\\\', '/') + '.asy')):
        if os.path.exists(p):
            b = open(p, 'rb').read()
            t = b.decode('utf-16-le') if b[1:2] == b'\x00' else b.decode('latin-1')
            pins = []; cur = None
            for l in t.splitlines():
                s = l.split()
                if s[:1] == ['PIN']: cur = [int(s[1]), int(s[2]), None]; pins.append(cur)
                elif s[:2] == ['PINATTR', 'SpiceOrder']: cur[2] = int(s[2])
            return [(x, y) for x, y, o in sorted(pins, key=lambda q: q[2])]
    raise SystemExit('symbol not found: ' + sym)
SUB = {'LT6220': ('Opamps\\\\LT6222', None), 'ADA4807': ('Opamps\\\\ADA4807-1', None),
       'OPA365': ('OPAMP5', 'OPA365'), 'OPA551': ('OPAMP6', 'OPA551'), 'OPA552': ('OPAMP6', 'OPA552'),
       'MAX14757_ON': ('SW2', 'MAX14757_ON'), 'MAX14757_OFF': ('SW2', 'MAX14757_OFF')}
PJF = {'MMBFJ270'}
def lines_of(path, seen=None):
    for l in open(path):
        l = l.rstrip('\n')
        m = re.match(r'\.include\s+(\S+)', l, re.I)
        if m: yield from lines_of(os.path.join(os.path.dirname(path), m.group(1))); continue
        yield l
def main():
    out = ['Version 4', 'SHEET 1 3600 2600']
    x0, y0, x, y, col = 0, 0, 0, 0, 0
    DX, DY, NCOL = 208, 272, 9
    directives, title = [], []
    first = True
    for l in lines_of(sys.argv[1]):
        s = l.strip()
        if not s or s.lower() == '.end': continue
        if s.startswith('*'):
            if first: title.append(s.lstrip('* ')); continue
            if s.startswith('* ---') or s.startswith('* ====='):
                if col: y += DY
                col = 0; x = 0
                out.append(f'TEXT {x} {y - 40} Left 2 ;{s.strip("*- =")}'); continue
            continue
        first = False
        s = s.split(';')[0].strip()
        if s.startswith('.'):
            if not s.lower().startswith('.include'): directives.append(s)
            continue
        t = s.split()
        name, kind = t[0], t[0][0].upper()
        if kind == 'E':
            # frequency-table source (hydrophone R(f)): no 2-pin symbol exists, so it goes in as a SPICE directive line
            # and connects to the drawn parts through the net names
            directives.append(s); continue
        if kind in 'RCV':
            sym = {'R': 'res', 'C': 'cap', 'V': 'voltage'}[kind]; nodes = t[1:3]; val = ' '.join(t[3:]); inst = name
        elif kind == 'D':
            nodes = t[1:3]; val = t[3]; sym = 'diode'; inst = name
        elif kind == 'J':
            nodes = t[1:4]; val = t[4]; sym = 'pjf' if val.upper() in PJF else 'njf'; inst = name
        elif kind == 'X':
            sub = t[-1]; sym, val = SUB[sub]; nodes = t[1:-1]; inst = name[1:]
        else:
            raise SystemExit('unsupported element: ' + s)
        pins = asy_pins(sym)
        assert len(pins) == len(nodes), (s, len(pins))
        ox, oy = x + 64, y + 48
        out.append(f'SYMBOL {sym} {ox} {oy} R0')
        out.append(f'SYMATTR InstName {inst}')
        if val is not None: out.append(f'SYMATTR Value {val}')
        for (px, py), n in zip(pins, nodes):
            out.append(f'FLAG {ox + px} {oy + py} {n}')
        col += 1; x += DX
        if col == NCOL: col = 0; x = 0; y += DY
    y += DY + 40
    hdr = '\\n'.join(';' + t for t in title)
    out.insert(2, f'TEXT 0 -160 Left 2 {hdr}')
    out.append(f'TEXT 0 {y} Left 2 !' + '\\n'.join(directives))
    open(sys.argv[2], 'w', encoding='latin-1').write('\n'.join(out) + '\n')
    print(sys.argv[2], 'written')

if __name__ == '__main__':
    main()
