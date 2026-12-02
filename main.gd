extends Node3D
## FOX League - Build 1 (feel test).
## One over of batting or bowling against a bot. Includes settings and device check.

enum State { MENU, WAITING, DELIVERY, HIT, RESULT, OVER_DONE }
enum Mode { BAT, BOWL }

const G := 9.81
const BALL_R := 0.11
const STUMP_Z := 10.06
const BOWL_Z := -10.06
const BAT_Z := 9.2
const BOUNDARY := 62.0
const BALLS_PER_OVER := 6
const FIELDER_SPEED := 7.0
const SWING_DELAY := 0.10

const LENGTH_NAMES := ["Yorker", "Full", "Good length", "Short"]
const LENGTH_Z := [8.4, 6.5, 3.5, 0.0]
const LINE_NAMES := ["Off stump line", "Middle stump line", "Leg stump line"]
const LINE_X := [0.35, 0.0, -0.3]
const SPEED_NAMES := ["Slow", "Medium", "Fast"]
const SPEED_VAL := [20.0, 26.0, 32.0]

var state: int = State.MENU
var mode: int = Mode.BAT

var cam: Camera3D
var sun: DirectionalLight3D
var ball: MeshInstance3D
var vel := Vector3.ZERO
var bounced := false
var ball_hit := false
var swung := false
var hit_time := 0.0
var timing_text := ""

var bot_pending := false
var bot_dt := 0.0
var bot_angle := 0.0
var bot_power := 0.7

var fielders: Array[MeshInstance3D] = []
var fielder_home: Array[Vector3] = []
var fielder_drop: Array[bool] = []
var cam_target := Vector3(0.0, 0.8, -4.0)
var wait_timer := 0.0

var runs := 0
var wickets := 0
var balls := 0
var over_log: Array[String] = []

var pressing := false
var press_pos := Vector2.ZERO

var lag_timer := 0.0
var lag_frames := 0
var lag_cooldown := 0.0

# UI
var ui: Control
var lbl_score: Label
var lbl_log: Label
var lbl_msg: Label
var lbl_hint: Label
var lbl_bench: Label
var lbl_over: Label
var lbl_device: Label
var lbl_rec: Label
var lbl_lock: Label
var menu_panel: Control
var bowl_panel: Control
var settings_panel: Control
var over_panel: Control
var lag_panel: Control
var opt_len: OptionButton
var opt_line: OptionButton
var opt_speed: OptionButton
var chk_music: CheckButton
var chk_sfx: CheckButton
var chk_shadows: CheckButton
var sld_master: HSlider
var sld_music: HSlider
var opt_preset: OptionButton
var opt_fps: OptionButton


func _ready() -> void:
    _build_world()
    _build_ui()
    Settings.settings_changed.connect(_on_settings_changed)
    _apply_graphics()
    Settings.start_benchmark()
    _set_camera()
    _reset_ball_and_field()
    _update_hud()
    state = State.MENU
    _show_only(menu_panel)


# ---------------------------------------------------------------- world

func _add_mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mi.material_override = mat
    mi.position = pos
    add_child(mi)
    return mi


