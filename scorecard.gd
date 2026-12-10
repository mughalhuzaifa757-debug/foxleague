extends Control
## Full-screen scorecard in the ICC T20 World Cup broadcast style:
## blue header bars, green rows for batters not out, white rows for the rest, blue totals bar.

signal closed

const UI := preload("res://ui_kit.gd")
const BLUE := Color(0.1, 0.5, 0.85)
const GREEN := Color(0.05, 0.55, 0.3)
const RED := Color(0.75, 0.1, 0.15)
const NAVY := Color(0.07, 0.05, 0.22)
const DARK := Color(0.1, 0.1, 0.18)

var tabs_box: HBoxContainer
var body: VBoxContainer
var data: Array = []
var result_text: String = ""
var title_text: String = "FOX League T20"
var cur_i: int = 0
var show_bowling: bool = false
var btn_mode: Button = null


func build(innings: Array, result: String = "") -> void:
    data = innings
    result_text = result
    UI.fit(self)
    var bg := ColorRect.new()
    bg.color = Color(0.03, 0.03, 0.1, 0.96)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.offset_left = 120
    root.offset_right = -120
    root.offset_top = 10
    root.offset_bottom = -10
    root.add_theme_constant_override("separation", 6)
    add_child(root)
    var ribbon := _panel(RED, 10)
    var rl := UI.label(title_text, 26, Color(1, 1, 1))
    rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    ribbon.add_child(rl)
    root.add_child(ribbon)
    if data.size() >= 2:
        var vs := _panel(NAVY, 6)
        var vl := UI.label("%s   VS   %s" % [String(data[0]["team"]).to_upper(), String(data[1]["team"]).to_upper()], 28, Color(1, 1, 1))
        vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        vs.add_child(vl)
        root.add_child(vs)
    tabs_box = HBoxContainer.new()
    tabs_box.add_theme_constant_override("separation", 10)
    root.add_child(tabs_box)
    for i in data.size():
        tabs_box.add_child(UI.button(String(data[i]["title"]), _show_innings.bind(i), 300.0, 46.0))
    btn_mode = UI.button("Bowling", _toggle_mode, 200.0, 46.0)
    tabs_box.add_child(btn_mode)
    tabs_box.add_child(UI.button("Back", _on_back, 160.0, 46.0))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    root.add_child(scroll)
    body = VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 2)
    scroll.add_child(body)
    if data.size() > 0:
        _show_innings(data.size() - 1)


func _on_back() -> void:
    closed.emit()


func _panel(col: Color, r: int = 0) -> PanelContainer:
    var p := PanelContainer.new()
    var s := StyleBoxFlat.new()
    s.bg_color = col
    s.set_corner_radius_all(r)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 1
    s.content_margin_bottom = 1
    p.add_theme_stylebox_override("panel", s)
    return p


func _cell(text: String, w: float, right: bool, col: Color, size: int = 21) -> Label:
    var l := UI.label(text, size, col)
    if w > 0.0:
        l.custom_minimum_size = Vector2(w, 0)
    else:
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.clip_text = true
    if right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return l


func _row(cells: Array, bg: Color) -> PanelContainer:
    var p := _panel(bg)
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 6)
    for c in cells:
        h.add_child(c)
    p.add_child(h)
    return p


func _toggle_mode() -> void:
    show_bowling = not show_bowling
    btn_mode.text = "Batting" if show_bowling else "Bowling"
    _show_innings(cur_i)


