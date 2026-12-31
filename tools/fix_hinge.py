"""Elbows bend one way only. For walking, running and standing clips, turn the upper arm so the
elbow is a clean hinge that bends forwards, keeping the upper-arm direction and the hand's angle."""
import json, math, struct
import numpy as np

CLIPS = ["general_walk", "general_walk_off_dejected", "umpire_walk", "bowl_walk_back", "general_celebrate_run",
         "bat_run_between_wickets", "bat_run_between_wickets_v2", "bat_run_turn_ground_bat", "bat_run_turn_and_return",
         "field_run_chase", "general_sprint", "general_jog", "general_idle", "field_ready_stance"]
CARPALS = ["Capitate", "Hamate", "Trapezium", "Trapezoid", "Scaphoid", "Lunate", "Triquetrum", "Pisiform"]


def mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])


def inv(q):
    return np.array([-q[0], -q[1], -q[2], q[3]])


def rot(q, v):
    return mul(mul(q, [v[0], v[1], v[2], 0.0]), inv(q))[:3]


def axis_q(ax, a):
    ax = np.asarray(ax, float) / np.linalg.norm(ax)
    return np.r_[ax * math.sin(a / 2), math.cos(a / 2)]


def arc(a, b):
    d = float(a @ b)
    if d < -0.9999:
        return axis_q([0, 1, 0], math.pi)
    q = np.r_[np.cross(a, b), 1 + d]
    return q / np.linalg.norm(q)


def unit(v):
    return v / np.linalg.norm(v)


def skeleton(root="."):
    with open(root + "/chars.dat", "rb") as f:
        n = struct.unpack("<I", f.read(4))[0]
        o, ln = json.loads(f.read(n))["fox_m.glb"][:2]
        f.seek(4 + n + o)
        b = f.read(ln)
    j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])
    names = [x.get("name") for x in j["nodes"]]
    par = {names[c]: names[i] for i, x in enumerate(j["nodes"]) for c in x.get("children", [])}
    off = {x.get("name"): np.array(x.get("translation", [0, 0, 0]), float) for x in j["nodes"]}
    return par, off


def fix(clips):
    par, off = skeleton()
    ident = np.array([0.0, 0.0, 0.0, 1.0])
    for name in CLIPS:
        c = clips.get(name)
        if not c:
            continue
        bones = c["bones"]
        n = c["frames"]
        out = {}
        for i in range(n):
            def local(b):
                return np.array(bones[b][i], float) if b in bones else ident

            def world(b):
                q = ident
                while b is not None:
                    q = mul(local(b), q)
                    b = par.get(b)
                return q / np.linalg.norm(q)

            chest = world("Sternum")
            for sd, sg in (("L", 1.0), ("R", -1.0)):
                hum, rad, cap = "Humerus_" + sd, "Radius_" + sd, "Capitate_" + sd
                h = world(hum)
                r = world(rad)
                hand = world(cap)
                u = unit(rot(inv(chest), rot(h, off[rad])))
                fore = unit(rot(inv(chest), rot(r, off[cap])))
                if u[1] > 0.3:
                    for b in [hum, rad, "Ulna_" + sd] + [x + "_" + sd for x in CARPALS]:
                        out.setdefault(b, []).append(local(b))
                    continue
                bend = math.acos(max(-1.0, min(1.0, float(u @ fore))))
                nat = arc(np.array([sg, 0.0, 0.0]), u)     # no roll: the elbow folds forwards
                front = rot(nat, [0.0, 0.0, 1.0])
                front = unit(front - u * float(front @ u))
                roll = 0.0
                if bend > math.radians(5):
                    side = unit(fore - u * float(u @ fore))
                    r_ = math.atan2(float(np.cross(front, side) @ u), float(front @ side))
                    a = abs(r_)
                    lim = math.radians(30)
                    keep = a if a <= lim else lim * max(0.0, 1.0 - (a - lim) / math.radians(60))
                    w = min(1.0, (bend - math.radians(5)) / math.radians(20))
                    roll = math.copysign(keep * w, r_)
                upper = mul(chest, mul(axis_q(u, roll), nat))
                hinge = axis_q([0, 1, 0], -sg * bend)
                lower = mul(upper, hinge)
                tax = unit(off[cap])
                d = mul(inv(lower), hand)
                if d[3] < 0:
                    d = -d
                tw = 2.0 * math.atan2(float(d[:3] @ tax), d[3])
                swing = mul(d, inv(axis_q(tax, tw)))
                tw = max(-1.6, min(1.6, tw))
                # a wrist only tips so far
                ang = 2.0 * math.acos(min(1.0, abs(float(swing[3]))))
                if ang > 0.6:
                    s = swing if swing[3] >= 0 else -swing
                    swing = axis_q(s[:3], 0.6)
                radius = mul(lower, axis_q(tax, tw * 0.6))
                ulna = mul(lower, axis_q(tax, tw * 0.3))
                wrist = mul(inv(radius), mul(lower, mul(swing, axis_q(tax, tw))))
                scap = world("Scapula_" + sd)
                out.setdefault(hum, []).append(mul(inv(scap), upper))
                out.setdefault(rad, []).append(mul(inv(upper), radius))
                out.setdefault("Ulna_" + sd, []).append(mul(inv(upper), ulna))
                for x in CARPALS:
                    out.setdefault(x + "_" + sd, []).append(wrist)
        for b, tr in out.items():
            prev = ident
            fixed = []
            for q in tr:
                q = q / np.linalg.norm(q)
                if float(q @ prev) < 0:
                    q = -q
                prev = q
                fixed.append([round(float(v), 4) for v in q])
            bones[b] = fixed
