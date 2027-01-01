extends CanvasLayer
## Loading screen from the splash design, with the fox hopping along the progress bar while a match opens.

const Gui := preload("res://gui.gd")
const TIPS := [
    "Watch the pitch marker early to time your front-foot drives through the gap.",
    "Press BOWL when the speed bar is near the top for pace, but the red part is a no ball.",
    "Change the field before the over when a batter keeps finding the same gap.",
    "A lofted shot clears the ring, but a mistimed one goes straight to a fielder.",
    "Pull the swing ball further to one side for more movement after it lands.",
]
const BAR := Rect2(305, 527, 672, 16)

var fill: Panel
var fox: TextureRect
var pct: Label
var p: float = 0.0
var t: float = 0.0


func _ready() -> void:
    layer = 20
    process_mode = Node.PROCESS_MODE_ALWAYS
    var g := Gui.new("bg_menu")
    add_child(g)
    g.icon(Rect2(540, 110, 200, 200), "fox")
    g.label(Rect2(0, 340, 1280, 80), "FOX LEAGUE", 68, Color.WHITE, 1)
    g.label(Rect2(0, 424, 1280, 28), "T20 CRICKET CHAMPIONSHIP", 17, Gui.DIM, 1)
    g.panel(Rect2(280, 482, 720, 76))
    g.label(Rect2(305, 496, 400, 22), "LOADING STADIUM & SQUADS...", 13)
    pct = g.label(Rect2(877, 496, 100, 22), "0%", 14, Gui.ORANGE, 2)
    g.panel(BAR, Color(1, 1, 1, 0.14), 8, Color(0, 0, 0, 0))
    fill = g.panel(Rect2(BAR.position, Vector2(16, 16)), Gui.ORANGE, 8, Color(0, 0, 0, 0))
    fox = g.icon(Rect2(BAR.position, Vector2(56, 56)), "fox")
    fox.pivot_offset = Vector2(28, 28)
    g.panel(Rect2(200, 592, 880, 64))
    g.panel(Rect2(221, 609, 72, 30), Color(0.98, 0.55, 0.12, 0.18), 15, Color(0.98, 0.55, 0.12, 0.55))
    g.label(Rect2(221, 609, 72, 30), "TIP", 12, Gui.ORANGE, 1)
    g.label(Rect2(309, 592, 750, 64), TIPS[randi() % TIPS.size()], 16)
    _move()


func _move() -> void:
    pct.text = "%d%%" % int(p * 100.0)
    fill.size.x = maxf(16.0, BAR.size.x * p)
    var hop: float = absf(sin(t * 9.0))
    fox.position = Vector2(BAR.position.x + BAR.size.x * p - 28.0, BAR.position.y - 44.0 - 22.0 * hop)
    fox.rotation = sin(t * 9.0) * 0.18


func _process(delta: float) -> void:
    var d: float = minf(delta, 0.1)
    t += d
    # quick to 90 percent, then creeping while the players are still being made
    p = minf(p + d * 0.6, 0.9) if p < 0.9 else minf(p + d * 0.02, 0.98)
    _move()


## Runs the fox most of the way, then calls `load_it` (the slow part). If that returns a match,
## the screen stays until the match says it is built.
func run(load_it: Callable) -> void:
    while p < 0.9:
        await get_tree().process_frame
    var made = load_it.call()
    if made != null and not made.is_built:
        await made.built
    p = 1.0
    _move()
    await get_tree().process_frame
    await get_tree().process_frame
    queue_free()
