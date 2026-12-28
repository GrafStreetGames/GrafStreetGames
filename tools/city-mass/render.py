"""SKETCH TOOL. Offline pictures of a block layout: sun with shadows, soft corners, haze. Not the engine's light.

python tools/city-mass/render.py <layout> <out dir> [view ...]     views: cameras.json, "inside" and "plan"
Needs numpy, numba and Pillow. Reads build/mass/<layout>.csv from `lune run city-mass <layout>`.
"""
import json, os, sys
import numpy as np, numba as nb
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
W, H, SS = 1600, 900, float(os.environ.get("MASS_SS", 1.5))  # MASS_SS=0.4 for a quick look
SUN = np.array([-np.cos(np.radians(21)), np.sin(np.radians(21)), 0.0])
PLAN_STUDS, PLAN_CUT = 1440, 36.5  # the plan shows this many studs across, cut open at this height

FACES = [
    ((1, 0, 0), [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)]),
    ((-1, 0, 0), [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)]),
    ((0, 1, 0), [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)]),
    ((0, -1, 0), [(-1, -1, 1), (-1, -1, -1), (1, -1, -1), (1, -1, 1)]),
    ((0, 0, 1), [(1, -1, 1), (1, 1, 1), (-1, 1, 1), (-1, -1, 1)]),
    ((0, 0, -1), [(-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)]),
]


def load(name):
    P = np.loadtxt(f"{ROOT}/build/mass/{name}.csv", delimiter=",", dtype=np.float32)
    pos, R, half = P[:, :3], P[:, 3:12].reshape(-1, 3, 3), P[:, 12:15] / 2
    wedge = P[:, 21] > 0.5
    Q, N, I = [], [], []
    for n, vs in FACES:
        v = np.repeat(np.array(vs, np.float32)[None], len(P), 0)
        # A wedge is a box whose upper front edge lies on the floor.
        low = wedge[:, None] & (v[:, :, 1] > 0) & (v[:, :, 2] < 0)
        v[:, :, 1] = np.where(low, -1, v[:, :, 1])
        q = np.einsum("nkj,nij->nki", v * half[:, None], R) + pos[:, None]
        normal = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        normal += np.cross(q[:, 2] - q[:, 0], q[:, 3] - q[:, 0])
        length = np.linalg.norm(normal, axis=1)
        out = np.einsum("nij,j->ni", R, np.array(n, np.float32))
        flip = np.where((normal * out).sum(1) < 0, -1, 1)
        keep = length > 1e-4
        Q.append(q[keep]); N.append((normal * flip[:, None] / np.maximum(length, 1e-6)[:, None])[keep])
        I.append(np.nonzero(keep)[0])
    return {"Q": np.concatenate(Q), "N": np.concatenate(N).astype(np.float32), "I": np.concatenate(I),
            "col": P[:, 15:18], "tr": P[:, 18], "neon": P[:, 19] > 0.5, "fill": P[:, 23], "P": P}


@nb.njit(parallel=True, cache=True)
def raster(V, persp, focal, W, H, zb, ib, ids):
    """Fills zb with the nearest value and ib with its face. persp: V is x, y, depth; else x, y, closeness."""
    bands = 48
    for b in nb.prange(bands):
        r0, r1 = H * b // bands, H * (b + 1) // bands
        o = np.zeros((8, 3)); X = np.zeros(3); Y = np.zeros(3); Z = np.zeros(3)
        for i in range(len(V)):
            m = 0
            for k in range(4):
                p, q = V[i, k], V[i, (k + 1) % 4]
                if not persp or p[2] > 0.3:
                    o[m] = p; m += 1
                if persp and (p[2] > 0.3) != (q[2] > 0.3):
                    o[m] = p + (q - p) * (0.3 - p[2]) / (q[2] - p[2]); m += 1
            for k in range(m):
                if persp:
                    d = o[k, 2]
                    o[k, 0] = W / 2 + o[k, 0] / d * focal; o[k, 1] = H / 2 - o[k, 1] / d * focal; o[k, 2] = 1 / d
                else:
                    o[k, 0] = W / 2 + o[k, 0] * focal; o[k, 1] = H / 2 - o[k, 1] * focal
            for t in range(1, m - 1):
                for c, j in enumerate((0, t, t + 1)):
                    X[c], Y[c], Z[c] = o[j, 0], o[j, 1], o[j, 2]
                y0, y1 = max(int(min(Y[0], Y[1], Y[2])), r0), min(int(max(Y[0], Y[1], Y[2])) + 1, r1)
                x0, x1 = max(int(min(X[0], X[1], X[2])), 0), min(int(max(X[0], X[1], X[2])) + 1, W)
                if y0 >= y1 or x0 >= x1:
                    continue
                d = (Y[1] - Y[2]) * (X[0] - X[2]) + (X[2] - X[1]) * (Y[0] - Y[2])
                if abs(d) < 1e-9:
                    continue
                for y in range(y0, y1):
                    for x in range(x0, x1):
                        l0 = ((Y[1] - Y[2]) * (x + 0.5 - X[2]) + (X[2] - X[1]) * (y + 0.5 - Y[2])) / d
                        l1 = ((Y[2] - Y[0]) * (x + 0.5 - X[2]) + (X[0] - X[2]) * (y + 0.5 - Y[2])) / d
                        l2 = 1 - l0 - l1
                        if l0 < 0 or l1 < 0 or l2 < 0:
                            continue
                        z = l0 * Z[0] + l1 * Z[1] + l2 * Z[2]
                        if z > zb[y, x]:
                            zb[y, x] = z; ib[y, x] = ids[i]