func _build_world() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.55, 0.75, 0.95)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.75, 0.75, 0.8)
    env.ambient_light_energy = 0.7
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)

    sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
    sun.directional_shadow_max_distance = 70.0
    add_child(sun)

    var ground := PlaneMesh.new()
    ground.size = Vector2(190.0, 190.0)
    _add_mesh(ground, Color(0.20, 0.55, 0.22), Vector3.ZERO)

    var rope := TorusMesh.new()
    rope.inner_radius = BOUNDARY - 0.3
    rope.outer_radius = BOUNDARY + 0.3
    rope.rings = 48
    rope.ring_segments = 4
    _add_mesh(rope, Color(1.0, 1.0, 1.0), Vector3(0.0, 0.05, 0.0))

    var pitch := BoxMesh.new()
    pitch.size = Vector3(3.05, 0.02, 20.12)
    _add_mesh(pitch, Color(0.76, 0.66, 0.45), Vector3(0.0, 0.01, 0.0))

    var stump := CylinderMesh.new()
    stump.top_radius = 0.02
    stump.bottom_radius = 0.02
    stump.height = 0.71
    stump.radial_segments = 6
    for z in [BOWL_Z, STUMP_Z]:
        for x in [-0.1, 0.0, 0.1]:
            _add_mesh(stump, Color(0.95, 0.9, 0.7), Vector3(x, 0.355, z))

    var person := CapsuleMesh.new()
    person.radius = 0.3
    person.height = 1.7
    person.radial_segments = 8
    person.rings = 2
    _add_mesh(person, Color(0.95, 0.95, 0.95), Vector3(0.6, 0.85, 9.6))
    _add_mesh(person, Color(0.95, 0.95, 0.95), Vector3(0.0, 0.85, -11.0))
    _add_mesh(person, Color(0.95, 0.55, 0.10), Vector3(0.0, 0.85, 12.5))

    var spots := [
        Vector2(-18, 0), Vector2(-28, -18), Vector2(-12, -32),
        Vector2(12, -32), Vector2(28, -18), Vector2(18, 0),
        Vector2(38, 12), Vector2(-38, 12), Vector2(0, -52)]
    for s in spots:
        var p := Vector3(s.x, 0.85, s.y)
        var f := _add_mesh(person, Color(0.95, 0.55, 0.10), p)
        fielders.append(f)
        fielder_home.append(p)
        fielder_drop.append(false)

    var bm := SphereMesh.new()
    bm.radius = BALL_R
    bm.height = BALL_R * 2.0
    bm.radial_segments = 8
    bm.rings = 4
    ball = _add_mesh(bm, Color(0.85, 0.1, 0.1), Vector3(0.0, 1.0, 0.0))
    ball.visible = false

    cam = Camera3D.new()
    cam.fov = 60.0
    cam.near = 0.1
    cam.far = 240.0
    add_child(cam)
    cam.current = true


func _default_target() -> Vector3:
    if mode == Mode.BAT:
        return Vector3(0.0, 0.8, -4.0)
    return Vector3(0.0, 0.8, 6.0)


func _set_camera() -> void:
    if mode == Mode.BAT:
        cam.position = Vector3(0.0, 2.4, 17.0)
    else:
        cam.position = Vector3(0.0, 3.2, -18.0)
    cam_target = _default_target()
    cam.look_at(cam_target, Vector3.UP)


func _apply_graphics() -> void:
    sun.shadow_enabled = Settings.shadows
    if Settings.bench_active:
        Engine.max_fps = 0
    else:
        Engine.max_fps = Settings.fps_cap
    var win := get_window()
    win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
    if Settings.preset == 0:
        win.content_scale_size = Vector2i(960, 540)
    elif Settings.preset == 1:
        win.content_scale_size = Vector2i(1280, 720)
    else:
        win.content_scale_size = Vector2i(1600, 900)
    if Settings.preset >= 2:
        get_viewport().msaa_3d = Viewport.MSAA_2X
    else:
        get_viewport().msaa_3d = Viewport.MSAA_DISABLED
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume, 0.0001)))
    AudioServer.set_bus_mute(0, Settings.master_volume <= 0.001)


func _on_settings_changed() -> void:
    _apply_graphics()
    if settings_panel != null and settings_panel.visible:
        _refresh_settings_ui()


# ---------------------------------------------------------------- UI

func _label(text: String, size: int = 24) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    return l


func _hud_label(size: int) -> Label:
    var l := _label("", size)
    l.add_theme_color_override("font_outline_color", Color.BLACK)
    l.add_theme_constant_override("outline_size", 8)
    ui.add_child(l)
    return l


func _button(text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = Vector2(300, 60)
    b.pressed.connect(cb)
    return b


func _make_panel(width: float) -> Dictionary:
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(width, 0)
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    panel.grow_vertical = Control.GROW_DIRECTION_BOTH
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 20)
    margin.add_theme_constant_override("margin_right", 20)
    margin.add_theme_constant_override("margin_top", 16)
    margin.add_theme_constant_override("margin_bottom", 16)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 10)
    margin.add_child(box)
    panel.add_child(margin)
    ui.add_child(panel)
    panel.visible = false
    return {"panel": panel, "box": box}


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui = Control.new()
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var th := Theme.new()
    th.default_font_size = 24
    ui.theme = th
    layer.add_child(ui)

    var swipe := Control.new()
    swipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    swipe.mouse_filter = Control.MOUSE_FILTER_STOP
    swipe.gui_input.connect(_on_swipe_input)
    ui.add_child(swipe)

    lbl_score = _hud_label(28)
    lbl_score.position = Vector2(20, 8)
    lbl_log = _hud_label(24)
    lbl_log.position = Vector2(20, 46)
    lbl_msg = _hud_label(42)
    lbl_msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    lbl_msg.offset_top = 90
    lbl_msg.offset_bottom = 150
    lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl_hint = _hud_label(22)
    lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    lbl_hint.offset_top = -44
    lbl_hint.offset_bottom = -8
    lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    _build_menu_panel()
    _build_bowl_panel()
    _build_settings_panel()
    _build_over_panel()
    _build_lag_panel()


