"""SKETCH TOOL. Numbers of a layout, from its solid parts: python tools/city-mass/measure.py <layout> [...]

Upper level only, on a grid of 2 studs. A way may climb 6.5 (a mantle) and drop any height; holes count as closed, and
so does everything under a storey lower than y 41 (tower lobbies), so real ways can be a little shorter.
Needs numpy, scipy and numba, and build/mass/<layout>.csv.
"""
import json, sys
import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from render import ROOT, load, raster

CELL, CUT, EYE = 2, 41, 33.5
SPRINT, WALL, SLIDE, SHUTTLE, JET_UP, LIFT = 41, 48, 64, 40, 19, 40  # studs a second, from the configs


def surface(S, solid, n, up, low, high, start=-1e9):
    """Highest (up) or lowest face height per cell among solid faces between two heights."""
    Q = S["Q"]; y = Q[:, :, 1]
    k = np.nonzero(solid[S["I"]] & (np.abs(S["N"][:, 1]) > 0.3) & (y.max(1) <= high) & (y.min(1) >= low)
                   & ((S["N"][:, 1] > 0) == up))[0]
    V = np.stack([Q[k][:, :, 0], -Q[k][:, :, 2], y[k] if up else -y[k]], 2).astype(np.float64)
    zb = np.full((n, n), start); ib = np.zeros((n, n), np.int32)
    raster(V, False, 1 / CELL, n, n, zb, ib, k.astype(np.int32))
    return zb if up else -zb


