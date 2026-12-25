#!/usr/bin/env python3
"""Draws "Noar Carved", the game's chiselled lettering, and writes it as a TrueType font.
Every letter is a set of strokes that flare at the ends, like cuts made with a chisel.
Lower-case letters are small capitals. No dependencies. Usage: make_font.py out.ttf"""
import math, struct, sys
CAP, ST = 720, 122

def flare(t): return 1 + 0.42 * abs(2 * t - 1) ** 3.2
def clip(poly, y, keep_above):
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        ia, ib = (a[1] >= y) == keep_above or a[1] == y, (b[1] >= y) == keep_above or b[1] == y
        if ia: out.append(a)
        if ia != ib:
            k = (y - a[1]) / (b[1] - a[1]); out.append((a[0] + (b[0] - a[0]) * k, y))
    return out
def ribbon(pts, w, fl=True):
    n = len(pts); left, right = [], []
    for i, (x, y) in enumerate(pts):
        a, b = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]; d = math.hypot(dx, dy) or 1
        h = w / 2 * (flare(i / (n - 1)) if fl else 1)
        left.append((x - dy / d * h, y + dx / d * h)); right.append((x + dy / d * h, y - dx / d * h))
    return left + right[::-1]
def L(x0, y0, x1, y1, w=ST):
    """Straight cut. Slanted ends that touch the baseline or cap line are cut level with it."""
    dx, dy = x1 - x0, y1 - y0
    slant = abs(dx) > 1 and abs(dy) > 1
    if slant:
        e = 0.16
        lo, hi = min(y0, y1), max(y0, y1)
        a = e if (y0 in (0, CAP)) else 0; b = e if (y1 in (0, CAP)) else 0
        x0, y0, x1, y1 = x0 - dx * a, y0 - dy * a, x1 + dx * b, y1 + dy * b
        p = ribbon([(x0 + (x1 - x0) * i / 14, y0 + (y1 - y0) * i / 14) for i in range(15)], w)
        if lo == 0: p = clip(p, 0, True)
        if hi == CAP: p = clip(p, CAP, False)
        return p
    return ribbon([(x0 + dx * i / 14, y0 + dy * i / 14) for i in range(15)], w)
def arc(cx, cy, rx, ry, a0, a1, w=ST, n=30, fl=True):
    return ribbon([(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)], w, fl)