func _build_menu_panel() -> void:
    var d := _make_panel(560.0)
    menu_panel = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(_label("FOX League", 40))
    box.add_child(_label("Build 1 - feel test (one over)", 22))
    lbl_bench = _label("", 20)
    lbl_bench.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lbl_bench.custom_minimum_size = Vector2(500, 0)
    box.add_child(lbl_bench)
    box.add_child(_button("Bat one over", _on_bat_pressed))
    box.add_child(_button("Bowl one over", _on_bowl_mode_pressed))
    box.add_child(_button("Settings", _on_settings_pressed))


func _build_bowl_panel() -> void:
    var d := _make_panel(900.0)
    bowl_panel = d["panel"]
    bowl_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    bowl_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    bowl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
    bowl_panel.offset_bottom = -52
    var box: VBoxContainer = d["box"]
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    box.add_child(row)
    opt_len = OptionButton.new()
    for n in LENGTH_NAMES:
        opt_len.add_item(n)
    opt_len.select(2)
    row.add_child(opt_len)
    opt_line = OptionButton.new()
    for n in LINE_NAMES:
        opt_line.add_item(n)
    opt_line.select(0)
    row.add_child(opt_line)
    opt_speed = OptionButton.new()
    for n in SPEED_NAMES:
        opt_speed.add_item(n)
    opt_speed.select(1)
    row.add_child(opt_speed)
    row.add_child(_button("Bowl!", _on_bowl_pressed))


func _add_row(parent: Control, text: String, control: Control) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    var l := _label(text, 22)
    l.custom_minimum_size = Vector2(260, 0)
    row.add_child(l)
    row.add_child(control)
    parent.add_child(row)


func _build_settings_panel() -> void:
    var d := _make_panel(900.0)
    settings_panel = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(_label("Settings", 34))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(860, 330)
    box.add_child(scroll)
    var inner := VBoxContainer.new()
    inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_theme_constant_override("separation", 10)
    scroll.add_child(inner)

    chk_music = CheckButton.new()
    chk_music.toggled.connect(_on_music_toggled)
    _add_row(inner, "Music", chk_music)
    chk_sfx = CheckButton.new()
    chk_sfx.toggled.connect(_on_sfx_toggled)
    _add_row(inner, "Sound effects", chk_sfx)
    sld_master = HSlider.new()
    sld_master.min_value = 0.0
    sld_master.max_value = 1.0
    sld_master.step = 0.05
    sld_master.custom_minimum_size = Vector2(400, 30)
    sld_master.value_changed.connect(_on_master_changed)
    _add_row(inner, "Game volume", sld_master)
    sld_music = HSlider.new()
    sld_music.min_value = 0.0
    sld_music.max_value = 1.0
    sld_music.step = 0.05
    sld_music.custom_minimum_size = Vector2(400, 30)
    sld_music.value_changed.connect(_on_music_vol_changed)
    _add_row(inner, "Music volume", sld_music)
    opt_preset = OptionButton.new()
    for n in Settings.PRESET_NAMES:
        opt_preset.add_item(n)
    opt_preset.item_selected.connect(_on_preset_selected)
    _add_row(inner, "Graphics", opt_preset)
    chk_shadows = CheckButton.new()
    chk_shadows.toggled.connect(_on_shadows_toggled)
    _add_row(inner, "Shadows", chk_shadows)
    opt_fps = OptionButton.new()
    opt_fps.add_item("30 FPS")
    opt_fps.add_item("60 FPS")
    opt_fps.item_selected.connect(_on_fps_selected)
    _add_row(inner, "Frame rate", opt_fps)

    lbl_lock = _label("", 20)
    lbl_lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lbl_lock.custom_minimum_size = Vector2(820, 0)
    inner.add_child(lbl_lock)
    lbl_rec = _label("", 20)
    lbl_rec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lbl_rec.custom_minimum_size = Vector2(820, 0)
    inner.add_child(lbl_rec)
    lbl_device = _label("", 20)
    lbl_device.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lbl_device.custom_minimum_size = Vector2(820, 0)
    inner.add_child(lbl_device)
    var note := _label("Music and sound effects are saved now. The sounds themselves arrive in Build 2.", 20)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.custom_minimum_size = Vector2(820, 0)
    inner.add_child(note)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    row.add_child(_button("Use recommended", _on_use_recommended))
    row.add_child(_button("Back", _on_settings_back))
    box.add_child(row)


