#!/usr/bin/env python3
"""Minimal LTspice .raw reader (binary or ASCII, UTF-16 header). Returns (names, data, steps).
data: dict name -> list of values (complex for AC). Stepped runs are split using the repeat of the first variable."""
import struct, re
def read(path):
    b = open(path, 'rb').read()
    enc = 'utf-16-le' if b[1:2] == b'\x00' else 'latin-1'
    w = 2 if enc == 'utf-16-le' else 1
    for marker in ('Binary:\n', 'Values:\n'):
        m = marker.encode(enc); i = b.find(m)
        if i >= 0: break
    hdr = b[:i].decode(enc); body = b[i + len(m):]
    nvars = int(re.search(r'No\. Variables:\s*(\d+)', hdr).group(1))
    npts = int(re.search(r'No\. Points:\s*(\d+)', hdr).group(1))
    flags = re.search(r'Flags:\s*(.*)', hdr).group(1)
    names = re.findall(r'^\t\d+\t(\S+)\t', hdr, re.M)[:nvars]
    cplx = 'complex' in flags; dbl = 'double' in flags
    data = {n: [] for n in names}
    if marker.startswith('Binary'):
        off = 0
        for _ in range(npts):
            for k, n in enumerate(names):
                if cplx:
                    re_, im = struct.unpack_from('<dd', body, off); off += 16; data[n].append(complex(re_, im))
                elif k == 0 or dbl:
                    v, = struct.unpack_from('<d', body, off); off += 8; data[n].append(abs(v) if k == 0 else v)
                else:
                    v, = struct.unpack_from('<f', body, off); off += 4; data[n].append(v)
    else:
        toks = body.decode(enc).split()
        p = 0
        for _ in range(npts):
            p += 1
            for n in names:
                t = toks[p]; p += 1
                data[n].append(complex(*map(float, t.split(','))) if cplx else float(t))
    # split steps: first variable (time/frequency) restarts
    x = [abs(v) for v in data[names[0]]]
    cuts = [0] + [k for k in range(1, len(x)) if x[k] < x[k - 1]] + [len(x)]
    steps = [(cuts[j], cuts[j + 1]) for j in range(len(cuts) - 1)]
    return names, data, steps
