extends Control
## Match HUD: broadcast scoreboard, messages, bowling controls, pointer capture and pop-up questions.

signal pointer(kind, pos)       # kind: "press", "drag", "release"
signal bowl_pressed
signal pause_pressed
signal answered(tag, idx)
signal controls_changed
signal field_pressed
signal length_picked(z)
signal hit_pressed
signal leave_pressed
signal run_pressed
signal cancel_run_pressed
signal dive_pressed
signal throw_end_picked(end)
signal catch_pressed
signal advance_changed(on)
signal land_moved(v)
signal stance_changed

const UI := preload("res://ui_kit.gd")
const ScoreBarS := preload("res://score_bar.gd")
const Ctl := preload("res://controls.gd")
const Gui := preload("res://gui.gd")

var theme_ref: Theme
var capture: Control
var sbar: Control
var lbl_team: Label
var lbl_msg: Label
var lbl_sub: Label
var lbl_hint: Label
var lbl_speed: Label
var btn_pause: Button
var bowl_panel: Control
var lbl_bowler: Label
var chk_round = null
var btn_field = null
var btn_bowl = null
var land_pad = null
var spin_pad = null
var speed_bar = null
var dir_pad = null
var stance_pad = null
var timing_bar = null
var btn_loft = null
var btn_adv = null
var btn_hit = null
var btn_leave = null
var btn_run = null
var btn_cancel = null
var btn_sprint = null
var btn_dive = null
var btn_end_k = null
var btn_end_b = null
var btn_catch = null
var catch_eta: float = 0.0       # seconds until the ball gets to the fielder
var nat_sign: float = 1.0
var off_mul: float = 1.0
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
    UI.fit(self)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    capture = Control.new()
    capture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    capture.mouse_filter = Control.MOUSE_FILTER_STOP
    capture.gui_input.connect(_on_capture_input)
    add_child(capture)
    _build_board()
    _build_messages()
    _build_bowl_panel()
    _build_controls()
    _build_ask()


func _on_capture_input(ev: InputEvent) -> void:
    if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
        if ev.pressed:
            pressing = true
            pointer.emit("press", ev.position * scale.x)
        elif pressing:
            pressing = false
            pointer.emit("release", ev.position * scale.x)
    elif ev is InputEventMouseMotion and pressing:
        pointer.emit("drag", ev.position * scale.x)


func _build_board() -> void:
    sbar = ScoreBarS.new()
    add_child(sbar)
    sbar.build()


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
    lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    lbl_hint.offset_top = -134
    lbl_hint.offset_bottom = -100
    lbl_hint.offset_left = 250
    lbl_hint.offset_right = -250
    lbl_hint.clip_text = true
    lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_speed = UI.hud_label(self, 28)
    lbl_speed.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    lbl_speed.offset_left = 16
    lbl_speed.offset_top = 10
    btn_pause = UI.button("II", _on_pause, 88.0, 56.0)
    btn_pause.position = Vector2(32, 32)
    btn_pause.size = Vector2(88, 56)
    add_child(btn_pause)
    btn_pause.visible = false


func _build_bowl_panel() -> void:
    # no panel any more: this only remembers whether the bowling controls are showing
    bowl_panel = PanelContainer.new()
    lbl_bowler = Label.new()
    bowl_panel.visible = false


func _place_b(c: Control, left: bool, x: float, gap: float) -> void:
    var sz: Vector2 = c.custom_minimum_size
    var ax: float = 0.0 if left else 1.0
    c.anchor_left = ax
    c.anchor_right = ax
    c.anchor_top = 1.0
    c.anchor_bottom = 1.0
    if left:
        c.offset_left = x
        c.offset_right = x + sz.x
    else:
        c.offset_left = -x - sz.x
        c.offset_right = -x
    c.offset_bottom = -gap
    c.offset_top = -gap - sz.y
    add_child(c)
    c.visible = false


func _place(c: Control, left: bool, x: float, y: float) -> void:
    var sz: Vector2 = c.custom_minimum_size
    var ax: float = 0.0 if left else 1.0
    c.anchor_left = ax
    c.anchor_right = ax
    c.anchor_top = 0.0
    c.anchor_bottom = 0.0
    if left:
        c.offset_left = x
        c.offset_right = x + sz.x
    else:
        c.offset_left = -x - sz.x
        c.offset_right = -x
    c.offset_top = y
    c.offset_bottom = y + sz.y
    add_child(c)
    c.visible = false


