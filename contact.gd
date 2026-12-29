extends RefCounted
## Where the ball meets the bat, and what comes off it.
## `across` is metres from the middle of the face (+ = toward the outside edge),
## `along` is how far the ball is above (+) or below (-) the height the shot is played at.

const CROSS := ["cut", "pull", "sweep"]


static func family(clip: String) -> String:
    if clip.contains("defensive"):
        return "defend"
    if clip.contains("cut"):
        return "cut"
    if clip.contains("pull"):
        return "pull"
    if clip.contains("sweep") or clip.contains("paddle") or clip.contains("ramp"):
        return "sweep"
    if clip.contains("flick") or clip.contains("glance"):
        return "leg"
    return "drive"


## i: e (s, + early), line (m toward off from the batter; the stumps are at 0.5), height, pitch_z,
## speed (m/s), away (sideways movement toward off, m/s), swing (toward off), clip, power, lofted,
## rel (deg, + off), set (1 = settled, above 1 = new at the crease), var (pitch).
static func judge(i: Dictionary) -> Dictionary:
    var fam: String = family(String(i["clip"]))
    var e: float = float(i["e"])
    var l: float = float(i["line"])
    var h: float = float(i["height"])
    var pz: float = float(i["pitch_z"])
    var rel: float = float(i["rel"])
    var power: float = float(i["power"])
    var lofted: bool = bool(i["lofted"])
    var cross: bool = fam in CROSS

    var sigma: float = 0.024 + 0.0007 * maxf(float(i["speed"]) - 26.0, 0.0) + 0.02 * float(i["var"])
    if lofted:
        sigma += 0.006
    if fam == "pull" or fam == "sweep":
        sigma += 0.007
    if fam == "defend":
        sigma *= 0.7
    sigma *= float(i["set"])

    var across: float = randfn(0.0, sigma) + 0.010 * float(i["away"]) + 0.004 * float(i["swing"])
    across += e * randf_range(-0.2, 0.2)
    if rel > 15.0 and l < 0.4:
        across -= (0.4 - l) * 0.15        # reaching across a ball at the body: inside edge
    elif rel < -15.0 and l > 0.65:
        across += (l - 0.65) * 0.16       # dragging a ball from outside off: outside or leading edge

    var lo: float = 0.12
    var hi: float = 0.75
    match fam:
        "defend":
            hi = 1.0
        "cut":
            lo = 0.6
            hi = 1.3
        "pull":
            lo = 0.75
            hi = 1.45
        "sweep":
            lo = 0.1
            hi = 0.65
        "leg":
            hi = 0.95
    var along: float = h - clampf(h, lo, hi) + randfn(0.0, 0.04 * float(i["set"]))
    if fam == "drive" and pz < 3.0:
        along += 0.1
    if pz > 7.8 and fam != "defend":
        along -= randf_range(0.0, 0.16)   # yorker: hard to get the bat down on it
    if (fam == "pull" or fam == "sweep") and absf(e) > 0.08:
        along += absf(e)

    var kind: String = "good"
    if absf(e) >= 0.22 or h > 1.9 or l < -0.25 or l > 1.25 or absf(across) > 0.085 or along > 0.42 or along < -0.4:
        kind = "miss"
    elif along > 0.16:
        kind = "top" if cross else "splice"
    elif along < -0.16:
        kind = "bottom"
    elif e > 0.11 and (fam == "leg" or fam == "pull"):
        kind = "leading"
    elif absf(across) > 0.048:
        kind = "edge_out" if across > 0.0 else "edge_in"
    elif absf(across) <= 0.024 and absf(along) <= 0.08 and absf(e) < 0.08:
        kind = "middle"

    var out: Dictionary = {"type": kind, "across": across, "along": along, "rel": rel, "spd": 0.0, "up": 0.0,
        "helmet": false, "played_on": false, "label": "", "fam": fam}
    var timing: float = clampf(1.0 - maxf(absf(e) - 0.07, 0.0) / 0.3, 0.6, 1.0)
    match kind:
        "middle", "good":
            var clean: bool = kind == "middle"
            out["label"] = "Middled it!" if clean else ("Early" if e > 0.08 else ("Late" if e < -0.08 else "Good contact"))
            if fam == "defend":
                out["spd"] = randf_range(1.5, 5.0)
                out["up"] = 0.2
                out["rel"] = randf_range(-25.0, 25.0)
                out["label"] = "Solid defence" if clean else "Blocked"
                return out
            var spd: float = lerpf(9.0, 36.0, power) * (1.08 if clean else 0.94) * timing
            # a good batter keeps a ground shot down; only a high ball gets away in the air
            var natural: float = randf_range(-0.05, 0.04)
            if h > 1.0 and fam != "cut":
                natural = randf_range(0.0, 0.2) * clampf((h - 0.8) / 0.7, 0.0, 1.0)
            var up: float = spd * natural
            if lofted:
                # the middle clears the rope; a slight mishit may or may not
                spd = lerpf(27.0, 34.0, clampf((power - 0.72) / 0.28, 0.0, 1.0)) * (1.0 if clean else randf_range(0.82, 0.98)) * timing
                up = spd * (randf_range(0.36, 0.48) if clean else randf_range(0.28, 0.55))
            out["spd"] = spd
            out["up"] = up
            out["rel"] = rel + randf_range(-4.0, 4.0) * (1.0 if clean else 3.0)
        "edge_out":
            out["label"] = "Outside edge!"
            out["rel"] = 180.0 - randf_range(5.0, 34.0)
            out["spd"] = randf_range(14.0, 26.0) * (0.6 if fam == "defend" else 1.0)
            out["up"] = randf_range(-2.5, 3.5)     # many edges die before the slips
        "edge_in":
            out["label"] = "Inside edge!"
            out["rel"] = -(180.0 - randf_range(8.0, 55.0))
            out["spd"] = randf_range(9.0, 20.0) * (0.6 if fam == "defend" else 1.0)
            out["up"] = randf_range(0.2, 2.0)
            out["played_on"] = l > 0.28 and l < 0.72 and h < 0.8 and randf() < 0.3
        "top":
            out["label"] = "Top edge!"
            out["rel"] = randf_range(100.0, 165.0) if fam == "cut" else randf_range(-170.0, -70.0)
            out["spd"] = randf_range(9.0, 19.0)
            out["up"] = randf_range(9.0, 16.0)
            out["helmet"] = fam == "pull" and h > 1.25 and randf() < 0.15
        "splice":
            out["label"] = "Off the splice!"
            out["rel"] = randf_range(-60.0, 70.0)
            out["spd"] = randf_range(5.0, 11.0)
            out["up"] = randf_range(0.5, 5.0)
        "bottom":
            out["label"] = "Bottom edge!"
            out["rel"] = rel + randf_range(-35.0, 35.0)
            out["spd"] = randf_range(3.0, 12.0)
            out["up"] = 0.1
            out["played_on"] = l > 0.28 and l < 0.72 and h < 0.55 and randf() < (0.3 if cross else 0.15)
        "leading":
            out["label"] = "Leading edge!"
            out["rel"] = randf_range(20.0, 85.0)
            out["spd"] = randf_range(10.0, 17.0)
            out["up"] = randf_range(7.0, 12.0)
        "miss":
            out["label"] = "Beaten!"
            out["helmet"] = fam == "pull" and h > 1.3 and h <= 1.9 and l > 0.25 and l < 0.8 and randf() < 0.35
    return out
