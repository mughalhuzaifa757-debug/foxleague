extends Control
## Menus: main menu, team select (scroll and pick), line-up, match setup, settings.

signal start_match(cfg)
signal resume_match
signal settings_applied

const UI := preload("res://ui_kit.gd")
const Extras := preload("res://extras.gd")
const Gui := preload("res://gui.gd")
var extras: RefCounted

var btn_resume: Button = null
var cfg: Dictionary = {}
var panels: Dictionary = {}
var team_step: int = 0
var picked_team: int = -1
var team_view: Control
var lineup_view: Control
var setup_view: Control
var lineup_msg: String = ""
var user_order: Array = []
const SHAPES := ["slim", "medium", "heavy"]
const SWATCHES := [Color(0.94, 0.78, 0.66), Color(0.86, 0.68, 0.54), Color(0.76, 0.58, 0.44), Color(0.66, 0.48, 0.35), Color(0.50, 0.35, 0.25), Color(0.34, 0.23, 0.17)]
var ball_i: int = 0
var ed_look: Dictionary = {"shape": "", "height": 0.0, "skin": -1, "face": {}}
const FaceS := preload("res://face.gd")
var ed_face_lbls: Dictionary = {}
var ed_tabs: Array = []
var ed_height_lbl: Label
var opt_overs: OptionButton
var opt_pitch: OptionButton
var opt_weather: OptionButton
var opt_moon: OptionButton
var lbl_bench: Label
var lbl_device: Label
var lbl_lock: Label
var lbl_rec: Label
var chk_music: CheckButton
var chk_sfx: CheckButton
var chk_shadows: CheckButton
var sld_master: HSlider
var sld_music: HSlider
var opt_preset: OptionButton
var opt_fps: OptionButton
var opt_batcam: OptionButton
var opt_bowlcam: OptionButton
var chk_landing: CheckButton
var chk_pro: CheckButton
var chk_timing: CheckButton
var chk_adv: CheckButton
var settings_return: String = "menu"


func _ready() -> void:
    UI.fit(self)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _build_menu()
    _build_team_select()
    _build_lineup()
    _build_editor()
    _build_setup()
    _build_settings()
    Settings.settings_changed.connect(_on_settings_changed)
    show_panel("menu")


func show_panel(name: String) -> void:
    if name == "menu" and extras != null:
        extras.refresh_home()
    for k in panels.keys():
        panels[k].visible = (k == name)
    if name == "settings":
        _refresh_settings()
    visible = name != ""


func hide_all() -> void:
    for k in panels.keys():
        panels[k].visible = false


func _process(_d: float) -> void:
    if panels.has("menu") and panels["menu"].visible:
        if Settings.bench_active:
            lbl_bench.text = "Checking your phone's speed (a few seconds)..."
        elif Settings.bench_message != "":
            lbl_bench.text = Settings.bench_message
        else:
            lbl_bench.text = "Graphics: %s" % Settings.PRESET_NAMES[Settings.preset]


# ------------------------------------------------------------------ menu

func _build_menu() -> void:
    extras = Extras.new(self)
    extras.build()


func _on_play() -> void:
    team_step = 0
    cfg = {}
    _refresh_team_select()
    show_panel("teams")


func _on_settings_from_menu() -> void:
    settings_return = "menu"
    show_panel("settings")


# ------------------------------------------------------------------ team select

func _screen(id: String) -> Control:
    var g := Gui.new("bg_menu")
    add_child(g)
    panels[id] = g
    g.visible = false
    return g


func _logo_at(g, id: String, r: Rect2) -> void:
    var t := TextureRect.new()
    t.texture = Assets.logo(id)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    g.stage.add_child(t)
    t.position = r.position
    t.size = r.size


func _build_team_select() -> void:
    team_view = _screen("teams")


func _refresh_team_select() -> void:
    picked_team = -1
    _draw_teams()


func _best(t: Dictionary) -> Array:
    var sq: Array = Data.squads[t["id"]]
    var bowlers: Array = Data.bowlers_of(sq)
    bowlers.sort_custom(func(a, b): return float(a["bowl"]) > float(b["bowl"]))
    return [String(Data.auto_order(sq)[0]["name"]), String(bowlers[0]["name"])]


