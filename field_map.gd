extends Control
## Top-down map of the ground. Small live radar during play, or an editor where fielders can be dragged.
## The map is drawn the way the broadcast camera sees the pitch: the batter is at the top.

signal changed

const R := 62.0
const CIRCLE := 27.4

var editable: bool = false
var spots: Array = []        # Vector3 positions of the nine fielders (ground coordinates)
var live: Array = []         # Vector3 positions of everybody (radar mode)
var keeper := Vector3(0.0, 0.0, 14.0)
var bowler := Vector3(0.0, 0.0, -12.0)
var ball := Vector3.ZERO
var show_ball: bool = false
var team_col := Color(0.9, 0.2, 0.2)
var max_outside: int = 5
var drag_i: int = -1


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP if editable else Control.MOUSE_FILTER_IGNORE


func _scale() -> float:
    return minf(size.x, size.y) * 0.5 / (R * 1.04)


func to_screen(g: Vector3) -> Vector2:
    var k: float = _scale()
    return Vector2(size.x * 0.5 - g.x * k, size.y * 0.5 - g.z * k)


func to_ground(p: Vector2) -> Vector3:
    var k: float = _scale()
    return Vector3((size.x * 0.5 - p.x) / k, 0.0, (size.y * 0.5 - p.y) / k)


func outside_count() -> int:
    var n: int = 0
    for s in spots:
        if Vector2(s.x, s.z).length() > CIRCLE:
            n += 1
    return n


func _draw() -> void:
    var c := Vector2(size.x * 0.5, size.y * 0.5)
    var k: float = _scale()
    if not editable:
        draw_circle(c, R * k + 4.0, Color(0, 0, 0, 0.35))
    draw_circle(c, R * k, Color(0.12, 0.38, 0.16, 0.92 if editable else 0.75))
    draw_arc(c, R * k, 0.0, TAU, 64, Color(1, 1, 1, 0.9), 2.0)
    var out_col := Color(1, 1, 1, 0.7)
    var seg: int = 48
    for i in seg:
        if i % 2 == 0:
            var a0: float = TAU * float(i) / float(seg)
            var a1: float = TAU * float(i + 1) / float(seg)
            draw_arc(c, CIRCLE * k, a0, a1, 4, out_col, 2.0)
    var pw: float = 3.05 * k
    var ph: float = 20.12 * k
    draw_rect(Rect2(c.x - pw * 0.5, c.y - ph * 0.5, pw, ph), Color(0.76, 0.66, 0.46, 1.0))
    var rr: float = maxf(3.0, 4.0 * k * 0.5 + 2.0)
    if editable:
        rr = 15.0
    # keeper and bowler
    draw_circle(to_screen(keeper), rr, Color(0.95, 0.85, 0.2))
    draw_circle(to_screen(bowler), rr, Color(0.95, 0.5, 0.15))
    var dots: Array = spots if editable else live
    for i in dots.size():
        var p: Vector2 = to_screen(dots[i])
        var outside: bool = Vector2(dots[i].x, dots[i].z).length() > CIRCLE
        draw_circle(p, rr, team_col)
        draw_arc(p, rr, 0.0, TAU, 16, Color(1, 1, 1, 1.0) if not outside else Color(1, 0.9, 0.3), 2.0)
        if editable:
            draw_string(ThemeDB.fallback_font, p + Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))
    if show_ball and not editable:
        draw_circle(to_screen(ball), 4.0, Color(1, 0.95, 0.4))


func _gui_input(ev: InputEvent) -> void:
    if not editable:
        return
    if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
        if ev.pressed:
            drag_i = -1
            var best: float = 56.0
            for i in spots.size():
                var d: float = to_screen(spots[i]).distance_to(ev.position)
                if d < best:
                    best = d
                    drag_i = i
        else:
            drag_i = -1
    elif ev is InputEventMouseMotion and drag_i >= 0:
        var g: Vector3 = to_ground(ev.position)
        var v := Vector2(g.x, g.z)
        if v.length() > R - 2.0:
            v = v.normalized() * (R - 2.0)
        # keep fielders off the pitch itself
        if absf(v.x) < 2.2 and absf(v.y) < 11.8:
            v.x = 2.2 if v.x >= 0.0 else -2.2
        spots[drag_i] = Vector3(v.x, 0.0, v.y)
        changed.emit()
        queue_redraw()