func _build_over_panel() -> void:
    var d := _make_panel(560.0)
    over_panel = d["panel"]
    var box: VBoxContainer = d["box"]
    lbl_over = _label("", 30)
    box.add_child(lbl_over)
    box.add_child(_button("Play again", _on_play_again))
    box.add_child(_button("Main menu", _on_to_menu))


func _build_lag_panel() -> void:
    var d := _make_panel(760.0)
    lag_panel = d["panel"]
    lag_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    lag_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
    lag_panel.offset_top = 160
    var box: VBoxContainer = d["box"]
    var l := _label("The game is running slowly. Switch to a lighter graphics setting?", 22)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.custom_minimum_size = Vector2(720, 0)
    box.add_child(l)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    row.add_child(_button("Switch to lighter", _on_lag_switch))
    row.add_child(_button("Not now", _on_lag_dismiss))
    box.add_child(row)


func _show_only(p: Control) -> void:
    for c in [menu_panel, bowl_panel, settings_panel, over_panel]:
        c.visible = (c == p)


func _refresh_settings_ui() -> void:
    chk_music.set_pressed_no_signal(Settings.music_on)
    chk_sfx.set_pressed_no_signal(Settings.sfx_on)
    sld_master.set_value_no_signal(Settings.master_volume)
    sld_music.set_value_no_signal(Settings.music_volume)
    opt_preset.select(Settings.preset)
    for i in 3:
        opt_preset.set_item_disabled(i, i > Settings.max_preset)
    chk_shadows.set_pressed_no_signal(Settings.shadows)
    chk_shadows.disabled = Settings.preset == 0
    opt_fps.select(0 if Settings.fps_cap == 30 else 1)
    opt_fps.set_item_disabled(1, Settings.max_preset == 0)
    if Settings.max_preset < 2:
        lbl_lock.text = "Higher graphics options are locked because this phone cannot run them smoothly."
    else:
        lbl_lock.text = "All graphics options are available on this phone."
    lbl_rec.text = "Recommended for this phone: %s graphics." % Settings.PRESET_NAMES[Settings.recommended]
    lbl_device.text = Settings.device_text


# ---------------------------------------------------------------- UI callbacks

func _on_music_toggled(v: bool) -> void:
    Settings.music_on = v
    Settings.save()


func _on_sfx_toggled(v: bool) -> void:
    Settings.sfx_on = v
    Settings.save()


func _on_master_changed(v: float) -> void:
    Settings.master_volume = v
    Settings.save()
    _apply_graphics()


func _on_music_vol_changed(v: float) -> void:
    Settings.music_volume = v
    Settings.save()


func _on_preset_selected(i: int) -> void:
    Settings.set_preset(i)


func _on_shadows_toggled(v: bool) -> void:
    Settings.set_shadows(v)


func _on_fps_selected(i: int) -> void:
    Settings.set_fps(30 if i == 0 else 60)


func _on_use_recommended() -> void:
    Settings.use_recommended()


func _on_settings_pressed() -> void:
    _refresh_settings_ui()
    _show_only(settings_panel)


func _on_settings_back() -> void:
    _show_only(menu_panel)


func _on_bat_pressed() -> void:
    _start_over(Mode.BAT)


func _on_bowl_mode_pressed() -> void:
    _start_over(Mode.BOWL)


func _on_play_again() -> void:
    _start_over(mode)


func _on_to_menu() -> void:
    state = State.MENU
    _reset_ball_and_field()
    lbl_msg.text = ""
    lbl_hint.text = ""
    _show_only(menu_panel)