func _draw_teams() -> void:
    var g = team_view
    g.clear()
    g.header("CHOOSE YOUR TEAM" if team_step == 0 else "CHOOSE YOUR OPPONENT", _on_team_back)
    for i in Data.TEAMS.size():
        var t: Dictionary = Data.TEAMS[i]
        var y: float = 108.0 + 82.0 * i
        var mine: bool = team_step == 1 and i == int(cfg["user_team"])
        var b: Button = g.button(Rect2(32, y, 800, 74), "", func(): _pick_team.call_deferred(i), picked_team == i)
        b.disabled = mine
        _logo_at(g, String(t["id"]), Rect2(52, y + 11, 52, 52))
        g.label(Rect2(124, y, 420, 74), String(t["name"]).to_upper(), 24, Gui.DIM if mine else Color.WHITE)
        g.panel(Rect2(552, y + 30, 14, 14), t["c1"], 3, Gui.EDGE)
        g.panel(Rect2(570, y + 30, 14, 14), t["c2"], 3, Gui.EDGE)
        if mine:
            g.label(Rect2(600, y, 130, 74), "YOUR TEAM", 13, Gui.ORANGE, 2)
        g.label(Rect2(740, y, 70, 74), str(int(t["rating"])), 30, Color.WHITE if picked_team == i else Gui.ORANGE, 2)
    g.panel(Rect2(856, 108, 392, 488), Gui.PANEL, 16, Gui.ORANGE if picked_team >= 0 else Gui.EDGE)
    if picked_team >= 0:
        var t2: Dictionary = Data.TEAMS[picked_team]
        var best: Array = _best(t2)
        _logo_at(g, String(t2["id"]), Rect2(977, 134, 150, 150))
        g.label(Rect2(856, 298, 392, 44), String(t2["name"]).to_upper(), 34, Color.WHITE, 1)
        g.label(Rect2(856, 342, 392, 24), "TEAM RATING %d" % int(t2["rating"]), 14, Gui.ORANGE, 1)
        for k in 2:
            var y2: float = 396.0 + 92.0 * k
            g.panel(Rect2(880, y2, 344, 80), Gui.ROW, 10)
            g.label(Rect2(898, y2 + 10, 310, 22), ["BEST BATTER", "BEST BOWLER"][k], 12, Gui.DIM)
            g.label(Rect2(898, y2 + 36, 310, 32), best[k], 22)
    else:
        g.icon(Rect2(992, 220, 120, 120), "ic_team", Gui.ORANGE)
        g.label(Rect2(856, 372, 392, 30), "TAP A TEAM", 20, Gui.DIM, 1)
    var go: Button = g.button(Rect2(856, 612, 392, 76), "SELECT", _on_team_next, picked_team >= 0, 22)
    go.disabled = picked_team < 0
    if picked_team < 0:
        go.add_theme_color_override("font_disabled_color", Gui.DIM)


func _pick_team(i: int) -> void:
    picked_team = i
    _draw_teams()


func _on_team_back() -> void:
    if team_step == 1:
        team_step = 0
        _refresh_team_select()
    else:
        show_panel("menu")


func _on_team_next() -> void:
    if picked_team < 0:
        return
    if team_step == 0:
        cfg["user_team"] = picked_team
        team_step = 1
        _refresh_team_select.call_deferred()
    else:
        cfg["opp_team"] = picked_team
        var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
        user_order = Data.auto_order(Data.squads[tid])
        _refresh_lineup.call_deferred()
        show_panel("lineup")


# ------------------------------------------------------------------ line-up

func _build_lineup() -> void:
    lineup_view = _screen("lineup")


func _role_text(p: Dictionary) -> String:
    var r: String = String(p["role"])
    if r == "bat":
        return "Batter"
    if r == "wk":
        return "Keeper"
    if r == "ar":
        return "All-rounder"
    if r == "fast":
        return "Fast bowler"
    return "Spinner"


func _refresh_lineup() -> void:
    var g = lineup_view
    g.clear()
    var tid: int = int(cfg["user_team"])
    g.header("PLAYING XI", func(): _on_lineup_back())
    _logo_at(g, String(Data.TEAMS[tid]["id"]), Rect2(1196, 34, 52, 52))
    g.label(Rect2(700, 32, 484, 56), String(Data.TEAMS[tid]["name"]).to_upper(), 20, Gui.DIM, 2)
    g.panel(Rect2(32, 100, 1216, 524))
    for c in [[52, 60, "#"], [100, 330, "BATTING ORDER"], [556, 60, "BAT"], [636, 60, "BOWL"], [724, 200, "BOWLING TYPE"]]:
        g.label(Rect2(c[0], 106, c[1], 28), c[2], 12, Gui.ORANGE)
    for i in user_order.size():
        var p: Dictionary = user_order[i]
        var y: float = 136.0 + 44.0 * i
        g.panel(Rect2(40, y, 1200, 41), Gui.ROW, 8, Gui.ORANGE if i < 2 else Gui.EDGE)
        g.label(Rect2(52, y, 40, 41), str(i + 1), 16, Gui.ORANGE if i < 2 else Gui.DIM)
        var nm: String = String(p["name"])
        g.label(Rect2(100, y, 340, 41), nm, 18)
        var tag: String = "CAPTAIN" if p["captain"] else ""
        if String(p["role"]) == "wk":
            tag += ("  ·  " if tag != "" else "") + "KEEPER"
        g.label(Rect2(340, y, 200, 41), tag, 11, Gui.ORANGE, 2)
        var bt: String = String(p["btype"])
        g.label(Rect2(556, y, 60, 41), str(int(p["bat"])), 18)
        g.label(Rect2(636, y, 60, 41), str(int(p["bowl"])) if bt != "" else "-", 18)
        g.label(Rect2(724, y, 250, 41), String(Data.BOWL_TYPES[bt]["label"]) if bt != "" else "-", 14, Gui.DIM, 0, false)
        var up: Button = g.button(Rect2(984, y + 2, 76, 37), "UP", func(): _on_move.call_deferred(i, -1), false, 13)
        up.disabled = i == 0
        var dn: Button = g.button(Rect2(1064, y + 2, 82, 37), "DOWN", func(): _on_move.call_deferred(i, 1), false, 13)
        dn.disabled = i == user_order.size() - 1
        for x in [up, dn]:
            x.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))
        g.button(Rect2(1150, y + 2, 84, 37), "EDIT", _on_edit.bind(i), false, 13)
    g.label(Rect2(32, 626, 500, 20), lineup_msg, 13, Gui.DIM, 0, false)
    g.button(Rect2(32, 648, 220, 56), "AUTO SETUP", func(): _on_auto_order.call_deferred(), false, 16)
    g.button(Rect2(268, 648, 300, 56), "RESET NAMES / LOOKS", func(): _on_reset_team.call_deferred(), false, 16)
    g.button(Rect2(1008, 640, 240, 64), "NEXT", _on_lineup_next, true, 22)


