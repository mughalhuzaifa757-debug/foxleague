extends RefCounted
## Touch control widgets in the style of World Cricket Championship:
## spin/swing pad, speed bar, batting direction pad, stance pad, timing bar and round buttons.

const WHITE := Color(1, 1, 1)
const GLASS := Color(0.05, 0.08, 0.14, 0.55)
const BLUE := Color(0.25, 0.6, 1.0)
const ORANGE := Color("fa8c1f")
const PANEL := Color(0.051, 0.071, 0.11, 0.9)
const EDGE := Color(1, 1, 1, 0.16)




class Base extends Control:
    func rbox(fill: Color, radius: int, edge: Color, width: int) -> StyleBoxFlat:
        var s := StyleBoxFlat.new()
        s.bg_color = fill
        s.set_corner_radius_all(radius)
        s.border_color = edge
        s.set_border_width_all(width)
        return s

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


## Small top-down pitch: drag to move the landing spot.
class LandPad extends Base:
    signal changed
    var val: Vector2 = Vector2(0, 0.2)    # x right, y up (further down the pitch), -1..1
    var dragging: bool = false

    func _init() -> void:
        custom_minimum_size = Vector2(140, 300)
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
        var v: Vector2 = (p - size * 0.5) / Vector2(size.x * 0.38, size.y * 0.4)
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(-v.y, -1.0, 1.0))
        queue_redraw()
        changed.emit()

    func set_val(v: Vector2) -> void:
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(v.y, -1.0, 1.0))
        queue_redraw()

    func _draw() -> void:
        draw_style_box(rbox(PANEL, 12, EDGE, 1), Rect2(Vector2.ZERO, size))
        for y in [32.0, size.y - 40.0]:
            draw_rect(Rect2(16, y, size.x - 32, 3), Color(1, 1, 1, 0.8))
        for y in [14.0, size.y - 30.0]:
            draw_rect(Rect2(size.x * 0.5 - 14, y, 28, 8), ORANGE if y < 20.0 else Color.WHITE)
        var at: Vector2 = size * 0.5 + Vector2(val.x * size.x * 0.38, -val.y * size.y * 0.4)
        draw_dashed_line(Vector2(size.x * 0.5, size.y - 34.0), at, Color(1, 1, 1, 0.7), 2.0, 7.0)
        draw_circle(at, 12.0, Color(ORANGE, 0.35))
        draw_arc(at, 12.0, 0.0, TAU, 24, ORANGE, 3.0)


## The ball on a spring. Drag the ball: straight up = a straight ball. Pull it to a side and the
## arrows bend that way, and the ball will move that way after it lands. The further, the more.
class SpringBall extends Base:
    signal changed
    var val: Vector2 = Vector2(0, 0.8)    # x: side, -1..1.  y: stretch, 0.25..1
    var dragging: bool = false
    var caption: String = "SWING"

    func _init() -> void:
        custom_minimum_size = Vector2(200, 200)
        mouse_filter = Control.MOUSE_FILTER_STOP

    func _pivot() -> Vector2:
        return Vector2(size.x * 0.5, size.y * 0.5 + 40.0)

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
        val = Vector2(clampf(d.x / (size.x * 0.4), -1.0, 1.0), clampf(-d.y / (size.y * 0.7), 0.25, 1.0))
        queue_redraw()
        changed.emit()

    func set_val(v: Vector2) -> void:
        val = Vector2(clampf(v.x, -1.0, 1.0), clampf(v.y, 0.25, 1.0))
        queue_redraw()

    func _draw() -> void:
        draw_style_box(rbox(PANEL, 12, EDGE, 1), Rect2(Vector2.ZERO, size))
        draw_line(Vector2(16, size.y * 0.5), Vector2(size.x - 16, size.y * 0.5), EDGE, 2.0)
        draw_line(Vector2(size.x * 0.5, 16), Vector2(size.x * 0.5, size.y - 32), EDGE, 2.0)
        var p0: Vector2 = _pivot()
        var b: Vector2 = p0 + Vector2(val.x * size.x * 0.4, -val.y * (size.y * 0.7))
        draw_line(p0, b, ORANGE, 3.0)
        draw_circle(b, 13.0, ORANGE)
        draw_arc(b, 13.0, 0.0, TAU, 24, Color.WHITE, 2.0)
        _text(caption, Vector2(0, size.y - 10.0), 13, Color(1, 1, 1, 0.8), size.x)


