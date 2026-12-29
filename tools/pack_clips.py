"""Merge anim/*.json (hips as an offset from rest, 0.86 skeleton) into the game's fox_clips.json."""
import json

clips = {}
for f in ["batting", "bowling", "field_general_keeper_umpire"]:
    d = json.load(open("anim/%s.json" % f))
    for name, c in d["clips"].items():
        k = 0.895 / 0.86
        bones = {}
        for b, tr in c["bones"].items():
            if all(abs(q[3]) > 0.99999 for q in tr):
                continue
            bones[b] = [[round(v, 4) for v in q] for q in tr]
        root = [[round(r[0] * k, 4), round(0.895 + r[1] * k, 4), round(r[2] * k, 4)] for r in c["root"]]
        clips[name] = {"fps": d.get("fps", 30), "frames": c["frames"], "bones": bones, "root": root}
json.dump({"clips": clips}, open("fox_clips.json", "w"), separators=(",", ":"))
print(len(clips), "clips")