func _on_lag_switch() -> void:
    Settings.set_preset(Settings.preset - 1)
    lag_panel.visible = false
    lag_cooldown = 60.0


func _on_lag_dismiss() -> void:
    lag_panel.visible = false
    lag_cooldown = 60.0


func _on_bowl_pressed() -> void:
    if state != State.WAITING or mode != Mode.BOWL:
        return
    var li: int = opt_len.selected
    var si: int = opt_speed.selected
    var speed: float = SPEED_VAL[si]
    var sigma: float = 0.15 + (speed - 20.0) * 0.004
    if li == 0 or li == 3:
        sigma *= 1.2
    bot_dt = randfn(0.0, sigma)
    bot_angle = randf_range(-80.0, 80.0)
    if randf() < 0.15:
        bot_angle = randf_range(100.0, 170.0) * (1.0 if randf() < 0.5 else -1.0)
    bot_power = randf_range(0.35, 1.0)
    bot_pending = true
    lbl_msg.text = ""
    _show_only(null)
    _deliver(LENGTH_Z[li], LINE_X[opt_line.selected], speed)


func _on_swipe_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            pressing = true
            press_pos = event.position
        elif pressing:
            pressing = false
            _swipe_done(event.position - press_pos)


# ---------------------------------------------------------------- match flow

func _start_over(m: int) -> void:
    mode = m
    runs = 0
    wickets = 0
    balls = 0
    over_log.clear()
    lbl_msg.text = ""
    _set_camera()
    _reset_ball_and_field()
    _update_hud()
    state = State.WAITING
    if mode == Mode.BAT:
        lbl_hint.text = "Swipe to hit. The swipe direction is where the ball goes. Time it as the ball reaches the bat."
        _show_only(null)
        wait_timer = 1.5
    else:
        lbl_hint.text = "Choose length, line and pace, then tap Bowl!"
        _show_only(bowl_panel)


func _reset_ball_and_field() -> void:
    ball.visible = false
    vel = Vector3.ZERO
    ball_hit = false
    swung = false
    bounced = false
    bot_pending = false
    for i in fielders.size():
        fielders[i].position = fielder_home[i]
        fielder_drop[i] = false


func _bot_delivery() -> void:
    var li: int = [0, 1, 1, 2, 2, 2, 3].pick_random()
    var x: float = [-0.3, 0.0, 0.0, 0.35].pick_random()
    var speed: float = randf_range(21.0, 30.0)
    lbl_msg.text = ""
    _deliver(LENGTH_Z[li], x, speed)


func _deliver(length_z: float, line_x: float, speed: float) -> void:
    ball.visible = true
    ball.position = Vector3(0.0, 2.2, BOWL_Z + 0.5)
    var t1: float = (length_z - ball.position.z) / speed
    vel.z = speed
    vel.x = (line_x - ball.position.x) / t1
    vel.y = (0.5 * G * t1 * t1 - (ball.position.y - BALL_R)) / t1
    bounced = false
    ball_hit = false
    swung = false
    hit_time = 0.0
    timing_text = ""
    state = State.DELIVERY


func _predict_contact() -> Dictionary:
    var p: Vector3 = ball.position
    var v: Vector3 = vel
    var t := 0.0
    var step := 1.0 / 60.0
    for i in 120:
        if p.z >= BAT_Z:
            break
        v.y -= G * step
        p += v * step
        if p.y <= BALL_R:
            p.y = BALL_R
            if v.y < 0.0:
                if absf(v.y) >= 1.0:
                    v.y = -v.y * 0.62
                    v.x *= 0.88
                    v.z *= 0.88
                else:
                    v.y = 0.0
        t += step
    return {"pos": p, "t": t}


func _swipe_done(v: Vector2) -> void:
    if mode != Mode.BAT or state != State.DELIVERY or ball_hit or swung:
        return
    swung = true
    var swipe_len: float = v.length()
    var angle := 0.0
    var power := 0.35
    if swipe_len > 40.0:
        angle = rad_to_deg(atan2(v.x, -v.y))
        power = clampf(swipe_len / 400.0, 0.3, 1.0)
    var info: Dictionary = _predict_contact()
    var dt: float
    if ball.position.z > BAT_Z:
        dt = -SWING_DELAY - (ball.position.z - BAT_Z) / maxf(vel.z, 1.0)
    else:
        dt = float(info["t"]) - SWING_DELAY
    _resolve_shot(angle, power, dt, info)