func _on_move(i: int, d: int) -> void:
    var j: int = i + d
    if j < 0 or j >= user_order.size():
        return
    var tmp: Dictionary = user_order[i]
    user_order[i] = user_order[j]
    user_order[j] = tmp
    _refresh_lineup()


func _on_auto_order() -> void:
    var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
    user_order = Data.auto_order(Data.squads[tid])
    _refresh_lineup()


# ------------------------------------------------------------------ player editor

var ed_player: Dictionary = {}
var ed_char: int = 0
var ed_name: LineEdit
var ed_left: OptionButton
var ed_keeper: CheckButton
var ed_captain: CheckButton
var ed_btype: OptionButton
const BT_KEYS := ["", "fast", "medfast", "offspin", "legspin", "lafast", "lamed", "lao", "lawrist"]
const BT_NAMES := ["Does not bowl", "Right-arm fast", "Right-arm fast-medium", "Right-arm off spin", "Right-arm leg spin", "Left-arm fast", "Left-arm fast-medium", "Left-arm orthodox spin", "Left-arm wrist spin"]
var ed_info: Label
var ed_msg: Label
var ed_preview: Control = null
var ed_btns: Dictionary = {}


## The drop-downs and ticks below hold the choices; they are not shown. The buttons on screen set them.
func _hidden(c: Control) -> Control:
    c.visible = false
    add_child(c)
    return c


