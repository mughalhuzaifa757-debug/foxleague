extends Node
## Broadcast replays, DRS review and on-screen broadcast banners.
## Records the last few seconds of every delivery (players, ball) and plays them back from broadcast cameras.

const FPS: float = 30.0
const MAXF: int = 260

# name, position, mode, fov, track (draw the ball path)
# modes: ball = look at ball, fixed = look at `look`, follow = ride behind the ball, top = look straight down at the ball
const CAMS: Array = [
    ["Run-up", Vector3(1.2, 1.7, -19.0), "fixed", Vector3(0, 1.3, -10), 40.0, false],
    ["Delivery", Vector3(3.4, 1.5, -12.5), "fixed", Vector3(0, 1.4, -9), 38.0, false],
    ["Release point", Vector3(-2.0, 2.2, -14.0), "fixed", Vector3(0, 2.0, -9), 34.0, false],
    ["Stump cam", Vector3(0.0, 0.25, 11.6), "fixed", Vector3(0, 0.45, 9.0), 52.0, false],
    ["Stump cam bowler end", Vector3(0.0, 0.25, -11.6), "fixed", Vector3(0, 0.45, -9.0), 52.0, false],
    ["Side-on pitch", Vector3(14.0, 1.6, 0.0), "fixed", Vector3(0, 0.8, 0), 42.0, false],
    ["Side-on pitch (leg)", Vector3(-14.0, 1.6, 0.0), "fixed", Vector3(0, 0.8, 0), 42.0, false],
    ["High behind bowler", Vector3(0.0, 11.0, -24.0), "fixed", Vector3(0, 0.0, 6), 40.0, false],
    ["High behind batter", Vector3(0.0, 11.0, 24.0), "fixed", Vector3(0, 0.0, -6), 40.0, false],
    ["Ball tracker", Vector3(0.0, 9.0, -20.0), "fixed", Vector3(0, 0.0, 5), 44.0, true],
    ["Ball tracker side", Vector3(15.0, 4.0, 0.0), "fixed", Vector3(0, 0.6, 0), 46.0, true],
    ["Strike zone", Vector3(0.0, 1.0, -16.0), "fixed", Vector3(0, 0.9, 10), 24.0, true],
    ["Impact view", Vector3(2.5, 0.9, 15.0), "fixed", Vector3(0, 0.7, 10), 30.0, true],
    ["Ball follow", Vector3(0, 0, 0), "follow", Vector3.ZERO, 55.0, false],
    ["Ball follow high", Vector3(0, 0, 0), "follow_high", Vector3.ZERO, 60.0, false],
    ["Top view", Vector3(0, 0, 0), "top", Vector3.ZERO, 55.0, false],
    ["Boundary cam", Vector3(-45.0, 3.0, -38.0), "ball", Vector3.ZERO, 38.0, false],
    ["Boundary cam 2", Vector3(48.0, 3.0, 30.0), "ball", Vector3.ZERO, 38.0, false],
    ["Deep point", Vector3(58.0, 2.5, -5.0), "ball", Vector3.ZERO, 36.0, false],
    ["Deep mid-wicket", Vector3(-55.0, 2.5, 12.0), "ball", Vector3.ZERO, 36.0, false],
    ["Slips", Vector3(5.0, 1.0, 16.0), "fixed", Vector3(0, 1.0, 10), 40.0, false],
    ["Mid-wicket", Vector3(-12.0, 1.4, 6.0), "fixed", Vector3(0, 1.0, 9), 40.0, false],
    ["Cover cam", Vector3(14.0, 1.4, 6.0), "fixed", Vector3(0, 1.0, 9), 40.0, false],
    ["Fish-eye", Vector3(0.6, 0.35, 8.6), "fixed", Vector3(0, 0.6, 10), 95.0, false],
    ["Run-out cam", Vector3(7.0, 2.0, 12.0), "fixed", Vector3(0, 0.6, 10), 36.0, false],
    ["Keeper view", Vector3(0.0, 1.2, 12.5), "fixed", Vector3(0, 1.0, -8), 36.0, false],
    ["Wide stadium", Vector3(-30.0, 22.0, -40.0), "fixed", Vector3(0, 1.0, 0), 50.0, false],
    ["Wide stadium 2", Vector3(30.0, 22.0, 40.0), "fixed", Vector3(0, 1.0, 0), 50.0, false],
    ["Infra-red edge", Vector3(0.0, 1.2, 13.0), "fixed", Vector3(0, 1.0, 9.5), 28.0, false],
    ["Crowd cam", Vector3(0.0, 2.0, 0.0), "fixed", Vector3(0, 8.0, 70), 55.0, false],
]