def curve(p, w=ST):
    """Smooth cut through the points (Catmull-Rom)."""
    q = [p[0]] + p + [p[-1]]; out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for s in range(8):
            t = s / 8
            out.append(tuple(0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return ribbon(out + [p[-1]], w)
class Hole(list): pass
def ring(cx, cy, rx, ry, w=ST):
    f = lambda a, b: [(cx + a * math.cos(i * math.pi / 28), cy + b * math.sin(i * math.pi / 28)) for i in range(56)]
    return [f(rx + w * .54, ry + w * .46), Hole(f(rx - w * .54, ry - w * .46))]
def dot(cx, cy, r): # a diamond, the mark a chisel leaves
    return [(cx - r, cy), (cx, cy + r * 1.1), (cx + r, cy), (cx, cy - r * 1.1)]
def bowl(x, y0, y1, r, w=ST): # right-hand bowl from a stem
    m, h = (y0 + y1) / 2, (y1 - y0) / 2; k = max(20, r - h * 0.9)
    pts = [(x, y1), (x + k * .5, y1), (x + k, y1)] + [(x + k + (r - k) * math.sin(math.radians(a)), m + h * math.cos(math.radians(a))) for a in range(9, 180, 9)] + [(x + k, y0), (x + k * .5, y0), (x, y0)]
    return ribbon(pts, w * .98, False)
T, B = CAP - 56, 56 # centre lines of level strokes
O = lambda: ring(330, 360, 268, 304)
G = {
 'A': (640, [L(75, 0, 320, 720), L(565, 0, 320, 720), curve([(165, 190), (320, 262), (475, 190)], 92)]),
 'B': (560, [L(110, 0, 110, 720), bowl(110, 390, T, 330), bowl(110, B, 390, 372)]),
 'C': (590, [arc(340, 360, 270, 304, 48, 312)]),
 'D': (640, [L(110, 0, 110, 720), bowl(110, B, T, 460)]),
 'E': (510, [L(110, 0, 110, 720), L(90, T, 460, T, 108), L(90, 366, 410, 366, 100), L(90, B, 470, B, 108)]),
 'F': (485, [L(110, 0, 110, 720), L(90, T, 455, T, 108), L(90, 356, 400, 356, 100)]),
 'G': (650, [arc(340, 360, 270, 304, 48, 335), L(560, 60, 560, 350, 116), L(390, 330, 590, 330, 96)]),
 'H': (650, [L(110, 0, 110, 720), L(540, 0, 540, 720), L(110, 366, 540, 366, 100)]),
 'I': (230, [L(115, 0, 115, 720)]),
 'J': (430, [curve([(310, 720), (310, 400), (308, 210), (240, 80), (130, 58), (55, 105)])]),
 'K': (600, [L(110, 0, 110, 720), L(150, 340, 510, 720), L(235, 420, 530, 0)]),
 'L': (480, [L(110, 0, 110, 720), L(90, B, 450, B, 108)]),
 'M': (780, [L(120, 0, 135, 720), L(660, 0, 645, 720), L(140, 720, 390, 150, 116), L(640, 720, 390, 150, 116)]),
 'N': (670, [L(110, 0, 110, 720, 112), L(560, 0, 560, 720, 112), L(118, 720, 552, 0)]),
 'O': (660, O()),
 'P': (540, [L(110, 0, 110, 720), bowl(110, 310, T, 360)]),
 'Q': (660, O() + [L(390, 230, 610, -60, 112)]),
 'R': (585, [L(110, 0, 110, 720), bowl(110, 340, T, 345), L(270, 345, 510, 0)]),
 'S': (530, [curve([(450, 590), (375, 655), (265, 668), (155, 635), (105, 540), (150, 440), (265, 378), (390, 310), (435, 200), (385, 95), (265, 52), (140, 72), (62, 150)])]),
 'T': (560, [L(280, 0, 280, 720), L(35, T, 525, T, 110)]),
 'U': (640, [curve([(110, 720), (110, 480), (112, 260), (170, 105), (320, 54), (470, 105), (528, 260), (530, 480), (530, 720)])]),
 'V': (620, [L(75, 720, 310, 0), L(545, 720, 310, 0)]),
 'W': (880, [L(75, 720, 250, 0, 116), L(440, 720, 250, 0, 112), L(440, 720, 630, 0, 112), L(805, 720, 630, 0, 116)]),
 'X': (620, [L(90, 0, 530, 720), L(90, 720, 530, 0)]),
 'Y': (600, [L(300, 0, 300, 370), L(75, 720, 300, 320), L(525, 720, 300, 320)]),
 'Z': (560, [L(50, T, 510, T, 108), L(50, B, 520, B, 108), L(105, 50, 455, 670, 116)]),
 '0': (580, ring(290, 360, 208, 304)),
 '1': (580, [L(310, 0, 310, 720), L(150, 575, 310, 690, 100)]),
 '2': (580, [curve([(100, 545), (165, 640), (290, 670), (415, 625), (450, 510), (390, 380), (270, 250), (125, 85)]), L(85, B, 500, B, 108)]),
 '3': (580, [curve([(105, 615), (200, 668), (330, 662), (420, 590), (405, 470), (270, 395)]), curve([(230, 395), (400, 365), (465, 240), (410, 100), (270, 50), (95, 110)])]),
 '4': (580, [L(385, 0, 385, 720), L(60, 210, 530, 210, 104), L(95, 220, 370, 700, 108)]),
 '5': (580, [L(130, T, 470, T, 108), L(155, 350, 165, 680, 110), curve([(150, 390), (280, 440), (410, 390), (462, 250), (405, 105), (265, 50), (95, 105)])]),
 '6': (580, ring(300, 225, 185, 170) + [curve([(430, 665), (270, 590), (145, 430), (112, 230)])]),
 '7': (580, [L(75, T, 500, T, 108), L(470, 680, 220, 0)]),
 '8': (580, ring(290, 535, 155, 132, 112) + ring(290, 210, 188, 158)),
 '9': (580, ring(280, 495, 185, 170) + [curve([(150, 55), (310, 130), (435, 290), (468, 490)])]),
 '!': (250, [[(62, 720), (188, 720), (158, 225), (92, 225)], dot(125, 78, 84)]),
 '?': (500, [curve([(70, 575), (140, 655), (260, 670), (380, 610), (395, 490), (310, 390), (245, 320), (240, 230)]), dot(242, 78, 84)]),
 '.': (230, [dot(115, 78, 82)]), ',': (230, [dot(115, 78, 78), [(85, 60), (175, 60), (95, -130), (45, -110)]]),
 ':': (230, [dot(115, 110, 80), dot(115, 420, 80)]),
 "'": (190, [[(40, 720), (150, 720), (112, 455), (72, 455)]]),
 '-': (360, [L(45, 300, 315, 300, 104)]), '+': (520, [L(60, 340, 460, 340, 104), L(260, 140, 260, 540, 104)]),
 '/': (430, [L(60, 0, 370, 720, 100)]), '\u2022': (300, [dot(150, 350, 95)]),
 '%': (760, ring(190, 540, 105, 115, 86) + ring(570, 180, 105, 115, 86) + [L(190, 0, 570, 720, 92)]),
 '&': (680, [curve([(620, 30), (430, 210), (230, 430), (185, 570), (280, 668), (400, 600), (370, 470), (180, 350), (92, 200), (180, 70), (340, 52), (500, 160), (585, 360)], 108)]),
 '(': (330, [arc(420, 330, 290, 440, 125, 235, 100)]), ')': (330, [arc(-90, 330, 290, 440, -55, 55, 100)]),
 '\ue000': (660, O() + [dot(330, 360, 92)]), # the sun sign, for the logo
}
def moved(g, dy): return [type(c)([(x, y + dy) for x, y in c]) if isinstance(c, Hole) else [(x, y + dy) for x, y in c] for c in g]
G['\u00cb'] = (510, G['E'][1] + [dot(180, 835, 66), dot(360, 835, 66)])
G['\u00c7'] = (590, G['C'][1] + [[(300, 40), (410, 40), (350, -170), (270, -150)]])
G['\u2019'] = G["'"]; G['\u2013'] = G['-']
G[' '] = (270, []); G['\u00a0'] = G[' ']
SC = 0.8
def heavier(g, k): # small capitals: scaled, then thickened a little so they match the capitals
    out = []
    for c in g:
        p = [(x * SC, y * SC) for x, y in c]; ar = area(p); s = (1 if ar > 0 else -1) * (-1 if isinstance(c, Hole) else 1); q = []
        for i, (x, y) in enumerate(p):
            a, b = p[i - 1], p[(i + 1) % len(p)]; dx, dy = b[0] - a[0], b[1] - a[1]; d = math.hypot(dx, dy) or 1
            q.append((x + dy / d * k * s, y - dx / d * k * s))
        q = [(x, max(0, y) if min(v for _, v in p) >= -.5 else y) for x, y in q]
        out.append(Hole(q) if isinstance(c, Hole) else q)
    return out
def area(p): return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])) / 2
for ch in list(G):
    if ch.isalpha() and ch.lower() != ch and len(ch.lower()) == 1: G[ch.lower()] = (G[ch][0] * SC + 14, moved(heavier(G[ch][1], 8), 0))