func _resolve_shot(angle_deg: float, power: float, dt: float, info: Dictionary) -> void:
    swung = true
    var contact: Vector3 = info["pos"]
    var ad := absf(dt)
    var q := 0.0
    var label := ""
    if ad < 0.07:
        q = 1.0
        label = "Perfect timing!"
    elif ad < 0.13:
        q = 0.75
        label = "Good timing"
    elif ad < 0.22:
        q = 0.4
        label = "Mistimed"
    if q > 0.0 and (contact.y > 1.7 or absf(contact.x) > 1.3):
        q = 0.0
    if q <= 0.0:
        if dt > 0.0:
            lbl_msg.text = "Missed - too early"
        else:
            lbl_msg.text = "Missed - too late"
        if mode == Mode.BOWL:
            lbl_msg.text = "The batter missed!"
        return
    if q < 0.75 and dt > 0.0:
        label += " (early)"
    elif q < 0.75:
        label += " (late)"
    timing_text = label
    var err := (1.0 - q) * 30.0
    var a := deg_to_rad(angle_deg + randf_range(-err, err))
    var dir := Vector3(sin(a), 0.0, -cos(a))
    var spd: float = lerpf(9.0, 36.0, power) * (0.5 + 0.5 * q)
    var up: float = spd * 0.08
    if q >= 0.75 and power > 0.7:
        up = spd * 0.40
    elif q < 0.5:
        up = spd * 0.55
    vel = dir * spd + Vector3(0.0, up, 0.0)
    ball.position = Vector3(contact.x, maxf(contact.y, 0.3), BAT_Z)
    ball_hit = true
    bounced = false
    hit_time = 0.0
    state = State.HIT
    if mode == Mode.BAT:
        lbl_msg.text = label


func _physics_process(delta: float) -> void:
    if state == State.WAITING:
        if mode == Mode.BAT:
            wait_timer -= delta
            if wait_timer <= 0.0:
                _bot_delivery()
    elif state == State.DELIVERY or state == State.HIT:
        _step_ball(delta)
    _monitor_fps(delta)


func _step_ball(delta: float) -> void:
    vel.y -= G * delta
    ball.position += vel * delta
    if ball.position.y <= BALL_R:
        ball.position.y = BALL_R
        if vel.y < 0.0:
            if absf(vel.y) < 1.0:
                vel.y = 0.0
            else:
                vel.y = -vel.y * (0.5 if ball_hit else 0.62)
                vel.x *= 0.88
                vel.z *= 0.9 if ball_hit else 0.88
            bounced = true
    if ball.position.y <= BALL_R + 0.001 and vel.y == 0.0:
        var h := Vector2(vel.x, vel.z).move_toward(Vector2.ZERO, 2.5 * delta)
        vel.x = h.x
        vel.z = h.y

    if state == State.DELIVERY:
        if bot_pending and ball.position.z >= BAT_Z - 1.0:
            bot_pending = false
            _resolve_shot(bot_angle, bot_power, bot_dt, _predict_contact())
            return
        if ball.position.z >= STUMP_Z:
            _delivery_passed()
        return

    hit_time += delta
    _update_fielders(delta)
    var gp := Vector2(ball.position.x, ball.position.z)
    if gp.length() >= BOUNDARY:
        if bounced:
            _end_ball(4, "FOUR!")
        else:
            _end_ball(6, "SIX!")
        return
    for i in fielders.size():
        if fielder_drop[i]:
            continue
        var fp := fielders[i].position
        var d := Vector2(fp.x - ball.position.x, fp.z - ball.position.z).length()
        if not bounced and ball.position.y < 2.1 and ball.position.y > 0.3 and d < 1.1 and vel.y < 4.0:
            if randf() < 0.85:
                _end_ball(0, "CAUGHT!", true)
                return
            fielder_drop[i] = true
            lbl_msg.text = "Dropped!"
        elif bounced and ball.position.y <= BALL_R + 0.05 and d < 0.9:
            _fielded()
            return
    if bounced and Vector2(vel.x, vel.z).length() < 0.5:
        _fielded()


