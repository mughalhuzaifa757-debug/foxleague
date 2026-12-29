extends SceneTree
## Headless check of the contact model: how often each kind of contact happens.


func _init() -> void:
    var C: GDScript = load("res://contact.gd")
    seed(7)
    var shots: Array = ["bat_defensive_front_foot", "bat_drive_cover", "bat_drive_straight", "bat_cut_square", "bat_pull_short", "bat_flick_leg", "bat_sweep_slog", "bat_drive_lofted_straight"]
    for timing in [0.05, 0.09]:
        print("SIM timing spread %.2f s" % timing)
        for clip in shots:
            var n: Dictionary = {}
            for i in 4000:
                var h: float = randf_range(0.2, 0.75)
                if clip.contains("cut"):
                    h = randf_range(0.6, 1.2)
                elif clip.contains("pull"):
                    h = randf_range(0.8, 1.6)
                var r: Dictionary = C.judge({"e": randfn(0.0, timing), "line": randf_range(0.2, 0.8), "height": h, "pitch_z": randf_range(3.0, 8.0),
                    "speed": randf_range(24.0, 38.0), "away": randf_range(-1.0, 1.0), "swing": randf_range(-2.0, 2.0), "clip": clip,
                    "power": 0.9 if clip.contains("lofted") else 0.6, "lofted": clip.contains("lofted"), "rel": 0.0, "set": 1.0, "var": 0.2})
                n[r["type"]] = int(n.get(r["type"], 0)) + 1
            var out: String = ""
            for k in ["middle", "good", "edge_out", "edge_in", "top", "bottom", "leading", "splice", "miss"]:
                out += " %s %d%%" % [k, roundi(float(n.get(k, 0)) / 40.0)]
            print("SIM ", clip, out)
    quit()
