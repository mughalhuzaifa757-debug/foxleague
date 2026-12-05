extends Control
## Match HUD: broadcast scoreboard, messages, bowling controls, pointer capture and pop-up questions.

signal pointer(kind, pos)       # kind: "press", "drag", "release"
signal bowl_pressed
signal pause_pressed
signal answered(tag, idx)
signal controls_changed
signal field_pressed
signal length_picked(z)

const UI := preload("res://ui_kit.gd")

var theme_ref: Theme
var capture: Control
var board: PanelContainer
var lbl_team: Label
var lbl_score: Label
var lbl_bats: Label
var lbl_bowl: Label
var lbl_over: Label
var lbl_chase: Label
var logo_rect: TextureRect
var lbl_msg: Label
var lbl_sub: Label
var lbl_hint: Label
var lbl_speed: Label
var btn_pause: Button
var bowl_panel: PanelContainer
var lbl_bowler: Label
var sld_pace: HSlider
var lbl_pace: Label
var sld_spin: HSlider
var spin_row: Control
var swing_group := ButtonGroup.new()
var swing_btns: Array = []
var swing_row: Control
var chk_round: CheckButton
var btn_bowl: Button
var ask_panel: PanelContainer
var ask_title: Label
var ask_body: Label
var ask_scroll: ScrollContainer
var ask_buttons: VBoxContainer
var ask_tag: String = ""
var pace_lo: float = 30.0
var pace_hi: float = 40.0
var is_spin: bool = false
var pressing: bool = false


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    capture = Control.new()
    capture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    capture.mouse_filter = Control.MOUSE_FILTER_STOP
    capture.gui_input.connect(_on_capture_input)
    add_child(capture)
    _build_board()
    _build_messages()
    _build_bowl_panel()
    _build_ask()


func _on_capture_input(ev: InputEvent) -> void:
    if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
        if ev.pressed:
            pressing = true
            pointer.emit("press", ev.position)
        elif pressing:
            pressing = false
            pointer.emit("release", ev.position)
    elif ev is InputEventMouseMotion and pressing:
        pointer.emit("drag", ev.position)


func _build_board() -> void:
    board = PanelContainer.new()
    board.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    board.grow_vertical = Control.GROW_DIRECTION_BEGIN
    board.offset_left = 12
    board.offset_bottom = -10
    board.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var hb := HBoxContainer.new()
    hb.add_theme_constant_override("separation", 12)
    hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board.add_child(hb)
    logo_rect = TextureRect.new()
    logo_rect.custom_minimum_size = Vector2(84, 84)
    logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hb.add_child(logo_rect)
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 0)
    vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hb.add_child(vb)
    lbl_score = UI.label("", 34, Color(1, 0.9, 0.5))
    vb.add_child(lbl_score)
    lbl_over = UI.label("", 19, Color(0.8, 0.9, 1.0))
    vb.add_child(lbl_over)
    lbl_bats = UI.label("", 20)
    vb.add_child(lbl_bats)
    lbl_bowl = UI.label("", 20, Color(0.8, 1.0, 0.85))
    vb.add_child(lbl_bowl)
    lbl_chase = UI.label("", 19, Color(1.0, 0.8, 0.6))
    vb.add_child(lbl_chase)
    for c in [lbl_score, lbl_over, lbl_bats, lbl_bowl, lbl_chase]:
        c.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(board)
    board.visible = false


func _build_messages() -> void:
    lbl_msg = UI.hud_label(self, 44)
    lbl_msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    lbl_msg.offset_top = 60
    lbl_msg.offset_bottom = 120
    lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_sub = UI.hud_label(self, 26)
    lbl_sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    lbl_sub.offset_top = 120
    lbl_sub.offset_bottom = 160
    lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_hint = UI.hud_label(self, 22)
    lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    lbl_hint.offset_top = 10
    lbl_hint.offset_bottom = 46
    lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_speed = UI.hud_label(self, 28)
    lbl_speed.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    lbl_speed.offset_left = 16
    lbl_speed.offset_top = 10
    btn_pause = UI.button("II", _on_pause, 70.0, 56.0)
    btn_pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    btn_pause.offset_left = -86
    btn_pause.offset_top = 10
    btn_pause.offset_right = -16
    btn_pause.offset_bottom = 66
    add_child(btn_pause)
    btn_pause.visible = false


