extends CanvasLayer
## Third umpire screen, laid out as in the FOX League DRS design: the checks are revealed one at a
## time, with ball tracking, the edge meter or the crease picture beside them, then the decision.

signal done

const Gui := preload("res://gui.gd")
const GREEN := Color("1f9d55")
const RED := Color("e02d3c")
const GREY := Color(0.22, 0.24, 0.28)

var g: Control = null
var data: Dictionary = {}
var t: float = 0.0
var step_i: int = -1
var banner: Label
var head: Label
var pills: Array = []
var pill_lbls: Array = []
var diagram: Control


func _ready() -> void:
    layer = 45
    visible = false
    process_mode = Node.PROCESS_MODE_PAUSABLE


## d: {title, note, rows: [[label, value, colour]], lines: [what is being checked], decision, reviews,
## diagram: "track" | "edge" | "crease", plus the numbers the diagram needs}
func open(d: Dictionary) -> void:
    data = d
    if g != null:
        g.queue_free()
    g = Gui.new("")
    add_child(g)
    (g.get_child(0) as ColorRect).color = Color(0.04, 0.09, 0.09, 0.9)
    var has_count: bool = int(d.get("reviews", -1)) >= 0
    g.panel(Rect2(32, 32, 880 if has_count else 1216, 64), Gui.PANEL, 12, Gui.ORANGE)
    g.icon(Rect2(52, 46, 36, 36), "ic_review_drs", Gui.ORANGE)
    head = g.label(Rect2(102, 32, 790, 64), String(d["title"]), 24)
    if has_count:
        g.panel(Rect2(936, 32, 312, 64))
        g.label(Rect2(954, 32, 190, 64), "REVIEWS LEFT: %d" % int(d["reviews"]), 16)
        for i in 2:
            g.panel(Rect2(1162 + 36 * i, 52, 24, 24), Gui.ORANGE if i < int(d["reviews"]) else Color(0, 0, 0, 0), 12, Color(1, 1, 1, 0.5))
    g.panel(Rect2(32, 116, 560, 380))
    g.label(Rect2(56, 136, 512, 24), String(d.get("note", "")), 14, Gui.ORANGE)
    pills = []
    pill_lbls = []
    var rows: Array = d["rows"]
    for i in rows.size():
        var y: float = 178.0 + 100.0 * i
        g.panel(Rect2(56, y, 512, 84), Gui.ROW, 12)
        g.label(Rect2(76, y, 230, 84), String(rows[i][0]), 18)
        pills.append(g.panel(Rect2(342, y + 20, 206, 44), GREY, 12))
        pill_lbls.append(g.label(Rect2(342, y + 20, 206, 44), "CHECKING...", 15, Gui.DIM, 1))
    g.panel(Rect2(616, 116, 632, 380))
    var titles := {"track": "TOP-DOWN BALL TRACK & STUMP ZONE", "edge": "ULTRA EDGE", "crease": "SQUARE-ON AT THE CREASE", "catch": "LOW CATCH: BALL AND GRASS"}
    g.label(Rect2(640, 136, 584, 24), titles[String(d["diagram"])], 14, Gui.ORANGE)
    diagram = Control.new()
    diagram.position = Vector2(640, 174)
    diagram.size = Vector2(584, 300)
    diagram.draw.connect(_draw_diagram.bind(diagram))
    g.stage.add_child(diagram)
    g.panel(Rect2(32, 516, 1216, 76), Gui.PANEL, 14, Gui.ORANGE)
    banner = g.label(Rect2(32, 516, 1216, 76), "REVIEWING...", 34, Color.WHITE, 1)
    t = 0.0
    step_i = -1
    visible = true


func _process(delta: float) -> void:
    if not visible:
        return
    t += delta
    diagram.queue_redraw()
    var lines: Array = data.get("lines", [])
    var rows: Array = data["rows"]
    var want: int = int(t / 1.2)
    if want <= step_i:
        return
    step_i = want
    if step_i < lines.size():
        banner.text = String(lines[step_i])
    var k: int = step_i - lines.size()
    if k >= 0 and k < rows.size():
        banner.text = "%s:  %s" % [rows[k][0], rows[k][1]]
        (pills[k] as Panel).add_theme_stylebox_override("panel", Gui.box(rows[k][2], 12))
        pill_lbls[k].text = String(rows[k][1])
        pill_lbls[k].add_theme_color_override("font_color", Color.WHITE)
        Sfx.play("ui_click")
    elif k == rows.size():
        var dec: String = String(data["decision"])
        head.text = "DECISION: " + dec
        banner.text = String(data.get("result", dec))
        banner.add_theme_color_override("font_color", Color("ff5a66") if dec == "OUT" else Color("46d98a"))
        Sfx.play("drs_decision_out" if dec == "OUT" else "ui_click")
    elif k >= rows.size() + 2:
        visible = false
        done.emit()


## How far the pictures have been drawn, 0..1.
func _shown() -> float:
    var lines: Array = data.get("lines", [])
    return clampf((t - 1.2 * lines.size()) / (1.2 * maxf((data["rows"] as Array).size(), 1.0)), 0.0, 1.0)


func _draw_diagram(c: Control) -> void:
    c.draw_rect(Rect2(0, 0, 584, 300), Color(0.07, 0.17, 0.11))
    match String(data["diagram"]):
        "track":
            _draw_track(c)
        "edge":
            _draw_edge(c)
        "crease":
            _draw_crease(c)
        "catch":
            _draw_catch(c)