@nb.njit(parallel=True, cache=True)
def corners(P, N, hit, eye, r, u, f, focal, zb, radius):
    """How open each visible point is, from 16 directions on the finished picture (0 dark to 1 open)."""
    h, w = hit.shape
    out = np.ones((h, w), np.float32)
    for y in nb.prange(h):
        for x in range(w):
            if not hit[y, x]:
                continue
            shut = 0.0
            jitter = ((x * 7 + y * 13) % 16) / 16
            for k in range(16):
                a = (k + jitter) * 2.399963
                t = (k + 0.5) / 16
                d = np.array([np.cos(a) * np.sqrt(1 - t * t), t, np.sin(a) * np.sqrt(1 - t * t)])
                n0, n1, n2 = N[y, x, 0], N[y, x, 1], N[y, x, 2]
                if d[0] * n0 + d[1] * n1 + d[2] * n2 < 0:
                    d = -d
                s = radius * (0.15 + 0.85 * ((k * 5 + 3) % 16) / 16)
                q0 = P[y, x, 0] + n0 * 0.3 + d[0] * s - eye[0]
                q1 = P[y, x, 1] + n1 * 0.3 + d[1] * s - eye[1]
                q2 = P[y, x, 2] + n2 * 0.3 + d[2] * s - eye[2]
                z = q0 * f[0] + q1 * f[1] + q2 * f[2]
                if z < 0.5:
                    continue
                px = int(w / 2 + (q0 * r[0] + q1 * r[1] + q2 * r[2]) / z * focal)
                py = int(h / 2 - (q0 * u[0] + q1 * u[1] + q2 * u[2]) / z * focal)
                if 0 <= px < w and 0 <= py < h and zb[py, px] > 0:
                    gap = z - 1 / zb[py, px]
                    if gap > 0.15 and gap < radius * 1.5:
                        shut += 1
            out[y, x] = 1 - shut / 16
    return out


def shadow_map(S, middle, half, n=5000):
    right = np.array([0.0, 0, 1]); up = np.cross(right, SUN); up /= np.linalg.norm(up)
    M = np.stack([right, up, SUN]).T
    solid = (S["tr"][S["I"]] < 0.5) & ~S["neon"][S["I"]]
    V = (S["Q"][solid] - middle) @ M
    inside = (np.abs(V[:, :, 0]).min(1) < half * 1.2) & (np.abs(V[:, :, 1]).min(1) < half * 1.2)
    V = V[inside]
    zb = np.full((n, n), -1e9, np.float32); ib = np.zeros((n, n), np.int32)
    raster(V.astype(np.float64), False, n / 2 / half, n, n, zb, ib, np.zeros(len(V), np.int32))

    def lit(P, N):
        q = (P + N * 0.7 - middle) @ M
        x = n / 2 + q[..., 0] * n / 2 / half; y = n / 2 - q[..., 1] * n / 2 / half
        total = np.zeros(P.shape[:-1], np.float32)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                xi, yi = (x + dx * 0.9).astype(int), (y + dy * 0.9).astype(int)
                ok = (xi >= 0) & (yi >= 0) & (xi < n) & (yi < n)
                seen = np.ones(ok.shape, bool)
                seen[ok] = zb[yi[ok], xi[ok]] < q[..., 2][ok] + 0.6
                total += seen
        return total / 9
    return lit


def sky(D):
    """Pale gold near the sun, teal away from it, as in Config/CityLight (by eye)."""
    up = np.clip(D[..., 1], 0, 1)[..., None]
    near = np.clip(D @ SUN, 0, 1)[..., None] ** 3
    low = np.array([0.62, 0.71, 0.73]) * (1 - near) + np.array([0.98, 0.84, 0.64]) * near
    high = np.array([0.20, 0.40, 0.52])
    t = up ** 0.6
    return low * (1 - t) + high * t


