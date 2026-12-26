"""Turns public OpenStreetMap data (c) OpenStreetMap contributors, ODbL, into the small map the car drives on.
usage: make_map.py roads.json bld.json shapes.json areas.json poi.json out.json [preview.ppm]     (the inputs are Overpass "out geom" / "out center" answers)
The middle of Istog and of Gurrakoc is NOT halved: there every building stands in its real place, in its real size, on its real outline.
The game's map is half the size of the real one and turned so that north is -x and west is +z, because the road in front of the yard runs along x:
to the right (-x) past Dajt to Gurrakoc, to the left (+x) towards Klina. The family's house is NOT on it: that stretch is made up, on purpose."""
import json, math, random, sys, heapq, collections
LAT, LON, K = 42.7254, 20.4719, 0.5
X0, Z0 = -600.0, 23.0
def flat(la, lo): return (X0 - (la - LAT) * 111320 * K, Z0 - (lo - LON) * math.cos(math.radians(LAT)) * 111320 * K)
TOWNS = {'istog': (flat(42.7810, 20.4879), 165.0), 'gurrakoc': (flat(42.7258, 20.4726), 95.0)} # the middle and how much of it (in halved metres) is drawn in full size
def grow(p): # full size inside, everything outside is pushed away by as much
    x, z = p
    for c, R in TOWNS.values(): d = math.hypot(p[0] - c[0], p[1] - c[1]); k = min(d, R) / d if d > 1e-6 else 1; x += (p[0] - c[0]) * k; z += (p[1] - c[1]) * k
    return x, z
HOLD = (-439.0, 32.0); MOVE = (HOLD[0] - 12 - grow(HOLD)[0], HOLD[1] - grow(HOLD)[1]) # the end of the made-up road stays where it is
def world(la, lo): x, z = grow(flat(la, lo)); return x + MOVE[0], z + MOVE[1]
SPOTS = {'gurrakoc': (42.7258, 20.4726), 'school': (42.7260, 20.4725), 'church': (42.7252, 20.4728), 'fuel': (42.7262, 20.4756), 'pitch': (42.7264, 20.4813), 'tomoc': (42.7385, 20.4794),
         'fuel2': (42.7672, 20.4878), 'market': (42.7601, 20.4867), 'istog': (42.7810, 20.4879), 'spring': (42.7892, 20.4812), 'trout': (42.7862, 20.4809)}
D = lambda a, b: math.hypot(a[0] - b[0], a[1] - b[1])
rank = {'primary': 0, 'secondary': 0, 'tertiary': 1, 'secondary_link': 1, 'unclassified': 2, 'residential': 2, 'living_street': 2}
ways = []; use = collections.Counter(); at = {}
for w in json.load(open(sys.argv[1]))['elements']:
    ids = w['nodes']; pts = [world(g['lat'], g['lon']) for g in w['geometry']]
    for i, p in zip(ids, pts): use[i] += 1; at[i] = p
    use[ids[0]] += 1; use[ids[-1]] += 1; ways.append((rank[w['tags']['highway']], w['tags'].get('name', ''), ids))
edges = []
for r, n, ids in ways:
    s = 0
    for i in range(1, len(ids)):
        if use[ids[i]] > 1: edges.append([ids[s], ids[i], r, n, ids[s:i + 1]]); s = i
def length(ids): return sum(D(at[a], at[b]) for a, b in zip(ids, ids[1:]))
def graph(es):
    g = collections.defaultdict(list)
    for k, e in enumerate(es): l = length(e[4]); g[e[0]].append((e[1], l, k)); g[e[1]].append((e[0], l, k))
    return g
def path(g, es, a, b):
    d = {a: 0}; via = {}; q = [(0, a)]
    while q:
        c, u = heapq.heappop(q)
        if u == b: break
        if c > d[u]: continue
        for v, l, k in g[u]:
            t = c + l * (1 + es[k][2] * 0.35)
            if t < d.get(v, 1e18): d[v] = t; via[v] = (u, k); heapq.heappush(q, (t, v))
    out = []
    while b != a: b, k = via[b]; out.append(k)
    return out
