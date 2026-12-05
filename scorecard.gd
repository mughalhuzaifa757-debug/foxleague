extends Control
## Full-screen scorecard drawn like a real cricket scorecard (tables for batting and bowling).

signal closed

const UI := preload("res://ui_kit.gd")

var tabs_box: HBoxContainer
var body: VBoxContainer
var data: Array = []


func build(innings: Array) -> void:
    data = innings
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.6)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(dim)
    var d: Dictionary = UI.make_panel(self, 0.0, true)
    var panel: PanelContainer = d["panel"]
    panel.visible = true
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label("Scorecard", 34, UI.ACCENT))
    tabs_box = UI.hbox(box)
    for i in data.size():
        var b := UI.button(String(data[i]["title"]), _show_innings.bind(i), 360.0, 48.0)
        tabs_box.add_child(b)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    body = VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 6)
    scroll.add_child(body)
    box.add_child(UI.button("Back", _on_back, 240.0, 54.0))
    if data.size() > 0:
        _show_innings(data.size() - 1)


func _on_back() -> void:
    closed.emit()


func _cell(text: String, w: float, align_right: bool = false, color: Color = Color(1, 1, 1), size: int = 20) -> Label:
    var l := UI.label(text, size, color)
    l.custom_minimum_size = Vector2(w, 0)
    if align_right:
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    else:
        l.clip_text = true
    return l


func _row(cells: Array) -> HBoxContainer:
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 6)
    for c in cells:
        h.add_child(c)
    return h


func _show_innings(i: int) -> void:
    for c in body.get_children():
        c.queue_free()
    var iv: Dictionary = data[i]
    var head := UI.label("%s   %d/%d  (%s overs)" % [iv["team"], int(iv["runs"]), int(iv["wkts"]), iv["overs"]], 28, Color(1, 0.85, 0.4))
    body.add_child(head)
    var hdr := Color(0.6, 0.75, 1.0)
    body.add_child(_row([_cell("BATTING", 250, false, hdr), _cell("", 380, false, hdr), _cell("R", 60, true, hdr), _cell("B", 60, true, hdr), _cell("4s", 56, true, hdr), _cell("6s", 56, true, hdr), _cell("SR", 80, true, hdr)]))
    for b in iv["batters"]:
        var how: String = String(b["how"])
        var out: bool = how != "not out" and how != "batting"
        var hc := Color(0.75, 0.78, 0.85)
        body.add_child(_row([_cell(String(b["name"]), 250, false, Color(1, 1, 1) if not out else Color(0.95, 0.95, 0.95)), _cell(how, 380, false, hc, 18), _cell(str(int(b["r"])), 60, true, Color(1, 0.9, 0.5)), _cell(str(int(b["b"])), 60, true), _cell(str(int(b["f"])), 56, true), _cell(str(int(b["s"])), 56, true), _cell(String(b["sr"]), 80, true)]))
    if String(iv["dnb"]) != "":
        body.add_child(UI.wrap_label("Did not bat: " + String(iv["dnb"]), 18, 900.0))
    body.add_child(UI.wrap_label("Extras: %d      Total: %d/%d (%s overs)" % [int(iv["extras"]), int(iv["runs"]), int(iv["wkts"]), iv["overs"]], 21, 900.0))
    body.add_child(UI.label(" ", 10))
    body.add_child(_row([_cell("BOWLING", 250, false, hdr), _cell("O", 70, true, hdr), _cell("M", 60, true, hdr), _cell("R", 70, true, hdr), _cell("W", 60, true, hdr), _cell("ECON", 90, true, hdr)]))
    for w in iv["bowlers"]:
        body.add_child(_row([_cell(String(w["name"]), 250), _cell(String(w["o"]), 70, true), _cell(str(int(w["m"])), 60, true), _cell(str(int(w["r"])), 70, true), _cell(str(int(w["w"])), 60, true, Color(1, 0.9, 0.5)), _cell(String(w["eco"]), 90, true)]))
    if String(iv["fow"]) != "":
        body.add_child(UI.label(" ", 10))
        body.add_child(UI.wrap_label("Fall of wickets: " + String(iv["fow"]), 18, 900.0))