def local(b, X, Z):
    """World to a building's own space: x along its front, z away from its centre."""
    if "at" not in b:
        return X, Z
    x, z, a = b["at"]; a = np.radians(a)
    return (X - x) * np.sin(a) - (Z - z) * np.cos(a), (X - x) * np.cos(a) + (Z - z) * np.sin(a)


def shape(b):
    from shapely.geometry import Polygon
    if "tri" in b:
        t = b["tri"]; q = [(t[0], t[1]), (t[2], t[3]), (t[4], t[5])]
    else:
        x0, z0, x1, z1 = b["rect"]; q = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    if "at" in b:
        x, z, a = b["at"]; a = np.radians(a)
        q = [(x + u * np.sin(a) + v * np.cos(a), z - u * np.cos(a) + v * np.sin(a)) for u, v in q]
    return Polygon(q)


def view(S, cam, out, inside=False, halls=()):
    w, h = int(W * SS), int(H * SS)
    eye = np.array(cam["at"], float); f = np.array(cam["to"], float) - eye; f /= np.linalg.norm(f)
    r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f)
    focal = h / 2 / np.tan(np.radians(cam["fov"]) / 2)
    I = S["I"]; solid = S["tr"][I] < 0.5
    face_on = ((eye - S["Q"][:, 0]) * S["N"]).sum(1) > 0
    V = (S["Q"] - eye) @ np.stack([r, u, f]).T
    ahead = V[:, :, 2].max(1) > 0.3
    if cam.get("near"):  # leaves out whole parts closer than this: scenery between the camera and the city
        size = np.linalg.norm(S["Q"][:, 0] - S["Q"][:, 2], axis=1)
        ahead &= np.linalg.norm(S["Q"].mean(1) - eye, axis=1) > cam["near"]
        ahead |= size > 1500
    k = np.nonzero(solid & face_on & ahead)[0]
    zb = np.zeros((h, w), np.float64); ib = np.full((h, w), -1, np.int32)
    raster(V[k].astype(np.float64), True, focal, w, h, zb, ib, k.astype(np.int32))
    X, Y = np.meshgrid((np.arange(w) + 0.5 - w / 2) / focal, (h / 2 - np.arange(h) - 0.5) / focal)
    ray = f + X[..., None] * r + Y[..., None] * u
    hit = ib >= 0
    depth = 1 / np.maximum(zb, 1e-5)
    P = eye + ray * depth[..., None]
    D = ray / np.linalg.norm(ray, axis=2, keepdims=True)
    N = S["N"][np.maximum(ib, 0)].astype(np.float64)
    part = I[np.maximum(ib, 0)]
    albedo = S["col"][part].astype(np.float64) ** 2.2
    lit = shadow_map(S, eye * 0.4 + np.array(cam["to"]) * 0.6, 160 if inside else cam.get("shadow", 620))(P, N)
    ao = 0.5 * corners(P, N, hit, eye, r, u, f, focal, zb, 9.0) + 0.5 * corners(P, N, hit, eye, r, u, f, focal, zb, 42.0)
    pad = np.pad(ao, 2, mode="edge")
    ao = sum(pad[i:i + h, j:j + w] for i in range(5) for j in range(5)) / 25
    ao = np.clip((ao - 0.25) / 0.6, 0.12, 1)
    sun = np.clip(N @ SUN, 0, 1) * lit
    top, side, under = np.array([0.36, 0.46, 0.56]), np.array([0.27, 0.33, 0.40]), np.array([0.15, 0.15, 0.16])
    ny = N[..., 1:2]
    ambient = np.where(ny > 0, side + (top - side) * ny, side + (side - under) * ny)
    if inside:
        ambient = ambient * 0.55
    # The east and west faces catch a little of the bright sky in the west.
    ambient = ambient * (1 + 0.25 * np.clip(-N[..., :1], -1, 1))
    light = ambient * ao[..., None] + sun[..., None] * np.array([2.25, 1.65, 1.1])
    warm = np.array([1.0, 0.85, 0.66])
    light += (S["fill"][part] * (0.35 + 0.65 * ao))[..., None] * warm
    # Rooms people fight in: lamps under every ceiling, seen from the street through glass and open bays.
    if not inside:
        for b in halls:
            x0, z0, x1, z1 = b["rect"]
            X, Z = local(b, P[..., 0], P[..., 2]); m = 0 if "at" in b else 2
            within = (X > x0 + m) & (X < x1 - m) & (Z > z0 + 2) & (Z < z1 - 2) & (P[..., 1] > 27) & (P[..., 1] < b["top"] + 0.1)
            if within.any():
                light[within] += (0.62 * (0.35 + 0.65 * ao[within]))[..., None] * warm
    for x, y, z, reach, power in cam.get("lights", []):
        to = np.array([x, y, z]) - P
        dist = np.linalg.norm(to, axis=2)
        fall = np.clip(1 - dist / reach, 0, 1) ** 1.5 * power
        light += (fall * (0.25 + 0.75 * np.clip((to * N).sum(2) / dist, 0, 1)) * (0.4 + 0.6 * ao))[..., None] * np.array([1.0, 0.86, 0.68])
    neon = S["neon"][part]
    color = np.where(neon[..., None], albedo * 1.25, albedo * light)
    dist = np.linalg.norm(P - eye, axis=2)
    air = sky(D * np.array([1, 0.35, 1]))
    haze = (1 - np.exp(-np.clip(dist - 60, 0, None) / cam.get("haze", 1700)))[..., None] * 0.92
    color = color * (1 - haze) + air ** 2.2 * haze
    color = np.where(hit[..., None], color, sky(D) ** 2.2)
    # Glass and holograms: from far to near over the finished picture.
    glass = np.nonzero(~solid & (S["tr"][I] < 0.93) & ahead & face_on)[0]
    if len(glass):
        far = -np.linalg.norm(S["Q"][glass].mean(1) - eye, axis=1)
        for j in glass[np.argsort(far)]:
            q = V[j]
            if q[:, 2].min() < 0.5:
                continue
            px = w / 2 + q[:, 0] / q[:, 2] * focal; py = h / 2 - q[:, 1] / q[:, 2] * focal
            x0, x1, y0, y1 = int(max(px.min(), 0)), int(min(px.max() + 1, w)), int(max(py.min(), 0)), int(min(py.max() + 1, h))
            if x1 - x0 < 2 or y1 - y0 < 2:
                continue
            m = Image.new("L", (x1 - x0, y1 - y0)); ImageDraw.Draw(m).polygon([(a - x0, b - y0) for a, b in zip(px, py)], fill=255)
            m = np.asarray(m) > 0
            m &= zb[y0:y1, x0:x1] < 1 / q[:, 2].mean() + 1e-4
            a = 1 - S["tr"][I[j]]
            c = S["col"][I[j]].astype(float) ** 2.2 * (1.1 if S["neon"][I[j]] else 0.4)
            color[y0:y1, x0:x1][m] = color[y0:y1, x0:x1][m] * (1 - a) + c * a
    color = color * cam.get("exposure", 1.15)
    color = color * (1 + color / 6) / (1 + color * 0.62)
    img = np.clip(color, 0, 1) ** (1 / 2.2)
    grey = img.mean(2, keepdims=True)
    img = np.clip((grey + (img - grey) * 1.02 - 0.5) * 1.1 + 0.5, 0, 1)
    Image.fromarray((img * 255).astype(np.uint8)).resize((W, H), Image.LANCZOS).save(out, quality=93)


