extends Control
## "Choose the bowler" screen in the FOX League design: figures table (overs, maidens, runs, dots,
## wides, no balls, wickets, economy) with the over and score on top.

signal picked(index: int)

const Gui := preload("res://gui.gd")
const COLS: Array = [["O", 70], ["M", 56], ["R", 66], ["DOT", 66], ["WD", 56], ["NB", 56], ["W", 56], ["ECO", 88]]

var rows: Array = []
var sel: int = -1
var row_panels: Array = []
var btn_go: Button = null
var g = null


func build(info: Dictionary, list: Array) -> void:
    rows = list
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    g = Gui.new("bg_menu")
    add_child(g)
    g.label(Rect2(32, 24, 700, 44), String(info["title"]).to_upper(), 28)
    g.label(Rect2(32, 66, 700, 24), "%s  BOWLING TO  %s" % [String(info["bowl"]).to_upper(), String(info["bat"]).to_upper()], 14, Gui.ORANGE)
    g.panel(Rect2(860, 32, 130, 52), Gui.ORANGE, 12, Gui.ORANGE)
    g.label(Rect2(860, 32, 130, 52), String(info["over"]), 18, Color.WHITE, 1)
    g.panel(Rect2(1002, 32, 246, 52), Gui.ROW, 12)
    g.label(Rect2(1002, 32, 246, 52), String(info["score"]), 16, Color.WHITE, 1)
    g.panel(Rect2(32, 104, 1216, 512), Gui.PANEL, 16)
    g.label(Rect2(56, 116, 300, 26), "BOWLER", 12, Gui.DIM)
    var x: float = 706.0
    for c in COLS:
        g.label(Rect2(x, 116, float(c[1]), 26), String(c[0]), 12, Gui.DIM, 2)
        x += float(c[1])
    var scroll := ScrollContainer.new()
    scroll.position = Vector2(44, 148)
    scroll.size = Vector2(1192, 456)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    g.stage.add_child(scroll)
    var lv := VBoxContainer.new()
    lv.add_theme_constant_override("separation", 6)
    scroll.add_child(lv)
    for i in rows.size():
        var r: Dictionary = rows[i]
        var ok: bool = bool(r["enabled"])
        var pn := Panel.new()
        pn.custom_minimum_size = Vector2(1192, 60)
        pn.add_theme_stylebox_override("panel", Gui.box(Gui.ROW, 10))
        pn.mouse_filter = Control.MOUSE_FILTER_PASS
        lv.add_child(pn)
        g.label(Rect2(16, 7, 600, 28), String(r["name"]).to_upper(), 19, Color.WHITE if ok else Gui.DIM, 0, true, pn)
        g.label(Rect2(16, 34, 600, 20), String(r["type"]) if ok else String(r["reason"]), 13, Gui.DIM if ok else Color(1.0, 0.45, 0.45), 0, false, pn)
        var vals: Array = [r["o"], str(int(r["m"])), str(int(r["r"])), str(int(r["d"])), str(int(r["wd"])), str(int(r["nb"])), str(int(r["w"])), String(r["eco"])]
        var cx: float = 662.0
        for k in vals.size():
            g.label(Rect2(cx, 0, float(COLS[k][1]), 60), String(vals[k]), 20 if k == 6 else 17, Gui.ORANGE if k == 6 else Color.WHITE, 2, k == 6, pn)
            cx += float(COLS[k][1])
        if not ok:
            pn.modulate = Color(1, 1, 1, 0.5)
        pn.gui_input.connect(_row_input.bind(i))
        row_panels.append(pn)
    btn_go = g.button(Rect2(848, 632, 400, 60), "SELECT A BOWLER", _on_go, true, 20)
    btn_go.disabled = true
    btn_go.modulate.a = 0.45


func _row_input(ev: InputEvent, i: int) -> void:
    if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
        _select(i)


func _select(i: int) -> void:
    if not bool(rows[i]["enabled"]):
        return
    sel = i
    for k in row_panels.size():
        var on: bool = k == i
        (row_panels[k] as Panel).add_theme_stylebox_override("panel", Gui.box(Color(0.35, 0.2, 0.05, 0.95) if on else Gui.ROW, 10, Gui.ORANGE if on else Gui.EDGE, 2 if on else 1))
    btn_go.disabled = false
    btn_go.modulate.a = 1.0
    btn_go.text = "BOWL: %s" % String(rows[i]["name"]).to_upper()


func _on_go() -> void:
    if sel >= 0:
        picked.emit(sel)


func auto_pick() -> void:
    for i in rows.size():
        if bool(rows[i]["enabled"]):
            picked.emit(i)
            return
