extends Control
## Menus: main menu, team select (scroll and pick), line-up, match setup, settings.

signal start_match(cfg)
signal resume_match
signal settings_applied

const UI := preload("res://ui_kit.gd")

var btn_resume: Button = null
var cfg: Dictionary = {}
var panels: Dictionary = {}
var team_step: int = 0
var picked_team: int = 0
var card_group := ButtonGroup.new()
var lbl_team_title: Label
var team_cards: Array = []
var btn_team_next: Button
var lineup_box: VBoxContainer
var lbl_lineup_msg: Label
var user_order: Array = []
var opt_overs: OptionButton
var opt_pitch: OptionButton
var opt_weather: OptionButton
var opt_moon: OptionButton
var lbl_pitch_desc: Label
var lbl_weather_desc: Label
var lbl_setup_title: Label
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
var moon_row: Control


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
    if name == "menu" and btn_resume != null:
        btn_resume.visible = FileAccess.file_exists("user://match_save.dat")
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
    var d: Dictionary = UI.make_panel(self, 600.0)
    panels["menu"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label("FOX League", 46, UI.ACCENT))
    box.add_child(UI.label("Build 2 - full T20 match   (APK build %d)" % Settings.BUILD_NO, 22))
    lbl_bench = UI.wrap_label("", 20, 540.0)
    box.add_child(lbl_bench)
    btn_resume = UI.button("Resume match", func(): resume_match.emit(), 540.0, 66.0)
    btn_resume.visible = false
    box.add_child(btn_resume)
    box.add_child(UI.button("Play match", _on_play, 540.0, 66.0))
    box.add_child(UI.button("Settings", _on_settings_from_menu, 540.0, 66.0))
    if not Assets.ok:
        box.add_child(UI.wrap_label("Warning: the character packs did not load, so simple shapes will be used.", 20, 540.0))


func _on_play() -> void:
    team_step = 0
    cfg = {}
    _refresh_team_select()
    show_panel("teams")


func _on_settings_from_menu() -> void:
    settings_return = "menu"
    show_panel("settings")


# ------------------------------------------------------------------ team select

var teams_scroll: ScrollContainer = null
var press_pos := Vector2.ZERO
var press_scroll: int = 0


## Cards ignore the mouse so a finger drag scrolls the list. A short tap picks the card under the finger.
var drag_vel: float = 0.0
var drag_on: bool = false