## A bar with a marker that runs to and fro. Tap to stop it and bowl. The red end is a no-ball.
class SpeedBar extends Base:
    signal stopped(v)
    var v: float = 0.0
    var dir: float = 1.0
    var running: bool = false
    var rate: float = 1.0
    const NB_START := 0.93

    func _init() -> void:
        custom_minimum_size = Vector2(68, 300)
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
        var bar := Rect2(4, 0, 60, size.y)
        var n: int = 30
        for i in n:
            var t: float = float(i) / float(n)   # 0 at the bottom
            var col: Color = Color(0.13, 0.77, 0.37).lerp(Color(0.95, 0.77, 0.25), clampf(t * 1.6, 0.0, 1.0))
            if t > 0.62:
                col = Color(0.95, 0.77, 0.25).lerp(Color(0.95, 0.4, 0.2), clampf((t - 0.62) / 0.3, 0.0, 1.0))
            if t >= NB_START - 0.02:
                col = Color(0.88, 0.18, 0.24)
            draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * (t + 1.0 / n), bar.size.x, bar.size.y / n + 1.0), col)
        draw_rect(bar, Color(1, 1, 1, 0.9), false, 2.0)
        _text("NO BALL", Vector2(4, 16), 10, Color.WHITE, 60)
        var py: float = bar.end.y - bar.size.y * v
        draw_rect(Rect2(0, py - 4.0, size.x, 8), Color.WHITE)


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
        var R: float = size.x * 0.38
        draw_circle(c, size.x * 0.5, PANEL)
        draw_arc(c, size.x * 0.5, 0.0, TAU, 48, EDGE, 1.5)
        for i in 24:
            draw_arc(c, R, TAU * i / 24.0, TAU * (i + 0.55) / 24.0, 4, Color(1, 1, 1, 0.3), 2.0)
        _text("OFF", Vector2(12, c.y + 5), 13, Color(1, 1, 1, 0.8), 40)
        _text("LEG", Vector2(size.x - 52, c.y + 5), 13, Color(1, 1, 1, 0.8), 40)
        var tip: Vector2 = c + Vector2(val.x, -val.y) * R
        draw_line(c, tip, Color(ORANGE, 0.8), 3.0)
        draw_circle(tip, 14.0, ORANGE)
        draw_arc(tip, 14.0, 0.0, TAU, 24, Color.WHITE, 2.0)
        _text("BAT DIRECTION", Vector2(0, size.y - 14.0), 11, Color(1, 1, 1, 0.8), size.x)


## Small picture of the crease: drag the batter to stand wider or further forward.
class StancePad extends Base:
    signal changed
    var val: Vector2 = Vector2.ZERO    # x -1..1 sideways, y -1 (back) .. 1 (forward)
    var dragging: bool = false

    func _init() -> void:
        custom_minimum_size = Vector2(160, 160)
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
        draw_style_box(rbox(PANEL, 12, EDGE, 1), Rect2(Vector2.ZERO, size))
        draw_line(Vector2(12, size.y * 0.5), Vector2(size.x - 12, size.y * 0.5), EDGE, 2.0)
        draw_line(Vector2(size.x * 0.5, 12), Vector2(size.x * 0.5, size.y - 26), EDGE, 2.0)
        var at := Vector2(size.x * 0.5 + val.x * size.x * 0.38, size.y * 0.5 - val.y * size.y * 0.3)
        draw_circle(at, 11.0, ORANGE)
        draw_arc(at, 11.0, 0.0, TAU, 20, Color.WHITE, 2.0)
        _text("STANCE", Vector2(0, size.y - 10.0), 13, Color(1, 1, 1, 0.8), size.x)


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
    var square: bool = false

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

    ## Make it a rounded rectangle of this size instead of a circle.
    func rect(w: float, h: float = 56.0) -> RoundBtn:
        custom_minimum_size = Vector2(w, h)
        square = true
        return self

    func _draw() -> void:
        var lit: bool = on or held
        if not square:
            var r: float = size.x * 0.5
            var c := Vector2(r, r)
            draw_circle(c, r - 1.0, ORANGE.darkened(0.2) if held else ORANGE)
            draw_arc(c, r - 1.0, 0.0, TAU, 48, Color.WHITE, 2.0)
            _text(text, Vector2(0, r + 8.0), 22, Color.WHITE, size.x)
            return
        var edge_col: Color = Color.WHITE if lit else (accent if accent == ORANGE else EDGE)
        draw_style_box(rbox(ORANGE if lit else PANEL, 12, edge_col, 2), Rect2(Vector2.ZERO, size))
        _text(text, Vector2(0, size.y * 0.5 + 5.0), 14, Color.WHITE, size.x)
