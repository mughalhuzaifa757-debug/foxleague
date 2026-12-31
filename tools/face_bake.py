"""Clean the head skin of the fox body: remove projection seams, ghost eyes and speckled ears, so the
eyes, brows and beard can be drawn by the face shader. Alpha of the colour texture marks hair.
Usage: python3 tools/face_bake.py original_chars.dat   (writes ./chars.dat)"""
import io, json, struct, sys
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

X0, EYE_Y, BROW_Y, MOUTH_Y = -0.004, 1.556, 1.571, 1.491


def read_pack(path):
    f = open(path, "rb")
    n = struct.unpack("<I", f.read(4))[0]
    idx = json.loads(f.read(n))
    out = {}
    for k, v in idx.items():
        f.seek(4 + n + v[0])
        out[k] = (f.read(v[1]), v[2:])
    return out


def write_pack(path, items):
    idx, blobs, off = {}, [], 0
    for k, (b, extra) in items.items():
        idx[k] = [off, len(b)] + list(extra)
        blobs.append(b)
        off += len(b)
    js = json.dumps(idx, separators=(",", ":")).encode()
    with open(path, "wb") as f:
        f.write(struct.pack("<I", len(js)) + js + b"".join(blobs))


def parse(b):
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def acc(j, bin_, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    dt = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(bin_, dt, a["count"] * nc, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], nc)


