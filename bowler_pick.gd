extends Control
## "Choose the bowler" screen in the broadcast-table style: team pills on top, a white figures card
## (overs, maidens, runs, dots, wides, no balls, wickets, economy) and score pills at the bottom.

signal picked(index: int)

const UI := preload("res://ui_kit.gd")
const NAVY := Color(0.15, 0.13, 0.42)
const PINK := Color(0.9, 0.24, 0.5)
const INK := Color(0.1, 0.1, 0.22)
const GREY := Color(0.45, 0.46, 0.55)
const COLS: Array = [["O", 62], ["M", 56], ["R", 62], ["DOT", 64], ["WD", 56], ["NB", 56], ["W", 52], ["ECO", 78]]

var rows: Array = []
var sel: int = -1
var row_panels: Array = []
var btn_go: Button = null
var hint: Label = null


func _pill(col: Color, txt: String, tcol: Color, size: int = 24, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> PanelContainer:
    var p := PanelContainer.new()
    var s := StyleBoxFlat.new()
    s.bg_color = col
    s.set_corner_radius_all(22)
    s.content_margin_left = 22
    s.content_margin_right = 22
    s.content_margin_top = 6
    s.content_margin_bottom = 6
    p.add_theme_stylebox_override("panel", s)
    p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var l := UI.label(txt, size, tcol)
    l.horizontal_alignment = align
    p.add_child(l)
    return p


func _cell(text: String, w: float, col: Color, size: int, right: bool = true) -> Label:
    var l := UI.label(text, size, col)
    if w > 0.0:
        l.custom_minimum_size = Vector2(w, 0)
    else:
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.clip_text = true
    if right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return l


func build(info: Dictionary, list: Array) -> void:
    rows = list
    UI.fit(self)
    var grad := Gradient.new()
    grad.set_color(0, Color(0.42, 0.68, 0.95))
    grad.set_color(1, Color(0.22, 0.58, 0.3))
    var gt := GradientTexture2D.new()
    gt.gradient = grad
    gt.fill_from = Vector2(0.5, 0.0)
    gt.fill_to = Vector2(0.5, 1.0)
    var bg := TextureRect.new()
    bg.texture = gt
    bg.stretch_mode = TextureRect.STRETCH_SCALE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var dim := ColorRect.new()
    dim.color = Color(0.02, 0.03, 0.12, 0.35)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(dim)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.offset_left = 110
    root.offset_right = -110
    root.offset_top = 12
    root.offset_bottom = -12
    root.add_theme_constant_override("separation", 8)
    add_child(root)
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 14)
    top.add_child(_pill(Color(1, 1, 1), String(info["bat"]).to_upper(), INK))
    top.add_child(_pill(PINK, String(info["bowl"]).to_upper(), Color(1, 1, 1)))
    root.add_child(top)
    var card := PanelContainer.new()
    var cs := StyleBoxFlat.new()
    cs.bg_color = Color(1, 1, 1, 0.97)
    cs.set_corner_radius_all(16)
    cs.content_margin_left = 16
    cs.content_margin_right = 16
    cs.content_margin_top = 8
    cs.content_margin_bottom = 8
    card.add_theme_stylebox_override("panel", cs)
    card.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(card)
    var cv := VBoxContainer.new()
    cv.add_theme_constant_override("separation", 2)
    card.add_child(cv)
    cv.add_child(UI.label(String(info["title"]), 24, NAVY))
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 6)
    head.add_child(_cell("BOWLER", 0, GREY, 16, false))
    for c in COLS:
        head.add_child(_cell(String(c[0]), float(c[1]), GREY, 16))
    cv.add_child(head)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    cv.add_child(scroll)
    var lv := VBoxContainer.new()
    lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lv.add_theme_constant_override("separation", 3)
    scroll.add_child(lv)
    for i in rows.size():
        var r: Dictionary = rows[i]
        var ok: bool = bool(r["enabled"])
        var pn := PanelContainer.new()
        var ps := StyleBoxFlat.new()
        ps.bg_color = Color(0.96, 0.96, 0.99)
        ps.set_corner_radius_all(8)
        ps.content_margin_left = 10
        ps.content_margin_right = 10
        ps.content_margin_top = 4
        ps.content_margin_bottom = 4
        pn.add_theme_stylebox_override("panel", ps)
        pn.mouse_filter = Control.MOUSE_FILTER_STOP
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 6)
        h.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var nv := VBoxContainer.new()
        nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        nv.add_theme_constant_override("separation", -2)
        nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var tcol: Color = INK if ok else GREY
        nv.add_child(UI.label(String(r["name"]), 22, tcol))
        var sub: String = String(r["type"]) if ok else String(r["reason"])
        nv.add_child(UI.label(sub, 15, GREY if ok else Color(0.8, 0.25, 0.3)))
        for ch in nv.get_children():
            (ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
        h.add_child(nv)
        var vals: Array = [r["o"], str(int(r["m"])), str(int(r["r"])), str(int(r["d"])), str(int(r["wd"])), str(int(r["nb"])), str(int(r["w"])), String(r["eco"])]
        for k in vals.size():
            var cl: Label = _cell(String(vals[k]), float(COLS[k][1]), tcol, 22 if k == 6 else 20)
            cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
            h.add_child(cl)
        pn.add_child(h)
        if not ok:
            pn.modulate = Color(1, 1, 1, 0.55)
        pn.gui_input.connect(_row_input.bind(i))
        lv.add_child(pn)
        row_panels.append(pn)
    var bottom := HBoxContainer.new()
    bottom.add_theme_constant_override("separation", 14)
    bottom.add_child(_pill(NAVY, String(info["over"]), Color(1, 1, 1), 22))
    bottom.add_child(_pill(PINK, String(info["score"]), Color(1, 1, 1), 22))
    btn_go = UI.button("Select a bowler", _on_go, 320.0, 46.0)
    btn_go.disabled = true
    btn_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom.add_child(btn_go)
    root.add_child(bottom)


func _row_input(ev: InputEvent, i: int) -> void:
    if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
        _select(i)


func _select(i: int) -> void:
    if not bool(rows[i]["enabled"]):
        return
    sel = i
    for k in row_panels.size():
        var ps: StyleBoxFlat = (row_panels[k] as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
        ps.bg_color = Color(1.0, 0.86, 0.92) if k == i else Color(0.96, 0.96, 0.99)
        (row_panels[k] as PanelContainer).queue_redraw()
    btn_go.disabled = false
    btn_go.text = "Bowl: %s" % String(rows[i]["name"])


func _on_go() -> void:
    if sel >= 0:
        picked.emit(sel)


func auto_pick() -> void:
    for i in rows.size():
        if bool(rows[i]["enabled"]):
            picked.emit(i)
            return
