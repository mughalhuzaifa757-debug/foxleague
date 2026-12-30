extends Node
## The TV director: cutaway shots with name cards between balls, and the logo wipe around replays.
## Only the picture changes. The match carries on underneath exactly as before.

const Gui := preload("res://gui.gd")

var g: Node = null
var enabled: bool = true
var cam: Camera3D = null
var active: bool = false
var shots: Array = []
var i: int = 0
var t: float = 0.0
var look: Vector3 = Vector3.ZERO
var layer: CanvasLayer
var card: PanelContainer
var lbl_title: Label
var lbl_sub: Label
var lbl_line: Label
var wipe_box: Control


func setup(game: Node) -> void:
    g = game
    enabled = not ("autofull" in OS.get_cmdline_user_args())
    cam = Camera3D.new()
    cam.far = 500.0
    g.add_child(cam)
    layer = CanvasLayer.new()
    layer.layer = 35
    add_child(layer)
    card = PanelContainer.new()
    var sb := Gui.box(Color(0.051, 0.071, 0.11, 0.95), 12, Gui.ORANGE, 0)
    sb.border_width_left = 9
    sb.content_margin_left = 28
    sb.content_margin_right = 30
    sb.content_margin_top = 10
    sb.content_margin_bottom = 12
    card.add_theme_stylebox_override("panel", sb)
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 0)
    card.add_child(vb)
    lbl_title = _label(vb, 30, Color.WHITE)
    lbl_sub = _label(vb, 19, Gui.ORANGE)
    lbl_line = _label(vb, 16, Gui.DIM)
    card.visible = false
    layer.add_child(card)
    # the wipe sits above the replay's own graphics
    var top := CanvasLayer.new()
    top.layer = 50
    add_child(top)
    wipe_box = Control.new()
    wipe_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wipe_box.visible = false
    top.add_child(wipe_box)
    for e in [[Gui.NAVY, -90.0, 1600.0], [Gui.ORANGE, 0.0, 1420.0], [Gui.NAVY, 110.0, 1200.0]]:
        var p := Polygon2D.new()
        var x: float = e[1]
        var w: float = e[2]
        p.polygon = PackedVector2Array([Vector2(x + 220, -20), Vector2(x + 220 + w, -20), Vector2(x + w, 740), Vector2(x, 740)])
        p.color = e[0]
        wipe_box.add_child(p)
    var fox := TextureRect.new()
    fox.texture = load("res://ui_art/fox.png")
    fox.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    fox.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    fox.position = Vector2(620, 240)
    fox.size = Vector2(240, 240)
    wipe_box.add_child(fox)


func _label(parent: Control, size: int, col: Color) -> Label:
    var l := Label.new()
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_font_override("font", Gui.bold())
    l.add_theme_color_override("font_color", col)
    parent.add_child(l)
    return l


## Sweeps the fox logo across the screen, as TV does going into and out of a replay.
func wipe() -> void:
    if not enabled:
        return
    var view: Vector2 = get_viewport().get_visible_rect().size
    var k: float = view.y / 720.0
    wipe_box.scale = Vector2(k, k)
    wipe_box.position = Vector2(-1900.0 * k, 0.0)
    # start mid-screen so the cut underneath is hidden
    wipe_box.position.x = (view.x - 1500.0 * k) * 0.5
    wipe_box.visible = true
    var tw := create_tween()
    tw.tween_interval(0.12)
    tw.tween_property(wipe_box, "position:x", view.x + 100.0 * k, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_callback(func(): wipe_box.visible = false)


## A shot on one player, from in front of him. side moves the camera left or right.
func close(who: Node3D, dist: float, height: float, side: float, fov: float, dur: float, text: Dictionary = {}) -> Dictionary:
    # a little further back than asked: the faces do not hold up to a very tight shot
    return {"who": who, "dist": dist * 1.2, "h": height, "side": side, "fov": fov, "dur": dur, "text": text}


## A fixed shot of a part of the ground.
func wide(pos: Vector3, at: Vector3, fov: float, dur: float, text: Dictionary = {}) -> Dictionary:
    return {"who": null, "pos": pos, "at": at, "fov": fov, "dur": dur, "text": text}


func play(list: Array) -> void:
    if not enabled or list.is_empty():
        return
    shots = list
    i = 0
    active = true
    _start()


func _start() -> void:
    var s: Dictionary = shots[i]
    t = 0.0
    var who = s["who"]
    if who != null and is_instance_valid(who):
        var fwd: Vector3 = who.global_transform.basis.z
        fwd.y = 0.0
        fwd = fwd.normalized()
        var right: Vector3 = fwd.cross(Vector3.UP)
        cam.position = who.position + fwd * float(s["dist"]) + right * float(s["side"]) + Vector3(0.0, float(s["h"]), 0.0)
        look = who.position + Vector3(0.0, 1.15, 0.0)
    elif who == null:
        cam.position = s["pos"]
        look = s["at"]
    cam.fov = float(s["fov"])
    cam.look_at(look, Vector3.UP)
    cam.current = true
    _show_card(s["text"])


func _show_card(d: Dictionary) -> void:
    card.visible = not d.is_empty()
    if d.is_empty():
        return
    lbl_title.text = String(d.get("title", "")).to_upper()
    lbl_sub.text = String(d.get("sub", ""))
    lbl_line.text = String(d.get("line", ""))
    lbl_sub.visible = lbl_sub.text != ""
    lbl_line.visible = lbl_line.text != ""
    var k: float = get_viewport().get_visible_rect().size.y / 720.0
    card.scale = Vector2(k, k)
    card.position = Vector2(-60.0 * k, 470.0 * k)
    card.modulate.a = 0.0
    var tw := create_tween().set_parallel(true)
    tw.tween_property(card, "position:x", 32.0 * k, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tw.tween_property(card, "modulate:a", 1.0, 0.25)


func stop() -> void:
    if not active:
        return
    active = false
    card.visible = false
    g.cam.current = true


## A replay takes over the screen.
func cancel() -> void:
    active = false
    card.visible = false


func _process(delta: float) -> void:
    if not active:
        return
    var s: Dictionary = shots[i]
    t += delta
    var who = s["who"]
    if who != null and is_instance_valid(who):
        # pan with him, like a camera operator
        look = look.lerp(who.position + Vector3(0.0, 1.15, 0.0), 1.0 - exp(-7.0 * delta))
    cam.fov = float(s["fov"]) * (1.0 - 0.07 * clampf(t / float(s["dur"]), 0.0, 1.0))
    cam.look_at(look, Vector3.UP)
    if t >= float(s["dur"]):
        i += 1
        if i >= shots.size():
            stop()
        else:
            _start()


func _unhandled_input(ev: InputEvent) -> void:
    if active and ev is InputEventMouseButton and ev.pressed:
        stop()
        g._tv_skipped()