func _show_bowling(iv: Dictionary) -> void:
    var white := Color(1, 1, 1)
    var ink := Color(0.08, 0.08, 0.15)
    var hdr: Array = ["O", "M", "R", "W", "Dots", "Wd", "Nb", "Eco"]
    var ws: Array = [70, 60, 70, 60, 80, 60, 60, 90]
    var navy := Color(0.15, 0.13, 0.42)
    var cells: Array = [_cell("BOWLING  vs  %s" % String(iv["team"]).to_upper(), 0, false, navy, 22)]
    for k in hdr.size():
        cells.append(_cell(String(hdr[k]).to_upper(), ws[k], true, navy, 18))
    body.add_child(_row(cells, Color(0.88, 0.88, 0.97)))
    var list: Array = iv.get("bowlers", [])
    if list.is_empty():
        body.add_child(_row([_cell("No bowling figures yet", 0, false, ink, 22)], Color(0.97, 0.97, 0.98)))
    for b in list:
        var vals: Array = [String(b["o"]), str(int(b["m"])), str(int(b["r"])), str(int(b["w"])), str(int(b.get("d", 0))), str(int(b.get("wd", 0))), str(int(b.get("nb", 0))), String(b["eco"])]
        var row: Array = [_cell(String(b["name"]), 0, false, ink, 23)]
        for k in vals.size():
            row.append(_cell(vals[k], ws[k], true, ink, 24 if k == 3 else 21))
        body.add_child(_row(row, Color(0.97, 0.97, 0.98)))
    body.add_child(_row([_cell("EXTRAS: %d" % int(iv["extras"]), 0, false, white, 23), _cell("OVERS: %s" % iv["overs"], 0, false, white, 23), _cell("TOTAL: %d-%d" % [int(iv["runs"]), int(iv["wkts"])], 0, true, white, 25)], Color(0.9, 0.24, 0.5)))
    if String(iv["fow"]) != "":
        var f := _panel(Color(0.15, 0.13, 0.42))
        f.add_child(UI.wrap_label("Fall of wickets: " + String(iv["fow"]), 18, 1000.0))
        body.add_child(f)


func _show_innings(i: int) -> void:
    cur_i = i
    for c in body.get_children():
        c.queue_free()
    var iv: Dictionary = data[i]
    if show_bowling:
        _show_bowling(iv)
        return
    var white := Color(1, 1, 1)
    var ink := Color(0.08, 0.08, 0.15)
    body.add_child(_row([_cell("%s Innings" % iv["team"], 0, false, white, 24), _cell("Runs", 80, true, white, 19), _cell("Balls", 80, true, white, 19), _cell("4s", 60, true, white, 19), _cell("6s", 60, true, white, 19), _cell("SR", 90, true, white, 19)], BLUE))
    for b in iv["batters"]:
        var how: String = String(b["how"])
        var live: bool = how == "not out" or how == "batting"
        var bg: Color = GREEN if live else Color(0.97, 0.97, 0.98)
        var fg: Color = white if live else ink
        var sub: Color = Color(0.85, 1, 0.9) if live else Color(0.4, 0.42, 0.5)
        var nm := _cell(String(b["name"]), 330, false, fg, 23)
        var hw := _cell(how, 0, false, sub, 18)
        body.add_child(_row([nm, hw, _cell(str(int(b["r"])), 80, true, fg, 24), _cell(str(int(b["b"])), 80, true, fg), _cell(str(int(b["f"])), 60, true, fg), _cell(str(int(b["s"])), 60, true, fg), _cell(String(b["sr"]), 90, true, fg, 19)], bg))
    if String(iv["dnb"]) != "":
        var names: PackedStringArray = String(iv["dnb"]).split(", ")
        for n in names:
            body.add_child(_row([_cell(n, 0, false, ink, 22)], Color(0.97, 0.97, 0.98)))
    body.add_child(_row([_cell("OVERS: %s" % iv["overs"], 0, false, white, 23), _cell("EXTRAS: %d" % int(iv["extras"]), 0, false, white, 23), _cell("TOTAL: %d-%d" % [int(iv["runs"]), int(iv["wkts"])], 0, true, white, 25)], BLUE))
    if String(iv["fow"]) != "":
        var f := _panel(DARK)
        var fl := UI.wrap_label("Fall of wickets: " + String(iv["fow"]), 18, 1000.0)
        f.add_child(fl)
        body.add_child(f)
    var sp := Control.new()
    sp.custom_minimum_size = Vector2(0, 8)
    body.add_child(sp)
    body.add_child(_row([_cell("Bowling", 0, false, white, 24), _cell("O", 80, true, white, 19), _cell("M", 60, true, white, 19), _cell("R", 80, true, white, 19), _cell("W", 60, true, white, 19), _cell("ECON", 90, true, white, 19)], BLUE))
    for w in iv["bowlers"]:
        var ink2 := ink
        body.add_child(_row([_cell(String(w["name"]), 0, false, ink2, 22), _cell(String(w["o"]), 80, true, ink2), _cell(str(int(w["m"])), 60, true, ink2), _cell(str(int(w["r"])), 80, true, ink2), _cell(str(int(w["w"])), 60, true, RED, 24), _cell(String(w["eco"]), 90, true, ink2, 19)], Color(0.97, 0.97, 0.98)))
    if result_text != "":
        var r := _panel(NAVY, 6)
        var rl := UI.label(result_text, 26, Color(1, 0.9, 0.5))
        rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        r.add_child(rl)
        body.add_child(r)
