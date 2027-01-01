extends Node
## Broadcast replays, DRS review and on-screen broadcast banners.
## Records the last few seconds of every delivery (players, ball) and plays them back from broadcast cameras.

const FPS: float = 30.0
const SLOW := 0.65    # every replay shot runs at this share of its listed speed
const HOLD := 0.9     # seconds the picture stays on the last frame of a shot
const MAXF: int = 480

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
    ["Fish-eye", Vector3(1.5, 0.5, 7.1), "fixed", Vector3(0, 0.8, 9.6), 68.0, false],
    ["Run-out cam", Vector3(7.0, 2.0, 12.0), "fixed", Vector3(0, 0.6, 10), 36.0, false],
    ["Keeper view", Vector3(0.0, 1.2, 12.5), "fixed", Vector3(0, 1.0, -8), 36.0, false],
    ["Wide stadium", Vector3(-30.0, 22.0, -40.0), "fixed", Vector3(0, 1.0, 0), 50.0, false],
    ["Wide stadium 2", Vector3(30.0, 22.0, 40.0), "fixed", Vector3(0, 1.0, 0), 50.0, false],
    ["Infra-red edge", Vector3(0.0, 1.2, 13.0), "fixed", Vector3(0, 1.0, 9.5), 28.0, false],
    ["Crowd cam", Vector3(0.0, 2.0, 0.0), "fixed", Vector3(0, 8.0, 70), 55.0, false],
    ["Square crease, batting end", Vector3(11.0, 0.8, 8.84), "fixed", Vector3(0, 0.5, 9.2), 24.0, false],
    ["Square crease, bowling end", Vector3(11.0, 0.8, -8.84), "fixed", Vector3(0, 0.5, -9.2), 24.0, false],
    ["Run-out cam, bowling end", Vector3(7.0, 2.0, -12.0), "fixed", Vector3(0, 0.6, -10), 36.0, false],
]

# The director's running order for each event: [camera, from mark, offset, to mark, offset, speed].
# Marks are frames: "rel" = ball released, "hit" = ball met bat, pad or stumps, "break" = wicket
# broken by a fielder, "end" = last frame.
# Offsets are frames (30 a second). Camera -1 = the deep camera nearest to where the ball finished.
const SEQ := {
    "four": [[7, "rel", -30, "end", 0, 0.8], [5, "hit", -18, "hit", 14, 0.4], [-1, "hit", 0, "end", 0, 0.75]],
    "six": [[7, "rel", -30, "hit", 24, 0.85], [5, "hit", -18, "hit", 14, 0.4], [-1, "hit", 0, "end", 0, 0.75]],
    "bowled": [[7, "rel", -36, "hit", 14, 0.85], [23, "hit", -16, "hit", 30, 0.4], [5, "hit", -14, "hit", 26, 0.4]],
    "caught": [[7, "rel", -30, "end", 0, 0.8], [5, "hit", -16, "hit", 12, 0.4], [-1, "hit", 0, "end", 0, 0.85], [-2, "end", -24, "end", 0, 0.3]],
    "noball": [[31, "rel", -16, "rel", 3, 0.25]],
    "stumped": [[7, "rel", -30, "break", 10, 0.85], [24, "hit", -14, "break", 15, 0.35], [21, "hit", -10, "break", 15, 0.4]],
    "runout": [[7, "rel", -20, "break", 10, 0.9], [24, "break", -45, "break", 18, 0.4], [30, "break", -30, "break", 12, 0.25]],
    "runout_b": [[7, "rel", -20, "break", 10, 0.9], [32, "break", -45, "break", 18, 0.4], [31, "break", -30, "break", 12, 0.25]],
    "lbw": [[11, "rel", -10, "hit", 6, 0.4], [9, "rel", -10, "hit", 6, 0.45], [28, "hit", -12, "hit", 10, 0.2]],
    "milestone": [[21, "rel", -20, "end", 0, 0.75]],
}
const DEEP := [16, 17, 18, 19]

