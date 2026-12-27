extends RefCounted
## Small helpers to build the menus and the match HUD in code.

const ACCENT := Color(0.98, 0.55, 0.12)
const DARK := Color(0.051, 0.071, 0.11, 0.93)


static func box(c: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = c
    s.set_corner_radius_all(radius)
    s.content_margin_left = 14
    s.content_margin_right = 14
    s.content_margin_top = 8
    s.content_margin_bottom = 8
    if bw > 0:
        s.border_color = border
        s.set_border_width_all(bw)
    return s


static func make_theme() -> Theme:
    var th := Theme.new()
    th.default_font_size = 24
    th.set_stylebox("normal", "Button", box(Color(0.11, 0.13, 0.18, 1.0), 12, Color(1, 1, 1, 0.14), 1))
    th.set_stylebox("hover", "Button", box(Color(0.22, 0.27, 0.36, 1.0)))
    th.set_stylebox("pressed", "Button", box(ACCENT.darkened(0.15)))
    th.set_stylebox("disabled", "Button", box(Color(0.12, 0.13, 0.16, 1.0)))
    th.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), 12, ACCENT, 3))
    th.set_color("font_color", "Button", Color(0.95, 0.96, 1.0))
    th.set_color("font_pressed_color", "Button", Color(0.05, 0.05, 0.08))
    th.set_color("font_hover_pressed_color", "Button", Color(0.05, 0.05, 0.08))
    th.set_stylebox("panel", "PanelContainer", box(DARK, 18, Color(1, 1, 1, 0.12), 2))
    return th


static func label(text: String, size: int = 24, color: Color = Color(1, 1, 1)) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l


static func wrap_label(text: String, size: int, width: float) -> Label:
    var l := label(text, size)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size = Vector2(width, 0)
    return l


static func hud_label(parent: Control, size: int) -> Label:
    var l := label("", size)
    l.add_theme_color_override("font_outline_color", Color.BLACK)
    l.add_theme_constant_override("outline_size", 8)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(l)
    return l


static func button(text: String, cb: Callable, w: float = 280.0, h: float = 58.0) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(w, h)
    b.pressed.connect(cb)
    b.pressed.connect(func(): Sfx.play("ui_back" if text == "Back" else "ui_click", -4.0))
    return b


## Returns {"panel", "box"}. Panel is centred; box is a VBox inside it.
## full = true makes the panel fill most of the screen (for tall screens), so nothing runs off the screen.
static func make_panel(parent: Control, width: float, full: bool = false) -> Dictionary:
    var panel := PanelContainer.new()
    if full:
        panel.anchor_left = 0.03
        panel.anchor_right = 0.97
        panel.anchor_top = 0.04
        panel.anchor_bottom = 0.96
        panel.offset_left = 0.0
        panel.offset_right = 0.0
        panel.offset_top = 0.0
        panel.offset_bottom = 0.0
    else:
        panel.custom_minimum_size = Vector2(width, 0)
        panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
        panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
        panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_bottom", 12)
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 10)
    vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(vb)
    panel.add_child(margin)
    parent.add_child(panel)
    panel.visible = false
    return {"panel": panel, "box": vb}


## Move the middle children of a VBox into a scroll area that fills the free space.
## The first keep_top and last keep_bottom children (title, buttons) stay fixed and always visible.
static func scrollify(box: VBoxContainer, keep_top: int, keep_bottom: int) -> ScrollContainer:
    var kids: Array = box.get_children()
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var inner := VBoxContainer.new()
    inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_theme_constant_override("separation", 10)
    scroll.add_child(inner)
    for i in range(keep_top, kids.size() - keep_bottom):
        box.remove_child(kids[i])
        inner.add_child(kids[i])
    box.add_child(scroll)
    box.move_child(scroll, keep_top)
    return scroll


static func row(parent: Control, text: String, control: Control, label_w: float = 240.0) -> void:
    var r := HBoxContainer.new()
    r.add_theme_constant_override("separation", 12)
    var l := label(text, 22)
    l.custom_minimum_size = Vector2(label_w, 0)
    r.add_child(l)
    r.add_child(control)
    parent.add_child(r)


static func hbox(parent: Control, sep: int = 12) -> HBoxContainer:
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", sep)
    parent.add_child(h)
    return h


## Design height the layouts were built for. At lower graphics presets the viewport is smaller, so
## UI roots are scaled down and given a bigger logical size, and every screen keeps the same layout.
const DESIGN_H := 720.0


static func ui_scale(vp: Vector2) -> float:
    return clampf(vp.y / DESIGN_H, 0.4, 2.0)


static func fit(c: Control) -> void:
    var apply := func() -> void:
        if not is_instance_valid(c) or not c.is_inside_tree():
            return
        var vp: Vector2 = c.get_viewport().get_visible_rect().size
        var s: float = ui_scale(vp)
        c.set_anchors_preset(Control.PRESET_TOP_LEFT)
        c.scale = Vector2(s, s)
        c.position = Vector2.ZERO
        c.size = vp / s
    apply.call()
    c.get_viewport().size_changed.connect(apply)