func _build_editor() -> void:
    var g = _screen("editor")
    ed_left = _hidden(OptionButton.new())
    ed_left.add_item("Right-handed")
    ed_left.add_item("Left-handed")
    ed_btype = _hidden(OptionButton.new())
    for n in BT_NAMES:
        ed_btype.add_item(n)
    ed_keeper = _hidden(CheckButton.new())
    ed_keeper.toggled.connect(_on_keeper_toggled)
    ed_captain = _hidden(CheckButton.new())
    g.header("EDIT PLAYER", _on_edit_cancel)
    g.panel(Rect2(32, 108, 340, 488))
    var ps = load("res://preview.gd")
    if ps != null and (ps as GDScript).can_instantiate():
        ed_preview = ps.new()
        g.stage.add_child(ed_preview)
        ed_preview.position = Vector2(52, 120)
        ed_preview.size = Vector2(300, 400)
    g.button(Rect2(48, 528, 148, 52), "‹ LOOK", _on_look.bind(-1), false, 15)
    g.button(Rect2(208, 528, 148, 52), "LOOK ›", _on_look.bind(1), false, 15)
    ed_info = g.label(Rect2(32, 604, 340, 48), "", 13, Gui.DIM, 1, false)
    g.panel(Rect2(392, 108, 856, 488))
    for k in 3:
        ed_btns["tab%d" % k] = g.button(Rect2(392 + 148 * k, 620, 140, 68), ["DETAILS", "BODY", "FACE"][k], _show_tab.bind(k), false, 16)
    var mark: int = g.stage.get_child_count()
    g.label(Rect2(416, 122, 200, 22), "NAME", 13, Gui.ORANGE)
    ed_name = LineEdit.new()
    ed_name.max_length = 22
    ed_name.add_theme_font_size_override("font_size", 24)
    ed_name.add_theme_stylebox_override("normal", Gui.box(Gui.ROW, 10))
    ed_name.add_theme_stylebox_override("focus", Gui.box(Color(0, 0, 0, 0), 10, Gui.ORANGE, 2))
    g.stage.add_child(ed_name)
    ed_name.position = Vector2(416, 148)
    ed_name.size = Vector2(440, 52)
    g.label(Rect2(416, 214, 200, 22), "BATTING", 13, Gui.ORANGE)
    for k in 2:
        ed_btns["hand%d" % k] = g.button(Rect2(416 + 208 * k, 240, 198, 50), ["RIGHT HAND", "LEFT HAND"][k], func():
            ed_left.select(k)
            _on_hand_changed(k)
            _sync_editor(), false, 15)
    g.label(Rect2(848, 214, 200, 22), "ROLE", 13, Gui.ORANGE)
    ed_btns["keeper"] = g.button(Rect2(848, 240, 184, 50), "WICKETKEEPER", func():
        ed_keeper.button_pressed = not ed_keeper.button_pressed
        _sync_editor(), false, 15)
    ed_btns["captain"] = g.button(Rect2(1042, 240, 184, 50), "CAPTAIN", func():
        ed_captain.button_pressed = not ed_captain.button_pressed
        _sync_editor(), false, 15)
    g.label(Rect2(416, 306, 300, 22), "BOWLING", 13, Gui.ORANGE)
    for k in BT_NAMES.size():
        ed_btns["bt%d" % k] = g.button(Rect2(416 + 272 * (k % 3), 332 + 62 * (k / 3), 262, 52), String(BT_NAMES[k]).to_upper(), func():
            ed_btype.select(k)
            _sync_editor(), false, 13)
    g.label(Rect2(416, 528, 810, 22), "A wicketkeeper cannot bowl.", 13, Gui.DIM, 0, false)
    ed_tabs = [g.stage.get_children().slice(mark), []]
    mark = g.stage.get_child_count()
    g.label(Rect2(416, 128, 300, 22), "HEIGHT", 13, Gui.ORANGE)
    g.button(Rect2(416, 154, 90, 56), "−", _on_height.bind(-0.02), false, 26)
    ed_height_lbl = g.label(Rect2(516, 154, 180, 56), "", 24, Color.WHITE, 1)
    g.button(Rect2(706, 154, 90, 56), "+", _on_height.bind(0.02), false, 26)
    g.label(Rect2(416, 240, 300, 22), "BODY SHAPE", 13, Gui.ORANGE)
    for k in SHAPES.size():
        ed_btns["shape%d" % k] = g.button(Rect2(416 + 272 * k, 266, 262, 56), String(SHAPES[k]).to_upper(), _on_shape.bind(String(SHAPES[k])), false, 15)
    g.label(Rect2(416, 352, 300, 22), "SKIN", 13, Gui.ORANGE)
    for k in SWATCHES.size():
        var sw: Button = g.button(Rect2(416 + 136 * k, 378, 120, 62), "", _on_skin.bind(k), false, 15)
        ed_btns["skin%d" % k] = sw
    g.button(Rect2(416, 476, 300, 52), "USE THE PRESET LOOK", _on_look_preset, false, 14)
    g.label(Rect2(736, 476, 490, 52), "Hair, eyes, beard, nose and ears are on the FACE tab.", 13, Gui.DIM, 0, false)
    ed_tabs[1] = g.stage.get_children().slice(mark)
    mark = g.stage.get_child_count()
    var row: int = 0
    for key in FaceS.OPTIONS:
        var x: float = 416.0 + 414.0 * (row % 2)
        var y: float = 122.0 + 86.0 * (row / 2)
        g.label(Rect2(x, y, 300, 22), String(FaceS.LABELS[key]), 13, Gui.ORANGE)
        g.button(Rect2(x, y + 24, 64, 52), "‹", _on_face.bind(key, -1), false, 24)
        ed_face_lbls[key] = g.label(Rect2(x + 70, y + 24, 256, 52), "", 18, Color.WHITE, 1)
        g.button(Rect2(x + 332, y + 24, 64, 52), "›", _on_face.bind(key, 1), false, 24)
        row += 1
    ed_tabs.append(g.stage.get_children().slice(mark))
    ed_msg = g.label(Rect2(416, 556, 810, 28), "", 15, Gui.ORANGE)
    g.button(Rect2(838, 620, 160, 68), "CANCEL", _on_edit_cancel, false, 18)
    g.button(Rect2(1008, 620, 240, 68), "SAVE", _on_edit_save, true, 22)


func _on_face(key: String, d: int) -> void:
    var shown: Dictionary = _shown_look()["face"]
    var chosen: Dictionary = (ed_look["face"] as Dictionary).duplicate()
    chosen[key] = posmod(int(shown[key]) + d, (FaceS.OPTIONS[key] as Array).size())
    ed_look["face"] = chosen
    _refresh_look()


func _show_tab(t: int) -> void:
    if ed_preview != null and ed_preview.has_method("zoom_face"):
        ed_preview.zoom_face(t == 2)
    for k in 3:
        for c in ed_tabs[k]:
            (c as Control).visible = k == t
        _lit(ed_btns["tab%d" % k], k == t)


## The look as it will be saved, with the preset's values where nothing was chosen.
func _shown_look() -> Dictionary:
    var c: Dictionary = Assets.char_info[ed_char] if ed_char < Assets.char_info.size() else {}
    return {
        "shape": ed_look["shape"] if ed_look["shape"] != "" else String(c.get("build", "medium")),
        "height": ed_look["height"] if ed_look["height"] > 0.0 else float(c.get("height", 1.75)),
        "skin": ed_look["skin"] if ed_look["skin"] >= 0 else int(c.get("skinTone", 3)),
        "face": FaceS.face_of(clampi(ed_char, 0, maxi(Assets.char_info.size() - 1, 0)), ed_look["face"]),
    }


func _on_height(d: float) -> void:
    ed_look["height"] = clampf(float(_shown_look()["height"]) + d, 1.62, 1.98)
    _refresh_look()


func _on_shape(v: String) -> void:
    ed_look["shape"] = v
    _refresh_look()