## Seen from above, bowler on the left. The width is stretched five times so the line can be read.
func _draw_track(c: Control) -> void:
    var at := func(x: float, z: float) -> Vector2:
        return Vector2(60.0 + (z + 10.06) / 20.12 * 464.0, 150.0 + x * float(data.get("off", 1.0)) * 240.0)
    c.draw_rect(Rect2(44, 64, 496, 172), Color(0.27, 0.31, 0.2))
    c.draw_rect(Rect2(44, 150 - 27, 496, 54), Color(0.98, 0.55, 0.12, 0.12))
    for z in [-8.84, 8.84]:
        c.draw_line(Vector2(at.call(0.0, z).x, 54), Vector2(at.call(0.0, z).x, 246), Color(1, 1, 1, 0.7), 2.0)
    for x in [-0.11, 0.0, 0.11]:
        c.draw_circle(at.call(x, -10.06), 4.0, Color.WHITE)
        c.draw_circle(at.call(x, 10.06), 5.0, Gui.ORANGE)
    var rel: Vector2 = at.call(float(data["rx"]), -8.9)
    var bounce: Vector2 = at.call(float(data["px"]), float(data["pz"]))
    var hit: Vector2 = at.call(float(data["ix"]), float(data["iz"]))
    var end: Vector2 = at.call(float(data["xs"]), 10.06)
    var k: float = _shown()
    c.draw_line(rel, rel.lerp(bounce, clampf(k * 3.0, 0.0, 1.0)), Color.WHITE, 4.0)
    if k > 0.33:
        c.draw_circle(bounce, 9.0, RED)
        c.draw_line(bounce, bounce.lerp(hit, clampf(k * 3.0 - 1.0, 0.0, 1.0)), Color.WHITE, 4.0)
    if k > 0.66:
        c.draw_circle(hit, 9.0, Color("48d1ff"))
        c.draw_dashed_line(hit, hit.lerp(end, clampf(k * 3.0 - 2.0, 0.0, 1.0)), Gui.ORANGE, 4.0, 10.0)
    var f: Font = Gui.bold()
    c.draw_string(f, Vector2(48, 40), "OFF SIDE ABOVE" if float(data.get("off", 1.0)) < 0.0 else "LEG SIDE ABOVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Gui.DIM)
    c.draw_string(f, Vector2(350, 278), "AT THE STUMPS: %d cm HIGH" % int(float(data["ys"]) * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


## The stump microphone trace as the ball goes by the bat: a spike means it touched bat or glove.
func _draw_edge(c: Control) -> void:
    var spike: bool = bool(data["spike"])
    var k: float = _shown()
    var pts := PackedVector2Array()
    var n: int = int(584.0 * clampf(k * 1.2, 0.02, 1.0) / 4.0)
    for i in n + 1:
        var x: float = i * 4.0
        var a: float = 5.0 + 3.0 * sin(x * 0.31)
        if spike:
            a += 95.0 * exp(-pow((x - 300.0) / 14.0, 2.0))
        pts.append(Vector2(x, 180.0 + a * sin(x * 0.9)))
    if pts.size() > 1:
        c.draw_polyline(pts, Color("48d1ff"), 2.0)
    c.draw_dashed_line(Vector2(300, 20), Vector2(300, 285), Gui.ORANGE, 2.0, 8.0)
    var f: Font = Gui.bold()
    c.draw_string(f, Vector2(316, 44), "BALL LEVEL WITH THE BAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
    if k > 0.75:
        c.draw_string(f, Vector2(20, 44), "SPIKE" if spike else "FLAT LINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, RED if spike else GREEN)


## The crease from square on: the batter is safe only with bat or body grounded beyond the line.
## The ball dropping into the hands, with the gap left to the turf when it was taken.
func _draw_catch(c: Control) -> void:
    var h: float = float(data["height"])
    var carried: bool = String(data["decision"]) == "OUT"
    c.draw_rect(Rect2(0, 236, 584, 64), Color(0.16, 0.42, 0.18))
    var k: float = _shown()
    var end := Vector2(380.0, 236.0 - clampf(h, 0.0, 0.5) * 300.0 - 9.0)
    var at: Vector2 = Vector2(80.0, 60.0).lerp(end, clampf(k * 1.4, 0.0, 1.0))
    c.draw_arc(end + Vector2(8, 2), 24.0, 0.2, PI - 0.2, 16, Color(0.86, 0.72, 0.5), 10.0)
    c.draw_circle(at, 11.0, Color(0.9, 0.9, 0.95))
    if k > 0.75:
        c.draw_string(Gui.bold(), Vector2(20, 44), "%d cm above the grass" % int(h * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GREEN if carried else RED)


func _draw_crease(c: Control) -> void:
    var gap: float = float(data["gap"])    # metres short of the line; negative = home
    c.draw_rect(Rect2(0, 210, 584, 90), Color(0.55, 0.47, 0.32))
    c.draw_rect(Rect2(286, 210, 12, 90), Color.WHITE)
    for i in 3:
        c.draw_rect(Rect2(470 + 12 * i, 80, 6, 130), Gui.ORANGE)
    var k: float = _shown()
    if k > 0.3:
        c.draw_line(Vector2(472, 76), Vector2(440, 44), Color("f5c542"), 6.0)    # bail off
    var px: float = clampf(292.0 - gap * 320.0, 40.0, 440.0)
    var from: float = px - 190.0 + 190.0 * clampf(k * 1.6, 0.0, 1.0)
    c.draw_line(Vector2(from - 150.0, 130), Vector2(from, 204), Color(0.86, 0.72, 0.5), 16.0)
    c.draw_circle(Vector2(from, 204), 8.0, Color(0.86, 0.72, 0.5))
    if k > 0.75:
        var txt: String = "%d cm SHORT" % maxi(int(gap * 100.0), 1) if gap >= 0.0 else "%d cm IN" % maxi(int(-gap * 100.0), 1)
        c.draw_string(Gui.bold(), Vector2(20, 44), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, RED if gap >= 0.0 else GREEN)