const SEQ := {
    "four": [16, 13, 5],
    "six": [14, 8, 17],
    "bowled": [3, 12, 5],
    "caught": [13, 5, 15],
    "stumped": [3, 24, 5],
    "runout": [24, 5, 8],
    "lbw": [11, 9, 28],
    "milestone": [27, 22],
}

var g: Node = null
var enabled: bool = true
var vis_keep: Dictionary = {}
var rec: Array = []
var acc: float = 0.0
var active: bool = false
var pending: Dictionary = {}
var pend_t: float = 0.0
var seq: Array = []
var seq_i: int = 0
var play_t: float = 0.0
var speed: float = 0.55
var unskippable: bool = false
var event_kind: String = ""
var rcam: Camera3D = null
var layer: CanvasLayer = null
var lbl_cam: Label = null
var btn_skip: Button = null
var ban: PanelContainer = null
var ban_title: Label = null
var ban_sub: Label = null
var ban_bar: ColorRect = null
var ban_logo: TextureRect = null
var ban_num: Label = null
var ban_tw: Tween = null
var path_mi: MeshInstance3D = null
var path_im: ImmediateMesh = null
var shot_n: int = 0
var shot_wait: float = -1.0
var test_mode: bool = false
var hold_t: float = 0.0
var final_banner: Array = []

# the eleven broadcast states: colour, tag
const Gui := preload("res://gui.gd")
const BAN := {
    "four": [Color(0.16, 0.5, 0.95), "FOUR"],
    "six": [Color(0.98, 0.55, 0.12), "SIX"],
    "wicket": [Color(0.86, 0.16, 0.2), "WICKET"],
    "milestone": [Color(0.95, 0.78, 0.2), "MILESTONE"],
    "toss": [Color(0.3, 0.7, 0.45), "TOSS"],
    "lineup": [Color(0.4, 0.45, 0.9), "TEAMS"],
    "potm": [Color(0.95, 0.78, 0.2), "PLAYER OF THE MATCH"],
    "replay": [Color(0.85, 0.88, 0.95), "REPLAY"],
    "end_over": [Color(0.4, 0.45, 0.9), "END OF OVER"],
    "innings_break": [Color(0.55, 0.3, 0.8), "INNINGS BREAK"],
    "match_result": [Color(0.98, 0.55, 0.12), "RESULT"],
    "drs": [Color(0.6, 0.3, 0.9), "DRS REVIEW"],
    "out": [Color(0.86, 0.16, 0.2), "OUT"],
    "not_out": [Color(0.2, 0.7, 0.4), "NOT OUT"],
}


func setup(game: Node) -> void:
    g = game
    test_mode = "autotest" in OS.get_cmdline_user_args()
    enabled = not ("autofull" in OS.get_cmdline_user_args())
    layer = CanvasLayer.new()
    layer.layer = 40
    add_child(layer)
    lbl_cam = Label.new()
    lbl_cam.position = Vector2(24.0, 18.0)
    lbl_cam.add_theme_font_size_override("font_size", 22)
    lbl_cam.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    lbl_cam.add_theme_constant_override("outline_size", 6)
    lbl_cam.visible = false
    layer.add_child(lbl_cam)
    btn_skip = Button.new()
    btn_skip.text = "SKIP  >>"
    btn_skip.custom_minimum_size = Vector2(150.0, 52.0)
    btn_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    btn_skip.offset_left = -180.0
    btn_skip.offset_right = -30.0
    btn_skip.offset_top = 70.0
    btn_skip.offset_bottom = 122.0
    btn_skip.visible = false
    btn_skip.pressed.connect(skip)
    layer.add_child(btn_skip)
    ban = PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.051, 0.071, 0.11, 0.95)
    sb.set_corner_radius_all(14)
    sb.content_margin_left = 0.0
    sb.content_margin_right = 24.0
    ban.add_theme_stylebox_override("panel", sb)
    ban.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 20)
    ban.add_child(row)
    ban_bar = ColorRect.new()
    ban_bar.custom_minimum_size = Vector2(9.0, 120.0)
    row.add_child(ban_bar)
    ban_logo = TextureRect.new()
    ban_logo.custom_minimum_size = Vector2(64.0, 64.0)
    ban_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    ban_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    ban_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    row.add_child(ban_logo)
    var vb := VBoxContainer.new()
    vb.alignment = BoxContainer.ALIGNMENT_CENTER
    vb.add_theme_constant_override("separation", 0)
    vb.custom_minimum_size = Vector2(300.0, 0.0)
    row.add_child(vb)
    ban_title = Label.new()
    ban_title.add_theme_font_size_override("font_size", 54)
    ban_title.add_theme_font_override("font", Gui.bold())
    vb.add_child(ban_title)
    ban_sub = Label.new()
    ban_sub.add_theme_font_size_override("font_size", 18)
    ban_sub.add_theme_font_override("font", Gui.bold())
    vb.add_child(ban_sub)
    ban_num = Label.new()
    ban_num.add_theme_font_size_override("font_size", 44)
    ban_num.add_theme_font_override("font", Gui.bold())
    ban_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    ban_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    ban_num.custom_minimum_size = Vector2(120.0, 76.0)
    ban_num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    ban_num.add_theme_stylebox_override("normal", Gui.box(Gui.ORANGE, 10, Gui.ORANGE))
    row.add_child(ban_num)
    ban.visible = false
    layer.add_child(ban)
    rcam = Camera3D.new()
    rcam.far = 500.0
    g.add_child(rcam)
    path_im = ImmediateMesh.new()
    path_mi = MeshInstance3D.new()
    path_mi.mesh = path_im
    var pm := StandardMaterial3D.new()
    pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    pm.albedo_color = Color(1.0, 0.55, 0.1)
    pm.no_depth_test = true
    path_mi.material_override = pm
    path_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    g.add_child(path_mi)