def noise(p, scale, seed):
    """Smooth value noise in 3D."""
    q = p * scale
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = ((i[:, 0] + dx) * 73856093) ^ ((i[:, 1] + dy) * 19349663) ^ ((i[:, 2] + dz) * 83492791) ^ (seed * 2654435761)
                v = ((h * 2246822519) % 100003) / 100003.0
                out = out + v * np.abs(1 - dx - f[:, 0]) * np.abs(1 - dy - f[:, 1]) * np.abs(1 - dz - f[:, 2])
    return out


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bake(glb):
    j, bin_ = parse(glb)
    prim = j["meshes"][0]["primitives"][0]
    at = prim["attributes"]
    P = acc(j, bin_, at["POSITION"]).astype(float)
    UV = acc(j, bin_, at["TEXCOORD_0"]).astype(float)
    F = acc(j, bin_, prim["indices"]).reshape(-1, 3).astype(int)
    bv = j["bufferViews"][j["images"][0]["bufferView"]]
    tex = np.array(Image.open(io.BytesIO(bin_[bv["byteOffset"]:bv["byteOffset"] + bv["byteLength"]])).convert("RGB")).astype(float)
    size = tex.shape[0]
    # 3D position of every head texel
    pos = np.full((size, size, 3), np.nan)
    best = np.full((size, size), -1e9)
    for f in F:
        if P[f, 1].max() < 1.34 or np.abs(P[f, 0]).max() > 0.16:
            continue
        a, b, c = UV[f] * size - 0.5
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        lo = np.maximum(np.floor(np.min([a, b, c], 0) - 2), 0).astype(int)
        hi = np.minimum(np.ceil(np.max([a, b, c], 0) + 2), size - 1).astype(int)
        gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
        l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
        l2 = 1 - l0 - l1
        m = np.minimum(np.minimum(l0, l1), l2)
        ok = (m > -0.12) & (m > best[gy, gx])
        yy, xx = gy[ok], gx[ok]
        best[yy, xx] = np.minimum(m[ok], 0)
        w = np.stack([l0[ok], l1[ok], l2[ok]], 1).clip(0, 1)
        w /= w.sum(1, keepdims=True)
        pos[yy, xx] = w @ P[f]
    ys, xs = np.nonzero(~np.isnan(pos[:, :, 0]))
    q = pos[ys, xs]
    col = tex[ys, xs]
    lum = col @ [0.3, 0.6, 0.1]
    x, y, z = q[:, 0] - X0, q[:, 1], q[:, 2]
    front = z > 0.045
    ear = (np.abs(x) > 0.064) & ((((y - 1.539) / 0.033) ** 2 + ((z + 0.003) / 0.022) ** 2) < 1)
    eyes = front & (np.abs(y - 1.563) < 0.022) & (np.abs(np.abs(x) - 0.03) < 0.032)
    lips = front & (((x / 0.03) ** 2 + ((y - MOUTH_Y) / 0.013) ** 2) < 1)
    good = (lum > 95) & (lum < 215) & (col[:, 0] > col[:, 1] + 8) & (col[:, 1] >= col[:, 2] - 4) & ~ear & ~eyes & ~lips
    gi = np.nonzero(good & (y > 1.47))[0]
    gi = gi[np.random.default_rng(1).permutation(len(gi))[:9000]]
    tree = cKDTree(q[gi])
    # one value per 2.5 mm cell is plenty for a smooth colour field, and saves memory
    cell, back = np.unique(np.round(q / 0.0025).astype(np.int32), axis=0, return_inverse=True)
    back = back.ravel()
    cq = cell * 0.0025
    field = np.zeros((len(cq), 3))
    for s0 in range(0, len(cq), 4000):
        d, i = tree.query(cq[s0:s0 + 4000], k=600)
        w = np.exp(-(d / 0.028) ** 2) + 1e-6 / (d + 0.01)
        field[s0:s0 + 4000] = (col[gi][i] * w[:, :, None]).sum(1) / w.sum(1)[:, None]
    skin = field[back]
    # colour of a real face: rosier nose, cheeks and ears, warmer shadow under the brow
    rose = np.exp(-((x / 0.014) ** 2 + ((y - 1.522) / 0.014) ** 2)) * front
    rose += 0.7 * np.exp(-(((np.abs(x) - 0.043) / 0.02) ** 2 + ((y - 1.528) / 0.018) ** 2)) * front
    rose += 0.35 * ear
    skin += rose[:, None] * np.array([7.0, -4.0, -3.0])
    socket = np.exp(-(((np.abs(x) - 0.03) / 0.017) ** 2 + ((y - 1.558) / 0.011) ** 2)) * front
    skin *= 1 - 0.13 * socket[:, None]
    skin *= (1 + 0.07 * (noise(q, 700, 3) - 0.5) + 0.05 * (noise(q, 220, 4) - 0.5))[:, None]
    # hair: dark in the photo, away from the face's own dark features
    face = front & (y < 1.597) & (np.abs(x) < 0.054)
    hair = ((lum < 82) & ~face & ~ear & (y > 1.50)) | ((y > 1.645) & (lum < 140))
    hair |= (y > 1.585) & (z < -0.03)
    share = np.bincount(back, weights=hair) / np.bincount(back)
    ctree = cKDTree(cq)
    _, ni = ctree.query(cq, k=28)
    share = share[ni].mean(1)
    share = share[ni].mean(1)
    d, i = ctree.query(q, k=8)
    w = 1.0 / (d + 0.0012) ** 2
    hm = (share[i] * w).sum(1) / w.sum(1)
    hm = smooth(0.22, 0.72, hm) * (~(face | ear))
    # strands run front to back on top and downwards at the sides
    top = smooth(1.625, 1.655, y)
    strand = top * noise(np.stack([x * 5.0, y, z * 0.35], 1), 330, 7) + (1 - top) * noise(np.stack([x, y * 0.3, z * 4.0], 1), 330, 9)
    strand = strand * 0.75 + noise(q, 1300, 8) * 0.25
    hairv = 28 + 64 * strand
    out = skin.copy()
    # keep the painted lips and nostrils
    keep = np.clip((1.25 - np.sqrt((x / 0.029) ** 2 + ((y - MOUTH_Y) / 0.0125) ** 2)) * 2.5, 0, 1) * front
    keep = np.maximum(keep, front * (np.abs(x) < 0.021) * np.clip(1 - np.abs(y - 1.509) / 0.009, 0, 1))
    out = out * (1 - keep[:, None]) + col * keep[:, None]
    out = out * (1 - hm[:, None]) + hairv[:, None] * hm[:, None]
    neck = smooth(1.447, 1.485, y)[:, None]
    out = col * (1 - neck) + out * neck
    # scraps of white collar painted on the neck
    bleed = (y < 1.51) & (lum > 160) & (col[:, 0] - col[:, 2] < 34)
    out[bleed] = skin[bleed] * 0.9
    rgba = np.zeros((size, size, 4), np.uint8)
    rgba[:, :, :3] = tex
    rgba[ys, xs, :3] = np.clip(out, 0, 255)
    rgba[ys, xs, 3] = np.clip(hm * 255, 0, 255)
    png = io.BytesIO()
    Image.fromarray(rgba).save(png, "PNG", optimize=True)
    # rebuild the binary chunk with the new picture
    views = j["bufferViews"]
    blob = bytearray()
    for k, v in enumerate(views):
        data = png.getvalue() if k == j["images"][0]["bufferView"] else bin_[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
        while len(blob) % 4:
            blob.append(0)
        v["byteOffset"] = len(blob)
        v["byteLength"] = len(data)
        blob.extend(data)
    while len(blob) % 4:
        blob.append(0)
    j["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)


items = read_pack(sys.argv[1])
for name in ("fox_s.glb", "fox_m.glb"):
    items[name] = (bake(items[name][0]), items[name][1])
    print(name, len(items[name][0]))
write_pack("chars.dat", items)