def font(size, bold=True):
    return ImageFont.truetype("C:/Windows/Fonts/" + ("arialbd.ttf" if bold else "arial.ttf"), size)


def plan(S, info, out):
    """From straight above, north up, cut open at PLAN_CUT: solid mass is dark, floors are pale."""
    n = 1400
    scale = n / PLAN_STUDS
    I = S["I"]; Q = S["Q"]
    # Faces below the cut, and the cut itself: every solid part that stands through it.
    y = Q[:, :, 1]
    P = S["P"]; high = np.zeros(len(P)); low = np.full(len(P), 1e9)
    np.maximum.at(high, I, y.max(1)); np.minimum.at(low, I, y.min(1))
    through = (P[:, 20] > 0.5) & (S["tr"] < 0.5) & (low < PLAN_CUT - 3) & (high > PLAN_CUT)
    flat = (S["tr"][I] < 0.95) & (S["N"][:, 1] > 0.5)
    k = np.nonzero(flat & ((y.max(1) < PLAN_CUT) | through[I]))[0]
    V = np.stack([Q[k][:, :, 0], -Q[k][:, :, 2], np.minimum(y[k], PLAN_CUT)], 2).astype(np.float64)
    zb = np.full((n, n), -1e9); ib = np.full((n, n), -1, np.int32)
    raster(V, False, scale, n, n, zb, ib, k.astype(np.int32))
    hit = ib >= 0
    face = np.maximum(ib, 0)
    col = S["col"][I[face]].astype(float)
    img = np.where((zb < 20)[..., None], np.array([0.08, 0.11, 0.16]) + col * 0.10, 0.36 + (col - 0.5) * 0.35)
    X, Z = np.meshgrid((np.arange(n) + 0.5) / scale - PLAN_STUDS / 2, (np.arange(n) + 0.5) / scale - PLAN_STUDS / 2)
    for b in info.get("buildings", []):
        x0, z0, x1, z1 = b["rect"]
        lx, lz = local(b, X, Z)
        img[(lx > x0) & (lx < x1) & (lz > z0) & (lz < z1) & (zb > 20)] = (0.80, 0.77, 0.70)
    img = np.where((hit & through[I[face]])[..., None], np.array([0.15, 0.17, 0.21]), img)
    img = np.where(hit[..., None], img, np.array([0.06, 0.08, 0.11]))
    # Outside the playable part everything is scenery: darker.
    outside = (np.abs(X) > info["half"][0]) | (np.abs(Z) > info["half"][1])
    if info.get("round"):
        outside = np.hypot(X, Z) > info["half"][0]
    img[outside] = img[outside] * 0.3 + 0.03
    pic = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)); d = ImageDraw.Draw(pic)

    def spot(x, z):
        return (x + PLAN_STUDS / 2) * scale, (z + PLAN_STUDS / 2) * scale
    hx, hz = info["half"]
    (d.ellipse if info.get("round") else d.rectangle)([*spot(-hx, -hz), *spot(hx, hz)], outline=(255, 255, 255), width=3)
    # Buildings with fighting floors: outlined. Portal places: pink.
    from shapely.ops import unary_union
    groups = {}
    for i, b in enumerate(info.get("buildings", [])):
        groups.setdefault(b.get("id", -i - 1), []).append(shape(b).buffer(0.3))
    for g in groups.values():
        d.line([spot(*p) for p in unary_union(g).exterior.coords], fill=(60, 214, 150), width=5, joint="curve")
    for p in info.get("portals", []):
        for s in (1, -1):
            px, py = spot(s * p[0], s * p[2]); d.ellipse([px - 8, py - 8, px + 8, py + 8], fill=(235, 92, 186), outline=(20, 20, 24), width=2)
    for (x, _, z), text, c in zip(info["bases"], "NS", [(86, 168, 255), (255, 138, 72)]):
        px, py = spot(x, z)
        d.rectangle([px - 60, py - 17, px + 60, py + 17], fill=c)
        d.text((px, py), "BASE " + text, font=font(22), fill=(10, 14, 20), anchor="mm")
    for m in info["marks"]:
        px, py = spot(m["at"][0], m["at"][2]); q = max(m["radius"] * scale, 16)
        d.ellipse([px - q, py - q, px + q, py + q], outline=(255, 214, 70), width=5)
        d.ellipse([px - 17, py - 17, px + 17, py + 17], fill=(255, 214, 70))
        d.text((px, py), m["name"], font=font(24), fill=(20, 20, 24), anchor="mm")
        d.text((px, py + q + 14), f"floor {m['at'][1]:g}", font=font(18), fill=(255, 214, 70), anchor="mm", stroke_width=3, stroke_fill=(10, 12, 16))
    d.line([40, n - 40, 40 + 200 * scale, n - 40], fill=(255, 255, 255), width=5)
    d.text((40, n - 78), "200 studs     green: building to fight in     dark: closed     pink: portal place", font=font(24), fill=(255, 255, 255))
    d.text((n - 40, 30), "N up", font=font(22), fill=(255, 255, 255), anchor="ra")
    pic.save(out, quality=93)


if __name__ == "__main__":
    name, folder, want = sys.argv[1], sys.argv[2], sys.argv[3:]
    cams = json.load(open(HERE + "/cameras.json")); info = json.load(open(f"{ROOT}/build/mass/{name}.json"))
    os.makedirs(folder, exist_ok=True)
    scene = load(name)
    for c in cams["views"]:
        c = {**c, **c.get("own", {}).get(name, {})}
        if not want or c["id"] in want:
            view(scene, c, f"{folder}/{name}-{c['id']}.jpg", halls=info["buildings"] if name != "now" else ()); print(name, c["id"], flush=True)
    if name in cams["inside"] and (not want or "inside" in want):
        c = cams["inside"][name]
        view(scene, c, f"{folder}/{name}-inside.jpg", not c.get("open"), info["buildings"]); print(name, "inside", flush=True)
    if not want or "plan" in want:
        plan(scene, info, f"{folder}/{name}-plan.jpg"); print(name, "plan", flush=True)