func _build_bowl_panel() -> void:
    bowl_panel = PanelContainer.new()
    bowl_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    bowl_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    bowl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    bowl_panel.offset_right = -12
    bowl_panel.offset_bottom = -10
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 6)
    bowl_panel.add_child(vb)
    lbl_bowler = UI.label("", 20, Color(0.9, 0.95, 1.0))
    vb.add_child(lbl_bowler)
    var pr := HBoxContainer.new()
    pr.add_theme_constant_override("separation", 10)
    lbl_pace = UI.label("", 20)
    lbl_pace.custom_minimum_size = Vector2(150, 0)
    pr.add_child(lbl_pace)
    sld_pace = HSlider.new()
    sld_pace.min_value = 0.0
    sld_pace.max_value = 1.0
    sld_pace.step = 0.02
    sld_pace.value = 0.6
    sld_pace.custom_minimum_size = Vector2(300, 36)
    sld_pace.value_changed.connect(_on_ctrl_changed)
    pr.add_child(sld_pace)
    vb.add_child(pr)
    swing_row = HBoxContainer.new()
    swing_row.add_theme_constant_override("separation", 8)
    vb.add_child(swing_row)
    for i in 3:
        var b := Button.new()
        b.toggle_mode = true
        b.button_group = swing_group
        b.custom_minimum_size = Vector2(150, 50)
        b.toggled.connect(_on_swing_toggled)
        swing_row.add_child(b)
        swing_btns.append(b)
    var sr := HBoxContainer.new()
    sr.add_theme_constant_override("separation", 10)
    var sl := UI.label("Spin", 20)
    sl.custom_minimum_size = Vector2(150, 0)
    sr.add_child(sl)
    sld_spin = HSlider.new()
    sld_spin.min_value = 0.2
    sld_spin.max_value = 1.0
    sld_spin.step = 0.02
    sld_spin.value = 0.7
    sld_spin.custom_minimum_size = Vector2(300, 36)
    sld_spin.value_changed.connect(_on_ctrl_changed)
    sr.add_child(sld_spin)
    spin_row = sr
    vb.add_child(sr)
    var lr := HBoxContainer.new()
    lr.add_theme_constant_override("separation", 8)
    var lens: Array = [["Yorker", 8.0], ["Full", 6.3], ["Good", 4.6], ["Short", 2.2]]
    for ln in lens:
        var lb := UI.button(String(ln[0]), _on_length.bind(float(ln[1])), 100.0, 46.0)
        lr.add_child(lb)
    lr.add_child(UI.button("Field", _on_field, 100.0, 46.0))
    vb.add_child(lr)
    var rr := HBoxContainer.new()
    rr.add_theme_constant_override("separation", 14)
    chk_round = CheckButton.new()
    chk_round.text = "Round the wicket"
    chk_round.toggled.connect(_on_round_toggled)
    rr.add_child(chk_round)
    btn_bowl = UI.button("BOWL!", _on_bowl, 190.0, 66.0)
    rr.add_child(btn_bowl)
    vb.add_child(rr)
    add_child(bowl_panel)
    bowl_panel.visible = false


func _on_length(z: float) -> void:
    length_picked.emit(z)


func _on_field() -> void:
    field_pressed.emit()


func _on_ctrl_changed(_v: float) -> void:
    _update_pace_label()
    controls_changed.emit()


func _on_swing_toggled(_on: bool) -> void:
    controls_changed.emit()


func _on_round_toggled(_on: bool) -> void:
    controls_changed.emit()


func _update_pace_label() -> void:
    var ms: float = lerpf(pace_lo, pace_hi, sld_pace.value)
    lbl_pace.text = "Pace %d km/h" % int(ms * 3.6)


