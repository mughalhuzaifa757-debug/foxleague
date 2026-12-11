extends Control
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
var lbl_teams: Label
var lbl_score: Label
var lbl_overs: Label
var lbl_chase: Label
var chase_box: PanelContainer
var lbl_bowler: Label
var lbl_fig: Label
var dots: Control
var dist_meter: Control
var speed_panel: PanelContainer
var speed_lbl: Label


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


func build() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    offset_left = 60
    offset_right = -60
    offset_top = -92
    offset_bottom = -8
    var row := HBoxContainer.new()
    row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    row.add_theme_constant_override("separation", 6)
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(row)
    logo_a = _logo()
    row.add_child(logo_a)
    # batters
    var bp := PanelContainer.new()
    bp.add_theme_stylebox_override("panel", _style(NAVY))
    bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bp.size_flags_stretch_ratio = 1.15
    bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(bp)
    var bv := VBoxContainer.new()
    bv.add_theme_constant_override("separation", 0)
    bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bp.add_child(bv)
    for i in 2:
        var h := HBoxContainer.new()
        h.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var n := _lbl(23)
        n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        n.clip_text = true
        var r := _lbl(25, Color(1, 1, 1))
        r.custom_minimum_size = Vector2(56, 0)
        r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        var b := _lbl(21, Color(0.75, 0.78, 0.95))
        b.custom_minimum_size = Vector2(52, 0)
        b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        h.add_child(n)
        h.add_child(r)
        h.add_child(b)
        bv.add_child(h)
        bat_name.append(n)
        bat_runs.append(r)
        bat_balls.append(b)
    # centre
    var cp := PanelContainer.new()
    cp.add_theme_stylebox_override("panel", _style(PURPLE))
    cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(cp)
    var cv := VBoxContainer.new()
    cv.add_theme_constant_override("separation", 0)
    cv.alignment = BoxContainer.ALIGNMENT_CENTER
    cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cp.add_child(cv)
    var top := HBoxContainer.new()
    top.alignment = BoxContainer.ALIGNMENT_CENTER
    top.add_theme_constant_override("separation", 14)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cv.add_child(top)
    lbl_teams = _lbl(20, Color(0.9, 0.85, 1.0))
    lbl_score = _lbl(38, Color(1, 1, 1))
    lbl_overs = _lbl(20, Color(0.9, 0.85, 1.0))
    top.add_child(lbl_teams)
    top.add_child(lbl_score)
    top.add_child(lbl_overs)
    chase_box = PanelContainer.new()
    chase_box.add_theme_stylebox_override("panel", _style(PINK, 4))
    chase_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lbl_chase = _lbl(17)
    lbl_chase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    chase_box.add_child(lbl_chase)
    cv.add_child(chase_box)
    # bowler
    var wp := PanelContainer.new()
    wp.add_theme_stylebox_override("panel", _style(NAVY))
    wp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    wp.size_flags_stretch_ratio = 1.15
    wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(wp)
    var wv := VBoxContainer.new()
    wv.add_theme_constant_override("separation", 2)
    wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wp.add_child(wv)
    var wh := HBoxContainer.new()
    wh.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lbl_bowler = _lbl(23)
    lbl_bowler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lbl_bowler.clip_text = true
    lbl_fig = _lbl(24, Color(1, 0.9, 0.5))
    wh.add_child(lbl_bowler)
    wh.add_child(lbl_fig)
    wv.add_child(wh)
    dots = Dots.new()
    dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wv.add_child(dots)
    logo_b = _logo()
    row.add_child(logo_b)
    # ball speed badge above the bowler's panel, six distance meter above the batters' panel
    speed_panel = PanelContainer.new()
    speed_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.03, 0.25, 0.92), 4))
    speed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    speed_panel.anchor_left = 1.0
    speed_panel.anchor_right = 1.0
    speed_panel.offset_right = -72.0
    speed_panel.offset_left = -240.0
    speed_panel.offset_top = -40.0
    speed_panel.offset_bottom = -4.0
    speed_lbl = _lbl(24, Color(1.0, 0.9, 0.4))
    speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_panel.add_child(speed_lbl)
    speed_panel.visible = false
    add_child(speed_panel)
    dist_meter = DistMeter.new()
    dist_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dist_meter.position = Vector2(72.0, -62.0)
    dist_meter.size = Vector2(230.0, 56.0)
    dist_meter.visible = false
    add_child(dist_meter)
    visible = false


func show_speed(t: String) -> void:
    speed_lbl.text = "BALL  " + t
    speed_panel.visible = t != ""


func show_six(d: float, best: float) -> void:
    dist_meter.set("d", d)
    dist_meter.set("best", best)
    dist_meter.visible = true
    dist_meter.queue_redraw()


func hide_six() -> void:
    dist_meter.visible = false


func set_data(d: Dictionary) -> void:
    visible = true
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
    lbl_teams.text = "%s v %s" % [d.get("code", ""), d.get("opp_code", "")]
    lbl_score.text = "%d-%d" % [int(d.get("runs", 0)), int(d.get("wkts", 0))]
    lbl_overs.text = "%s OVERS" % String(d.get("overs", "0.0"))
    var ch: String = String(d.get("chase", ""))
    lbl_chase.text = ch.to_upper()
    chase_box.visible = ch != ""
    lbl_bowler.text = String(d.get("bowler", ""))
    lbl_fig.text = String(d.get("fig", ""))
    var dd: Control = dots
    dd.set("vals", d.get("over_log", []))
    dd.queue_redraw()