var g: Node = null
var enabled: bool = true
var vis_keep: Dictionary = {}
var pos_keep: Dictionary = {}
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
var marks: Dictionary = {}
var marks_at: Dictionary = {}    # moment -> number of the recorded frame
var frame_no: int = 0
var stumps_keep: Array = []
var manual: bool = false          # the third umpire is choosing the shots
var zoom_k: float = 1.0
var near_cam: Array = []
var mk_im: ImmediateMesh = null
var ball_keep: Array = []
var shot_from: float = 0.0
var shot_to: float = 0.0
var look_s: Vector3 = Vector3.ZERO
var snap: bool = true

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
    mk_im = ImmediateMesh.new()
    var mk := MeshInstance3D.new()
    mk.mesh = mk_im
    var mm := StandardMaterial3D.new()
    mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mm.vertex_color_use_as_albedo = true
    mm.cull_mode = BaseMaterial3D.CULL_DISABLED
    mm.no_depth_test = true
    mk.material_override = mm
    mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    g.add_child(mk)


func clear() -> void:
    rec.clear()
    pending = {}
    marks_at.clear()
    frame_no = 0


func mark(nm: String) -> void:
    marks_at[nm] = frame_no


func marked(nm: String) -> bool:
    return marks_at.has(nm)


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
    var fr := {"b": g.ball_node.position, "bv": g.ball_node.visible, "a": [], "st": g.stad.stump_pose()}
    for a in g.all_actors:
        if a.visible:
            fr["a"].append([a, a.transform, a.cur_h, a.cur_q.duplicate(), a.grip_w, a.ov_name, a.ov_t, a.aim_now, a.pivot.position if a.pivot != null else Vector3.ZERO])
    rec.append(fr)
    frame_no += 1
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
        if key == "runout" and g.break_end == "bowl":
            key = "runout_b"
    if not SEQ.has(key):
        return
    if kind == "four" or kind == "six" or kind == "wicket":
        banner(kind, title, sub, 2.4)
    elif kind == "milestone":
        banner("milestone", title, sub, 2.6)
    pending = {"key": key, "kind": kind, "detail": detail, "title": title, "sub": sub}
    pend_t = 1.1


func _begin(p: Dictionary) -> void:
    if rec.size() < 20:
        return
    event_kind = String(p["key"])
    seq = SEQ[event_kind].duplicate()
    _take_over()
    lbl_cam.visible = true
    btn_skip.visible = not unskippable
    Sfx.play("replay_wipe_swoosh")
    _start_cam()


## Freeze the game's picture as it is and give the screen to the recording.
func _take_over() -> void:
    _find_marks()
    g.stad.finish_stumps()
    stumps_keep = g.stad.stump_pose()
    ball_keep = [g.ball_node.position, g.ball_node.visible]
    if g.tv != null:
        g.tv.cancel()
        g.tv.wipe()
    seq_i = 0
    unskippable = false
    active = true
    layer.layer = 40
    g.mui.visible = false
    g.marker.visible = false
    g.land_ring.visible = false
    for dot in g.trail:
        dot.visible = false
    pos_keep.clear()
    for a in g.all_actors:
        pos_keep[a] = [a.transform, a.pivot.position if a.pivot != null else Vector3.ZERO]
    if g.radar != null:
        g.radar.visible = false


## Hand the footage to the third umpire: nothing plays until he asks for a shot.
func open_review() -> bool:
    if not enabled or active or rec.size() < 25:
        return false
    pending = {}
    manual = true
    event_kind = "review"
    _take_over()
    lbl_cam.visible = false
    btn_skip.visible = false
    cut(7, "rel", -10, "rel", 0, 0.5, 1.0)
    return true


## One shot for the third umpire. Camera -2 is a low camera right beside where the ball is at the end.
func cut(cam_id: int, from_mark: String, from_off: int, to_mark: String, to_off: int, spd: float, zoom: float) -> void:
    seq = [[cam_id, from_mark, from_off, to_mark, to_off, spd / SLOW]]
    seq_i = 0
    zoom_k = zoom
    _start_cam()
    shot_wait = -1.0


func close_review() -> void:
    if active and manual:
        _end()


func clear_marks3d() -> void:
    mk_im.clear_surfaces()


## Lines drawn in the world, as ribbons turned towards the camera: [from, to, colour, half width]
func marks3d(segs: Array) -> void:
    mk_im.clear_surfaces()
    if segs.is_empty():
        return
    mk_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    for s in segs:
        var a: Vector3 = s[0]
        var b: Vector3 = s[1]
        var side: Vector3 = (b - a).cross(rcam.position - a).normalized() * float(s[3])
        for v in [a - side, a + side, b + side, a - side, b + side, b - side]:
            mk_im.surface_set_color(s[2])
            mk_im.surface_add_vertex(v)
    mk_im.surface_end()