S = {k: world(*v) for k, v in SPOTS.items()}
near = lambda ns, p: min(ns, key=lambda i: D(at[i], p))
g = graph(edges); comp = {}; 
start = near([n for n in g if any(edges[k][2] == 0 for _, _, k in g[n])], S['gurrakoc'])
def reach(g, a):
    seen = {a}; st = [a]
    while st:
        for v, _, _ in g[st.pop()]:
            if v not in seen: seen.add(v); st.append(v)
    return seen
big = reach(g, start); keep = set()
main = []
for t in ('istog', 'spring', 'trout'): main += path(g, edges, start, near(big, S[t]))
line = [at[i] for k in main for i in edges[k][4]]
grid = collections.defaultdict(list)
for p in line: grid[int(p[0] // 60), int(p[1] // 60)].append(p)
def toline(p): return min((D(p, q) for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((int(p[0] // 60) + a, int(p[1] // 60) + b), ())), default=999)
def inside(p):
    if p[0] > -425: return False
    return D(p, S['gurrakoc']) < 500 or D(p, S['istog']) < 440 or toline(p) < 58
def samples(ids, s=5.0):
    o = []
    for a, b in zip(ids, ids[1:]):
        n = max(1, int(D(at[a], at[b]) / s)); o += [(lerp(at[a][0], at[b][0], i / n), lerp(at[a][1], at[b][1], i / n)) for i in range(n)]
    return o + [at[ids[-1]]]
lerp = lambda a, b, t: a + (b - a) * t
occ = collections.defaultdict(list)
def mark(ids): [occ[int(p[0] // 16), int(p[1] // 16)].append(p) for p in samples(ids, 3)]
def clear(p): return min((D(p, q) for a in (-1, 0, 1) for b in (-1, 0, 1) for q in occ.get((int(p[0] // 16) + a, int(p[1] // 16) + b), ())), default=99)
chosen = list(dict.fromkeys(main)); [mark(edges[k][4]) for k in chosen]; have = set(chosen)
for k in sorted(range(len(edges)), key=lambda k: (edges[k][2], -length(edges[k][4]))):
    e = edges[k]
    if k in have or e[0] not in big or not all(inside(at[i]) for i in e[4]): continue
    q = samples(e[4]); l = length(e[4]); crowd = sum(clear(p) < 13 for p in q) / len(q)
    if e[2] == 2 and (crowd > 0.5 or l < 16): continue
    chosen.append(k); have.add(k); mark(e[4])
E = [edges[k] for k in chosen]
# throw away short dead ends and whatever hangs in the air
for _ in range(4):
    g = graph(E); ok = reach(g, start); E = [e for e in E if e[0] in ok and not (e[2] == 2 and length(e[4]) < 34 and (len(g[e[0]]) == 1 or len(g[e[1]]) == 1))]
# junctions with only two roads are not junctions
def merge():
    g = graph(E)
    for n, l in g.items():
        if len(l) == 2 and l[0][2] != l[1][2] and n != start:
            a, b = E[l[0][2]], E[l[1][2]]
            if a[2] == b[2] and a[3] == b[3] and a[0] != a[1] and b[0] != b[1]:
                p = a[4] if a[1] == n else a[4][::-1]; q = b[4] if b[0] == n else b[4][::-1]
                if p[0] == q[-1]: continue
                E.remove(a); E.remove(b); E.append([p[0], q[-1], a[2], a[3], p + q[1:]]); return True
while merge(): pass
def rdp(p, t):
    if len(p) < 3: return p
    a, b = p[0], p[-1]; l = max(D(a, b), 1e-6); m, k = max((abs((b[0] - a[0]) * (a[1] - q[1]) - (a[0] - q[0]) * (b[1] - a[1])) / l if D(a, b) > 1e-3 else D(a, q), i) for i, q in enumerate(p[1:-1], 1))
    return [a, b] if m < t else rdp(p[:k + 1], t)[:-1] + rdp(p[k:], t)
def smooth(p):
    for _ in range(2): p = [p[0]] + [q for a, b in zip(p, p[1:]) for q in ((lerp(a[0], b[0], .25), lerp(a[1], b[1], .25)), (lerp(a[0], b[0], .75), lerp(a[1], b[1], .75)))] + [p[-1]]
    return rdp(p, 0.12)
ids = {}; nodes = []
def nid(i):
    if i not in ids: ids[i] = len(nodes); nodes.append(at[i])
    return ids[i]
roads = [[nid(e[0]), nid(e[1]), e[2], e[3], smooth(rdp([at[i] for i in e[4]], 0.7))] for e in E]
# in front of the yard: the drive, the road to the left (Klina) and the road to the right, past Dajt and into the village
yard = len(nodes); nodes += [(8.8, 13.0), (8.8, 24.0), (300.0, 24.0)]; E2 = (-330.0, 24.0)
main0 = {r[0] for r in roads if r[2] == 0} | {r[1] for r in roads if r[2] == 0}; j = min(main0, key=lambda k: D(nodes[k], E2)); q = nodes[j]
r0 = next(r for r in roads if r[2] == 0 and j in (r[0], r[1])); a, b = (r0[4][0], r0[4][1]) if r0[0] == j else (r0[4][-1], r0[4][-2]); l = D(a, b); u = ((a[0] - b[0]) / l, (a[1] - b[1]) / l); m = D(E2, q) * 0.4
P = [E2, (E2[0] - m, E2[1]), (q[0] + u[0] * m, q[1] + u[1] * m), q]
bend = [tuple(sum(c * p[k] for c, p in zip(((1-t)**3, 3*t*(1-t)**2, 3*t*t*(1-t), t**3), P)) for k in (0, 1)) for t in [i / 16 for i in range(17)]]
roads += [[yard, yard + 1, 2, 'Rruga e Noarit', [(8.8, 13.0), (8.8, 24.0)]], [yard + 1, yard + 2, 0, 'Klina', [(8.8, 24.0), (300.0, 24.0)]], [yard + 1, j, 0, 'Dajt', [(8.8, 24.0)] + rdp(bend, 0.15)]]
yard_road = len(roads) - 1; seg = collections.defaultdict(list)
for r in roads:
    for a, b in zip(r[4], r[4][1:]):
        n = max(1, int(D(a, b) / 2))
        for i in range(n + 1): p = (lerp(a[0], b[0], i / n), lerp(a[1], b[1], i / n)); seg[int(p[0] // 20), int(p[1] // 20)].append((p, 3.6 if r[2] == 0 else 3.0 if r[2] == 1 else 2.7))
def road(p, R=2): # gap to the edge of the nearest road, and the nearest point
    return min(((D(p, q) - w, q) for a in range(-R, R + 1) for b in range(-R, R + 1) for q, w in seg.get((int(p[0] // 20) + a, int(p[1] // 20) + b), ())), default=(999, p), key=lambda t: t[0])
rnd = random.Random(7); things = []; cells = collections.defaultdict(list)
def free(p, r): return all(D(p, q) > r + s for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2) for q, s in cells.get((int(p[0] // 20) + a, int(p[1] // 20) + b), ()))
def put(kind, p, yaw, r): cells[int(p[0] // 20), int(p[1] // 20)].append((p, r)); things.append([kind, round(p[0], 1), round(p[1], 1), round(yaw, 2)])
def off(p, r): # moves a place away from the road until it fits
    for _ in range(60):
        gap, q = road(p)
        if gap >= r: break
        l = max(D(p, q), .01); u = ((p[0] - q[0]) / l, (p[1] - q[1]) / l) if l > .3 else (1, 0); p = (p[0] + u[0], p[1] + u[1])
    return p
def face(p): q = road(p)[1]; return math.atan2(q[0] - p[0], q[1] - p[1])
size = {'school': 11, 'church': 7, 'fuel': 9, 'fuel2': 9, 'market': 11, 'trout': 7, 'spring': 9, 'pitch': 15}; places = {}
for k, p in S.items():
    if k in size: p = off(p, size[k]); put(k, p, face(p), size[k])
    places[k] = [round(v, 1) for v in (road(p, 4)[1])]
town = S['istog']; n = 0
places['istog'] = [round(v, 1) for v in road((town[0] - 84, town[1] + 36), 4)[1]] # the main road, between the town hall and the park
# ---- the two middles, from the real outlines
def turn(p): return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])) / 2
def ring(w):
    p = [world(g['lat'], g['lon']) for g in w['geometry']]; p = p[:-1] if D(p[0], p[-1]) < 0.05 else p
    q = [a for i, a in enumerate(p) if D(a, p[i - 1]) > 0.25]
    q = [b for a, b, c in zip(q[-1:] + q[:-1], q, q[1:] + q[:1]) if abs((b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])) > 0.12 * D(a, c)] if len(q) > 4 else q
    return q if len(q) < 3 or turn(q) < 0 else q[::-1]
def within(p, q): return sum((a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0] for a, b in zip(q, q[1:] + q[:1])) % 2 == 1
def ears(p):
    i = list(range(len(p))); o = []; tries = 0; X = lambda a, b, c: (p[b][0] - p[a][0]) * (p[c][1] - p[a][1]) - (p[b][1] - p[a][1]) * (p[c][0] - p[a][0])
    while len(i) > 3 and tries < len(i):
        a, b, c = i[0], i[1], i[2]
        if X(a, b, c) < 0 and not any(X(a, b, e) <= 0 and X(b, c, e) <= 0 and X(c, a, e) <= 0 for e in i[3:]): o += [a, b, c]; i.pop(1); tries = 0
        else: i = i[1:] + i[:1]; tries += 1
    return o + i[:3] if len(i) == 3 else []
def mid(p): return (sum(a[0] for a in p) / len(p), sum(a[1] for a in p) / len(p))
def edge(p, s=1.5): return [(lerp(a[0], b[0], i / m), lerp(a[1], b[1], i / m)) for a, b in zip(p, p[1:] + p[:1]) for m in [max(1, int(D(a, b) / s))] for i in range(m)]
def swell(p, w): # the outline, w further out
    o = []
    for a, b, c in zip(p[-1:] + p[:-1], p, p[1:] + p[:1]):
        u = ((b[0] - a[0]) / D(a, b), (b[1] - a[1]) / D(a, b)); v = ((c[0] - b[0]) / D(b, c), (c[1] - b[1]) / D(b, c)); k = max(0.45, 1 + u[0] * v[0] + u[1] * v[1]); o.append((b[0] - (u[1] + v[1]) / k * w, b[1] + (u[0] + v[0]) / k * w))
    return o
def rect(p): # the smallest turned rectangle around it, long side first
    best = None
    for a, b in zip(p, p[1:] + p[:1]):
        u = ((b[0] - a[0]) / D(a, b), (b[1] - a[1]) / D(a, b)); s = [q[0] * u[0] + q[1] * u[1] for q in p]; t = [-q[0] * u[1] + q[1] * u[0] for q in p]; w, h = max(s) - min(s), max(t) - min(t)
        if best is None or w * h < best[0]: best = (w * h, u, min(s), max(s), min(t), max(t))
    A, u, s0, s1, t0, t1 = best; c = [(s * u[0] - t * u[1], s * u[1] + t * u[0]) for s, t in ((s0, t1), (s1, t1), (s1, t0), (s0, t0))]
    return A, c if s1 - s0 >= t1 - t0 else c[1:] + c[:1]
zones = [(S[k], 2 * R) for k, (_, R) in TOWNS.items()]
def zone(p): return any(D(p, c) < R for c, R in zones)
SAY = {'cafe': 'Kafe', 'bar': 'Kafe', 'restaurant': 'Restorant', 'fast_food': 'Qebaptore', 'bank': 'Bankë', 'pharmacy': 'Barnatore', 'post_office': 'Posta', 'library': 'Biblioteka', 'courthouse': 'Gjykata', 'police': 'Policia', 'school': 'Shkolla', 'kindergarten': 'Çerdhja', 'townhall': 'Komuna e Istogut', 'clinic': 'Klinika',
       'doctors': 'Klinika', 'dentist': 'Dentist', 'community_centre': 'Shtëpia e Kulturës', 'bus_station': 'Autobusët', 'marketplace': 'Market', 'supermarket': 'Market', 'convenience': 'Market', 'bakery': 'Furra', 'hotel': 'Hotel', 'guest_house': 'Hotel', 'fuel': 'Karburante', 'hairdresser': 'Berber', 'clothes': 'Butik', 'internet_cafe': 'Internet'}
def says(t):
    for k in ('amenity', 'shop', 'tourism'):
        if t.get(k) in SAY: return SAY[t[k]]
    return 'Dyqan' if 'shop' in t else None
faith = lambda t: t.get('religion') == 'muslim' or t.get('building') == 'mosque' or t.get('landuse') == 'cemetery' or t.get('amenity') == 'grave_yard'
raw = [w for w in json.load(open(sys.argv[3]))['elements'] if 'geometry' in w]; poi = []; art = []; skip = []
for e in json.load(open(sys.argv[5]))['elements']:
    t = e.get('tags', {}); c = e.get('center') or (e if 'lat' in e else e['geometry'][0]); p = world(c['lat'], c['lon'])
    if not zone(p): continue
    if faith(t): skip.append(p); continue
    if t.get('tourism') == 'artwork': art.append(p)
    if says(t): poi.append((p, says(t)))
builds = []; areas = []; shapes = []; lost = moved = 0
for w in raw:
    t = w['tags']; p = ring(w)
    if len(p) < 3 or not zone(mid(p)) or abs(turn(p)) < 14: continue
    c = mid(p)
    if faith(t) or any(within(q, p) for q in skip): continue # left out on purpose: grass and trees grow there
    if any(D(c, (x[1], x[2])) < size[x[0]] + 4 for x in things): continue # a place that has a model of its own
    if t.get('building') == 'church' or t.get('religion') == 'christian':
        c = off(c, 7); put('church', c, face(c), 9); continue
    was = c; ok = False
    for step in range(16):
        worst = min(((*road(q), q) for q in edge(p)), key=lambda g: g[0])
        if worst[0] >= 0.9 and not within(worst[1], p): ok = True; break
        a = mid(p); l = max(D(a, worst[1]), .01); u = ((a[0] - worst[1][0]) / l, (a[1] - worst[1][1]) / l); k = 1.0 if step < 8 else 0
        p = [(q[0] + u[0] * k, q[1] + u[1] * k) for q in p] if k else [(lerp(a[0], q[0], .9), lerp(a[1], q[1], .9)) for q in p]
    if not ok or abs(turn(p)) < 14: lost += 1; continue
    moved += D(mid(p), was) > 0.5; A = abs(turn(p)); kind = t.get('building'); seed = w['id'] % 9973; far = min(D(mid(p), z[0]) / z[1] for z in zones); city = D(mid(p), town) < zones[0][1]
    say = list(dict.fromkeys([says(t)] * bool(says(t)) + [n for q, n in poi if within(q, swell(p, 2.5))]))[:4]
    levels = t.get('building:levels', ''); tall = int(levels) if levels.isdigit() else 0
    k = 1 if kind in ('apartments', 'commercial', 'public', 'industrial', 'school') or (city and (say or A > 260 or far < 0.36 and A > 90)) else 0
    f = tall or (4 + seed % 3 if kind == 'apartments' else (2 + seed % 3 if far < 0.4 else 2 + seed % 2) if k else 1 if A < 55 else 2)
    if kind in ('garage', 'farm_auxiliary') or A < 28: k, f = 0, 1
    if kind == 'industrial': f = 2
    box, R = rect(p); front = [i for i, (a, b) in enumerate(zip(p, p[1:] + p[:1])) if D(a, b) > 3 and road(((a[0] + b[0]) / 2 - (b[1] - a[1]) / D(a, b) * 3, (a[1] + b[1]) / 2 + (b[0] - a[0]) / D(a, b) * 3))[0] < 13]
    if not front: front = [min(range(len(p)), key=lambda i: road(((p[i][0] + p[(i + 1) % len(p)][0]) / 2, (p[i][1] + p[(i + 1) % len(p)][1]) / 2), 4)[0] - min(D(p[i], p[(i + 1) % len(p)]), 6))]
    b = {'p': [round(v, 1) for q in p for v in q], 't': ears(p), 'f': f, 'k': k, 'e': front, 'n': seed}
    if say: b['s'] = say
    if A / box > 0.8 and (k == 0 or A < 420 and seed % 3 != 0): b['r'] = [round(v, 1) for q in R for v in q]
    if not b['t']: lost += 1; continue
    builds.append(b); shapes.append(p)
    if k and city: areas.append(('pave', swell(p, 4.2 if say or f > 2 else 2.6)))
    for q in edge(p, 3): cells[int(q[0] // 20), int(q[1] // 20)].append((q, 0.4))
def built(p, r=0): return any(within(p, q) or any(D(p, e) < r for e in edge(q, 2)) for q in shapes if D(p, q[0]) < 90)
parks = []; lots = []; water = []; cars = 0
for w in json.load(open(sys.argv[4]))['elements']:
    t = w.get('tags', {})
    if faith(t): continue
    if t.get('waterway') == 'river': water.append(rdp([world(g['lat'], g['lon']) for g in w['geometry']], 0.5)); continue
    p = ring(w)
    if len(p) < 3 or not zone(mid(p)) or w['geometry'][0] != w['geometry'][-1]: continue
    if t.get('leisure') in ('park', 'garden'): parks.append(p); areas.append(('park', p))
    elif t.get('leisure') == 'pitch': areas.append(('pitch', p)); lots.append(p)
    elif t.get('amenity') == 'parking':
        areas.append(('lot', p)); lots.append(p); _, R = rect(p); a, b, c, d = R; W, H = D(a, b), D(b, c); u = ((b[0] - a[0]) / W, (b[1] - a[1]) / W); v = ((c[0] - b[0]) / H, (c[1] - b[1]) / H)
        for j in range(int(W / 2.9)):
            for y in ([2.6, H - 2.6] if H > 9 else [H / 2]):
                q = (a[0] + u[0] * (1.45 + j * 2.9) + v[0] * y, a[1] + u[1] * (1.45 + j * 2.9) + v[1] * y)
                if rnd.random() < 0.42 and cars < 90 and within(q, p) and road(q)[0] > 2.8 and not built(q, 2.6): things.append(['car', round(q[0], 1), round(q[1], 1), round(math.atan2(v[0], v[1]) + (math.pi if rnd.random() < .5 else 0), 2)]); cells[int(q[0] // 20), int(q[1] // 20)].append((q, 2)); cars += 1
# the roundabout, statues, the fountain of the town park, trees in the parks
for w in json.load(open(sys.argv[1]))['elements']:
    if w['tags'].get('junction') == 'roundabout':
        p = [world(g['lat'], g['lon']) for g in w['geometry']]; c = mid(p[:-1] if p[0] == p[-1] else p)
        if zone(c): R = road(c)[0] - 0.4; print('roundabout', [round(v) for v in c], 'island %.1f' % R); R > 1 and things.append(['island', round(c[0], 1), round(c[1], 1), round(R, 2)]); cells[int(c[0] // 20), int(c[1] // 20)].append((c, max(R, 1)))
for p in art:
    p = off(p, 1.6)
    if not built(p, 1.2) and free(p, 1.4): put('statue', p, face(p), 1.6)
for i, p in enumerate(sorted(parks, key=lambda p: (D(mid(p), town) > 200, turn(p)))):
    c = mid(p)
    if i == 0: put('fountain', c, 0, 5.5); print('town park', [round(v) for v in c])
    xs, zs = [q[0] for q in p], [q[1] for q in p]
    for _ in range(int(min(-turn(p) / 14, 160))):
        q = (rnd.uniform(min(xs), max(xs)), rnd.uniform(min(zs), max(zs)))
        if within(q, p) and road(q)[0] > 2 and free(q, 3.4) and not built(q, 2.5): put(rnd.choice(['tree', 'tree', 'pine', 'bench']), q, face(q), 1.8)
def flow(p): return min((D(p, (lerp(a[0], b[0], k), lerp(a[1], b[1], k))) for l in water for a, b in zip(l, l[1:]) for L2 in [max(D(a, b) ** 2, 1e-6)] for k in [min(1, max(0, ((p[0] - a[0]) * (b[0] - a[0]) + (p[1] - a[1]) * (b[1] - a[1])) / L2))]), default=99)
def cross(a, b, c, d):
    r1, s1 = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1]); q = r1[0] * s1[1] - r1[1] * s1[0]
    if abs(q) < 1e-9: return None
    t, u = ((c[0] - a[0]) * s1[1] - (c[1] - a[1]) * s1[0]) / q, ((c[0] - a[0]) * r1[1] - (c[1] - a[1]) * r1[0]) / q
    return (a[0] + r1[0] * t, a[1] + r1[1] * t) if 0 <= t <= 1 and 0 <= u <= 1 else None
bridges = [[round(x[0], 1), round(x[1], 1), round(math.atan2(b[0] - a[0], b[1] - a[1]), 2), [3.8, 3.3, 3.0][r[2]]] for r in roads for a, b in zip(r[4], r[4][1:]) for l in water for c, d in zip(l, l[1:]) for x in [cross(a, b, c, d)] if x]
print('real buildings', len(builds), 'moved', moved, 'left out', lost, 'parks', len(parks), 'parked cars', cars, 'river', sum(map(len, water)), 'bridges', len(bridges), 'signs', sum(len(b.get('s', [])) for b in builds))
B = [world(b['center']['lat'], b['center']['lon']) for b in json.load(open(sys.argv[2]))['elements'] if 'center' in b]; rnd.shuffle(B)
for p in B:
    gap, q = road(p)
    if gap > 34 or p[0] > -405 or zone(p): continue
    tall = D(p, town) < 420 and rnd.random() < 0.55; r = 7.0 if tall else 5.6; p = off(p, r - 0.6)
    if road(p)[0] < r - 0.9 or flow(p) < r + 4 or not free(p, r): continue
    put('flat' if tall else 'house', p, face(p), r); n += 1
samp = [q for l in seg.values() for q, _ in l]; m = 0
# hardly any house of Gurrakoc is on the map yet, so along its real streets ours stand where houses would be
for _ in range(2600):
    if n > 330: break
    q = rnd.choice(samp); a = rnd.random() * 6.283; d = rnd.uniform(9.5, 15); p = (q[0] + math.cos(a) * d, q[1] + math.sin(a) * d)
    if D(p, zones[1][0]) > 270 or not 5.4 < road(p)[0] < 11 or p[0] > -520 or not free(p, 7.2) or built(p, 6.5) or any(within(p, l) for l in parks + lots): continue
    put('house', p, face(p), 7.2); n += 1
for _ in range(9000):
    q = rnd.choice(samp); a = rnd.random() * 6.283; d = 5 + 42 * rnd.random() ** 1.6; p = (q[0] + math.cos(a) * d, q[1] + math.sin(a) * d)
    if -400 < p[0] < 45 or road(p)[0] < 1.6 or not free(p, 2.6): continue
    if flow(p) < 4.5: continue
    if zone(p) and (built(p, 2.4) or any(within(p, l) for l in lots) or road(p)[0] < 2.9 or D(p, town) < 210 and rnd.random() < .8): continue
    put(rnd.choice(['pine', 'tree', 'tree', 'bush', 'hay' if D(p, town) > 520 and D(p, S['gurrakoc']) > 330 else 'tree', 'sheep' if D(p, town) > 520 and D(p, S['gurrakoc']) > 260 else 'bush']), p, a, 1.7); m += 1
json.dump({'credit': '(c) OpenStreetMap contributors, ODbL', 'yard': yard, 'nodes': [[round(a, 1), round(b, 1)] for a, b in nodes], 'roads': [{'a': r[0], 'b': r[1], 'c': r[2], 'n': r[3], 'p': [round(v, 1) for q in r[4] for v in q]} for r in roads], 'places': places, 'things': things, 'towns': [[round(c[0], 1), round(c[1], 1), R] for c, R in zones], 'builds': builds, 'water': [[round(v, 1) for q in l for v in q] for l in water], 'bridges': bridges,
           'areas': [[k, [round(v, 1) for i in ears(p) for v in p[i]]] for k, p in areas]}, open(sys.argv[6], 'w'), ensure_ascii=False, separators=(',', ':'))
L = lambda r: sum(D(a, b) for a, b in zip(r[4], r[4][1:]))
print('nodes', len(nodes), 'roads', len(roads), 'km %.1f' % (sum(map(L, roads)) / 1000), 'houses', n, 'green', m, 'yard joins', [round(v) for v in q0] if (q0 := roads[yard_road][4][-1]) else '')
for k, v in places.items(): print(k, v, end='; ')
xs = [p[0] for p in nodes]; zs = [p[1] for p in nodes]; print('\nbox', *(round(v) for v in (min(xs), max(xs), min(zs), max(zs))))
if len(sys.argv) > 7:
    s = 0.42; x1 = max(xs) + 40; z1 = max(zs) + 60; W = int((x1 - min(xs) + 40) * s); H = int((z1 - min(zs) + 60) * s); im = bytearray(b'\xd8\xe8\xc4' * (W * H))
    def dot(p, c, r):
        cx, cy = int((x1 - p[0]) * s), int((z1 - p[1]) * s)
        for y in range(max(0, cy - r), min(H, cy + r + 1)):
            for x in range(max(0, cx - r), min(W, cx + r + 1)): im[3 * (y * W + x):3 * (y * W + x) + 3] = bytes(c)
    col = {'house': (190, 90, 60), 'flat': (120, 60, 120), 'pine': (60, 140, 70), 'tree': (90, 170, 80)}
    for t in things: dot((t[1], t[2]), col.get(t[0], (30, 30, 220) if t[0] in size else (150, 180, 90)), 1 if t[0] not in size else 6)
    for r in roads:
        for a, b in zip(r[4], r[4][1:]):
            n = max(1, int(D(a, b)))
            for i in range(n + 1): dot((lerp(a[0], b[0], i / n), lerp(a[1], b[1], i / n)), (40, 40, 44) if r[2] == 0 else (110, 110, 118), 2 if r[2] == 0 else 1)
    dot((8.8, 13), (255, 0, 0), 7); dot((-314, 1), (255, 140, 0), 7); open(sys.argv[7], 'wb').write(b'P6 %d %d 255\n' % (W, H) + im)