func _landing_point() -> Vector3:
    if bounced or ball.position.y <= BALL_R + 0.02:
        return Vector3(ball.position.x, 0.0, ball.position.z)
    var y: float = ball.position.y - BALL_R
    var disc: float = vel.y * vel.y + 2.0 * G * y
    var t: float = (vel.y + sqrt(maxf(disc, 0.0))) / G
    return Vector3(ball.position.x + vel.x * t, 0.0, ball.position.z + vel.z * t)


func _update_fielders(delta: float) -> void:
    var target := _landing_point()
    var best := -1
    var best_d := 1e9
    for i in fielders.size():
        var fp := fielders[i].position
        var d := Vector2(fp.x - target.x, fp.z - target.z).length()
        if d < best_d:
            best_d = d
            best = i
    if best >= 0:
        var f := fielders[best]
        var goal := Vector3(target.x, f.position.y, target.z)
        f.position = f.position.move_toward(goal, FIELDER_SPEED * delta)


func _fielded() -> void:
    var d := Vector2(ball.position.x, ball.position.z - BAT_Z).length()
    var throw_t: float = hit_time + d / 25.0 + 0.5
    var r: int = clampi(int(throw_t / 3.0), 0, 3)
    if r == 0:
        _end_ball(0, "Dot ball")
    elif r == 1:
        _end_ball(1, "1 run")
    else:
        _end_ball(r, "%d runs" % r)


func _delivery_passed() -> void:
    if absf(ball.position.x) < 0.16 and ball.position.y < 0.78:
        _end_ball(0, "BOWLED!", true)
    elif swung:
        _end_ball(0, "Dot ball (missed)")
    else:
        _end_ball(0, "Dot ball")


func _end_ball(r: int, text: String, is_wicket: bool = false) -> void:
    state = State.RESULT
    balls += 1
    if is_wicket:
        wickets += 1
        over_log.append("W")
    else:
        runs += r
        over_log.append(str(r))
    if timing_text != "" and mode == Mode.BAT:
        lbl_msg.text = "%s  -  %s" % [timing_text, text]
    else:
        lbl_msg.text = text
    _update_hud()
    await get_tree().create_timer(2.2).timeout
    if state != State.RESULT:
        return
    _next_ball()


func _next_ball() -> void:
    _reset_ball_and_field()
    if balls >= BALLS_PER_OVER or wickets >= 10:
        _over_done()
        return
    state = State.WAITING
    lbl_msg.text = ""
    if mode == Mode.BAT:
        wait_timer = 1.0
    else:
        _show_only(bowl_panel)


func _over_done() -> void:
    state = State.OVER_DONE
    lbl_over.text = "Over complete!\nScore: %d/%d\n%s" % [runs, wickets, " ".join(PackedStringArray(over_log))]
    _show_only(over_panel)


func _update_hud() -> void:
    lbl_score.text = "Score %d/%d     Ball %d of %d" % [runs, wickets, mini(balls + 1, BALLS_PER_OVER), BALLS_PER_OVER]
    lbl_log.text = "This over: " + " ".join(PackedStringArray(over_log))


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
    if state == State.HIT and ball.visible:
        var t := Vector3(ball.position.x, 0.5, ball.position.z)
        cam_target = cam_target.lerp(t, clampf(2.5 * delta, 0.0, 1.0))
    elif state != State.DELIVERY:
        cam_target = cam_target.lerp(_default_target(), clampf(2.0 * delta, 0.0, 1.0))
    cam.look_at(cam_target, Vector3.UP)

    if menu_panel.visible:
        if Settings.bench_active:
            lbl_bench.text = "Checking your phone's speed (a few seconds)..."
        elif Settings.bench_message != "":
            lbl_bench.text = Settings.bench_message
        else:
            lbl_bench.text = "Graphics: %s" % Settings.PRESET_NAMES[Settings.preset]


func _monitor_fps(delta: float) -> void:
    if Settings.bench_active or state == State.MENU:
        return
    if lag_cooldown > 0.0:
        lag_cooldown -= delta
        return
    lag_timer += delta
    lag_frames += 1
    if lag_timer >= 6.0:
        var fps: float = float(lag_frames) / lag_timer
        lag_timer = 0.0
        lag_frames = 0
        if fps < 20.0 and Settings.preset > 0 and not lag_panel.visible:
            lag_panel.visible = true
