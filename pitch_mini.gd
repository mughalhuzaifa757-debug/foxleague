extends Control
## Tiny top-down strip of the pitch: shows both batters, the thrown ball and whether another run is safe.

var show_it: bool = false
var striker_z: float = 9.35
var non_z: float = -8.6
var ball_z: float = 0.0
var ball_vis: bool = false
var status: String = ""
var status_col: Color = Color(1, 1, 1)
var team_col: Color = Color(0.9, 0.2, 0.2)
var running: bool = false


func _init() -> void:
    custom_minimum_size = Vector2(170.0, 64.0)
    size = Vector2(170.0, 64.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _zx(z: float) -> float:
    # bowler's end (z -10) on the left, batter's end (z +10) on the right
    return 16.0 + (clampf(z, -14.0, 14.0) + 14.0) / 28.0 * (size.x - 32.0)


func _draw() -> void:
    draw_rect(Rect2(0, 0, size.x, size.y), Color(0, 0, 0, 0.55), true)
    var py: float = 26.0
    draw_rect(Rect2(_zx(-10.06), py - 7.0, _zx(10.06) - _zx(-10.06), 14.0), Color(0.72, 0.62, 0.4), true)
    for zc in [-8.84, 8.84, -10.06, 10.06]:
        var xx: float = _zx(zc)
        draw_line(Vector2(xx, py - 8.0), Vector2(xx, py + 8.0), Color(1, 1, 1, 0.9 if absf(zc) < 9.5 else 0.45), 1.5)
    # fielding side marker (ball)
    var sc: Color = Color(1.0, 0.95, 0.2)
    draw_circle(Vector2(_zx(striker_z), py - 3.0), 4.5, sc)
    draw_circle(Vector2(_zx(non_z), py + 3.0), 4.5, Color(0.4, 0.8, 1.0))
    if ball_vis:
        draw_circle(Vector2(_zx(ball_z), py), 3.0, Color(1, 0.2, 0.2))
        draw_circle(Vector2(_zx(ball_z), py), 3.0, Color(1, 1, 1), false, 1.0)
    var f: Font = ThemeDB.fallback_font
    if status != "":
        draw_string(f, Vector2(6.0, 55.0), status, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12.0, 14, status_col)
    draw_string(f, Vector2(6.0, 11.0), "BOWL END", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.55))
    draw_string(f, Vector2(size.x - 62.0, 11.0), "BAT END", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.55))
