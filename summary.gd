extends Control
## Match result screen, laid out as in the UI design.

signal scorecard_pressed
signal menu_pressed

const Gui := preload("res://gui.gd")


static func _short(n: String) -> String:
    var s: String = n.replace(" (c)", "").replace(" †", "")
    var p: PackedStringArray = s.split(" ")
    return ("%s. %s" % [p[0].left(1), p[-1]]).to_upper() if p.size() > 1 else s.to_upper()


func _logo(g, tex: Texture2D, r: Rect2) -> void:
    var t := TextureRect.new()
    t.texture = tex
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    g.stage.add_child(t)
    t.position = r.position
    t.size = r.size


static func _plain(n: String) -> String:
    return n.replace(" (c)", "").replace(" †", "")


## Player of the Match: most runs plus 22 a wicket, from the winning side if there is one.
static func best_player(innings: Array, result: String) -> Dictionary:
    var merit := {}
    for i in mini(2, innings.size()):
        var iv: Dictionary = innings[i]
        var other: String = String(innings[1 - i]["team"]) if innings.size() > 1 else ""
        for b in iv["batters"]:
            var full: String = _plain(String(b["name"]))
            var key: String = full + "|" + String(iv["team"])
            merit[key] = merit.get(key, {"name": _short(full), "full": full, "team": String(iv["team"]), "pts": 0.0, "bat": "", "bowl": ""})
            merit[key]["pts"] += float(b["r"])
            merit[key]["bat"] = "%d (%d)" % [int(b["r"]), int(b["b"])]
        for w in iv["bowlers"]:
            var full2: String = _plain(String(w["name"]))
            var key2: String = full2 + "|" + other
            merit[key2] = merit.get(key2, {"name": _short(full2), "full": full2, "team": other, "pts": 0.0, "bat": "", "bowl": ""})
            merit[key2]["pts"] += 22.0 * float(w["w"])
            merit[key2]["bowl"] = "%d/%d (%s)" % [int(w["w"]), int(w["r"]), w["o"]]
    var winner: String = ""
    for iv2 in innings:
        if result.begins_with(String(iv2["team"]) + " won"):
            winner = String(iv2["team"])
    var best: Dictionary = {}
    for k in merit:
        if winner != "" and merit[k]["team"] != winner:
            continue
        if best.is_empty() or merit[k]["pts"] > best["pts"]:
            best = merit[k]
    return best


func build(innings: Array, result: String, logos: Array) -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var g = Gui.new("bg_menu")
    add_child(g)
    g.panel(Rect2(32, 24, 1216, 92), Gui.PANEL, 16, Gui.ORANGE)
    g.panel(Rect2(58, 54, 128, 32), Gui.ORANGE, 16, Gui.ORANGE)
    g.label(Rect2(58, 54, 128, 32), "RESULT", 14, Color.WHITE, 1)
    var res: String = result.to_upper()
    g.label(Rect2(212, 24, 1010, 92), res, 34 if res.length() < 46 else 26)
    var bats: Array = []
    var bowls: Array = []
    for i in mini(2, innings.size()):
        var iv: Dictionary = innings[i]
        var x: float = 32 + 620 * i
        g.panel(Rect2(x, 134, 596, 86), Gui.PANEL, 14, Gui.ORANGE if result.begins_with(String(iv["team"])) else Gui.EDGE)
        if i < logos.size():
            _logo(g, logos[i], Rect2(x + 20, 152, 50, 50))
        g.label(Rect2(x + 86, 134, 300, 86), String(iv["team"]).to_upper(), 26)
        g.label(Rect2(x + 376, 144, 200, 42), "%d/%d" % [int(iv["runs"]), int(iv["wkts"])], 34, Color.WHITE, 2)
        g.label(Rect2(x + 376, 186, 200, 24), "%s OVERS" % iv["overs"], 13, Gui.DIM, 2)
        var other: String = String(innings[1 - i]["team"]) if innings.size() > 1 else ""
        for b in iv["batters"]:
            var n: String = _short(String(b["name"]))
            bats.append([int(b["r"]), int(b["b"]), n, String(iv["team"]), String(b["sr"]), String(b["how"]) == "not out"])
        for w in iv["bowlers"]:
            var n2: String = _short(String(w["name"]))
            bowls.append([int(w["w"]), int(w["r"]), n2, other, String(w["o"]), String(w["eco"])])
    bats.sort_custom(func(a, b): return a[0] > b[0])
    bowls.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
    var best: Dictionary = best_player(innings, result)
    g.panel(Rect2(32, 240, 360, 350), Gui.PANEL, 14, Gui.ORANGE)
    g.label(Rect2(32, 252, 360, 24), "PLAYER OF THE MATCH", 13, Gui.ORANGE, 1)
    var box := SubViewportContainer.new()
    box.stretch = true
    g.stage.add_child(box)
    box.position = Vector2(132, 280)
    box.size = Vector2(160, 134)
    var vp := SubViewport.new()
    vp.own_world_3d = true
    vp.transparent_bg = true
    box.add_child(vp)
    var lamp := DirectionalLight3D.new()
    lamp.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
    vp.add_child(lamp)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
    vp.add_child(env)
    vp.add_child(preload("res://ceremony.gd").cactus())
    var view := Camera3D.new()
    view.fov = 32.0
    vp.add_child(view)
    view.position = Vector3(0.0, 0.3, 0.78)
    view.rotation.x = -atan(0.11 / 0.78)
    if not best.is_empty():
        g.label(Rect2(32, 416, 360, 36), best["name"], 27, Color.WHITE, 1)
        g.label(Rect2(32, 452, 360, 22), String(best["team"]).to_upper(), 13, Gui.DIM, 1)
        var line: String = "  ·  ".join(PackedStringArray([best["bat"], best["bowl"]].filter(func(t): return t != "")))
        g.panel(Rect2(56, 500, 312, 56), Gui.ROW, 10)
        g.label(Rect2(56, 500, 312, 56), line, 18, Gui.ORANGE, 1)
    for c in [[412, "TOP 3 BATTERS", bats], [840, "TOP 3 BOWLERS", bowls]]:
        g.panel(Rect2(c[0], 240, 408, 350))
        g.label(Rect2(c[0] + 20, 252, 300, 24), c[1], 13, Gui.ORANGE)
        var list: Array = c[2]
        for k in mini(3, list.size()):
            var e: Array = list[k]
            var y: float = 290 + 96 * k
            g.panel(Rect2(c[0] + 18, y, 372, 82), Gui.ROW, 10)
            g.label(Rect2(c[0] + 34, y + 14, 200, 30), e[2], 19)
            g.label(Rect2(c[0] + 34, y + 46, 200, 22), String(e[3]).to_upper(), 12, Gui.DIM)
            var bat: bool = c[1] == "TOP 3 BATTERS"
            g.label(Rect2(c[0] + 220, y + 14, 154, 30), ("%d%s (%d)" % [e[0], "*" if e[5] else "", e[1]]) if bat else ("%d / %d" % [e[0], e[1]]), 22, Color.WHITE, 2)
            g.label(Rect2(c[0] + 220, y + 46, 154, 22), ("SR %s" % e[4]) if bat else ("%s OV · %s" % [e[4], e[5]]), 12, Gui.ORANGE, 2)
    g.button(Rect2(32, 612, 220, 76), "HOME", func(): menu_pressed.emit())
    g.button(Rect2(1008, 612, 240, 76), "SCORECARD", func(): scorecard_pressed.emit(), true)