func clear() -> void:
    rec.clear()
    pending = {}


## A broadcast banner (the eleven states: four, six, wicket, milestone, toss, lineup, potm, replay, end_over, innings_break, match_result).
func banner(kind: String, title: String = "", sub: String = "", dur: float = 2.6) -> void:
    if not BAN.has(kind) or ban == null:
        return
    var def: Array = BAN[kind]
    ban_bar.color = def[0]
    ban_title.text = title if title != "" else String(def[1])
    ban_title.add_theme_color_override("font_color", def[0])
    ban_sub.text = sub
    ban_sub.visible = sub != ""
    ban_logo.visible = g.teams.has(g.bat_side)
    if ban_logo.visible:
        ban_logo.texture = Assets.logo(String(g.teams[g.bat_side]["id"]))
    ban_num.text = "4" if kind == "four" else "6"
    ban_num.visible = kind == "four" or kind == "six"
    var k: float = get_viewport().get_visible_rect().size.y / 720.0
    ban.scale = Vector2(k, k)
    ban.position.y = 470.0 * k
    ban.visible = true
    ban.modulate.a = 0.0
    ban.position.x = -300.0
    if ban_tw != null and ban_tw.is_valid():
        ban_tw.kill()
    ban_tw = create_tween()
    ban_tw.set_parallel(true)
    ban_tw.tween_property(ban, "position:x", 32.0 * k, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    ban_tw.tween_property(ban, "modulate:a", 1.0, 0.25)
    ban_tw.chain().tween_interval(dur)
    ban_tw.chain().tween_property(ban, "modulate:a", 0.0, 0.4)
    ban_tw.chain().tween_callback(func(): ban.visible = false)


func record(delta: float) -> void:
    if not enabled or active:
        return
    acc += delta
    if acc < 1.0 / FPS:
        return
    acc = 0.0
    var fr := {"b": g.ball_node.position, "bv": g.ball_node.visible, "a": []}
    for a in g.all_actors:
        if a.visible:
            fr["a"].append([a, a.transform, a.cur_h, a.cur_q.duplicate(), a.grip_w, a.ov_name, a.ov_t, a.aim_now, a.pivot.position if a.pivot != null else Vector3.ZERO])
    rec.append(fr)
    if rec.size() > MAXF:
        rec.pop_front()
    if not pending.is_empty():
        pend_t -= delta
        if pend_t <= 0.0:
            var p: Dictionary = pending
            pending = {}
            _begin(p)


## Called by the game when a ball has finished: boundary, wicket or milestone.
func event(kind: String, detail: String = "", title: String = "", sub: String = "") -> void:
    if not enabled:
        return
    var key: String = kind
    if kind == "wicket":
        key = detail if SEQ.has(detail) else "caught"
    if not SEQ.has(key):
        return
    if kind == "wicket" and detail == "lbw":
        banner("drs", "DRS REVIEW", "Ball tracking", 3.0)
        Sfx.play("drs_review_sting")
    elif kind == "four" or kind == "six" or kind == "wicket":
        banner(kind, title, sub, 2.4)
    elif kind == "milestone":
        banner("milestone", title, sub, 2.6)
    pending = {"key": key, "kind": kind, "detail": detail, "title": title, "sub": sub}
    pend_t = 2.0 if key == "lbw" else 1.1


func _begin(p: Dictionary) -> void:
    if rec.size() < 20:
        return
    event_kind = String(p["key"])
    seq = SEQ[event_kind].duplicate()
    if rec.size() > 0 and event_kind in ["four", "six"]:
        seq = seq.slice(0, 2)
    seq_i = 0
    unskippable = event_kind == "lbw"
    active = true
    layer.layer = 40
    lbl_cam.visible = true
    btn_skip.visible = not unskippable
    Sfx.play("replay_wipe_swoosh")
    _start_cam()
    g.mui.visible = false


func _start_cam() -> void:
    var c: Array = CAMS[int(seq[seq_i])]
    play_t = maxf(0.0, float(rec.size()) - 130.0) if event_kind in ["four", "six"] else maxf(0.0, float(rec.size()) - 110.0)
    lbl_cam.text = "REPLAY   " + String(c[0]).to_upper() if event_kind != "lbw" else "DRS   " + String(c[0]).to_upper()
    rcam.fov = float(c[4])
    rcam.current = true
    hold_t = 0.0
    shot_wait = 0.7 if test_mode and shot_n < 6 else -1.0
    if String(c[0]).begins_with("Stump cam"):
        Sfx.play("stump_cam_whoosh")


func skip() -> void:
    if unskippable and active:
        return
    _end()


func _end() -> void:
    active = false
    for a in vis_keep:
        if is_instance_valid(a):
            a.visible = vis_keep[a]
    vis_keep.clear()
    lbl_cam.visible = false
    btn_skip.visible = false
    path_im.clear_surfaces()
    g.cam.current = true
    g.mui.visible = true
    if event_kind == "lbw":
        banner("out", "OUT", "Umpire's decision stands", 2.8)
        Sfx.play("drs_decision_out")
        Sfx.play("umpire_finger_raise_beep")


func step(delta: float) -> void:
    if not active:
        return
    play_t += delta * FPS * speed
    var i: int = int(play_t)
    var last: bool = i >= rec.size()
    if last:
        hold_t += delta
        i = rec.size() - 1
        if hold_t > 0.7:
            seq_i += 1
            if seq_i >= seq.size():
                _end()
                return
            _start_cam()
            return
    var fr: Dictionary = rec[i]
    if vis_keep.is_empty():
        for a in g.all_actors:
            vis_keep[a] = a.visible
    for a in g.all_actors:
        a.visible = false
    for e in fr["a"]:
        var a = e[0]
        if is_instance_valid(a):
            a.visible = true
            a.transform = e[1]
            a.pose_from(e[2], e[3], e[4], e[5], e[6], e[7])
            if a.pivot != null:
                a.pivot.position = e[8]
    g.ball_node.position = fr["b"]
    g.ball_node.visible = fr["bv"]
    _move_cam(fr, i)
    if shot_wait >= 0.0:
        shot_wait -= delta
        if shot_wait < 0.0:
            _save_shot()


func _move_cam(fr: Dictionary, i: int) -> void:
    var c: Array = CAMS[int(seq[seq_i])]
    var mode: String = String(c[2])
    var bp: Vector3 = fr["b"]
    var look: Vector3 = c[3]
    var pos: Vector3 = c[1]
    if mode == "ball":
        look = bp
    elif mode == "follow" or mode == "follow_high":
        var back: Vector3 = Vector3(0.0, 0.0, 0.0)
        var prev: Vector3 = (rec[maxi(i - 6, 0)] as Dictionary)["b"]
        var dir: Vector3 = (bp - prev)
        dir.y = 0.0
        dir = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, 1)
        pos = bp - dir * 7.0 + Vector3(0.0, 2.2 if mode == "follow" else 6.0, 0.0)
        look = bp
    elif mode == "top":
        pos = bp + Vector3(0.0, 16.0, 0.01)
        look = bp
    rcam.position = rcam.position.lerp(pos, 0.25) if (mode == "follow" or mode == "follow_high") else pos
    if rcam.position.distance_to(look) > 0.3:
        rcam.look_at(look, Vector3.UP if mode != "top" else Vector3(0, 0, -1))
    path_im.clear_surfaces()
    if bool(c[5]):
        path_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
        for k in range(0, i + 1):
            var f2: Dictionary = rec[k]
            if f2["bv"]:
                path_im.surface_add_vertex(f2["b"])
        path_im.surface_end()


func _save_shot() -> void:
    shot_n += 1
    await RenderingServer.frame_post_draw
    var img: Image = get_viewport().get_texture().get_image()
    var d: String = OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else "/tmp/shots"
    img.save_png("%s/replay_%d.png" % [d, shot_n])
    print("[REPLAY] shot ", shot_n, " cam ", lbl_cam.text)