func _on_skin(v: int) -> void:
    ed_look["skin"] = v
    _refresh_look()


func _on_look_preset() -> void:
    ed_look = {"shape": "", "height": 0.0, "skin": -1, "face": {}}
    _refresh_look()


func _lit(b: Button, on: bool) -> void:
    var fill := Gui.box(Gui.ORANGE if on else Gui.ROW, 12, Color(1, 1, 1, 0.75) if on else Gui.EDGE, 2 if on else 1)
    for k in ["normal", "hover", "disabled"]:
        b.add_theme_stylebox_override(k, fill)


func _sync_editor() -> void:
    for k in 2:
        _lit(ed_btns["hand%d" % k], ed_left.selected == k)
    _lit(ed_btns["keeper"], ed_keeper.button_pressed)
    _lit(ed_btns["captain"], ed_captain.button_pressed)
    for k in BT_NAMES.size():
        var b: Button = ed_btns["bt%d" % k]
        _lit(b, ed_btype.selected == k)
        b.disabled = ed_keeper.button_pressed and k > 0
        b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3) if k > 0 else Color.WHITE)


func _on_edit(i: int) -> void:
    ed_player = user_order[i]
    ed_char = int(ed_player["char"])
    ed_look = Data.look_of(ed_player)
    ed_name.text = String(ed_player["name"])
    ed_left.select(1 if bool(ed_player["left"]) else 0)
    ed_msg.text = ""
    ed_keeper.set_pressed_no_signal(String(ed_player["role"]) == "wk")
    ed_captain.set_pressed_no_signal(bool(ed_player["captain"]))
    ed_btype.select(maxi(BT_KEYS.find(String(ed_player["btype"])), 0))
    _sync_editor()
    show_panel("editor")
    _show_tab(0)
    _refresh_look()


func _on_keeper_toggled(on: bool) -> void:
    if on:
        ed_btype.select(0)


func _on_hand_changed(_i: int) -> void:
    _refresh_look()


func _on_look(d: int) -> void:
    ed_char = posmod(ed_char + d, 50)
    _refresh_look()


func _refresh_look() -> void:
    var look: Dictionary = _shown_look()
    ed_info.text = "Look %d of 50\n%s build, %.2f m tall" % [ed_char + 1, String(look["shape"]).capitalize(), float(look["height"])]
    ed_height_lbl.text = "%.2f m" % float(look["height"])
    for key in ed_face_lbls:
        (ed_face_lbls[key] as Label).text = String(FaceS.OPTIONS[key][int(look["face"][key])])
    for k in SHAPES.size():
        _lit(ed_btns["shape%d" % k], look["shape"] == SHAPES[k])
    for k in SWATCHES.size():
        var on: bool = int(look["skin"]) == k
        var fill := Gui.box(SWATCHES[k], 12, Gui.ORANGE if on else Gui.EDGE, 5 if on else 1)
        for st_name in ["normal", "hover", "pressed"]:
            (ed_btns["skin%d" % k] as Button).add_theme_stylebox_override(st_name, fill)
    if ed_preview != null:
        var t: Dictionary = Data.TEAMS[int(cfg["user_team"])]
        ed_preview.show_player(ed_char, t["c1"], t["c2"], ed_left.selected == 1, look)


func _on_edit_cancel() -> void:
    show_panel("lineup")


func _on_edit_save() -> void:
    var nm: String = ed_name.text.strip_edges()
    if nm.length() < 2:
        ed_msg.text = "Please type a name (at least 2 letters)."
        return
    var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
    if Data.name_taken(tid, nm, ed_player):
        ed_msg.text = "Another player in your team already has that name."
        return
    var squad: Array = Data.squads[tid]
    var new_bt: String = BT_KEYS[ed_btype.selected]
    var is_keeper: bool = ed_keeper.button_pressed
    if is_keeper:
        new_bt = ""
        for q in squad:
            if q != ed_player and String(q["role"]) == "wk":
                q["role"] = "bat"
    if ed_captain.button_pressed:
        for q in squad:
            q["captain"] = false
    elif bool(ed_player["captain"]):
        ed_msg.text = "A team needs a captain. Tick Captain on another player to change it."
        return
    ed_player["captain"] = ed_captain.button_pressed
    ed_player["btype"] = new_bt
    if new_bt != "" and float(ed_player["bowl"]) < 50.0:
        ed_player["bowl"] = 50.0
    ed_player["role"] = _derive_role(ed_player, is_keeper)
    ed_player["name"] = nm
    ed_player["char"] = ed_char
    for key in ["shape", "height", "skin", "face"]:
        ed_player[key] = ed_look[key]
    ed_player["left"] = ed_left.selected == 1
    for q in squad:
        if String(q["role"]) != "wk":
            q["role"] = _derive_role(q, false)
    Data.save_edits()
    _refresh_lineup()
    show_panel("lineup")


func _derive_role(p: Dictionary, keeper: bool) -> String:
    if keeper:
        return "wk"
    var bt: String = String(p["btype"])
    if bt == "":
        return "bat"
    if float(p["bat"]) >= 55.0:
        return "ar"
    if bt == "fast" or bt == "medfast" or bt == "lafast" or bt == "lamed":
        return "fast"
    return "spin"