TRACK = 26
def glyph(adv, contours):
    if not contours: return b'', 0, 0
    flat, ends, flags, xs, ys = [], [], b'', b'', b''
    for c in contours:
        p = [(round(x + TRACK / 2), round(y)) for x, y in c]
        p = [v for i, v in enumerate(p) if v != p[i - 1]]
        if (area(p) > 0) != isinstance(c, Hole): p.reverse() # solid parts clockwise
        flat += p; ends.append(len(flat) - 1)
    px = py = 0
    for i, (x, y) in enumerate(flat):
        flags += bytes([0x41 if i == 0 else 1]); xs += struct.pack('>h', x - px); ys += struct.pack('>h', y - py); px, py = x, y
    X, Y = [p[0] for p in flat], [p[1] for p in flat]
    d = struct.pack('>5h', len(ends), min(X), min(Y), max(X), max(Y)) + b''.join(struct.pack('>H', e) for e in ends) + struct.pack('>H', 0) + flags + xs + ys
    return d + b'\0' * (-len(d) % 4), min(X), len(flat)
def build(path):
    chars = sorted(G, key=ord); order = {c: i + 1 for i, c in enumerate(chars)}
    data = [glyph(500, [[(60, 0), (60, 720), (440, 720), (440, 0)]])] + [glyph(*G[c]) for c in chars]
    adv = [500] + [round(G[c][0] + TRACK) for c in chars]
    loca, glyf = [0], b''
    for d, _, _ in data: glyf += d; loca.append(len(glyf))
    n = len(data)
    segs = []
    for c in chars:
        o = ord(c)
        if segs and segs[-1][1] == o - 1: segs[-1][1] = o
        else: segs.append([o, o, order[c]])
    segs.append([0xffff, 0xffff, 0]); s = len(segs); e = int(math.log2(s)); r = 2 ** e * 2
    sub = struct.pack('>7H', 4, 16 + 8 * s, 0, s * 2, r, e, s * 2 - r) + b''.join(struct.pack('>H', x[1]) for x in segs) + b'\0\0' + b''.join(struct.pack('>H', x[0]) for x in segs) + b''.join(struct.pack('>H', (x[2] - x[0]) & 0xffff if x[0] != 0xffff else 1) for x in segs) + b'\0\0' * s
    cmap = struct.pack('>HHHHLHHL', 0, 2, 0, 3, 20, 3, 1, 20) + sub
    pairs = {}
    for ab, k in {'AV': 95, 'AY': 95, 'AT': 85, 'AW': 70, 'LT': 95, 'LY': 100, 'LV': 95, 'PA': 85, 'TO': 25, 'FA': 70, 'RY': 30, 'RT': 20, 'OA': 25, 'DA': 25, 'RV': 25}.items():
        for a, b in {(ab[0], ab[1]), (ab[1], ab[0])} if ab not in ('LT', 'LY', 'LV', 'PA', 'FA', 'RY', 'RT', 'RV') else {(ab[0], ab[1])}:
            for x, y, q in ((a, b, 1), (a, b.lower(), .8), (a.lower(), b.lower(), .8)): pairs[order[x], order[y]] = -round(k * q)
    m = len(pairs); e = int(math.log2(m)); r = 2 ** e * 6
    kern = struct.pack('>HHHHHHHHH', 0, 1, 0, 14 + 6 * m, 1, m, r, e, m * 6 - r) + b''.join(struct.pack('>HHh', a, b, k) for (a, b), k in sorted(pairs.items()))
    names = [(1, 'Noar Carved'), (2, 'Regular'), (3, 'NoarCarved 1.0'), (4, 'Noar Carved'), (5, 'Version 1.0'), (6, 'NoarCarved')]
    st, rec = b'', b''
    for i, v in names: v = v.encode('utf-16-be'); rec += struct.pack('>6H', 3, 1, 0x409, i, len(v), len(st)); st += v
    mxp = max(d[2] for d in data); mxc = max(len(G[c][1]) for c in chars)
    tab = {
     'head': struct.pack('>LLLLHHqqhhhhHHhhh', 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, 1000, 0, 0, -50, -200, 900, 940, 0, 8, 2, 1, 0),
     'hhea': struct.pack('>LhhhHhhhhhh4hhH', 0x10000, 860, -200, 40, max(adv), -20, -20, 900, 1, 0, 0, 0, 0, 0, 0, 0, n),
     'maxp': struct.pack('>L14H', 0x10000, n, mxp, mxc, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
     'OS/2': struct.pack('>HhHHH11h10B4L4sHHHhhhHHLLhhHHH', 4, 560, 800, 5, 0, 650, 600, 0, 75, 650, 600, 0, 350, 50, 300, 0, *[0] * 10, 1, 0, 0, 0, b'NOAR', 0x40, 32, 0xe000, 860, -200, 40, 900, 220, 1, 0, 576, 720, 0, 32, 1),
     'hmtx': b''.join(struct.pack('>Hh', a, d[1]) for a, d in zip(adv, data)), 'cmap': cmap, 'kern': kern,
     'loca': b''.join(struct.pack('>L', x) for x in loca), 'glyf': glyf,
     'name': struct.pack('>HHH', 0, len(names), 6 + len(rec)) + rec + st, 'post': struct.pack('>LLhhLLLLL', 0x30000, 0, -80, 50, 0, 0, 0, 0, 0)}
    cs = lambda b: sum(struct.unpack('>%dL' % ((len(b) + 3) // 4), b + b'\0' * (-len(b) % 4))) & 0xffffffff
    k = len(tab); e = int(math.log2(k)); r = 2 ** e * 16
    head, body, off = struct.pack('>LHHHH', 0x10000, k, r, e, k * 16 - r), b'', 12 + 16 * k
    for t in sorted(tab):
        b = tab[t]; head += t.encode() + struct.pack('>LLL', cs(b), off + len(body), len(b))
        if t == 'head': at = off + len(body) + 8
        body += b + b'\0' * (-len(b) % 4)
    f = bytearray(head + body); f[at:at + 4] = struct.pack('>L', (0xB1B0AFBA - cs(bytes(f))) & 0xffffffff)
    open(path, 'wb').write(f); print(path, n, 'glyphs')
build(sys.argv[1])