## Positions follow the 1280 x 720 designs. from_left: x counts from the left edge, else from the right.
func _build_controls() -> void:
    var or_: Color = Ctl.ORANGE
    land_pad = Ctl.LandPad.new()
    land_pad.changed.connect(func(): land_moved.emit(land_pad.val))
    _place(land_pad, false, 160.0, 180.0)
    spin_pad = Ctl.SpringBall.new()
    spin_pad.changed.connect(_on_ctrl_changed)
    _place(spin_pad, true, 32.0, 380.0)
    speed_bar = Ctl.SpeedBar.new()
    speed_bar.stopped.connect(_on_speed_stopped)
    _place(speed_bar, false, 48.0, 180.0)
    btn_bowl = Ctl.RoundBtn.new("BOWL", false, 50.0)
    btn_bowl.pressed.connect(func():
        if speed_bar.running:
            speed_bar.halt()
            speed_bar.queue_redraw()
            _on_speed_stopped(speed_bar.v))
    _place(btn_bowl, false, 32.0, 496.0)
    btn_field = Ctl.RoundBtn.new("FIELD", false).rect(120.0)
    btn_field.pressed.connect(_on_field)
    _place(btn_field, false, 260.0, 32.0)
    chk_round = Ctl.RoundBtn.new("ROUND THE WICKET", true).rect(216.0)
    chk_round.toggled.connect(func(_o: bool): controls_changed.emit())
    _place(chk_round, false, 32.0, 32.0)
    btn_adv = Ctl.RoundBtn.new("ADVANCE", true).rect(140.0)
    btn_adv.toggled.connect(func(on: bool): advance_changed.emit(on))
    _place(btn_adv, true, 32.0, 544.0)
    btn_loft = Ctl.RoundBtn.new("LOFT", true).rect(120.0)
    _place(btn_loft, true, 184.0, 544.0)
    stance_pad = Ctl.StancePad.new()
    stance_pad.changed.connect(func(): stance_changed.emit())
    _place(stance_pad, true, 32.0, 320.0)
    dir_pad = Ctl.DirPad.new()
    _place(dir_pad, false, 180.0, 396.0)
    btn_hit = Ctl.RoundBtn.new("HIT", false, 60.0)
    btn_hit.pressed.connect(func(): hit_pressed.emit())
    _place(btn_hit, false, 32.0, 436.0)
    btn_leave = Ctl.RoundBtn.new("LEAVE", false).rect(120.0)
    btn_leave.pressed.connect(func(): leave_pressed.emit())
    _place(btn_leave, false, 32.0, 310.0)
    btn_run = Ctl.RoundBtn.new("RUN", false).rect(212.0)
    btn_run.accent = or_
    btn_run.pressed.connect(func(): run_pressed.emit())
    _place(btn_run, false, 32.0, 32.0)
    btn_cancel = Ctl.RoundBtn.new("CANCEL RUN", false).rect(212.0)
    btn_cancel.accent = or_
    btn_cancel.pressed.connect(func(): cancel_run_pressed.emit())
    _place(btn_cancel, false, 32.0, 168.0)
    btn_sprint = Ctl.RoundBtn.new("SPRINT", true).rect(160.0)
    _place(btn_sprint, true, 32.0, 440.0)
    btn_dive = Ctl.RoundBtn.new("DIVE", false).rect(160.0)
    btn_dive.pressed.connect(func(): dive_pressed.emit())
    _place(btn_dive, true, 32.0, 544.0)
    btn_end_k = Ctl.RoundBtn.new("THROW: KEEPER", true).rect(232.0)
    btn_end_k.toggled.connect(func(_o: bool): _pick_end("k"))
    _place(btn_end_k, false, 32.0, 440.0)
    btn_end_b = Ctl.RoundBtn.new("THROW: BOWLER", true).rect(232.0)
    btn_end_b.toggled.connect(func(_o: bool): _pick_end("b"))
    _place(btn_end_b, false, 32.0, 544.0)
    btn_catch = Ctl.RoundBtn.new("CATCH", false, 66.0)
    btn_catch.pressed.connect(func(): catch_pressed.emit())
    btn_catch.draw.connect(_draw_catch_ring)
    _place(btn_catch, true, 60.0, 300.0)
    timing_bar = Ctl.TimingBar.new()
    _place(timing_bar, false, 130.0, 42.0)


