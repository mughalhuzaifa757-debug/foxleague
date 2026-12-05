extends RefCounted
## Touch control widgets in the style of World Cricket Championship:
## spin/swing pad, speed bar, batting direction pad, stance pad, timing bar and round buttons.

const WHITE := Color(1, 1, 1)
const GLASS := Color(0.05, 0.08, 0.14, 0.55)
const BLUE := Color(0.25, 0.6, 1.0)


class Base extends Control:
    func _text(s: String, pos: Vector2, fsize: int, col: Color, width: float = -1.0) -> void:
        draw_string(ThemeDB.fallback_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, fsize, col)

    func _ball(at: Vector2, r: float) -> void:
        draw_circle(at, r, Color(1, 1, 1))
        draw_arc(at, r * 0.62, -0.6, 0.6, 12, Color(0.8, 0.1, 0.1), 2.0)
        draw_arc(at, r * 0.62, PI - 0.6, PI + 0.6, 12, Color(0.8, 0.1, 0.1), 2.0)

    func _brackets(rect: Rect2, col: Color) -> void:
        var l: float = minf(rect.size.x, rect.size.y) * 0.18
        var p: Vector2 = rect.position
        var q: Vector2 = rect.end
        for corner in [[p, Vector2(1, 0), Vector2(0, 1)], [Vector2(q.x, p.y), Vector2(-1, 0), Vector2(0, 1)],
                [Vector2(p.x, q.y), Vector2(1, 0), Vector2(0, -1)], [q, Vector2(-1, 0), Vector2(0, -1)]]:
            var o: Vector2 = corner[0]
            draw_line(o, o + corner[1] * l, col, 3.0)
            draw_line(o, o + corner[2] * l, col, 3.0)


## Joystick-style pad: drag the ball to move the landing spot over the pitch.
class LandPad extends Base:
    signal changed
    var val: Vector2 = Vector2(0, 0.2)    # x right, y up (further down the pitch), -1..1
    var dragging: bool = false

    func _init() -> void:
        custom_minimum_size = Vector2(200, 200)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            dragging = (ev as InputEventMouseButton).pressed
            if dragging:
                _set_from((ev as InputEventMouseButton).position)
            accept_event()
        elif ev is InputEventMouseMotion and dragging:
            _set_from((ev as InputEventMouseMotion).position)
            accept_event()

    func _set_from(p: Vector2) -> void:
        var v: Vector2 = (p - size * 0.5) / (size.x * 0.4)
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(-v.y, -1.0, 1.0))
        queue_redraw()
        changed.emit()

    func set_val(v: Vector2) -> void:
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(v.y, -1.0, 1.0))
        queue_redraw()

    func _draw() -> void:
        var c: Vector2 = size * 0.5
        var R: float = size.x * 0.4
        _brackets(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(1, 1, 1, 0.85))
        var b: Vector2 = c + Vector2(val.x, -val.y) * R
        for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
            var tip: Vector2 = b + d * 36.0
            var perp := Vector2(-d.y, d.x)
            draw_colored_polygon(PackedVector2Array([tip + d * 9.0, tip - d * 4.0 + perp * 8.0, tip - d * 4.0 - perp * 8.0]), Color(0.25, 0.6, 1.0))
        _ball(b, 24.0)
        _text("LANDING SPOT", Vector2(0, size.y - 2.0), 15, Color(1, 1, 1, 0.8), size.x)


## The ball on a spring. Drag the ball: straight up = a straight ball. Pull it to a side and the
## arrows bend that way, and the ball will move that way after it lands. The further, the more.
class SpringBall extends Base:
    signal changed
    var val: Vector2 = Vector2(0, 0.8)    # x: side, -1..1.  y: stretch, 0.25..1
    var dragging: bool = false
    var caption: String = "SWING"

    func _init() -> void:
        custom_minimum_size = Vector2(230, 250)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _pivot() -> Vector2:
        return Vector2(size.x * 0.5, size.y - 34.0)

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            dragging = (ev as InputEventMouseButton).pressed
            if dragging:
                _set_from((ev as InputEventMouseButton).position)
            accept_event()
        elif ev is InputEventMouseMotion and dragging:
            _set_from((ev as InputEventMouseMotion).position)
            accept_event()

    func _set_from(p: Vector2) -> void:
        var d: Vector2 = p - _pivot()
        val = Vector2(clampf(d.x / (size.x * 0.4), -1.0, 1.0), clampf(-d.y / (size.y - 90.0), 0.25, 1.0))
        queue_redraw()
        changed.emit()

    func set_val(v: Vector2) -> void:
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(v.y, 0.25, 1.0))
        queue_redraw()

    func _draw() -> void:
        var p0: Vector2 = _pivot()
        var b: Vector2 = p0 + Vector2(val.x * size.x * 0.4, -val.y * (size.y - 90.0))
        var ctrl := Vector2(p0.x, lerpf(p0.y, b.y, 0.65))
        draw_circle(p0, 9.0, Color(1, 1, 1, 0.6))
        var n: int = 6
        for i in n:
            var t: float = (float(i) + 0.6) / float(n)
            var q: Vector2 = p0.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
            var t2: float = t + 0.04
            var q2: Vector2 = p0.lerp(ctrl, t2).lerp(ctrl.lerp(b, t2), t2)
            var d: Vector2 = (q2 - q).normalized()
            var perp := Vector2(-d.y, d.x)
            var sz: float = lerpf(8.0, 14.0, t)
            draw_colored_polygon(PackedVector2Array([q + d * sz, q - d * sz * 0.2 + perp * sz, q - d * sz * 0.2 - perp * sz]), Color(0.25, 0.6, 1.0, lerpf(0.6, 1.0, t)))
        _ball(b, 26.0)
        _text(caption, Vector2(0, size.y - 2.0), 15, Color(1, 1, 1, 0.8), size.x)