func configure_bowl(spin: bool, lo: float, hi: float, info: String) -> void:
    is_spin = spin
    pace_lo = lo
    pace_hi = hi
    lbl_bowler.text = info
    _update_pace_label()
    spin_row.visible = spin
    var names: Array = ["Stock", "Variation", ""]
    if not spin:
        names = ["Outswing", "Straight", "Inswing"]
    for i in 3:
        swing_btns[i].text = names[i]
        swing_btns[i].visible = names[i] != ""
    swing_btns[1].set_pressed_no_signal(true)
    swing_btns[0].set_pressed_no_signal(false)
    swing_btns[2].set_pressed_no_signal(false)
    if spin:
        swing_btns[0].set_pressed_no_signal(true)
        swing_btns[1].set_pressed_no_signal(false)


func get_pace_ms() -> float:
    return lerpf(pace_lo, pace_hi, sld_pace.value)


func get_pace01() -> float:
    return sld_pace.value


func get_spin() -> float:
    return sld_spin.value


## Fast bowlers: -1 outswing, 0 straight, +1 inswing. Spinners: 0 stock, 1 variation.
func get_swing() -> int:
    if is_spin:
        return 1 if swing_btns[1].button_pressed else 0
    if swing_btns[0].button_pressed:
        return -1
    if swing_btns[2].button_pressed:
        return 1
    return 0


func get_round() -> bool:
    return chk_round.button_pressed


func set_scoreboard(d: Dictionary) -> void:
    board.visible = true
    btn_pause.visible = true
    logo_rect.texture = d.get("logo")
    lbl_score.text = String(d.get("score", ""))
    lbl_over.text = String(d.get("over", ""))
    lbl_bats.text = String(d.get("bats", ""))
    lbl_bowl.text = String(d.get("bowl", ""))
    lbl_chase.text = String(d.get("chase", ""))
    lbl_chase.visible = lbl_chase.text != ""


func hide_board() -> void:
    board.visible = false
    btn_pause.visible = false


func set_msg(t: String, sub: String = "") -> void:
    lbl_msg.text = t
    lbl_sub.text = sub


func set_hint(t: String) -> void:
    lbl_hint.text = t


func set_speed(t: String) -> void:
    lbl_speed.text = t


func show_bowl_panel(v: bool) -> void:
    bowl_panel.visible = v


func _build_ask() -> void:
    ask_panel = PanelContainer.new()
    ask_panel.custom_minimum_size = Vector2(900, 0)
    ask_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    ask_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    ask_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 10)
    ask_panel.add_child(vb)
    ask_title = UI.label("", 34, UI.ACCENT)
    vb.add_child(ask_title)
    ask_scroll = ScrollContainer.new()
    ask_scroll.custom_minimum_size = Vector2(860, 60)
    vb.add_child(ask_scroll)
    ask_body = UI.wrap_label("", 22, 840.0)
    ask_scroll.add_child(ask_body)
    ask_buttons = VBoxContainer.new()
    ask_buttons.add_theme_constant_override("separation", 8)
    vb.add_child(ask_buttons)
    add_child(ask_panel)
    ask_panel.visible = false


## Show a question with buttons. Emits answered(tag, index).
func ask(tag: String, title: String, body: String, options: Array, body_height: float = 60.0) -> void:
    ask_tag = tag
    ask_title.text = title
    ask_body.text = body
    var max_h: float = maxf(get_viewport_rect().size.y - 90.0 - 70.0 * float(options.size()), 60.0)
    ask_scroll.custom_minimum_size = Vector2(860, minf(body_height, max_h))
    for c in ask_buttons.get_children():
        c.queue_free()
    for i in options.size():
        ask_buttons.add_child(UI.button(String(options[i]), _on_ask_button.bind(i), 840.0, 56.0))
    ask_panel.visible = true


func _on_ask_button(i: int) -> void:
    ask_panel.visible = false
    answered.emit(ask_tag, i)


func close_ask() -> void:
    ask_panel.visible = false


func _on_pause() -> void:
    pause_pressed.emit()


func _on_bowl() -> void:
    bowl_pressed.emit()