func _on_speed_stopped(_v: float) -> void:
    bowl_pressed.emit()


func _on_length(z: float) -> void:
    length_picked.emit(z)


func _on_field() -> void:
    field_pressed.emit()


func _on_ctrl_changed() -> void:
    controls_changed.emit()


func _on_round_toggled(_on: bool) -> void:
    controls_changed.emit()


## spin: true for spinners. nat: screen side (+1 right, -1 left) a stock delivery turns. off: batter's off_sign.
func configure_bowl(spin: bool, lo: float, hi: float, info: String, nat: float = 1.0, off: float = 1.0) -> void:
    is_spin = spin
    pace_lo = lo
    pace_hi = hi
    nat_sign = nat
    off_mul = off
    lbl_bowler.text = info
    spin_pad.caption = "SPIN" if spin else "SWING"
    spin_pad.set_val(Vector2(nat * 0.6, 0.8) if spin else Vector2(0.0, 0.8))


func get_pace_ms() -> float:
    return lerpf(pace_lo, pace_hi, float(speed_bar.v))


func get_pace_preview_ms() -> float:
    return lerpf(pace_lo, pace_hi, 0.6)


func is_no_ball() -> bool:
    return bool(speed_bar.is_no_ball())


func get_spin() -> float:
    var v: Vector2 = spin_pad.val
    return clampf(absf(v.x) * (0.6 + 0.4 * v.y) * 1.15, 0.2, 1.0)


## Fast bowlers: -1 outswing, 0 straight, +1 inswing. Spinners: 0 stock, 1 variation.
func get_swing() -> int:
    var v: Vector2 = spin_pad.val
    if is_spin:
        return 1 if v.x * nat_sign < -0.12 else 0
    if absf(v.x) < 0.25:
        return 0
    return int(signf(v.x) * off_mul)


func get_round() -> bool:
    return bool(chk_round.on)


func set_scoreboard(d: Dictionary) -> void:
    sbar.set_data(d)
    btn_pause.visible = true


func hide_board() -> void:
    sbar.visible = false
    btn_pause.visible = false
    show_bowl_panel(false)
    show_bat_controls(false, false)


func set_msg(t: String, sub: String = "") -> void:
    lbl_msg.text = t
    lbl_sub.text = sub


func set_hint(t: String) -> void:
    lbl_hint.text = t


func set_speed(t: String) -> void:
    lbl_speed.visible = false
    if t != "":
        sbar.show_speed(t)


func show_six(d: float, best: float) -> void:
    sbar.show_six(d, best)


func hide_six() -> void:
    sbar.hide_six()


func show_bowl_panel(v: bool) -> void:
    bowl_panel.visible = v
    spin_pad.visible = v
    land_pad.visible = v
    btn_field.visible = v
    chk_round.visible = v
    speed_bar.visible = v
    btn_bowl.visible = v
    lbl_msg.offset_top = 60.0
    lbl_msg.offset_bottom = lbl_msg.offset_top + 60.0
    lbl_sub.offset_top = lbl_msg.offset_bottom
    lbl_sub.offset_bottom = lbl_sub.offset_top + 40.0
    if v:
        speed_bar.start()
    else:
        speed_bar.halt()


## pro: swipe mode is on, so only LEAVE and the timing bar are shown.
func show_bat_controls(v: bool, pro: bool, timing: bool = true, adv: bool = true) -> void:
    btn_loft.visible = v
    btn_leave.visible = v and adv
    btn_adv.visible = v and adv
    stance_pad.visible = v and adv
    timing_bar.visible = v and timing
    btn_hit.visible = v and pro
    dir_pad.visible = v and pro
    if not v:
        btn_loft.set_on(false)
        btn_adv.set_on(false)


func show_run_controls(run_v: bool, cancel_v: bool) -> void:
    btn_run.visible = run_v
    btn_cancel.visible = cancel_v
    btn_sprint.visible = run_v or cancel_v
    btn_dive.visible = cancel_v
    if not run_v and not cancel_v:
        btn_sprint.set_on(false)


