extends Control
const Gui := preload("res://gui.gd")
## In-match score bar in the 2026 T20 World Cup broadcast style.
## Left: batters. Centre: score, overs, chase line. Right: bowler and this over's balls.

const NAVY := Color(0.06, 0.04, 0.2, 0.96)
const PURPLE := Color(0.3, 0.1, 0.52, 0.98)
const PINK := Color(0.86, 0.2, 0.62)

var logo_a: TextureRect
var logo_b: TextureRect
var bat_name: Array = []
var bat_runs: Array = []
var bat_balls: Array = []
var lbl_score: Label
var lbl_overs: Label
var lbl_chase: Label
var lbl_bowler: Label
var lbl_fig: Label
var dots: Control
var dist_meter: Control
var lbl_need: Label
var speed_bowler: String = ""
var speed_lbl: Label
var placed: Array = []
var back: ColorRect
var edge: ColorRect


class Dots extends Control:
    var vals: Array = []

    func _init() -> void:
        custom_minimum_size = Vector2(260, 38)

    func _draw() -> void:
        var f: Font = ThemeDB.fallback_font
        var start: int = maxi(vals.size() - 6, 0)
        for i in 6:
            var c := Vector2(16.0 + i * 32.0, 24.0)
            var idx: int = start + i
            if idx >= vals.size():
                draw_arc(c, 11.0, 0.0, TAU, 24, Color(1, 1, 1, 0.55), 2.0)
                continue
            var v: String = String(vals[idx])
            var col := Color(1, 1, 1)
            var txt := Color(0.1, 0.05, 0.25)
            var tag: String = ""
            var label: String = v
            if v == "W":
                col = Color(0.9, 0.15, 0.2)
                txt = Color(1, 1, 1)
            elif v == "4" or v == "6":
                col = Color(0.3, 0.85, 0.45) if v == "4" else Color(1.0, 0.8, 0.2)
            elif v.begins_with("Wd") or v.begins_with("Nb"):
                # extras: the total runs of the ball in the circle, the type (WD / NB) above it
                var extra: int = 0
                if v.length() > 3 and v[2] == "+":
                    extra = int(v.substr(3))
                label = str(1 + extra)
                if v.begins_with("Wd"):
                    tag = "WD"
                    col = Color(0.98, 0.62, 0.15)
                else:
                    tag = "NB"
                    col = Color(0.88, 0.32, 0.9)
                    txt = Color(1, 1, 1)
            elif v.ends_with("b") and v.length() > 1:
                tag = "BYE"
                label = v.substr(0, v.length() - 1)
                col = Color(0.35, 0.78, 0.88)
            elif v == "0":
                col = Color(1, 1, 1, 0.25)
                txt = Color(1, 1, 1)
                label = "•"
            draw_circle(c, 12.0, col)
            var sz: Vector2 = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
            draw_string(f, Vector2(c.x - sz.x * 0.5, c.y + 5.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, txt)
            if tag != "":
                var ts: Vector2 = f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
                var pill := Rect2(c.x - ts.x * 0.5 - 3.0, 0.0, ts.x + 6.0, 13.0)
                draw_rect(pill, col)
                draw_string(f, Vector2(pill.position.x + 3.0, 10.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.08, 0.03, 0.2))


class DistMeter extends Control:
    var d: float = 0.0
    var best: float = 0.0
    var rope: float = 62.0
    var top: float = 130.0

    func _init() -> void:
        custom_minimum_size = Vector2(230, 56)

    func _draw() -> void:
        var f: Font = ThemeDB.fallback_font
        draw_rect(Rect2(0, 0, size.x, size.y), Color(0.08, 0.03, 0.25, 0.92))
        draw_rect(Rect2(0, 0, 5, size.y), Color(1.0, 0.8, 0.2))
        draw_string(f, Vector2(12, 24), "SIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.8, 0.2))
        var t: String = "%d m" % int(roundf(d))
        draw_string(f, Vector2(58, 26), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
        if best > 0.0:
            draw_string(f, Vector2(size.x - 86, 20), "BEST %d" % int(roundf(best)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.7))
        var bx: float = 12.0
        var bw: float = size.x - 24.0
        var by: float = size.y - 14.0
        draw_rect(Rect2(bx, by, bw, 7), Color(1, 1, 1, 0.18))
        var fw: float = bw * clampf(d / top, 0.0, 1.0)
        var col: Color = Color(0.3, 0.85, 0.45) if d < 80.0 else (Color(1.0, 0.8, 0.2) if d < 100.0 else Color(1.0, 0.35, 0.35))
        draw_rect(Rect2(bx, by, fw, 7), col)
        var rx: float = bx + bw * rope / top
        draw_rect(Rect2(rx - 1, by - 4, 2, 15), Color(1, 1, 1))
        draw_string(f, Vector2(rx - 10, by - 6), "ROPE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.7))
        if best > 0.0:
            var px: float = bx + bw * clampf(best / top, 0.0, 1.0)
            draw_rect(Rect2(px - 1, by - 4, 2, 15), Color(1.0, 0.8, 0.2, 0.9))


func _style(col: Color, r: int = 8) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = col
    s.set_corner_radius_all(r)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 6
    s.content_margin_bottom = 6
    return s


func _lbl(size: int, col: Color = Color(1, 1, 1)) -> Label:
    var l := Label.new()
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", col)
    l.add_theme_constant_override("outline_size", 0)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l


func _logo() -> TextureRect:
    var t := TextureRect.new()
    t.custom_minimum_size = Vector2(66, 66)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return t


## Full-width bar along the bottom, on the 1280-wide design grid; extra phone width spreads the blocks.
func _at(c: Control, x: float, y: float, w: float, h: float) -> void:
    add_child(c)
    c.position = Vector2(x, y)
    c.size = Vector2(w, h)
    placed.append([c, x, w])


func _text(x: float, y: float, w: float, h: float, sz: int, col: Color = Color.WHITE) -> Label:
    var l := _lbl(sz, col)
    l.add_theme_font_override("font", Gui.bold())
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.clip_text = true
    _at(l, x, y, w, h)
    return l


func _relayout() -> void:
    var spread: float = maxf(0.0, size.x - 1280.0)
    for e in placed:
        var c: Control = e[0]
        var x: float = e[1]
        if c == back or c == edge:
            c.size.x = size.x
        else:
            c.position.x = x + spread * clampf((x - 32.0) / 960.0, 0.0, 1.0)


func build() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    offset_left = 0
    offset_right = 0
    offset_top = -96
    offset_bottom = 0
    back = ColorRect.new()
    back.color = Color(0.051, 0.071, 0.11, 0.95)
    back.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _at(back, 0, 0, 1280, 96)
    edge = ColorRect.new()
    edge.color = Gui.ORANGE
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _at(edge, 0, 0, 1280, 2)
    # left to right: batting side and score, the two batters, the chase, the bowler, this over
    logo_a = _logo()
    logo_a.custom_minimum_size = Vector2(48, 48)
    _at(logo_a, 16, 24, 48, 48)
    lbl_score = _text(74, 10, 196, 42, 30)
    lbl_overs = _text(74, 54, 196, 24, 15, Gui.ORANGE)
    for i in 2:
        var y: float = 16.0 + 34.0 * i
        bat_name.append(_text(286, y, 168, 30, 18, Color.WHITE if i == 0 else Gui.DIM))
        bat_runs.append(_text(456, y, 42, 30, 20))
        bat_balls.append(_text(504, y, 34, 30, 14, Gui.DIM))
        (bat_runs[i] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var box := ColorRect.new()
    box.color = Gui.ORANGE
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _at(box, 550, 12, 170, 72)
    lbl_need = _text(550, 16, 170, 20, 12)
    lbl_chase = _text(550, 38, 170, 40, 25)
    lbl_need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_chase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_bowler = _text(736, 16, 150, 30, 19)
    lbl_fig = _text(890, 16, 100, 30, 19, Gui.ORANGE)
    lbl_fig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    speed_lbl = _text(736, 52, 254, 28, 17, Gui.DIM)
    var over := _text(1004, 8, 200, 20, 11, Gui.DIM)
    over.text = "THIS OVER"
    dots = Dots.new()
    dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _at(dots, 1002, 34, 200, 38)
    logo_b = _logo()
    logo_b.custom_minimum_size = Vector2(44, 44)
    _at(logo_b, 1220, 26, 44, 44)
    # six distance meter above the batters' block
    dist_meter = DistMeter.new()
    dist_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dist_meter.visible = false
    _at(dist_meter, 286, -62, 230, 56)
    resized.connect(_relayout)
    _relayout.call_deferred()
    visible = false


func show_speed(t: String) -> void:
    speed_lbl.text = "LAST BALL  " + t if t != "" else ""
    speed_bowler = lbl_bowler.text


func show_six(d: float, best: float) -> void:
    dist_meter.set("d", d)
    dist_meter.set("best", best)
    dist_meter.visible = true
    dist_meter.queue_redraw()


func hide_six() -> void:
    dist_meter.visible = false


func set_data(d: Dictionary) -> void:
    visible = true
    _relayout.call_deferred()
    logo_a.texture = d.get("logo")
    logo_b.texture = d.get("opp_logo")
    var bats: Array = d.get("bats_list", [])
    for i in 2:
        if i < bats.size():
            var e: Array = bats[i]
            bat_name[i].text = String(e[0])
            bat_runs[i].text = str(int(e[1]))
            bat_balls[i].text = str(int(e[2]))
        else:
            bat_name[i].text = ""
            bat_runs[i].text = ""
            bat_balls[i].text = ""
    var runs: int = int(d.get("runs", 0))
    var balls: int = int(d.get("balls", 0))
    lbl_score.text = "%s %d/%d" % [d.get("code", ""), runs, int(d.get("wkts", 0))]
    var target: int = int(d.get("target", 0))
    lbl_overs.text = "%s OVERS" % d.get("overs", "0.0")
    if target > 0:
        lbl_overs.text += "  ·  TARGET %d" % target
        lbl_need.text = "NEED"
        lbl_chase.text = "%d off %d" % [maxi(target - runs, 0), int(d.get("left", 0))]
    else:
        lbl_need.text = "RUN RATE"
        lbl_chase.text = "%.2f" % (runs * 6.0 / balls) if balls > 0 else "-"
    lbl_bowler.text = String(d.get("bowler", ""))
    lbl_fig.text = String(d.get("fig", "")).replace("  ", " · ")
    if lbl_bowler.text != speed_bowler:
        speed_lbl.text = ""
    var dd: Control = dots
    dd.set("vals", d.get("over_log", []))
    dd.queue_redraw()