func _on_reset_team() -> void:
    var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
    Data.reset_team(tid)
    user_order = Data.auto_order(Data.squads[tid])
    _refresh_lineup()


# ------------------------------------------------------------------ match setup

func _choice(count: int, selected: int) -> OptionButton:
    var o := OptionButton.new()
    for i in count:
        o.add_item(str(i))
    o.select(clampi(selected, 0, count - 1))
    _hidden(o)
    return o


func _build_setup() -> void:
    setup_view = _screen("setup")
    opt_overs = _choice(Data.OVER_CHOICES.size(), Settings.overs_i)
    opt_pitch = _choice(Data.PITCHES.size(), Settings.pitch_i)
    opt_weather = _choice(Data.WEATHERS.size(), Settings.weather_i)
    opt_moon = _choice(Data.MOON_PHASES.size(), 1)


func _refresh_setup() -> void:
    _draw_setup()


func _set_choice(o: OptionButton, i: int) -> void:
    o.select(i)
    _draw_setup.call_deferred()


func _options(g, opt: OptionButton, names: Array, y: float, x: float = 56.0, width: float = 1168.0, h: float = 56.0) -> void:
    var w: float = (width - 10.0 * (names.size() - 1)) / names.size()
    for i in names.size():
        g.button(Rect2(x + i * (w + 10.0), y, w, h), String(names[i]).to_upper(), func(): _set_choice(opt, i), opt.selected == i, 16)


func _draw_setup() -> void:
    var g = setup_view
    g.clear()
    g.header("MATCH SETUP", _on_setup_back)
    if cfg.has("user_team") and cfg.has("opp_team"):
        g.label(Rect2(700, 32, 548, 56), "%s  v  %s" % [String(Data.TEAMS[int(cfg["user_team"])]["name"]).to_upper(), String(Data.TEAMS[int(cfg["opp_team"])]["name"]).to_upper()], 20, Gui.DIM, 2)
    g.panel(Rect2(32, 104, 1216, 100))
    g.label(Rect2(56, 112, 300, 22), "MATCH LENGTH", 13, Gui.ORANGE)
    _options(g, opt_overs, Data.OVER_CHOICES.map(func(o): return "%d overs" % int(o)), 138.0)
    var p: Dictionary = Data.PITCHES[opt_pitch.selected]
    g.panel(Rect2(32, 216, 1216, 188))
    g.label(Rect2(56, 224, 300, 22), "PITCH", 13, Gui.ORANGE)
    _options(g, opt_pitch, Data.PITCHES.map(func(x): return x["name"]), 250.0)
    g.label(Rect2(56, 318, 1168, 24), p["desc"], 16, Gui.DIM, 0, false)
    var stats: Array = [["PACE", "pace"], ["BOUNCE", "bounce"], ["SEAM", "seam"], ["SPIN", "turn"]]
    for i in stats.size():
        var x: float = 56.0 + 296.0 * i
        var v: float = float(p[stats[i][1]])
        g.label(Rect2(x, 352, 160, 20), stats[i][0], 12, Gui.DIM)
        g.label(Rect2(x + 180, 352, 90, 20), "%d%%" % int(roundf(v * 100.0)), 14, Color.WHITE, 2)
        g.panel(Rect2(x, 380, 270, 8), Color(1, 1, 1, 0.14), 4, Color(0, 0, 0, 0))
        g.panel(Rect2(x, 380, maxf(8.0, 270.0 * minf(v / 1.25, 1.0)), 8), Gui.ORANGE, 4, Color(0, 0, 0, 0))
    var w: Dictionary = Data.WEATHERS[opt_weather.selected]
    var wt := ""
    if w["id"] == "sunny":
        wt = "Bright sun that moves across the sky during the match. Less swing."
    elif w["id"] == "cloudy":
        wt = "Overcast. The ball swings a lot for fast bowlers."
    elif w["id"] == "rainy":
        wt = "Rain and clouds. Wet outfield is slower, ball swings and skids."
    else:
        wt = "Floodlights are on, with a moon in the sky. Dew can make the ball skid later."
    g.panel(Rect2(32, 416, 1216, 188))
    g.label(Rect2(56, 424, 300, 22), "WEATHER", 13, Gui.ORANGE)
    _options(g, opt_weather, Data.WEATHERS.map(func(x): return x["name"]), 450.0)
    g.label(Rect2(56, 514, 1168, 24), wt, 16, Gui.DIM, 0, false)
    if bool(w["night"]):
        g.label(Rect2(56, 546, 100, 46), "MOON", 13, Gui.ORANGE)
        _options(g, opt_moon, Data.MOON_PHASES, 546.0, 160.0, 620.0, 46.0)
    g.label(Rect2(32, 614, 100, 20), "BALL", 13, Gui.ORANGE)
    for i in Data.BALLS.size():
        g.button(Rect2(32 + 200 * i, 638, 190, 46), String(Data.BALLS[i]["name"]).to_upper(), _on_ball.bind(i), ball_i == i, 15)
    g.label(Rect2(32, 690, 1216, 22), String(Data.BALLS[ball_i]["desc"]), 13, Gui.DIM, 0, false)
    g.button(Rect2(928, 624, 320, 62), "GO TO THE TOSS", _on_go_toss, true, 22)