func get_sprint() -> bool:
    return bool(btn_sprint.on)


func _pick_end(end: String) -> void:
    btn_end_k.set_on(end == "k")
    btn_end_b.set_on(end == "b")
    throw_end_picked.emit(end)


## Fielding side: which end the throw goes to.
func show_throw_choice(v: bool) -> void:
    if v == btn_end_k.visible:
        return
    btn_end_k.visible = v
    btn_end_b.visible = v
    if not v:
        btn_end_k.set_on(false)
        btn_end_b.set_on(false)


## A ring closes on the button as the ball comes down: tap when it is nearly shut.
func show_catch(eta: float) -> void:
    catch_eta = eta
    btn_catch.visible = eta > 0.0
    btn_catch.queue_redraw()


func _draw_catch_ring() -> void:
    var r: float = btn_catch.size.x * 0.5
    var grow: float = clampf(catch_eta - 0.25, 0.0, 2.0) * 55.0
    btn_catch.draw_arc(Vector2(r, r), r + 4.0 + grow, 0.0, TAU, 48, Color(0.3, 1.0, 0.5) if catch_eta <= 0.5 else Color(1, 1, 1, 0.8), 4.0)


func reset_toggles() -> void:
    btn_loft.set_on(false)
    btn_adv.set_on(false)


func get_loft() -> bool:
    return bool(btn_loft.on)


func get_advance() -> bool:
    return bool(btn_adv.on)


func get_dir() -> Vector2:
    return dir_pad.val


func get_stance() -> Vector2:
    return stance_pad.val


func set_timing(p: float) -> void:
    timing_bar.set_p(p)


func _build_ask() -> void:
    ask_panel = PanelContainer.new()
    ask_panel.custom_minimum_size = Vector2(800, 0)
    ask_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    ask_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    ask_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    var style: StyleBoxFlat = Gui.box(Gui.PANEL, 18, Gui.ORANGE, 2)
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 18
    style.content_margin_bottom = 20
    ask_panel.add_theme_stylebox_override("panel", style)
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 10)
    ask_panel.add_child(vb)
    ask_title = UI.label("", 30, Gui.ORANGE)
    ask_title.add_theme_font_override("font", Gui.bold())
    vb.add_child(ask_title)
    ask_scroll = ScrollContainer.new()
    ask_scroll.custom_minimum_size = Vector2(760, 60)
    ask_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    vb.add_child(ask_scroll)
    ask_body = UI.wrap_label("", 22, 740.0)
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
    var vh: float = size.y
    var n: int = maxi(options.size(), 1)
    body_height = maxf(body_height, float(body.length() / 50 + body.count("\n") + 1) * 30.0)
    var bh: float = clampf((vh - 120.0 - minf(body_height, 120.0)) / float(n) - 8.0, 38.0, 56.0)
    var max_h: float = maxf(vh - 110.0 - (bh + 8.0) * float(n), 40.0)
    ask_scroll.custom_minimum_size = Vector2(760, minf(body_height, max_h))
    for c in ask_buttons.get_children():
        c.queue_free()
    for i in options.size():
        var b: Button = UI.button(String(options[i]).to_upper(), _on_ask_button.bind(i), 760.0, bh)
        b.add_theme_font_override("font", Gui.bold())
        b.add_theme_font_size_override("font_size", 19)
        for k in ["normal", "hover", "focus"]:
            var fill: Color = Gui.ORANGE if i == 0 else Gui.ROW
            b.add_theme_stylebox_override(k, Gui.box(Color(0, 0, 0, 0) if k == "focus" else fill, 12, Color(1, 1, 1, 0.75) if i == 0 else Gui.EDGE, 2 if i == 0 else 1))
        b.add_theme_stylebox_override("pressed", Gui.box(Gui.ORANGE.darkened(0.2), 12, Color.WHITE, 2))
        b.add_theme_color_override("font_pressed_color", Color.WHITE)
        ask_buttons.add_child(b)
    ask_panel.visible = true


func _on_ask_button(i: int) -> void:
    ask_panel.visible = false
    answered.emit(ask_tag, i)


func close_ask() -> void:
    ask_panel.visible = false


func _on_pause() -> void:
    pause_pressed.emit()