## Where the ball went from the bowler's hand to the moment it met bat or pad.
func path_points() -> Array:
    var out: Array = []
    for k in range(int(marks["rel"]), mini(int(marks["hit"]) + 1, rec.size())):
        if rec[k]["bv"]:
            out.append(rec[k]["b"])
    return out


func _cam(i: int) -> Array:
    return near_cam if i >= CAMS.size() else CAMS[i]


## Finds when the ball was released and when it was hit (or hit the stumps) in the recording.
func _find_marks() -> void:
    var last: int = rec.size() - 1
    var rel: int = -1
    var hit: int = -1
    for k in rec.size():
        if rec[k]["bv"]:
            rel = k
            break
    if rel < 0:
        rel = maxi(last - 100, 0)
    for k in range(rel + 2, rec.size()):
        var now: Vector3 = rec[k]["b"]
        var was: Vector3 = rec[k - 1]["b"]
        # it was travelling down the pitch, then came back or stopped dead near the batter
        if was.z > 6.0 and (now.z < was.z - 0.03 or not rec[k]["bv"]):
            hit = k - 1
            break
    if hit < 0:
        hit = mini(rel + 20, last)
    marks = {"rel": rel, "hit": hit, "end": last, "break": last}
    # the moments the game reported are exact: prefer them to what the picture suggests
    for nm in marks_at:
        marks[nm] = clampi(int(marks_at[nm]) - (frame_no - rec.size()), 0, last)


func _cam_of(shot: Array) -> int:
    var id: int = int(shot[0])
    if id >= 0:
        return id
    if id == -2:
        # a low camera beside where the ball was last seen
        var at := Vector3.ZERO
        for k in range(rec.size() - 1, -1, -1):
            if rec[k]["bv"]:
                at = rec[k]["b"]
                break
        var inward := Vector3(-at.x, 0.0, -at.z).normalized()
        near_cam = ["Low camera", at + inward * 4.5 + Vector3(0.0, 0.5, 0.0), "fixed", at, 34.0, false]
        return CAMS.size()
    var bp: Vector3 = rec[rec.size() - 1]["b"]
    var best: int = DEEP[0]
    for d in DEEP:
        if (CAMS[d][1] as Vector3).distance_to(bp) < (CAMS[best][1] as Vector3).distance_to(bp):
            best = d
    return best


func _start_cam() -> void:
    var shot: Array = seq[seq_i]
    var c: Array = _cam(_cam_of(shot))
    var last: float = float(rec.size() - 1)
    shot_from = clampf(float(marks[shot[1]]) + float(shot[2]), 0.0, last)
    shot_to = clampf(float(marks[shot[3]]) + float(shot[4]), minf(shot_from + 12.0, last), last)
    speed = float(shot[5]) * SLOW
    play_t = shot_from
    snap = true
    lbl_cam.text = "REPLAY"
    rcam.fov = float(c[4])
    rcam.current = true
    hold_t = 0.0
    shot_wait = 0.4 if test_mode and shot_n < 9 else -1.0
    if String(c[0]).begins_with("Stump cam"):
        Sfx.play("stump_cam_whoosh")


func skip() -> void:
    if unskippable and active:
        return
    _end()


func _end() -> void:
    var was_review: bool = manual
    manual = false
    zoom_k = 1.0
    mk_im.clear_surfaces()
    active = false
    if g.tv != null:
        g.tv.wipe()
    for a in vis_keep:
        if is_instance_valid(a):
            a.visible = vis_keep[a]
    vis_keep.clear()
    for a in pos_keep:
        if is_instance_valid(a):
            a.transform = pos_keep[a][0]
            if a.pivot != null:
                a.pivot.position = pos_keep[a][1]
    pos_keep.clear()
    lbl_cam.visible = false
    btn_skip.visible = false
    g.stad.set_stump_pose(stumps_keep)
    if ball_keep.size() == 2:
        g.ball_node.position = ball_keep[0]
        g.ball_node.visible = ball_keep[1]
    path_im.clear_surfaces()
    g.cam.current = true
    g.mui.visible = true
    if not was_review:
        g.after_replay(String(event_kind))


