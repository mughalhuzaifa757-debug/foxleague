extends CanvasLayer
## The third umpire, shown the way a broadcast does it: the real footage of the ball plays on screen
## while the checks are made one after another (front foot, edge, ball tracking, crease), and only
## then does the decision go up. Without footage the same checks still run over the live picture.

signal done

const Gui := preload("res://gui.gd")
const GREEN := Color("1f9d55")
const RED := Color("e02d3c")
const AMBER := Color("fa8c1f")

var g: Node = null               # the match
var rp: Node = null              # replay system; null or no footage = graphics only
var film: bool = false
var data: Dictionary = {}
var ui: Control = null
var wave: Control = null
var head: Label = null
var now_lbl: Label = null
var stages: Array = []
var si: int = -1
var t: float = 0.0
var rows_shown: int = 0
var spike: bool = false


func _ready() -> void:
    layer = 45
    visible = false
    process_mode = Node.PROCESS_MODE_PAUSABLE


## d: {title, diagram: "track"|"edge"|"crease"|"catch", rows: [[label, value, colour]], lines,
## decision, result, reviews, and the numbers the check needs}
func open(d: Dictionary, game: Node) -> void:
    g = game
    rp = g.rp
    data = d
    film = rp != null and rp.open_review()
    if ui != null:
        ui.queue_free()
    ui = Gui.new("")
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(ui)
    (ui.get_child(0) as ColorRect).visible = false
    ui.panel(Rect2(24, 20, 660, 58), Gui.PANEL, 10, Gui.ORANGE)
    ui.icon(Rect2(40, 32, 34, 34), "ic_review_drs", Gui.ORANGE)
    head = ui.label(Rect2(86, 20, 590, 58), "THIRD UMPIRE  ·  " + String(d["title"]), 20)
    var left: int = int(d.get("reviews", -1))
    if left >= 0:
        ui.panel(Rect2(24, 84, 220, 36), Gui.PANEL, 8)
        ui.label(Rect2(38, 84, 200, 36), "REVIEWS LEFT: %d" % left, 15, Gui.DIM)
    ui.panel(Rect2(24, 646, 820, 52), Gui.PANEL, 10)
    now_lbl = ui.label(Rect2(44, 646, 790, 52), "", 19, Color.WHITE)
    ui.button(Rect2(1088, 640, 168, 60), "SKIP  >>", _skip)
    wave = Control.new()
    wave.position = Vector2(300, 470)
    wave.size = Vector2(680, 160)
    wave.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wave.visible = false
    wave.draw.connect(_draw_wave)
    ui.stage.add_child(wave)
    rows_shown = 0
    spike = bool(d.get("spike", false))
    _build_stages()
    si = -1
    visible = true
    _next()


## Each stage: {text, dur, shot: [camera, mark, offset, mark, offset, speed, zoom], kind, rows: [row index]}
func _build_stages() -> void:
    stages = []
    var kind: String = String(data["diagram"])
    var lines: Array = data.get("lines", [])
    if lines.size() > 0:
        stages.append({"text": "Checking the front foot", "dur": 2.4, "kind": "foot", "shot": [31, "rel", -14, "rel", 0, 0.2, 0.8]})
    var n: int = (data["rows"] as Array).size()
    match kind:
        "track":
            stages.append({"text": "Is there bat or glove on it?  UltraEdge", "dur": 3.4, "kind": "edge", "shot": [30, "hit", -9, "hit", 3, 0.1, 0.8]})
            stages.append({"text": "Ball tracking", "dur": 5.6, "kind": "track", "shot": [9, "rel", 0, "hit", 0, 0.55, 0.5], "rows": range(n)})
        "edge":
            stages.append({"text": "Rocking it back and forth on UltraEdge", "dur": 3.8, "kind": "edge", "shot": [30, "hit", -10, "hit", 4, 0.09, 0.8], "rows": range(n)})
        "crease":
            var cam: int = 31 if bool(data.get("bowl_end", false)) else 30
            stages.append({"text": "Looking at the replay, square of the wicket", "dur": 3.2, "kind": "run", "shot": [cam, "break", -30, "break", 8, 0.3, 1.0]})
            stages.append({"text": "Frame by frame: when do the bails come off?", "dur": 3.4, "kind": "frames", "shot": [cam, "break", -8, "break", 0, 0.08, 0.75], "rows": [0]})
            stages.append({"text": "And where is the bat at that moment?", "dur": 3.0, "kind": "line", "shot": [cam, "break", 0, "break", 0, 0.1, 0.55], "rows": [1]})
        "catch":
            stages.append({"text": "Did it carry?", "dur": 3.2, "kind": "run", "shot": [-2, "hit", -20, "end", 0, 0.3, 1.0]})
            stages.append({"text": "Zooming in on the hands", "dur": 3.4, "kind": "frames", "shot": [-2, "end", -10, "end", 0, 0.08, 0.6], "rows": range(n)})
    stages.append({"text": "Decision", "dur": 3.0, "kind": "decision"})


func _next() -> void:
    si += 1
    t = 0.0
    if si >= stages.size():
        _close()
        return
    var s: Dictionary = stages[si]
    now_lbl.text = String(s["text"])
    wave.visible = s["kind"] == "edge"
    if film:
        # the tracking stays up while the decision is shown
        if s["kind"] != "decision":
            rp.clear_marks3d()
        if s.has("shot"):
            var sh: Array = s["shot"]
            rp.cut(sh[0], sh[1], sh[2], sh[3], sh[4], sh[5], sh[6])
    if s["kind"] == "foot":
        s["foot_done"] = false
    elif s["kind"] == "decision":
        _show_decision()