func _on_ball(i: int) -> void:
    ball_i = i
    _draw_setup.call_deferred()


func _on_go_toss() -> void:
    Settings.overs_i = opt_overs.selected
    Settings.pitch_i = opt_pitch.selected
    Settings.weather_i = opt_weather.selected
    Settings.save()
    cfg["overs"] = int(Data.OVER_CHOICES[opt_overs.selected])
    cfg["pitch"] = Data.PITCHES[opt_pitch.selected]
    cfg["weather"] = Data.WEATHERS[opt_weather.selected]
    cfg["moon"] = opt_moon.selected
    cfg["ball"] = ball_i
    cfg["user_order"] = user_order.duplicate()
    var oid: String = Data.TEAMS[int(cfg["opp_team"])]["id"]
    cfg["opp_order"] = Data.auto_order(Data.squads[oid])
    hide_all()
    start_match.emit(cfg)


# ------------------------------------------------------------------ settings

func _build_settings() -> void:
    var g = preload("res://gui.gd").new("bg_menu")
    add_child(g)
    panels["settings"] = g
    g.visible = false
    g.header("SETTINGS", _on_settings_back)
    var cols: Array = []
    for e in [[32, 600, "AUDIO & VISUALS"], [656, 592, "CONTROLS, CAMERA & SUPPORT"]]:
        g.panel(Rect2(e[0], 112, e[1], 484))
        g.label(Rect2(e[0] + 24, 126, e[1] - 48, 24), e[2], 13, g.ORANGE)
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        g.stage.add_child(scroll)
        scroll.position = Vector2(e[0] + 24, 162)
        scroll.size = Vector2(e[1] - 40, 420)
        var v := VBoxContainer.new()
        v.custom_minimum_size = Vector2(e[1] - 56, 0)
        v.add_theme_constant_override("separation", 12)
        scroll.add_child(v)
        cols.append(v)
    var left: VBoxContainer = cols[0]
    var right: VBoxContainer = cols[1]
    chk_sfx = CheckButton.new()
    chk_sfx.toggled.connect(_on_sfx)
    UI.row(left, "Sound FX", chk_sfx)
    sld_master = HSlider.new()
    sld_master.max_value = 1.0
    sld_master.step = 0.05
    sld_master.custom_minimum_size = Vector2(260, 30)
    sld_master.value_changed.connect(_on_master)
    UI.row(left, "Game volume", sld_master)
    chk_music = CheckButton.new()
    chk_music.toggled.connect(_on_music)
    UI.row(left, "Music", chk_music)
    sld_music = HSlider.new()
    sld_music.max_value = 1.0
    sld_music.step = 0.05
    sld_music.custom_minimum_size = Vector2(260, 30)
    sld_music.value_changed.connect(_on_musicvol)
    UI.row(left, "Music volume", sld_music)
    opt_preset = OptionButton.new()
    for n in Settings.PRESET_NAMES:
        opt_preset.add_item(n)
    opt_preset.item_selected.connect(_on_preset)
    UI.row(left, "Graphics", opt_preset)
    chk_shadows = CheckButton.new()
    chk_shadows.toggled.connect(_on_shadows)
    UI.row(left, "Shadows", chk_shadows)
    opt_fps = OptionButton.new()
    opt_fps.add_item("30 FPS")
    opt_fps.add_item("60 FPS")
    opt_fps.item_selected.connect(_on_fps)
    UI.row(left, "Frame rate", opt_fps)
    lbl_lock = UI.wrap_label("", 16, 520.0)
    left.add_child(lbl_lock)
    lbl_rec = UI.wrap_label("", 16, 520.0)
    left.add_child(lbl_rec)

    opt_batcam = OptionButton.new()
    opt_bowlcam = OptionButton.new()
    for n in Settings.CAM_NAMES:
        opt_batcam.add_item(n)
        opt_bowlcam.add_item(n)
    opt_batcam.item_selected.connect(_on_batcam)
    opt_bowlcam.item_selected.connect(_on_bowlcam)
    UI.row(right, "Batting camera", opt_batcam, 190.0)
    UI.row(right, "Bowling camera", opt_bowlcam, 190.0)
    chk_landing = CheckButton.new()
    chk_landing.text = "Show where the ball will land"
    chk_landing.toggled.connect(_on_landing_toggled)
    right.add_child(chk_landing)
    chk_timing = CheckButton.new()
    chk_timing.text = "Batting timing bar"
    chk_timing.toggled.connect(_on_timing_toggled)
    right.add_child(chk_timing)
    chk_adv = CheckButton.new()
    chk_adv.text = "ADVANCE, STANCE and LEAVE buttons"
    chk_adv.toggled.connect(_on_adv_toggled)
    right.add_child(chk_adv)
    chk_pro = CheckButton.new()
    chk_pro.text = "Direction pad + HIT button"
    chk_pro.toggled.connect(_on_pro_toggled)
    right.add_child(chk_pro)
    for t in ["Left-hand controls", "Language: Urdu / Hindi"]:
        right.add_child(UI.button(t + "  (coming soon)", func(): extras.open_soon("settings"), 500.0, 52.0))
    right.add_child(UI.button("Report a bug", func(): extras.open_bug(), 500.0, 56.0))
    lbl_device = UI.wrap_label("", 16, 500.0)
    right.add_child(lbl_device)
    g.panel(Rect2(32, 616, 1216, 72))
    g.label(Rect2(56, 616, 680, 72), "FOX LEAGUE T20  ·  APK BUILD %d" % Settings.BUILD_NO, 14, g.DIM)
    g.button(Rect2(820, 624, 280, 56), "USE RECOMMENDED", _on_recommended)
    g.button(Rect2(1116, 624, 120, 56), "SAVE", _on_settings_back, true)


