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
var off_sign: float = 1.0
var bad: Array = []          # indices of fielders that break a rule (drawn in red)
var leg_bad: bool = false
var circle_bad: bool = false


func evaluate(max_out: int) -> Array:
    # ICC T20 fielding restrictions. Returns plain-language problems (empty = legal field).
    var msgs: Array = []
    bad = []
    leg_bad = false
    circle_bad = false
    var outside: Array = []
    var behind: Array = []
    for i in spots.size():
        var s: Vector3 = spots[i]
        if Vector2(s.x, s.z).length() > CIRCLE:
            outside.append(i)
        if s.z > 9.35 and s.x * off_sign < 0.0:
            behind.append(i)
    if outside.size() > max_out:
        circle_bad = true
        bad.append_array(outside)
        msgs.append("%d fielders are outside the circle, only %d allowed%s. Move %d inside the dotted ring." % [outside.size(), max_out, " in the powerplay" if max_out == 2 else "", outside.size() - max_out])
    if behind.size() > 2:
        leg_bad = true
        for i in behind:
            if not bad.has(i):
                bad.append(i)
        msgs.append("%d fielders are behind square on the leg side. Max 2 may stand behind the red line." % behind.size())
    for i in spots.size():
        for j in range(i + 1, spots.size()):
            var a: Vector3 = spots[i]
            var b: Vector3 = spots[j]
            if Vector2(a.x - b.x, a.z - b.z).length() < 1.2:
                if not bad.has(i):
                    bad.append(i)
                if not bad.has(j):
                    bad.append(j)
                if msgs.size() < 3:
                    msgs.append("Fielders %d and %d are standing on the same spot." % [i + 1, j + 1])
    return msgs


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
    if editable and circle_bad:
        out_col = Color(1.0, 0.25, 0.2, 1.0)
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
    if editable:
        # leg-side line: at most two fielders may be behind it
        var ly: float = to_screen(Vector3(0.0, 0.0, 9.35)).y
        var lx0: float = to_screen(Vector3(-R * off_sign, 0.0, 9.35)).x
        var lx1: float = to_screen(Vector3(0.0, 0.0, 9.35)).x
        var lc := Color(1.0, 0.25, 0.2, 1.0) if leg_bad else Color(1.0, 0.6, 0.3, 0.55)
        draw_line(Vector2(lx0, ly), Vector2(lx1, ly), lc, 3.0 if leg_bad else 1.5)
        draw_string(ThemeDB.fallback_font, Vector2(maxf(lx0, lx1) - 130.0, ly - 5.0), "leg side: max 2 behind", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, lc)
    var dots: Array = spots if editable else live
    for i in dots.size():
        var p: Vector2 = to_screen(dots[i])
        var outside: bool = Vector2(dots[i].x, dots[i].z).length() > CIRCLE
        draw_circle(p, rr, team_col)
        draw_arc(p, rr, 0.0, TAU, 16, Color(1, 1, 1, 1.0) if not outside else Color(1, 0.9, 0.3), 2.0)
        if editable and bad.has(i):
            draw_arc(p, rr + 5.0, 0.0, TAU, 20, Color(1.0, 0.2, 0.15, 1.0), 4.0)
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