func _add_row(i: int) -> void:
    var r: Array = (data["rows"] as Array)[i]
    _row(String(r[0]), String(r[1]), r[2])


func _row(label: String, value: String, colour: Color) -> void:
    var y: float = 96.0 + 76.0 * rows_shown
    rows_shown += 1
    ui.panel(Rect2(900, y, 356, 68), Gui.PANEL, 10)
    ui.label(Rect2(916, y + 4, 330, 24), label, 13, Gui.DIM)
    ui.panel(Rect2(912, y + 30, 332, 30), colour, 8)
    ui.label(Rect2(912, y + 30, 332, 30), value, 15, Color.WHITE, 1)
    Sfx.play("ui_click")


func _show_decision() -> void:
    var dec: String = String(data["decision"])
    var col: Color = RED if dec == "OUT" else GREEN
    head.text = "DECISION: " + dec
    now_lbl.text = String(data.get("result", dec))
    ui.panel(Rect2(270, 440, 600, 150), col, 18, Color.WHITE)
    ui.label(Rect2(270, 440, 600, 150), dec, 72, Color.WHITE, 1)
    g.stad.show_message(dec, col.lightened(0.2))
    Sfx.play("drs_decision_out" if dec == "OUT" else "ui_click")


func _process(delta: float) -> void:
    if not visible or si < 0 or si >= stages.size():
        return
    t += delta
    var s: Dictionary = stages[si]
    wave.queue_redraw()
    var k: float = t / float(s["dur"])
    match String(s["kind"]):
        "foot":
            if k > 0.65 and not bool(s["foot_done"]):
                s["foot_done"] = true
                _row("FRONT FOOT", "FAIR DELIVERY", GREEN)
        "track":
            if film:
                _draw_track(clampf(k * 1.5, 0.0, 1.0))
        "line":
            if film:
                var z: float = -8.84 if bool(data.get("bowl_end", false)) else 8.84
                var c: Color = RED if float(data["gap"]) >= 0.0 else GREEN
                rp.marks3d([[Vector3(-1.4, 0.03, z), Vector3(1.4, 0.03, z), c, 0.025]])
    var want: Array = s.get("rows", [])
    for i in want.size():
        var due: float = 0.45 + 0.5 * float(i) / float(want.size())
        if k >= due and int(s.get("given", 0)) <= i:
            s["given"] = i + 1
            _add_row(int(want[i]))
    if t >= float(s["dur"]):
        _next()


## The path the ball really took, then where it was going: drawn on the pitch itself.
func _draw_track(k: float) -> void:
    # the real path stops where it met the pad
    var pts: Array = rp.path_points().filter(func(p: Vector3) -> bool: return p.z <= float(data["iz"]))
    if pts.size() < 2:
        return
    var segs: Array = []
    var end := Vector3(float(data["xs"]), maxf(float(data["ys"]), 0.04), 10.06)
    var n: int = int(clampf(k / 0.65, 0.0, 1.0) * (pts.size() - 1))
    for i in n:
        segs.append([pts[i], pts[i + 1], Color(0.95, 0.97, 1.0), 0.03])
    if k > 0.65:
        var from: Vector3 = pts[pts.size() - 1]
        var f: float = clampf((k - 0.65) / 0.35, 0.0, 1.0)
        for i in int(14 * f):
            if i % 2 == 0:
                segs.append([from.lerp(end, i / 14.0), from.lerp(end, (i + 1) / 14.0), AMBER, 0.055])
        _disc(segs, from, Color("48d1ff"))
    var bounce := Vector3(float(data["px"]), 0.04, float(data["pz"]))
    if n > 0 and (pts[n] as Vector3).z >= bounce.z - 0.3:
        _disc(segs, bounce, RED)
    rp.marks3d(segs)


func _disc(segs: Array, p: Vector3, c: Color) -> void:
    segs.append([p + Vector3(-0.07, 0, 0), p + Vector3(0.07, 0, 0), c, 0.07])


func _draw_wave() -> void:
    wave.draw_rect(Rect2(0, 0, 680, 160), Color(0.03, 0.05, 0.08, 0.9))
    var f: Font = Gui.bold()
    var s: Dictionary = stages[si]
    var k: float = clampf(t / (float(s["dur"]) * 0.8), 0.0, 1.0)
    var pts := PackedVector2Array()
    for i in int(170 * k) + 1:
        var x: float = i * 4.0
        var a: float = 4.0 + 3.0 * sin(x * 0.31)
        if spike:
            a += 62.0 * exp(-pow((x - 480.0) / 14.0, 2.0))
        pts.append(Vector2(x, 88.0 + a * sin(x * 0.9)))
    if pts.size() > 1:
        wave.draw_polyline(pts, Color("48d1ff"), 2.0)
    wave.draw_dashed_line(Vector2(480, 10), Vector2(480, 150), AMBER, 2.0, 7.0)
    wave.draw_string(f, Vector2(14, 22), "ULTRA EDGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AMBER)
    wave.draw_string(f, Vector2(492, 22), "BALL PASSES BAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
    if k > 0.8:
        wave.draw_string(f, Vector2(492, 150), "SPIKE" if spike else "NO SPIKE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, RED if spike else GREEN)


## Straight to the decision.
func _skip() -> void:
    if si >= stages.size() - 1:
        _close()
        return
    si = stages.size() - 2
    _next()


func _close() -> void:
    visible = false
    si = stages.size()
    if film:
        rp.close_review()
    done.emit()
