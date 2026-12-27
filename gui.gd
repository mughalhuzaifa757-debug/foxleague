extends Control
## A screen drawn on the 1280 x 720 design grid, scaled to fit the phone. Layouts follow the FOX League UI designs.

const ORANGE := Color("fa8c1f")
const NAVY := Color("0d121c")
const PANEL := Color(0.051, 0.071, 0.11, 0.93)
const ROW := Color(0.11, 0.13, 0.18, 0.95)
const EDGE := Color(1, 1, 1, 0.14)
const DIM := Color(0.72, 0.75, 0.82)

var stage: Control
var back_tex: TextureRect
static var _bold: Font


func _init(bg: String = "bg_menu") -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    var c := ColorRect.new()
    c.color = NAVY
    c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(c)
    if bg != "":
        back_tex = TextureRect.new()
        back_tex.texture = load("res://ui_art/%s.png" % bg)
        back_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        back_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        back_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        add_child(back_tex)
    stage = Control.new()
    stage.size = Vector2(1280, 720)
    stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(stage)
    resized.connect(_layout)


func _ready() -> void:
    _layout()


func _layout() -> void:
    var s: float = minf(size.x / 1280.0, size.y / 720.0)
    stage.scale = Vector2(s, s)
    stage.position = (size - Vector2(1280, 720) * s) * 0.5


func clear() -> void:
    for c in stage.get_children():
        stage.remove_child(c)
        c.queue_free()


static func bold() -> Font:
    if _bold == null:
        var f := FontVariation.new()
        f.base_font = ThemeDB.fallback_font
        f.variation_embolden = 0.7
        _bold = f
    return _bold


static func box(fill: Color, radius: int = 12, edge: Color = EDGE, width: int = 1) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = fill
    s.set_corner_radius_all(radius)
    s.border_color = edge
    s.set_border_width_all(width)
    return s


func panel(r: Rect2, fill: Color = PANEL, radius: int = 14, edge: Color = EDGE, parent: Control = null) -> Panel:
    var p := Panel.new()
    p.position = r.position
    p.size = r.size
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    p.add_theme_stylebox_override("panel", box(fill, radius, edge))
    (parent if parent else stage).add_child(p)
    return p


func label(r: Rect2, text: String, sz: int = 18, col: Color = Color.WHITE, align: int = 0, heavy: bool = true, parent: Control = null) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", sz)
    l.add_theme_color_override("font_color", col)
    if heavy:
        l.add_theme_font_override("font", bold())
    l.horizontal_alignment = align
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    (parent if parent else stage).add_child(l)
    l.clip_text = true
    l.position = r.position
    l.size = r.size
    return l


func para(r: Rect2, text: String, sz: int = 18, col: Color = DIM, parent: Control = null) -> Label:
    var l := label(r, text, sz, col, 0, false, parent)
    l.clip_text = false
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    l.size = r.size
    return l


func icon(r: Rect2, name: String, col: Color = Color.WHITE, parent: Control = null) -> TextureRect:
    var t := TextureRect.new()
    t.texture = load("res://ui_art/%s.png" % name)
    t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    t.modulate = col
    t.mouse_filter = Control.MOUSE_FILTER_IGNORE
    (parent if parent else stage).add_child(t)
    t.position = r.position
    t.size = r.size
    return t


## A button. on = the filled orange style.
func button(r: Rect2, text: String, cb: Callable, on: bool = false, sz: int = 18, parent: Control = null) -> Button:
    var b := Button.new()
    b.text = text
    b.add_theme_font_override("font", bold())
    b.add_theme_font_size_override("font_size", sz)
    var fill: Color = ORANGE if on else PANEL
    var edge: Color = Color(1, 1, 1, 0.75) if on else EDGE
    for k in ["normal", "hover", "disabled", "focus"]:
        b.add_theme_stylebox_override(k, box(Color(0, 0, 0, 0) if k == "focus" else fill, 12, edge, 2 if on else 1))
    b.add_theme_stylebox_override("pressed", box(ORANGE.darkened(0.2), 12, Color.WHITE, 2))
    for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
        b.add_theme_color_override(k, Color.WHITE)
    b.pressed.connect(cb)
    b.pressed.connect(func(): Sfx.play("ui_back" if text.ends_with("BACK") else "ui_click", -4.0))
    (parent if parent else stage).add_child(b)
    b.position = r.position
    b.size = r.size
    return b


func header(title: String, back: Callable) -> void:
    button(Rect2(32, 32, 112, 56), "‹ BACK", back)
    label(Rect2(164, 32, 700, 56), title, 32)