func _on_teams_input(ev: InputEvent, scroll: ScrollContainer) -> void:
    if ev is InputEventMouseMotion and drag_on:
        var dx: float = (ev as InputEventMouseMotion).relative.x
        scroll.scroll_horizontal = int(scroll.scroll_horizontal - dx)
        drag_vel = lerpf(drag_vel, dx, 0.5)
    elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
        if ev.pressed:
            press_pos = ev.position
            press_scroll = scroll.scroll_horizontal
            drag_on = true
            drag_vel = 0.0
        else:
            drag_on = false
            if (ev.position - press_pos).length() < 22.0 and absi(scroll.scroll_horizontal - press_scroll) < 8:
                for i in team_cards.size():
                    var c: Control = team_cards[i]
                    var r := Rect2(c.global_position, c.size)
                    if r.has_point(scroll.get_global_transform() * ev.position):
                        (team_cards[i] as Button).button_pressed = true
                        break
            elif absf(drag_vel) > 2.0:
                var tw := create_tween()
                tw.tween_property(scroll, "scroll_horizontal", int(scroll.scroll_horizontal - drag_vel * 14.0), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _nudge_teams(dir: int) -> void:
    var tw := create_tween()
    tw.tween_property(teams_scroll, "scroll_horizontal", int(teams_scroll.scroll_horizontal + dir * 500), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build_team_select() -> void:
    var d: Dictionary = UI.make_panel(self, 1200.0, true)
    panels["teams"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_theme_constant_override("separation", 6)
    lbl_team_title = UI.label("Choose your team", 36, UI.ACCENT)
    box.add_child(lbl_team_title)
    var head_p := _lp_panel(Color(0.1, 0.5, 0.85))
    var hh := HBoxContainer.new()
    hh.add_theme_constant_override("separation", 10)
    hh.add_child(_lp_cell("#", 50, Color(1, 1, 1), 20))
    hh.add_child(_lp_cell("", 56, Color(1, 1, 1), 20))
    hh.add_child(_lp_cell("Team", 0, Color(1, 1, 1), 20))
    hh.add_child(_lp_cell("Rating", 110, Color(1, 1, 1), 20, true))
    hh.add_child(_lp_cell("Best batter", 300, Color(1, 1, 1), 20))
    hh.add_child(_lp_cell("Best bowler", 300, Color(1, 1, 1), 20))
    head_p.add_child(hh)
    box.add_child(head_p)
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 4)
    list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(list)
    for i in Data.TEAMS.size():
        var t: Dictionary = Data.TEAMS[i]
        var card := Button.new()
        card.toggle_mode = true
        card.button_group = card_group
        card.custom_minimum_size = Vector2(0, 62)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.size_flags_vertical = Control.SIZE_EXPAND_FILL
        card.toggled.connect(_on_card_toggled.bind(i))
        var sq: Array = Data.squads[t["id"]]
        var ordr: Array = Data.auto_order(sq)
        var bowlers: Array = Data.bowlers_of(sq)
        bowlers.sort_custom(func(a, b): return float(a["bowl"]) > float(b["bowl"]))
        var r := HBoxContainer.new()
        r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        r.offset_left = 12
        r.offset_right = -12
        r.mouse_filter = Control.MOUSE_FILTER_IGNORE
        r.add_theme_constant_override("separation", 10)
        var c1 := _lp_cell(str(i + 1), 50, Color(0.8, 0.9, 1.0), 26)
        var tr := TextureRect.new()
        tr.texture = Assets.logo(String(t["id"]))
        tr.custom_minimum_size = Vector2(56, 56)
        tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        var c3 := _lp_cell(String(t["name"]), 0, Color(1, 1, 1), 30)
        var c4 := _lp_cell(str(int(t["rating"])), 110, Color(1, 0.85, 0.3), 28, true)
        var c5 := _lp_cell(String(ordr[0]["name"]), 300, Color(0.75, 0.78, 0.85), 20)
        var c6 := _lp_cell(String(bowlers[0]["name"]), 300, Color(0.75, 0.78, 0.85), 20)
        for c in [c1, tr, c3, c4, c5, c6]:
            c.mouse_filter = Control.MOUSE_FILTER_IGNORE
            if c is Label:
                (c as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
            r.add_child(c)
        card.add_child(r)
        list.add_child(card)
        team_cards.append(card)
    var row := UI.hbox(box)
    row.add_child(UI.button("Back", _on_team_back, 200.0))
    btn_team_next = UI.button("Select", _on_team_next, 300.0)
    row.add_child(btn_team_next)


func _refresh_team_select() -> void:
    if team_step == 0:
        lbl_team_title.text = "Choose your team"
    else:
        lbl_team_title.text = "Choose your opponent"
    picked_team = -1
    for i in team_cards.size():
        var c: Button = team_cards[i]
        c.set_pressed_no_signal(false)
        c.disabled = (team_step == 1 and i == int(cfg["user_team"]))
    btn_team_next.disabled = true


func _on_card_toggled(on: bool, i: int) -> void:
    if on:
        picked_team = i
        btn_team_next.disabled = false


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
        _refresh_team_select()
    else:
        cfg["opp_team"] = picked_team
        var tid: String = Data.TEAMS[int(cfg["user_team"])]["id"]
        user_order = Data.auto_order(Data.squads[tid])
        _refresh_lineup()
        show_panel("lineup")


# ------------------------------------------------------------------ line-up

func _build_lineup() -> void:
    var d: Dictionary = UI.make_panel(self, 1500.0, true)
    panels["lineup"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_theme_constant_override("separation", 4)
    box.add_child(UI.label("Playing XI and batting order", 30, UI.ACCENT))
    box.add_child(UI.label("Use Up / Down to change the batting order. Green = openers.", 16, Color(0.75, 0.78, 0.85)))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 120)
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(scroll)
    lineup_box = VBoxContainer.new()
    lineup_box.add_theme_constant_override("separation", 2)
    lineup_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(lineup_box)
    lbl_lineup_msg = UI.wrap_label("", 18, 1300.0)
    box.add_child(lbl_lineup_msg)
    var row := UI.hbox(box)
    row.add_child(UI.button("Back", _on_lineup_back, 160.0, 46.0))
    row.add_child(UI.button("Auto setup", _on_auto_order, 240.0, 46.0))
    row.add_child(UI.button("Reset names/looks", _on_reset_team, 300.0, 46.0))
    row.add_child(UI.button("Next", _on_lineup_next, 240.0, 46.0))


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


func _lp_cell(text: String, w: float, col: Color, size: int = 21, right: bool = false) -> Label:
    var l := UI.label(text, size, col)
    if w > 0.0:
        l.custom_minimum_size = Vector2(w, 0)
    else:
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.clip_text = true
    if right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return l


func _lp_panel(col: Color) -> PanelContainer:
    var p := PanelContainer.new()
    var s := StyleBoxFlat.new()
    s.bg_color = col
    s.content_margin_left = 12
    s.content_margin_right = 8
    s.content_margin_top = 0
    s.content_margin_bottom = 0
    p.add_theme_stylebox_override("panel", s)
    return p


func _refresh_lineup() -> void:
    for c in lineup_box.get_children():
        c.queue_free()
    var white := Color(1, 1, 1)
    var ink := Color(0.08, 0.08, 0.16)
    var head := _lp_panel(Color(0.1, 0.5, 0.85))
    var hh := HBoxContainer.new()
    hh.add_theme_constant_override("separation", 6)
    hh.add_child(_lp_cell("%s Innings (batting order)" % Data.TEAMS[int(cfg["user_team"])]["name"], 0, white, 20))
    hh.add_child(_lp_cell("Bat", 70, white, 18, true))
    hh.add_child(_lp_cell("Bowl", 70, white, 18, true))
    hh.add_child(_lp_cell("Bowling type", 200, white, 18))
    hh.add_child(_lp_cell("", 270, white, 18))
    head.add_child(hh)
    lineup_box.add_child(head)
    for i in user_order.size():
        var p: Dictionary = user_order[i]
        var top2: bool = i < 2
        var bg := Color(0.05, 0.55, 0.3) if top2 else Color(0.97, 0.97, 0.98)
        var fg: Color = white if top2 else ink
        var sub: Color = Color(0.85, 1, 0.9) if top2 else Color(0.4, 0.42, 0.5)
        var pn := _lp_panel(bg)
        var r := HBoxContainer.new()
        r.add_theme_constant_override("separation", 6)
        var nm: String = "%d  %s" % [i + 1, String(p["name"])]
        if p["captain"]:
            nm += " (c)"
        if String(p["role"]) == "wk":
            nm += " †"
        r.add_child(_lp_cell(nm, 0, fg, 20))
        r.add_child(_lp_cell(str(int(p["bat"])), 70, fg, 20, true))
        var bowl_txt: String = str(int(p["bowl"])) if String(p["btype"]) != "" else "-"
        r.add_child(_lp_cell(bowl_txt, 70, fg, 20, true))
        var bt: String = String(p["btype"])
        var bl: String = "-"
        if bt != "":
            bl = String(Data.BOWL_TYPES[bt]["label"])
        r.add_child(_lp_cell(bl, 200, sub, 17))
        var up := UI.button("Up", _on_move.bind(i, -1), 80.0, 32.0)
        up.disabled = i == 0
        r.add_child(up)
        r.add_child(UI.button("Edit", _on_edit.bind(i), 90.0, 32.0))
        var dn := UI.button("Down", _on_move.bind(i, 1), 90.0, 32.0)
        dn.disabled = i == user_order.size() - 1
        r.add_child(dn)
        pn.add_child(r)
        lineup_box.add_child(pn)
        for ch in r.get_children():
            if ch is Button:
                _compact_button(ch as Button)


func _compact_button(b: Button) -> void:
    b.add_theme_font_size_override("font_size", 18)
    for sn in ["normal", "hover", "pressed", "disabled", "focus"]:
        var sb: StyleBox = b.get_theme_stylebox(sn, "Button").duplicate()
        sb.content_margin_top = 1
        sb.content_margin_bottom = 1
        b.add_theme_stylebox_override(sn, sb)


func _cell(text: String, w: float) -> Label:
    var l := UI.label(text, 21)
    l.custom_minimum_size = Vector2(w, 0)
    return l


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


func _build_editor() -> void:
    var d: Dictionary = UI.make_panel(self, 1000.0, true)
    panels["editor"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label("Edit player", 34, UI.ACCENT))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    var h := UI.hbox(scroll, 24)
    h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var left := VBoxContainer.new()
    left.add_theme_constant_override("separation", 10)
    h.add_child(left)
    ed_name = LineEdit.new()
    ed_name.custom_minimum_size = Vector2(420, 52)
    ed_name.max_length = 22
    UI.row(left, "Name", ed_name, 120.0)
    var lr := HBoxContainer.new()
    lr.add_theme_constant_override("separation", 10)
    lr.add_child(UI.button("< Prev", _on_look.bind(-1), 140.0, 52.0))
    lr.add_child(UI.button("Next >", _on_look.bind(1), 140.0, 52.0))
    UI.row(left, "Look", lr, 120.0)
    ed_info = UI.wrap_label("", 20, 560.0)
    left.add_child(ed_info)
    ed_left = OptionButton.new()
    ed_left.add_item("Right-handed")
    ed_left.add_item("Left-handed")
    UI.row(left, "Batting", ed_left, 120.0)
    ed_left.item_selected.connect(_on_hand_changed)
    ed_keeper = CheckButton.new()
    ed_keeper.text = "Wicketkeeper (cannot bowl)"
    ed_keeper.toggled.connect(_on_keeper_toggled)
    left.add_child(ed_keeper)
    ed_captain = CheckButton.new()
    ed_captain.text = "Captain"
    left.add_child(ed_captain)
    ed_btype = OptionButton.new()
    for n in BT_NAMES:
        ed_btype.add_item(n)
    UI.row(left, "Bowling", ed_btype, 120.0)
    ed_msg = UI.wrap_label("", 20, 560.0)
    left.add_child(ed_msg)
    var ps = load("res://preview.gd")
    if ps != null and (ps as GDScript).can_instantiate():
        ed_preview = ps.new()
        h.add_child(ed_preview)
    var row := UI.hbox(box)
    row.add_child(UI.button("Cancel", _on_edit_cancel, 200.0))
    row.add_child(UI.button("Save", _on_edit_save, 240.0))


func _on_edit(i: int) -> void:
    ed_player = user_order[i]
    ed_char = int(ed_player["char"])
    ed_name.text = String(ed_player["name"])
    ed_left.select(1 if bool(ed_player["left"]) else 0)
    ed_msg.text = ""
    ed_keeper.set_pressed_no_signal(String(ed_player["role"]) == "wk")
    ed_captain.set_pressed_no_signal(bool(ed_player["captain"]))
    ed_btype.select(maxi(BT_KEYS.find(String(ed_player["btype"])), 0))
    ed_btype.disabled = ed_keeper.button_pressed
    show_panel("editor")
    _refresh_look()


func _on_keeper_toggled(on: bool) -> void:
    if on:
        ed_btype.select(0)
    ed_btype.disabled = on


func _on_hand_changed(_i: int) -> void:
    _refresh_look()


func _on_look(d: int) -> void:
    ed_char = posmod(ed_char + d, 50)
    _refresh_look()


func _refresh_look() -> void:
    var info := "Look %d of 50" % (ed_char + 1)
    if ed_char < Assets.char_info.size():
        var c: Dictionary = Assets.char_info[ed_char]
        info += "\n%s build, %s skin, %.2f m tall" % [str(c.get("build", "")).capitalize(), str(c.get("skinToneName", "")), float(c.get("height", 1.75))]
    ed_info.text = info
    if ed_preview != null:
        var t: Dictionary = Data.TEAMS[int(cfg["user_team"])]
        ed_preview.show_player(ed_char, t["c1"], t["c2"], ed_left.selected == 1)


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

func _build_setup() -> void:
    var d: Dictionary = UI.make_panel(self, 1000.0, true)
    panels["setup"] = d["panel"]
    var box: VBoxContainer = d["box"]
    lbl_setup_title = UI.label("Match setup", 34, UI.ACCENT)
    box.add_child(lbl_setup_title)
    opt_overs = OptionButton.new()
    for o in Data.OVER_CHOICES:
        opt_overs.add_item("%d overs" % int(o))
    opt_overs.select(clampi(Settings.overs_i, 0, Data.OVER_CHOICES.size() - 1))
    UI.row(box, "Match length", opt_overs)
    opt_pitch = OptionButton.new()
    for p in Data.PITCHES:
        opt_pitch.add_item(String(p["name"]))
    opt_pitch.select(clampi(Settings.pitch_i, 0, Data.PITCHES.size() - 1))
    opt_pitch.item_selected.connect(_on_desc_change)
    UI.row(box, "Pitch", opt_pitch)
    lbl_pitch_desc = UI.wrap_label("", 19, 940.0)
    box.add_child(lbl_pitch_desc)
    opt_weather = OptionButton.new()
    for w in Data.WEATHERS:
        opt_weather.add_item(String(w["name"]))
    opt_weather.select(clampi(Settings.weather_i, 0, Data.WEATHERS.size() - 1))
    opt_weather.item_selected.connect(_on_desc_change)
    UI.row(box, "Weather", opt_weather)
    lbl_weather_desc = UI.wrap_label("", 19, 940.0)
    box.add_child(lbl_weather_desc)
    opt_moon = OptionButton.new()
    for m in Data.MOON_PHASES:
        opt_moon.add_item(String(m))
    opt_moon.select(1)
    var mr := HBoxContainer.new()
    mr.add_theme_constant_override("separation", 12)
    var ml := UI.label("Moon", 22)
    ml.custom_minimum_size = Vector2(240, 0)
    mr.add_child(ml)
    mr.add_child(opt_moon)
    box.add_child(mr)
    moon_row = mr
    var row := UI.hbox(box)
    row.add_child(UI.button("Back", _on_setup_back, 180.0))
    row.add_child(UI.button("Go to the toss", _on_go_toss, 340.0, 64.0))
    UI.scrollify(box, 1, 1)
    _update_desc()


func _refresh_setup() -> void:
    _update_desc()


func _update_desc() -> void:
    var p: Dictionary = Data.PITCHES[opt_pitch.selected]
    lbl_pitch_desc.text = "%s\n%s" % [p["desc"], Data.pitch_rating_text(p)]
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
    lbl_weather_desc.text = wt
    moon_row.visible = bool(w["night"])


func _on_go_toss() -> void:
    Settings.overs_i = opt_overs.selected
    Settings.pitch_i = opt_pitch.selected
    Settings.weather_i = opt_weather.selected
    Settings.save()
    cfg["overs"] = int(Data.OVER_CHOICES[opt_overs.selected])
    cfg["pitch"] = Data.PITCHES[opt_pitch.selected]
    cfg["weather"] = Data.WEATHERS[opt_weather.selected]
    cfg["moon"] = opt_moon.selected
    cfg["user_order"] = user_order.duplicate()
    var oid: String = Data.TEAMS[int(cfg["opp_team"])]["id"]
    cfg["opp_order"] = Data.auto_order(Data.squads[oid])
    hide_all()
    start_match.emit(cfg)


# ------------------------------------------------------------------ settings

func _build_settings() -> void:
    var d: Dictionary = UI.make_panel(self, 960.0, true)
    panels["settings"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label("Settings", 34, UI.ACCENT))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 120)
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(scroll)
    var inner := VBoxContainer.new()
    inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_theme_constant_override("separation", 10)
    scroll.add_child(inner)

    chk_music = CheckButton.new()
    chk_music.toggled.connect(_on_music)
    UI.row(inner, "Music", chk_music)
    chk_sfx = CheckButton.new()
    chk_sfx.toggled.connect(_on_sfx)
    UI.row(inner, "Sound effects", chk_sfx)
    sld_master = HSlider.new()
    sld_master.max_value = 1.0
    sld_master.step = 0.05
    sld_master.custom_minimum_size = Vector2(400, 30)
    sld_master.value_changed.connect(_on_master)
    UI.row(inner, "Game volume", sld_master)
    sld_music = HSlider.new()
    sld_music.max_value = 1.0
    sld_music.step = 0.05
    sld_music.custom_minimum_size = Vector2(400, 30)
    sld_music.value_changed.connect(_on_musicvol)
    UI.row(inner, "Music volume", sld_music)
    opt_preset = OptionButton.new()
    for n in Settings.PRESET_NAMES:
        opt_preset.add_item(n)
    opt_preset.item_selected.connect(_on_preset)
    UI.row(inner, "Graphics", opt_preset)
    chk_shadows = CheckButton.new()
    chk_shadows.toggled.connect(_on_shadows)
    UI.row(inner, "Shadows", chk_shadows)
    opt_fps = OptionButton.new()
    opt_fps.add_item("30 FPS")
    opt_fps.add_item("60 FPS")
    opt_fps.item_selected.connect(_on_fps)
    UI.row(inner, "Frame rate", opt_fps)
    opt_batcam = OptionButton.new()
    opt_bowlcam = OptionButton.new()
    for n in Settings.CAM_NAMES:
        opt_batcam.add_item(n)
        opt_bowlcam.add_item(n)
    opt_batcam.item_selected.connect(_on_batcam)
    opt_bowlcam.item_selected.connect(_on_bowlcam)
    UI.row(inner, "Camera when batting", opt_batcam, 300.0)
    UI.row(inner, "Camera when bowling", opt_bowlcam, 300.0)
    chk_landing = CheckButton.new()
    chk_landing.text = "Show where the ball will land when batting"
    chk_landing.toggled.connect(_on_landing_toggled)
    inner.add_child(chk_landing)
    chk_timing = CheckButton.new()
    chk_timing.text = "Show the batting timing bar"
    chk_timing.toggled.connect(_on_timing_toggled)
    inner.add_child(chk_timing)
    chk_adv = CheckButton.new()
    chk_adv.text = "Advanced batting buttons (ADVANCE, STANCE, LEAVE)"
    chk_adv.toggled.connect(_on_adv_toggled)
    inner.add_child(chk_adv)
    chk_pro = CheckButton.new()
    chk_pro.text = "Professional batting controls (direction pad + HIT button). Off: tap anywhere to hit"
    chk_pro.toggled.connect(_on_pro_toggled)
    inner.add_child(chk_pro)
    lbl_lock = UI.wrap_label("", 20, 880.0)
    inner.add_child(lbl_lock)
    lbl_rec = UI.wrap_label("", 20, 880.0)
    inner.add_child(lbl_rec)
    lbl_device = UI.wrap_label("", 20, 880.0)
    inner.add_child(lbl_device)
    var row := UI.hbox(box)
    row.add_child(UI.button("Use recommended", _on_recommended, 300.0))
    row.add_child(UI.button("Back", _on_settings_back, 200.0))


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
        lbl_lineup_msg.text = msg
        return
    lbl_lineup_msg.text = "Bowlers: %d (spinners: %d)" % [bowlers, spinners]
    _refresh_setup()
    show_panel("setup")


func _on_setup_back() -> void:
    show_panel("lineup")


func _on_desc_change(_i: int) -> void:
    _update_desc()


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