## A bar with a marker that runs to and fro. Tap to stop it and bowl. The red end is a no-ball.
class SpeedBar extends Base:
    signal stopped(v)
    var v: float = 0.0
    var dir: float = 1.0
    var running: bool = false
    var rate: float = 1.0
    const NB_START := 0.93

    func _init() -> void:
        custom_minimum_size = Vector2(320, 78)
        mouse_filter = Control.MOUSE_FILTER_STOP
        set_process(false)

    func start() -> void:
        v = 0.0
        dir = 1.0
        running = true
        set_process(true)
        queue_redraw()

    func halt() -> void:
        running = false
        set_process(false)

    func _process(delta: float) -> void:
        if not running:
            return
        v += dir * rate * delta
        if v >= 1.0:
            v = 1.0
            dir = -1.0
        elif v <= 0.0:
            v = 0.0
            dir = 1.0
        queue_redraw()

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
            if running:
                running = false
                set_process(false)
                queue_redraw()
                stopped.emit(v)
            accept_event()

    func is_no_ball() -> bool:
        return v >= NB_START

    func _draw() -> void:
        var bw: float = size.x - 20.0
        var bar := Rect2(Vector2(10, 6), Vector2(bw, 30))
        var n: int = 24
        for i in n:
            var t0: float = float(i) / float(n)
            var col: Color = Color(0.2, 0.6, 1.0).lerp(Color(0.2, 0.85, 0.35), clampf(t0 * 2.0, 0.0, 1.0))
            if t0 > 0.5:
                col = Color(0.2, 0.85, 0.35).lerp(Color(1.0, 0.65, 0.1), clampf((t0 - 0.5) * 2.0, 0.0, 1.0))
            if t0 >= NB_START - 0.02:
                col = Color(0.9, 0.12, 0.12)
            draw_rect(Rect2(bar.position + Vector2(bw * t0, 0), Vector2(bw / float(n) + 1.0, bar.size.y)), col)
        draw_rect(bar, Color(1, 1, 1, 0.9), false, 2.0)
        var px: float = bar.position.x + bw * v
        draw_colored_polygon(PackedVector2Array([Vector2(px, bar.position.y + bar.size.y + 2.0), Vector2(px - 11.0, bar.position.y + bar.size.y + 20.0), Vector2(px + 11.0, bar.position.y + bar.size.y + 20.0)]), Color(1, 1, 1))
        _text("TAP TO BOWL  (red = no ball)", Vector2(0, size.y - 4.0), 15, Color(1, 1, 1, 0.85), size.x)


## Batting direction pad: drag to aim, the direction stays until changed.
class DirPad extends Base:
    signal changed
    var val: Vector2 = Vector2(0, 0.6)   # x right, y up (straight), magnitude = power

    var dragging: bool = false

    func _init() -> void:
        custom_minimum_size = Vector2(200, 200)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            dragging = (ev as InputEventMouseButton).pressed
            if dragging:
                _set_from((ev as InputEventMouseButton).position)
            accept_event()
        elif ev is InputEventMouseMotion and dragging:
            _set_from((ev as InputEventMouseMotion).position)
            accept_event()

    func _set_from(p: Vector2) -> void:
        var v: Vector2 = (p - size * 0.5) / (size.x * 0.4)
        if v.length() > 1.0:
            v = v.normalized()
        val = Vector2(v.x, -v.y)
        queue_redraw()
        changed.emit()

    func _draw() -> void:
        var c: Vector2 = size * 0.5
        var R: float = size.x * 0.4
        draw_circle(c, size.x * 0.46, Color(0.05, 0.08, 0.14, 0.5))
        draw_arc(c, R, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)
        draw_arc(c, R * 0.25, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 2.0)
        var tip: Vector2 = c + Vector2(val.x, -val.y) * R
        draw_line(c, tip, Color(1.0, 0.85, 0.2), 6.0)
        var d: Vector2 = Vector2(val.x, -val.y).normalized()
        var perp := Vector2(-d.y, d.x)
        draw_colored_polygon(PackedVector2Array([tip + d * 14.0, tip - d * 4.0 + perp * 12.0, tip - d * 4.0 - perp * 12.0]), Color(1.0, 0.85, 0.2))
        draw_circle(c, 12.0, Color(1, 1, 1, 0.9))
        _text("DIRECTION", Vector2(0, size.y - 4.0), 16, Color(1, 1, 1, 0.8), size.x)
        _text("centre = defend", Vector2(0, 16.0), 14, Color(1, 1, 1, 0.55), size.x)


