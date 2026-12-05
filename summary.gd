extends Control
## Match summary card in the T20 World Cup final style: both innings side by side,
## top batters and bowlers, and a result bar.

signal scorecard_pressed
signal menu_pressed

const UI := preload("res://ui_kit.gd")
const PINK := Color(0.86, 0.2, 0.62)
const PURPLE := Color(0.3, 0.1, 0.52)
const NAVY := Color(0.1, 0.06, 0.3)
const WHITE := Color(1, 1, 1)


func _panel(col: Color, r: int = 0) -> PanelContainer:
    var p := PanelContainer.new()
    var s := StyleBoxFlat.new()
    s.bg_color = col
    s.set_corner_radius_all(r)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 3
    s.content_margin_bottom = 3
    p.add_theme_stylebox_override("panel", s)
    return p


func _cell(text: String, w: float, right: bool, col: Color, size: int = 22) -> Label:
    var l := UI.label(text, size, col)
    if w > 0.0:
        l.custom_minimum_size = Vector2(w, 0)
    else:
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.clip_text = true
    if right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return l


func _line(cells: Array, bg: Color) -> PanelContainer:
    var p := _panel(bg)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 6)
    for c in cells:
        h.add_child(c)
    p.add_child(h)
    return p


func _column(iv: Dictionary, logo: Texture2D) -> VBoxContainer:
    var v := VBoxContainer.new()
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    v.add_theme_constant_override("separation", 0)
    var head := _line([_cell("%d-%d" % [int(iv["runs"]), int(iv["wkts"])], 0, false, WHITE, 30)], PINK)
    v.add_child(head)
    var bats: Array = iv["batters"].duplicate()
    bats.sort_custom(func(a, b): return int(a["r"]) > int(b["r"]))
    for k in mini(4, bats.size()):
        var b: Dictionary = bats[k]
        var nm: String = String(b["name"]).replace(" (c)", "").replace(" †", "").split(" ")[-1].to_upper()
        var star: String = "*" if (String(b["how"]) == "not out" or String(b["how"]) == "batting") else ""
        v.add_child(_line([_cell(nm, 0, false, Color(0.1, 0.05, 0.3)), _cell(str(int(b["r"])) + star, 70, true, Color(0.1, 0.05, 0.3), 24), _cell(str(int(b["b"])), 60, true, Color(0.4, 0.4, 0.55), 20)], Color(0.96, 0.95, 0.99)))
    v.add_child(_line([_cell("%s OVERS" % iv["overs"], 0, false, WHITE, 22)], PINK))
    var bw: Array = iv["bowlers"].duplicate()
    bw.sort_custom(func(a, b): return int(a["w"]) > int(b["w"]) if int(a["w"]) != int(b["w"]) else int(a["r"]) < int(b["r"]))
    for k in mini(3, bw.size()):
        var w: Dictionary = bw[k]
        var nm2: String = String(w["name"]).split(" ")[-1].to_upper()
        v.add_child(_line([_cell(nm2, 0, false, Color(0.1, 0.05, 0.3)), _cell("%d-%d" % [int(w["w"]), int(w["r"])], 90, true, Color(0.1, 0.05, 0.3), 24), _cell(String(w["o"]), 60, true, Color(0.4, 0.4, 0.55), 20)], Color(0.96, 0.95, 0.99)))
    return v


func build(innings: Array, result: String, logos: Array) -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var bg := ColorRect.new()
    bg.color = Color(0.02, 0.02, 0.08, 0.93)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.offset_left = 230
    root.offset_right = -230
    root.offset_top = 14
    root.offset_bottom = -14
    root.add_theme_constant_override("separation", 0)
    add_child(root)
    var top := _line([], Color(1, 1, 1))
    var th: HBoxContainer = top.get_child(0)
    for i in 2:
        if i >= innings.size():
            break
        var lg := TextureRect.new()
        lg.custom_minimum_size = Vector2(54, 54)
        lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        if i < logos.size():
            lg.texture = logos[i]
        var nl := _cell(String(innings[i]["team"]).to_upper(), 0, i == 1, Color(0.1, 0.05, 0.3), 34)
        if i == 0:
            th.add_child(lg)
            th.add_child(nl)
        else:
            th.add_child(nl)
            th.add_child(lg)
    root.add_child(top)
    root.add_child(_line([_cell("FOX LEAGUE  ·  MATCH SUMMARY", 0, false, Color(0.85, 0.8, 1.0), 20)], PURPLE))
    var cols := HBoxContainer.new()
    cols.add_theme_constant_override("separation", 0)
    root.add_child(cols)
    for i in mini(2, innings.size()):
        var lg2: Texture2D = logos[i] if i < logos.size() else null
        cols.add_child(_column(innings[i], lg2))
    var rb := _line([_cell(result.to_upper(), 0, false, Color(1, 0.9, 0.5), 28)], NAVY)
    (rb.get_child(0).get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    root.add_child(rb)
    var sp := Control.new()
    sp.custom_minimum_size = Vector2(0, 12)
    root.add_child(sp)
    var br := HBoxContainer.new()
    br.alignment = BoxContainer.ALIGNMENT_CENTER
    br.add_theme_constant_override("separation", 16)
    br.add_child(UI.button("Full scorecard", func(): scorecard_pressed.emit(), 300.0, 56.0))
    br.add_child(UI.button("Main menu", func(): menu_pressed.emit(), 260.0, 56.0))
    root.add_child(br)