func step(delta: float) -> void:
    if not active:
        return
    play_t += delta * FPS * speed
    if play_t >= shot_to:
        play_t = shot_to
        hold_t += delta
        if hold_t > HOLD and not manual:
            seq_i += 1
            if seq_i >= seq.size():
                _end()
                return
            _start_cam()
            return
    var i: int = int(play_t)
    var fr: Dictionary = rec[i]
    var nx: Dictionary = rec[mini(i + 1, rec.size() - 1)]
    var w: float = clampf(play_t - float(i), 0.0, 1.0)
    if vis_keep.is_empty():
        for a in g.all_actors:
            vis_keep[a] = a.visible
    for a in g.all_actors:
        a.visible = false
    var later := {}
    for e in nx["a"]:
        later[e[0]] = e
    for e in fr["a"]:
        var a = e[0]
        if not is_instance_valid(a):
            continue
        a.visible = true
        var f: Array = later.get(a, e)
        var x0: Transform3D = e[1]
        var x1: Transform3D = f[1]
        if x0.basis.determinant() > 0.0 and x1.basis.determinant() > 0.0:
            a.transform = x0.interpolate_with(x1, w)
        else:
            # mirrored (left-handed) players: blend the position only
            a.transform = Transform3D(x0.basis, x0.origin.lerp(x1.origin, w))
        var q: Array = []
        for k in e[3].size():
            var q0: Quaternion = e[3][k]
            var q1: Quaternion = f[3][k]
            q.append(q0.slerp(q1, w))
        var same: bool = String(e[5]) == String(f[5]) and float(f[6]) >= float(e[6])
        a.pose_from((e[2] as Vector3).lerp(f[2], w), q, lerpf(e[4], f[4], w), e[5], lerpf(e[6], f[6], w) if same else float(e[6]), (e[7] as Vector3).lerp(f[7], w))
        if a.pivot != null:
            a.pivot.position = (e[8] as Vector3).lerp(f[8], w)
    var bp: Vector3 = (fr["b"] as Vector3).lerp(nx["b"], w)
    g.ball_node.position = bp
    g.ball_node.visible = fr["bv"]
    g.stad.set_stump_pose(fr["st"])
    _move_cam(bp, i, delta)
    if shot_wait >= 0.0:
        shot_wait -= delta
        if shot_wait < 0.0:
            _save_shot()


func _move_cam(bp: Vector3, i: int, delta: float) -> void:
    var c: Array = _cam(_cam_of(seq[seq_i]))
    var mode: String = String(c[2])
    var look: Vector3 = c[3]
    var pos: Vector3 = c[1]
    if mode == "ball":
        look = bp
    elif mode == "follow" or mode == "follow_high":
        var prev: Vector3 = (rec[maxi(i - 6, 0)] as Dictionary)["b"]
        var dir: Vector3 = (bp - prev)
        dir.y = 0.0
        dir = dir.normalized() if dir.length() > 0.01 else Vector3(0, 0, 1)
        pos = bp - dir * 7.0 + Vector3(0.0, 2.2 if mode == "follow" else 6.0, 0.0)
        look = bp
    elif mode == "top":
        pos = bp + Vector3(0.0, 16.0, 0.01)
        look = bp
    # the camera eases after its subject instead of jerking to it
    look_s = look if snap else look_s.lerp(look, 1.0 - exp(-9.0 * delta))
    rcam.position = rcam.position.lerp(pos, 0.2) if (not snap and (mode == "follow" or mode == "follow_high")) else pos
    snap = false
    var zoom: float = clampf((play_t - shot_from) / maxf(shot_to - shot_from, 1.0), 0.0, 1.0)
    rcam.fov = float(c[4]) * zoom_k * (1.0 - 0.08 * zoom)
    if rcam.position.distance_to(look_s) > 0.3:
        rcam.look_at(look_s, Vector3.UP if mode != "top" else Vector3(0, 0, -1))
    path_im.clear_surfaces()
    var seen: int = 0
    for k in range(0, i + 1):
        seen += 1 if (rec[k] as Dictionary)["bv"] else 0
    if bool(c[5]) and seen > 1 and not manual:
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