## Small picture of the crease: drag the batter to stand wider or further forward.
class StancePad extends Base:
    signal changed
    var val: Vector2 = Vector2.ZERO    # x -1..1 sideways, y -1 (back) .. 1 (forward)
    var dragging: bool = false

    func _init() -> void:
        custom_minimum_size = Vector2(210, 120)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            dragging = (ev as InputEventMouseButton).pressed
            if dragging:
                _set_from((ev as InputEventMouseButton).position)
            accept_event()
        elif ev is InputEventMouseMotion and dragging:
            _set_from((ev as InputEventMouseMotion).position)
            accept_event()

    func _set_from(p: Vector2) -> void:
        var x: float = clampf((p.x - size.x * 0.5) / (size.x * 0.38), -1.0, 1.0)
        var y: float = clampf((size.y * 0.5 - p.y) / (size.y * 0.3), -1.0, 1.0)
        val = Vector2(x, y)
        queue_redraw()
        changed.emit()

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.14, 0.45))
        draw_rect(Rect2(size.x * 0.3, 0, size.x * 0.4, size.y), Color(0.7, 0.58, 0.38, 0.45))
        draw_line(Vector2(size.x * 0.2, size.y * 0.5), Vector2(size.x * 0.8, size.y * 0.5), Color(1, 1, 1, 0.9), 2.0)
        draw_line(Vector2(size.x * 0.2, size.y * 0.15), Vector2(size.x * 0.8, size.y * 0.15), Color(1, 1, 1, 0.5), 2.0)
        var at := Vector2(size.x * 0.5 + val.x * size.x * 0.38, size.y * 0.5 - val.y * size.y * 0.3)
        draw_circle(at, 14.0, Color(1.0, 0.85, 0.2))
        draw_arc(at, 14.0, 0.0, TAU, 20, Color(1, 1, 1), 2.0)
        _text("STANCE", Vector2(0, size.y - 4.0), 15, Color(1, 1, 1, 0.8), size.x)


## Red - yellow - green - yellow - red. The pointer slides to the green when the ball is in the hitting zone.
class TimingBar extends Base:
    var p: float = 1.0

    func _init() -> void:
        custom_minimum_size = Vector2(420, 26)
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func set_p(v: float) -> void:
        p = clampf(v, 0.0, 1.0)
        queue_redraw()

    func _draw() -> void:
        var cols: Array = [Color(0.85, 0.15, 0.1), Color(0.95, 0.7, 0.1), Color(0.2, 0.85, 0.3), Color(0.95, 0.7, 0.1), Color(0.85, 0.15, 0.1)]
        var w: Array = [0.2, 0.17, 0.26, 0.17, 0.2]
        var x: float = 0.0
        for i in 5:
            draw_rect(Rect2(x * size.x, 0, w[i] * size.x + 1.0, size.y), cols[i])
            x += float(w[i])
        draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.85), false, 2.0)
        var px: float = p * size.x
        draw_colored_polygon(PackedVector2Array([Vector2(px, size.y + 1.0), Vector2(px - 9.0, size.y + 15.0), Vector2(px + 9.0, size.y + 15.0)]), Color(1, 1, 1))


## A round glass button. Toggle ones stay lit when switched on.
class RoundBtn extends Base:
    signal pressed
    signal toggled(on)
    var text: String = ""
    var toggle: bool = false
    var on: bool = false
    var accent: Color = Color(0.2, 0.85, 0.35)
    var held: bool = false

    func _init(t: String = "", is_toggle: bool = false, r: float = 48.0, col: Color = Color(0.2, 0.85, 0.35)) -> void:
        text = t
        toggle = is_toggle
        accent = col
        custom_minimum_size = Vector2(r * 2.0, r * 2.0 + 6.0)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func set_on(v: bool) -> void:
        on = v
        queue_redraw()

    func _gui_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
            if (ev as InputEventMouseButton).pressed:
                held = true
                if toggle:
                    on = not on
                    toggled.emit(on)
                else:
                    pressed.emit()
                queue_redraw()
            else:
                held = false
                queue_redraw()
            accept_event()

    func _draw() -> void:
        var r: float = size.x * 0.5
        var c := Vector2(r, r)
        var lit: bool = on or held
        draw_circle(c, r - 2.0, accent.darkened(0.2) if lit else Color(0.08, 0.1, 0.16, 0.65))
        draw_arc(c, r - 2.0, 0.0, TAU, 40, accent if lit else Color(1, 1, 1, 0.55), 4.0)
        var fs: int = 22 if text.length() <= 4 else (16 if text.length() <= 6 else 13)
        _text(text, Vector2(0, r + float(fs) * 0.35), fs, Color(1, 1, 1), size.x)