func _on_settings_back() -> void:
    settings_applied.emit()
    if settings_return == "pause":
        hide_all()
        visible = false
        settings_closed.emit()
    else:
        show_panel("menu")


signal settings_closed


func open_settings_from_pause() -> void:
    settings_return = "pause"
    visible = true
    show_panel("settings")


func _on_settings_changed() -> void:
    if panels.has("settings") and panels["settings"].visible:
        _refresh_settings()
    settings_applied.emit()


func _refresh_settings() -> void:
    chk_music.set_pressed_no_signal(Settings.music_on)
    chk_sfx.set_pressed_no_signal(Settings.sfx_on)
    sld_master.set_value_no_signal(Settings.master_volume)
    sld_music.set_value_no_signal(Settings.music_volume)
    opt_preset.select(Settings.preset)
    for i in 3:
        opt_preset.set_item_disabled(i, i > Settings.max_preset)
    chk_shadows.set_pressed_no_signal(Settings.shadows)
    chk_shadows.disabled = Settings.preset == 0
    opt_fps.select(0 if Settings.fps_cap == 30 else 1)
    opt_fps.set_item_disabled(1, Settings.max_preset == 0)
    opt_batcam.select(Settings.bat_cam)
    opt_bowlcam.select(Settings.bowl_cam)
    chk_landing.set_pressed_no_signal(Settings.show_landing)
    chk_timing.set_pressed_no_signal(Settings.timing_bar)
    chk_pro.set_pressed_no_signal(Settings.pro_controls)
    chk_adv.set_pressed_no_signal(Settings.adv_buttons)
    if Settings.max_preset < 2:
        lbl_lock.text = "Higher graphics options are locked because this phone cannot run them smoothly."
    else:
        lbl_lock.text = "All graphics options are available on this phone."
    lbl_rec.text = "Recommended for this phone: %s graphics." % Settings.PRESET_NAMES[Settings.recommended]
    lbl_device.text = Settings.device_text


func _on_lineup_back() -> void:
    team_step = 1
    show_panel("teams")


func _on_lineup_next() -> void:
    var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
    var keepers: int = 0
    var caps: int = 0
    var bowlers: int = 0
    var spinners: int = 0
    for p in Data.squads[tid]:
        if String(p["role"]) == "wk":
            keepers += 1
        if bool(p["captain"]):
            caps += 1
        if String(p["btype"]) != "":
            bowlers += 1
            if Data.BOWL_TYPES[String(p["btype"])]["spin"]:
                spinners += 1
    var msg := ""
    if keepers != 1:
        msg = "Your team needs exactly one wicketkeeper."
    elif caps != 1:
        msg = "Your team needs exactly one captain."
    elif bowlers < 5:
        msg = "You need at least 5 players who can bowl (you have %d)." % bowlers
    if msg != "":
        lineup_msg = msg
        _refresh_lineup()
        return
    lineup_msg = ""
    _refresh_setup()
    show_panel("setup")


func _on_setup_back() -> void:
    show_panel("lineup")


func _on_music(v: bool) -> void:
    Settings.music_on = v
    Settings.save()


func _on_sfx(v: bool) -> void:
    Settings.sfx_on = v
    Settings.save()


func _on_master(v: float) -> void:
    Settings.master_volume = v
    Settings.save()
    settings_applied.emit()


func _on_musicvol(v: float) -> void:
    Settings.music_volume = v
    Settings.save()


func _on_timing_toggled(on: bool) -> void:
    Settings.timing_bar = on
    Settings.save()


func _on_adv_toggled(on: bool) -> void:
    Settings.adv_buttons = on
    Settings.save()


func _on_pro_toggled(on: bool) -> void:
    Settings.pro_controls = on
    Settings.save()


func _on_landing_toggled(on: bool) -> void:
    Settings.show_landing = on
    Settings.save()


func _on_batcam(i: int) -> void:
    Settings.bat_cam = i
    Settings.save()


func _on_bowlcam(i: int) -> void:
    Settings.bowl_cam = i
    Settings.save()


func _on_preset(i: int) -> void:
    Settings.set_preset(i)


func _on_shadows(v: bool) -> void:
    Settings.set_shadows(v)


func _on_fps(i: int) -> void:
    Settings.set_fps(30 if i == 0 else 60)


func _on_recommended() -> void:
    Settings.use_recommended()