def measure(name):
    S = load(name); info = json.load(open(f"{ROOT}/build/mass/{name}.json"))
    P = np.loadtxt(f"{ROOT}/build/mass/{name}.csv", delimiter=",", dtype=np.float32)
    solid = P[:, 20] > 0.5
    hx, hz = info["half"]
    n = int(2 * max(hx, hz) / CELL) + 20
    cell = lambda x, z: (int(n / 2 + z / CELL), int(n / 2 + x / CELL))
    reach = np.einsum("nij,nj->ni", np.abs(P[:, 3:12].reshape(-1, 3, 3)), P[:, 12:15] / 2)
    top, bottom = P[:, 1] + reach[:, 1], P[:, 1] - reach[:, 1]
    print(f"\n== {name}: {len(P):,} parts listed ({int(P[:, 22].sum()):,} of the sketch), playable {2 * hx} x {2 * hz} studs, "
          f"base to base {abs(info['bases'][1][2] - info['bases'][0][2])}")

    def closed(low, high, over=-1e9):
        """Cells where something solid stands between two heights (and reaches higher than `over`)."""
        grid = np.zeros((n, n), bool)
        for i in np.nonzero(solid & (top > low + 0.05) & (bottom < high - 0.05) & (top > over))[0]:
            a, b = cell(P[i, 0] - reach[i, 0] + 0.6, P[i, 2] - reach[i, 2] + 0.6), cell(P[i, 0] + reach[i, 0] - 0.6, P[i, 2] + reach[i, 2] - 0.6)
            ya, xa = max(a[0], 0), max(a[1], 0)
            if min(abs(P[i, 3]), abs(P[i, 5])) < 1e-3 or abs(P[i, 7]) < 0.99:
                grid[ya:b[0] + 1, xa:b[1] + 1] = True
                continue
            # A turned part: only the cells it really covers.
            zz, xx = np.mgrid[ya:min(b[0] + 1, n), xa:min(b[1] + 1, n)]
            wx, wz = (xx + 0.5 - n / 2) * CELL - P[i, 0], (zz + 0.5 - n / 2) * CELL - P[i, 2]
            u, v = wx * P[i, 3] + wz * P[i, 9], wx * P[i, 5] + wz * P[i, 11]
            grid[ya:b[0] + 1, xa:b[1] + 1] |= (np.abs(u) < max(P[i, 12] / 2, 1.2)) & (np.abs(v) < max(P[i, 14] / 2, 1.2))
        return grid

    floor = surface(S, solid, n, True, -200, CUT)
    crossing = closed(29, 35, CUT + 0.5)
    inside = np.zeros((n, n), bool)
    a, b = cell(-hx, -hz), cell(hx, hz); inside[a[0]:b[0], a[1]:b[1]] = True
    if info.get("round"):
        zz, xx = np.mgrid[0:n, 0:n]; inside &= np.hypot(xx - n / 2, zz - n / 2) * CELL < hx
    walk = inside & ~crossing & (floor > 26)
    print(f"open upper ground {walk.sum() * CELL ** 2:,} square studs, {walk.sum() * CELL ** 2 / 30:,.0f} for each of 30 players")

    # Ways.
    ids = np.full((n, n), -1); ids[walk] = np.arange(walk.sum())
    rows, cols, cost = [], [], []
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        A = (slice(0, n - dy), slice(max(-dx, 0), n - max(dx, 0))); B = (slice(dy, n), slice(max(dx, 0), n + min(dx, 0)))
        ok = walk[A] & walk[B]
        rise = floor[B] - floor[A]
        long = CELL * np.hypot(dx, dy)
        for f, t, up in ((A, B, rise), (B, A, -rise)):
            good = ok & (up < 6.5)
            rows.append(ids[f][good]); cols.append(ids[t][good]); cost.append(np.full(good.sum(), long) + (up[good] > 2.4) * 12.0)
    G = coo_matrix((np.concatenate(cost), (np.concatenate(rows), np.concatenate(cols))), shape=(walk.sum(),) * 2).tocsr()

    def nearest(x, z):
        d = np.where(walk, (np.arange(n)[:, None] - cell(x, z)[0]) ** 2 + (np.arange(n)[None] - cell(x, z)[1]) ** 2, 1e12)
        return ids[np.unravel_index(d.argmin(), d.shape)]
    bases = [nearest(b[0], b[2]) for b in info["bases"]]
    D = dijkstra(G, indices=bases)
    print("way on the ground   " + "".join(f"{'from ' + t:>22}" for t in ("north", "south")))
    for m in info["marks"]:
        at = nearest(m["at"][0], m["at"][2])
        # From the nearest open upper ground up or down to the floor of the point.
        climb = abs(m["at"][1] - floor[walk][at])
        extra = 1.9 * climb if m["at"][1] < 20 else climb / JET_UP * SPRINT
        print(f"  {m['name']} (floor {m['at'][1]:g})".ljust(20) + "".join(f"{d[at] + extra:12.0f} = {(d[at] + extra) / SPRINT:4.1f} s" for d in D))
    across = D[0][bases[1]]
    print(f"  base to base {across:.0f}: sprint {across / SPRINT:.1f} s, wall run speed {across / WALL:.1f} s, "
          f"slide speed {across / SLIDE:.1f} s, shuttle speed {across / SHUTTLE:.1f} s without stops")

    # Widths and sight lines at eye height.
    wall = closed(EYE - 1, EYE + 1) | ~inside
    wide = ndimage.distance_transform_edt(~wall) * CELL * 2
    ridge = (wide == ndimage.maximum_filter(wide, 15)) & walk & (wide > 6)
    print("open width between walls at eye height: " + ", ".join(f"p{q} {np.percentile(wide[ridge], q):.0f}" for q in (10, 50, 90)) + " studs")
    random = np.random.default_rng(1); spots = np.argwhere(walk & ~wall); spots = spots[random.choice(len(spots), 1500)]
    seen = []
    for y, x in spots:
        for t in random.uniform(0, 2 * np.pi, 8):
            s = np.arange(1, 700); yy = (y + s * np.sin(t)).astype(int).clip(0, n - 1); xx = (x + s * np.cos(t)).astype(int).clip(0, n - 1)
            seen.append(np.argmax(wall[yy, xx]) * CELL)
    print("sight line at eye height: " + ", ".join(f"p{q} {np.percentile(seen, q):.0f}" for q in (50, 90, 99)) + " studs")

    # Floors to fight on above the street: flat, solid, at least 7 clear.
    print("floors at or above y 40 with 7 studs of room, over 1,500 square studs:")
    for y in sorted(set(np.round(top[solid & (reach[:, 1] < 6) & (reach[:, 0] * reach[:, 2] > 60) & (top >= 40) & (top < 200)]).astype(int))):
        at = surface(S, solid, n, True, y - 0.6, y + 0.6)
        area = ((at > 0) & inside & ~closed(y + 1.5, y + 7)).sum() * CELL ** 2
        if area > 1500:
            print(f"  y {y}: {area:,}", end="")
    print()


def overlaps(name):
    """Footprints of the curved versions that run into each other, and slits too narrow to walk through."""
    from shapely.ops import unary_union
    from render import shape
    g = [unary_union([shape(b).buffer(0.05) for b in p]) for p in json.load(open(f"{ROOT}/build/mass/{name}.json"))["prints"]]
    bad = narrow = 0
    for i in range(len(g)):
        for j in range(i):
            gap = g[i].distance(g[j])
            if gap < 14:
                both = g[i].intersection(g[j]).area
                bad += both > 1; narrow += both <= 1
                c = g[i].centroid
                print(f"  {'overlap ' + format(both, '.0f') if both > 1 else 'gap ' + format(gap, '.1f')} at {c.x:.0f}, {c.y:.0f} with {g[j].centroid.x:.0f}, {g[j].centroid.y:.0f}")
    print(f"{name}: {len(g)} footprints, {bad} overlaps, {narrow} gaps under 14 studs")


for name in sys.argv[1:]:
    if name.startswith("+"):
        overlaps(name[1:])
    else:
        measure(name)
