extends Node3D
## The match: toss, innings, bowling (you or the bot), batting (you or the bot), fielding, scoring.

signal exit_to_menu
signal settings_requested

const Ach := preload("res://achievements.gd")
const Tour := preload("res://tournament.gd")
const BallPhys := preload("res://ballphys.gd")
const StadiumS := preload("res://stadium.gd")
const ReplayS := preload("res://replay.gd")
var rp = null
const MatchUIS := preload("res://match_ui.gd")
const UI := preload("res://ui_kit.gd")
const ScorecardS := preload("res://scorecard.gd")
const BowlerPickS := preload("res://bowler_pick.gd")
const SummaryS := preload("res://summary.gd")
const FieldMapS := preload("res://field_map.gd")
const PitchMiniS := preload("res://pitch_mini.gd")
const ContactS := preload("res://contact.gd")

const STUMP_Z := 10.06
const BOWL_Z := -10.06
const BAT_Z := 9.0
const BOUNDARY := 62.0
const IDEAL_LEAD := 0.28
const SHOT_REACH_OFF := 1.3
const SHOT_REACH_LEG := 0.95

enum St { LOADING, TOSS, WAIT, RUNUP, FLIGHT, PLAY, RESULT, BREAK, DONE }

const CAMS := [
    [Vector3(0.0, 3.3, -17.5), Vector3(0.0, 1.0, 7.5), 31.0],
    [Vector3(0.0, 2.9, 17.5), Vector3(0.0, 0.9, -6.0), 52.0],
    [Vector3(17.0, 3.2, 0.0), Vector3(0.0, 1.0, 0.0), 58.0],
    [Vector3(0.0, 1.4, -14.5), Vector3(0.0, 1.0, 9.0), 52.0],
]

var cfg: Dictionary = {}
var st: int = St.LOADING
var paused_before: int = St.WAIT

var stad: Node3D
var cam: Camera3D
var cam_look := Vector3(0.0, 1.0, 0.0)
var cam_fov: float = 50.0
var mui: Control
var layer: CanvasLayer
var ball_node: MeshInstance3D
var ball_shadow: MeshInstance3D
var trail: Array = []
var marker: Node3D
var marker_label: Label3D
var preview: MeshInstance3D
var preview_mesh: ImmediateMesh
var line_node: MeshInstance3D
var coin: MeshInstance3D

var teams: Dictionary = {}          # "user"/"opp" -> {idx, name, code, c1, c2, order, actors}
var staff: Dictionary = {}
var ump_a: Node3D
var ump_b: Node3D
var referee: Node3D = null
var all_actors: Array = []

var ball = null                     # BallPhys
var inn: Dictionary = {}
var innings_done: Array = []
var inn_no: int = 0
var bat_side: String = "user"
var bowl_side: String = "opp"
var total_overs: int = 20
var cur_bowler: Dictionary = {}
var last_bowler_name: String = ""
var off_sign: float = 1.0
var batter_a: Node3D = null
var nonstriker_a: Node3D = null
var bowler_a: Node3D = null
var tv: Node = null
var keeper_a: Node3D = null
var fielders: Array = []
var fielder_players: Dictionary = {}
var field_homes: Dictionary = {}
var chaser: Node3D = null
var chase_target := Vector3.ZERO
var second_chaser: Node3D = null
var dropped: Dictionary = {}

# delivery
var plan: Dictionary = {}
var rel_x: float = 0.45
var run_start := Vector3.ZERO
var run_end := Vector3.ZERO
var release_t: float = 2.1
var approach: Dictionary = {}    # the run from the bowling mark to where the delivery clip takes over
var walkers: Array = []          # fielders walking in with the bowler
var delivery_info: Dictionary = {}
var shot: Dictionary = {}
var shot_pending: bool = false
var swung: bool = false
var ball_passed: bool = false
var hit_time: float = 0.0
var pitch_z: float = 0.0
var no_ball: bool = false
var free_hit: bool = false
var bot_fire_in: float = -1.0
var bot_shot: Dictionary = {}
var marker_pos := Vector3(0.3, 0.03, 3.5)
var dragging_marker: bool = false
var press_pos := Vector2.ZERO
var result_timer: float = 0.0
var result_data: Dictionary = {}
var run_anim: Dictionary = {}
var hit_origin := Vector3.ZERO
var best_six: float = 0.0
var celebrate_clip: String = ""
var hat_bowler: String = ""
var hat_count: int = 0
var celebrate_hat: bool = false
var catcher_cele: Node3D = null
var catcher_cele_t: float = 0.0
var walk_anim: Dictionary = {}
var ball_settled: bool = true
var marker_mi: MeshInstance3D = null
var bp_view: Control = null
var over_bouncers: int = 0
var height_judged: bool = false
var miss_roll: bool = false
var throw_anim: Dictionary = {}
var run_ph: Dictionary = {}
var throw_pick: String = ""        # the end the user chose to throw to
var catch_at: float = -1.0         # hit_time at which the ball reaches the catcher
var catch_tap: float = -1.0        # how long before that the user tapped CATCH
var swipe_start: Vector2 = Vector2.ZERO
var swipe_on: bool = false
const RUN_LEG := 3.0    # seconds for one run: 17.7 m from a standing start with pads on
var toss_state: Dictionary = {}
var user_called_heads: bool = true
var lag_timer: float = 0.0
var lag_frames: int = 0
var next_ball_pending: bool = false
var tension: float = 0.0
var sc_view: Control = null
var sum_view: Control = null
var result_text: String = ""
var radar: Control = null
var pmini: Control = null
var field_custom: Array = []
var field_overlay: Control = null
var fe_map: Control = null
var fe_msg: Label = null
var land_ring: MeshInstance3D = null
var radar_t: float = 0.0
var show_landing: bool = true
var left_alone: bool = false
var reviewing: bool = false        # play is stopped while a decision is being made
var rv_view: CanvasLayer = null
var break_end: String = "bat"
var skip_replay: bool = false      # the third umpire has already shown it
var advance_on: bool = false
var shot_mod: float = 1.0
const WIDE_X := 0.89   # wide guideline: 17 in inside the return crease = 0.89 m from the middle stump
var x_at_bat: float = 0.0
var y_at_bat: float = 0.0
var break_text: String = ""
var done_head: String = ""
var done_body: String = ""


func _exit_tree() -> void:
    Sfx.crowd_stop()


const SAVE_PATH := "user://match_save.dat"


func _notification(what: int) -> void:
    # leaving the app (home button, switching apps): freeze the match so nothing runs behind the person's back
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        if st != St.LOADING and st != St.DONE and not get_tree().paused and mui != null and not mui.ask_panel.visible:
            _on_pause()


func _save_match(phase: String = "ball") -> void:
    if cfg.get("nets", false) or inn.is_empty() or st == St.DONE or st == St.LOADING:
        return
    var d: Dictionary = {"v": 1, "phase": phase, "cfg": cfg, "inn": inn, "innings_done": innings_done, "inn_no": inn_no,
        "bat_side": bat_side, "bowl_side": bowl_side, "cur_bowler": cur_bowler, "last_bowler_name": last_bowler_name,
        "free_hit": free_hit, "field_custom": field_custom, "break_text": break_text}
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f == null:
        return
    f.store_var(d, false)
    f.close()


func _clear_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _resume_match(sv: Dictionary) -> void:
    inn = sv["inn"]
    innings_done = sv["innings_done"]
    inn_no = int(sv["inn_no"])
    bat_side = String(sv["bat_side"])
    bowl_side = String(sv["bowl_side"])
    cur_bowler = sv.get("cur_bowler", {})
    last_bowler_name = String(sv.get("last_bowler_name", ""))
    free_hit = bool(sv.get("free_hit", false))
    field_custom = sv.get("field_custom", [])
    break_text = String(sv.get("break_text", ""))
    for a in all_actors:
        a.visible = false
    stad.reset_stumps()
    _setup_bat_side()
    _setup_field_side()
    _setup_umpires()
    ball_node.visible = false
    ball_shadow.visible = false
    stad.set_progress(float(inn["balls"]) / float(total_overs * 6))
    st = St.WAIT
    _update_hud()
    if String(sv.get("phase", "ball")) == "break":
        _ask_break()
        return
    mui.set_msg("Match resumed", "%s %d/%d" % [inn["code"], int(inn["runs"]), int(inn["wkts"])])
    await get_tree().create_timer(1.4, false).timeout
    mui.set_msg("")
    if cur_bowler.is_empty():
        _choose_bowler()
    else:
        _set_bowler(cur_bowler)


# ================================================================== setup

## Sent once the ground and all the players are ready; the loading screen stays up until then.
signal built
var is_built: bool = false


func start(config: Dictionary, saved: Dictionary = {}) -> void:
    cfg = config
    total_overs = int(cfg["overs"])
    layer = CanvasLayer.new()
    layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(layer)
    mui = MatchUIS.new()
    mui.theme = UI.make_theme()
    mui.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(mui)
    mui.pointer.connect(_on_pointer)
    mui.bowl_pressed.connect(_on_bowl_pressed)
    mui.hit_pressed.connect(_on_hit_pressed)
    mui.land_moved.connect(_on_land_moved)
    mui.leave_pressed.connect(_on_leave_pressed)
    mui.run_pressed.connect(_on_run_pressed)
    mui.cancel_run_pressed.connect(_on_cancel_run)
    mui.dive_pressed.connect(_on_dive_pressed)
    mui.throw_end_picked.connect(_on_throw_end_picked)
    mui.catch_pressed.connect(_on_catch_pressed)
    mui.advance_changed.connect(_on_advance_changed)
    mui.stance_changed.connect(_apply_stance)
    mui.pause_pressed.connect(_on_pause)
    mui.answered.connect(_on_answered)
    mui.controls_changed.connect(_update_preview)
    mui.field_pressed.connect(_open_field_editor)
    mui.length_picked.connect(_on_length_picked)
    radar = FieldMapS.new()
    radar.position = Vector2(14.0, 100.0)
    radar.size = Vector2(150.0, 150.0)
    radar.visible = false
    radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(radar)
    pmini = PitchMiniS.new()
    pmini.visible = false
    layer.add_child(pmini)
    await get_tree().process_frame

    _build_teams()
    stad = StadiumS.new()
    add_child(stad)
    stad.build(cfg["weather"], cfg["pitch"], int(cfg["moon"]))
    _build_camera()
    _build_ball()
    rp = ReplayS.new()
    add_child(rp)
    rp.setup(self)
    tv = preload("res://director.gd").new()
    add_child(tv)
    tv.setup(self)
    _build_marker()
    await get_tree().process_frame
    await _build_actors()
    is_built = true
    built.emit()
    Sfx.crowd_start()
    if saved.is_empty():
        if cfg.get("nets", false):
            _after_toss(not cfg.get("nets_bowling", false))
        else:
            _begin_toss()
    else:
        _resume_match(saved)


func _build_teams() -> void:
    var ui: int = int(cfg["user_team"])
    var oi: int = int(cfg["opp_team"])
    teams["user"] = _team_dict(ui, cfg["user_order"])
    teams["opp"] = _team_dict(oi, cfg["opp_order"])
    # two similar shirt colours are hard to tell apart on the field: the opponent wears its second colour instead
    var c_user: Color = teams["user"]["c1"]
    var c_opp: Color = teams["opp"]["c1"]
    var dist: float = absf(c_user.r - c_opp.r) + absf(c_user.g - c_opp.g) + absf(c_user.b - c_opp.b)
    if dist < 0.6:
        var keep: Color = teams["opp"]["c1"]
        teams["opp"]["c1"] = teams["opp"]["c2"]
        teams["opp"]["c2"] = keep


func _team_dict(i: int, order: Array) -> Dictionary:
    var t: Dictionary = Data.TEAMS[i]
    return {"idx": i, "id": t["id"], "name": t["name"], "code": t["code"], "c1": t["c1"], "c2": t["c2"], "order": order, "actors": {}}


func _build_camera() -> void:
    cam = Camera3D.new()
    cam.near = 0.1
    cam.far = 420.0
    cam.fov = 50.0
    add_child(cam)
    cam.current = true
    cam.position = Vector3(0.0, 1.6, -5.0)


func _ball_type() -> Dictionary:
    return Data.BALLS[clampi(int(cfg.get("ball", 0)), 0, Data.BALLS.size() - 1)]


func _build_ball() -> void:
    var sm := SphereMesh.new()
    sm.radius = 0.085
    sm.height = 0.17
    sm.radial_segments = 10
    sm.rings = 5
    ball_node = MeshInstance3D.new()
    ball_node.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = _ball_type()["color"]
    m.emission_enabled = true
    m.emission = m.albedo_color * 0.35
    ball_node.material_override = m
    ball_node.visible = false
    add_child(ball_node)
    var sh := CylinderMesh.new()
    sh.top_radius = 0.14
    sh.bottom_radius = 0.14
    sh.height = 0.005
    sh.radial_segments = 10
    ball_shadow = MeshInstance3D.new()
    ball_shadow.mesh = sh
    var sm2 := StandardMaterial3D.new()
    sm2.albedo_color = Color(0, 0, 0, 0.45)
    sm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    ball_shadow.material_override = sm2
    ball_shadow.visible = false
    add_child(ball_shadow)
    var tm := SphereMesh.new()
    tm.radius = 0.06
    tm.height = 0.12
    tm.radial_segments = 6
    tm.rings = 3
    var tmat := StandardMaterial3D.new()
    tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tmat.albedo_color = Color(1.0, 0.85, 0.4)
    for i in 8:
        var t := MeshInstance3D.new()
        t.mesh = tm
        t.material_override = tmat
        t.visible = false
        add_child(t)
        trail.append(t)


func _build_marker() -> void:
    marker = Node3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.24
    tm.outer_radius = 0.42
    tm.rings = 20
    tm.ring_segments = 4
    var mi := MeshInstance3D.new()
    mi.mesh = tm
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(1.0, 0.55, 0.1)
    mi.material_override = mat
    marker.add_child(mi)
    marker_mi = mi
    marker_label = Label3D.new()
    marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    marker_label.font_size = 48
    marker_label.pixel_size = 0.006
    marker_label.position = Vector3(0.0, 0.7, 0.0)
    marker_label.modulate = Color(1, 0.85, 0.4)
    marker_label.outline_size = 10
    marker.add_child(marker_label)
    add_child(marker)
    marker.visible = false
    preview_mesh = ImmediateMesh.new()
    preview = MeshInstance3D.new()
    preview.mesh = preview_mesh
    var pm := StandardMaterial3D.new()
    pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    pm.albedo_color = Color(1.0, 0.85, 0.3)
    preview.material_override = pm
    add_child(preview)
    # the imaginary line that shows the bowler's run-up side and the umpire's side
    var lm := BoxMesh.new()
    lm.size = Vector3(0.16, 0.012, 22.0)
    line_node = MeshInstance3D.new()
    line_node.mesh = lm
    var lmat := StandardMaterial3D.new()
    lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lmat.albedo_color = Color(1.0, 0.95, 0.5, 0.55)
    lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    line_node.material_override = lmat
    line_node.position = Vector3(0.45, 0.03, -16.0)
    add_child(line_node)
    line_node.visible = false
    var lr := TorusMesh.new()
    lr.inner_radius = 0.32
    lr.outer_radius = 0.5
    lr.rings = 24
    lr.ring_segments = 4
    land_ring = MeshInstance3D.new()
    land_ring.mesh = lr
    var lrm := StandardMaterial3D.new()
    lrm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    lrm.albedo_color = Color(0.3, 0.95, 1.0)
    land_ring.material_override = lrm
    land_ring.visible = false
    add_child(land_ring)


func _build_actors() -> void:
    var n: int = 0
    for side in ["user", "opp"]:
        var t: Dictionary = teams[side]
        for p in t["order"]:
            var a = Assets.make_actor(int(p["char"]), t["c1"], t["c2"], Data.look_of(p))
            add_child(a)
            a.visible = false
            a.rate = 0.2
            t["actors"][p["name"]] = a
            all_actors.append(a)
            n += 1
            if n % 4 == 0:
                await get_tree().process_frame
    ump_a = Assets.make_actor(46, Color(0.1, 0.1, 0.12), Color(0.9, 0.9, 0.9), {"gear": ["gear_umpire_hat.glb"]})
    ump_b = Assets.make_actor(47, Color(0.1, 0.1, 0.12), Color(0.9, 0.9, 0.9), {"gear": ["gear_umpire_hat.glb"]})
    for u in [ump_a, ump_b]:
        add_child(u)
        u.rate = 0.0
        all_actors.append(u)
    referee = Assets.make_actor(45, Color(0.09, 0.11, 0.2), Color(0.16, 0.16, 0.18), {})
    add_child(referee)
    referee.visible = false
    referee.rate = 0.0
    all_actors.append(referee)
    var sc: int = 42
    for side in ["user", "opp"]:
        var arr: Array = []
        for k in 2:
            var a = Assets.make_actor(sc, teams[side]["c2"], teams[side]["c1"], {"gear": ["gear_cap.glb"]})
            sc += 1
            add_child(a)
            a.visible = false
            a.rate = 0.25
            arr.append(a)
            all_actors.append(a)
        staff[side] = arr
    await get_tree().process_frame


# ================================================================== helpers

func _clip(a: Node3D, names: Array, loop: bool = false, spd: float = 1.0, start: float = 0.0, blend: float = 0.15) -> bool:
    for n in names:
        if a.has_clip(String(n)):
            if not loop and a.rate > 0.04:
                # one-shot actions (pickup, throw, catch) always animate at full smoothness
                a.rate = 0.0
            return a.play(String(n), loop, spd, start, blend)
    return false


func _place(a: Node3D, pos: Vector3, face: Vector3, left: bool = false) -> void:
    a.visible = true
    a.position = pos
    a.face_dir(face)
    a.set_mirror(left)


func _bat_rot(left: bool) -> void:
    pass


func _actor_of(side: String, p: Dictionary) -> Node3D:
    return teams[side]["actors"][p["name"]]


func _hands(a: Node3D, l: String, r: String) -> void:
    a.set_hand("left", l)
    a.set_hand("right", r)


func _overs_text(balls: int) -> String:
    return "%d.%d" % [balls / 6, balls % 6]


func _rating(p: Dictionary, key: String) -> float:
    return float(p[key]) / 100.0


# ================================================================== toss

func _begin_toss() -> void:
    st = St.TOSS
    for a in all_actors:
        a.visible = false
    var uc: Dictionary = _captain("user")
    var oc: Dictionary = _captain("opp")
    var ua = _actor_of("user", uc)
    var oa = _actor_of("opp", oc)
    _place(ua, Vector3(-1.2, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
    _place(oa, Vector3(1.2, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
    ua.rate = 0.0
    oa.rate = 0.0
    _clip(ua, ["general_idle"], true)
    _clip(oa, ["general_idle"], true)
    _place(referee, Vector3(0.0, 0.0, 1.5), Vector3(0.0, 0.0, -1.0))
    _clip(referee, ["general_idle"], true)
    _place(ump_a, Vector3(-2.6, 0.0, 2.6), Vector3(0.4, 0.0, -1.0))
    _clip(ump_a, ["umpire_idle"], true)
    stad.reset_stumps()
    coin = MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 0.055
    cm.bottom_radius = 0.055
    cm.height = 0.008
    coin.mesh = cm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.95, 0.8, 0.25)
    m.metallic = 0.6
    coin.material_override = m
    coin.position = Vector3(0.0, 1.25, 0.0)
    coin.visible = false
    add_child(coin)
    var tosser: String = "user" if randf() < 0.5 else "opp"
    toss_state = {"tosser": tosser, "result_heads": randf() < 0.5, "winner": ""}
    var pitch: Dictionary = cfg["pitch"]
    var w: Dictionary = cfg["weather"]
    var info: String = "Pitch: %s\nWeather: %s" % [pitch["name"], w["name"]]
    if tosser == "user":
        mui.ask("toss_flip", "The toss", "Your captain %s tosses the coin and %s's captain will call it.\n%s" % [uc["name"], teams["opp"]["name"], info], ["Toss the coin"], 110.0)
    else:
        mui.ask("toss_call", "The toss", "%s's captain tosses the coin. You call it, %s.\n%s" % [teams["opp"]["name"], uc["name"], info], ["Heads", "Tails"], 110.0)


func _captain(side: String) -> Dictionary:
    for p in teams[side]["order"]:
        if p["captain"]:
            return p
    return teams[side]["order"][0]


## The captain flicks the coin, it spins up, lands on the pitch, and the match referee reads it.
func _flip_coin() -> void:
    var thrower: Node3D = _actor_of(String(toss_state["tosser"]), _captain(String(toss_state["tosser"])))
    var other: Node3D = _actor_of("opp" if String(toss_state["tosser"]) == "user" else "user", _captain("opp" if String(toss_state["tosser"]) == "user" else "user"))
    var sgn: float = signf(thrower.position.x)
    toss_state["from"] = Vector3(sgn * 0.8, 1.15, 0.0)
    toss_state["to"] = Vector3(-sgn * 0.15, 0.012, 0.1)
    _clip(thrower, ["umpire_signal_out_finger", "general_idle"], false, 1.6, 0.0, 0.2)
    await get_tree().create_timer(0.35).timeout
    coin.visible = true
    coin.position = toss_state["from"]
    coin.rotation = Vector3.ZERO
    var tw := create_tween()
    tw.set_parallel(true)
    tw.tween_property(coin, "rotation:x", TAU * 8.0 + (0.0 if bool(toss_state["result_heads"]) else PI), 1.8)
    tw.tween_method(_coin_arc, 0.0, 1.0, 1.8)
    await tw.finished
    Sfx.play("ui_click")
    _clip(thrower, ["general_idle"], true, 1.0, 0.0, 0.3)
    _clip(referee, ["general_disappointed_head_down", "general_idle"], false, 1.0, 0.0, 0.3)
    await get_tree().create_timer(1.3).timeout
    var heads: bool = bool(toss_state["result_heads"])
    mui.set_msg("Match referee: it's %s!" % ("HEADS" if heads else "TAILS"))
    _clip(referee, ["general_idle"], true, 1.0, 0.0, 0.3)
    _clip(other, ["general_idle"], true)
    await get_tree().create_timer(1.6).timeout
    _toss_decided()


func _coin_arc(f: float) -> void:
    var p: Vector3 = (toss_state["from"] as Vector3).lerp(toss_state["to"], f)
    p.y += 2.0 * 4.0 * f * (1.0 - f)
    coin.position = p


func _toss_decided() -> void:
    var tosser: String = String(toss_state["tosser"])
    var heads: bool = bool(toss_state["result_heads"])
    var call_heads: bool = bool(toss_state["call_heads"])
    var caller_wins: bool = (heads == call_heads)
    var caller: String = "opp" if tosser == "user" else "user"
    var winner: String = caller if caller_wins else tosser
    toss_state["winner"] = winner
    mui.set_msg("")
    _clip(referee, ["umpire_signal_bye", "general_idle"], false, 1.0, 0.0, 0.3)
    if winner == "user":
        mui.ask("toss_choice", "You won the toss!", "What do you want to do first?\n%s | %s" % [cfg["pitch"]["name"], cfg["weather"]["name"]], ["Bat first", "Bowl first"], 70.0)
    else:
        var ch: Array = Data.ai_toss_choice(cfg["pitch"], cfg["weather"])
        toss_state["ai_choice"] = ch[0]
        var txt: String = "%s won the toss and chose to %s first.\n%s" % [teams["opp"]["name"], "bat" if ch[0] == "bat" else "bowl", ch[1]]
        mui.ask("toss_info", "Toss result", txt, ["Continue"], 110.0)


func _after_toss(user_bats: bool) -> void:
    if st == St.TOSS and toss_state.has("winner"):
        var side: String = String(toss_state["winner"])
        var bats: bool = user_bats if side == "user" else not user_bats
        mui.set_msg("%s: \"We will %s first.\"" % [_captain(side)["name"], "bat" if bats else "bowl"])
        await get_tree().create_timer(2.2).timeout
        mui.set_msg("")
    if coin != null and is_instance_valid(coin):
        coin.visible = false
    bat_side = "user" if user_bats else "opp"
    bowl_side = "opp" if user_bats else "user"
    innings_done.clear()
    inn_no = 0
    _start_innings()


# ================================================================== innings

func _start_innings() -> void:
    inn_no += 1
    st = St.WAIT
    if inn_no == 2:
        bat_side = "opp" if bat_side == "user" else "user"
        bowl_side = "opp" if bat_side == "user" else "user"
    var bt: Dictionary = teams[bat_side]
    var ft: Dictionary = teams[bowl_side]
    inn = {"side": bat_side, "team": bt["name"], "code": bt["code"], "runs": 0, "wkts": 0, "balls": 0, "extras": 0,
        "striker": 0, "non": 1, "next": 2, "bstats": {}, "over_log": [], "fow": [], "target": -1, "legal_in_over": 0,
        "stats": [], "over_runs": 0, "ball_no": 0}
    for i in 11:
        inn["stats"].append({"runs": 0, "balls": 0, "fours": 0, "sixes": 0, "out": "", "in": i < 2})
    if inn_no == 2:
        inn["target"] = int(innings_done[0]["runs"]) + 1
    last_bowler_name = ""
    hat_bowler = ""
    hat_count = 0
    cur_bowler = {}
    field_custom = []
    for a in all_actors:
        a.visible = false
    stad.reset_stumps()
    _setup_bat_side()
    _setup_field_side()
    _setup_umpires()
    ball_node.visible = false
    ball_shadow.visible = false
    stad.set_progress(0.0)
    _update_hud()
    var tgt: String = ""
    if inn_no == 2:
        tgt = "\nTarget: %d runs" % int(inn["target"])
    mui.set_msg("%s batting" % bt["name"], "%d overs%s" % [total_overs, tgt])
    await get_tree().create_timer(1.8, false).timeout
    mui.set_msg("")
    _choose_bowler()


func _bat_gear(a: Node3D) -> void:
    a.remove_gear()
    for g in ["gear_helmet.glb", "gear_bat.glb", "gear_batting_pad_left.glb", "gear_batting_pad_right.glb", "gear_thigh_pad.glb"]:
        a.attach_gear(g, teams[bat_side]["c1"], teams[bat_side]["c2"])


func _setup_bat_side() -> void:
    var bt: Dictionary = teams[bat_side]
    var order: Array = bt["order"]
    var sp: Dictionary = order[int(inn["striker"])]
    off_sign = -1.0 if sp["left"] else 1.0
    for i in 11:
        var a = _actor_of(bat_side, order[i])
        a.rate = 0.2
    # striker, non-striker
    batter_a = _actor_of(bat_side, order[int(inn["striker"])])
    nonstriker_a = _actor_of(bat_side, order[int(inn["non"])])
    _bat_gear(batter_a)
    _bat_gear(nonstriker_a)
    _put_batter()
    _put_nonstriker(rel_x)
    # waiting batters (never touch the two batters at the crease; hide the ones already out)
    var seats: Array = stad.seats
    var si: int = 0
    var striker_i: int = int(inn["striker"])
    var non_i: int = int(inn["non"])
    for i in range(0, 11):
        if i == striker_i or i == non_i:
            continue
        var a = _actor_of(bat_side, order[i])
        if String(inn["stats"][i]["out"]) != "":
            a.visible = false
            continue
        if i < 2:
            a.visible = false
            continue
        a.remove_gear()
        a.rate = 0.25
        if i == int(inn["next"]):
            _bat_gear(a)
            _place(a, stad.ready_spot, Vector3(1.0, 0.0, 0.0))
            _hands(a, "hand_relaxed", "hand_relaxed")
            _clip(a, ["bat_stance_idle", "general_idle"], true)
        elif si < seats.size():
            _place(a, seats[si], Vector3(1.0, 0.0, 0.0))
            _clip(a, ["general_idle"], true, 1.0, randf() * 2.0)
            si += 1
        else:
            a.visible = false
    var sf: Array = staff[bat_side]
    for k in sf.size():
        var s = sf[k]
        _place(s, stad.staff_spots[k], Vector3(1.0, 0.0, 0.0))
        _clip(s, ["general_idle"], true, 1.0, randf() * 2.0)


func _put_batter() -> void:
    var order: Array = teams[bat_side]["order"]
    var p: Dictionary = order[int(inn["striker"])]
    var left: bool = bool(p["left"])
    off_sign = -1.0 if left else 1.0
    batter_a = _actor_of(bat_side, order[int(inn["striker"])])
    batter_a.rate = 0.0
    var bpos := Vector3(-0.5 * off_sign, 0.0, 9.35)
    if bat_side == "user" and mui != null:
        bpos = _stance_pos()
    _place(batter_a, bpos, Vector3(off_sign, 0.0, 0.0), left)
    _hands(batter_a, "hand_bat_grip_top", "hand_bat_grip_bottom")
    _clip(batter_a, ["bat_stance_idle", "general_idle"], true)


func _put_nonstriker(bowler_x: float) -> void:
    var order: Array = teams[bat_side]["order"]
    nonstriker_a = _actor_of(bat_side, order[int(inn["non"])])
    nonstriker_a.rate = 0.1
    var sgn: float = -1.0 if bowler_x > 0.0 else 1.0
    _place(nonstriker_a, Vector3(sgn * 1.9, 0.0, -8.5), Vector3(0.0, 0.0, 1.0))
    _hands(nonstriker_a, "hand_bat_grip_top", "hand_bat_grip_bottom")
    _clip(nonstriker_a, ["general_idle"], true)


func _preset_spots(nm: String) -> Array:
    # right-hander positions: +x is the off side, +z is behind the batter
    if nm == "attacking":
        return [Vector3(1.8, 0, 12.8), Vector3(14.0, 0, 8.0), Vector3(19.0, 0, -7.0), Vector3(9.0, 0, -23.0),
            Vector3(-9.0, 0, -23.0), Vector3(-23.0, 0, -6.0), Vector3(-15.0, 0, 5.0), Vector3(-17.0, 0, 40.0),
            Vector3(10.0, 0, -52.0)]
    if nm == "defensive":
        return [Vector3(14.0, 0, 8.5), Vector3(22.0, 0, -8.0), Vector3(12.0, 0, -24.0), Vector3(-26.0, 0, -4.0),
            Vector3(40.0, 0, -24.0), Vector3(-14.0, 0, -52.0), Vector3(-44.0, 0, -20.0), Vector3(-48.0, 0, 6.0),
            Vector3(-18.0, 0, 40.0)]
    return [Vector3(1.8, 0, 12.8), Vector3(14.0, 0, 8.5), Vector3(22.0, 0, -6.0), Vector3(12.0, 0, -24.0),
        Vector3(-12.0, 0, -24.0), Vector3(-26.0, 0, -4.0), Vector3(-46.0, 0, 8.0), Vector3(-18.0, 0, 40.0),
        Vector3(10.0, 0, -52.0)]


func _powerplay_overs() -> int:
    return maxi(1, int(round(float(total_overs) * 0.3)))


func _max_outside() -> int:
    var over_no: int = 0
    if not inn.is_empty():
        over_no = int(inn["balls"]) / 6
    return 2 if over_no < _powerplay_overs() else 5


func _count_outside() -> int:
    var n: int = 0
    for a in fielders:
        var h: Vector3 = field_homes.get(a, Vector3.ZERO)
        if Vector2(h.x, h.z).length() > 27.4:
            n += 1
    return n


func _auto_preset() -> String:
    var over_no: int = 0
    if not inn.is_empty():
        over_no = int(inn["balls"]) / 6
    if over_no < _powerplay_overs():
        return "attacking"
    if over_no >= total_overs - maxi(2, total_overs / 5):
        return "defensive"
    return "balanced"


## Fielding positions for the current over, nearest to the bat first (so the best fielders get the deep spots).
func _field_spots() -> Array:
    var base: Array = _preset_spots(_auto_preset())
    if not field_custom.is_empty() and bowl_side == "user":
        base = field_custom
    var custom: bool = (not field_custom.is_empty() and bowl_side == "user")
    var kz: float = _keeper_z()
    var out: Array = []
    for v in base:
        var p := Vector3(v.x * off_sign, 0.0, v.z)
        if not custom and p.z > 10.6 and p.z < 16.0 and absf(p.x) < 6.0:
            # slip cordon: stands level with the keeper (well back for fast bowling), never close to the batter
            p.z = kz + 0.7
        if absf(p.x) < 2.2 and p.z > -12.5 and p.z < 11.5:
            p.x = 2.4 if p.x >= 0.0 else -2.4
        out.append(p)
    out.sort_custom(func(a, b): return Vector2(a.x, a.z).length() < Vector2(b.x, b.z).length())
    return out


func _setup_field_side() -> void:
    var ft: Dictionary = teams[bowl_side]
    var order: Array = ft["order"]
    fielders.clear()
    fielder_players.clear()
    field_homes.clear()
    dropped.clear()
    var keeper_p: Dictionary = order[0]
    for p in order:
        if p["role"] == "wk":
            keeper_p = p
    keeper_a = _actor_of(bowl_side, keeper_p)
    var rest: Array = []
    for p in order:
        if p != keeper_p:
            rest.append(p)
    for p in order:
        var a = _actor_of(bowl_side, p)
        a.remove_gear()
        a.rate = 0.0
        a.visible = false
    keeper_a.attach_gear("gear_keeper_pad_left.glb", ft["c1"], ft["c2"])
    keeper_a.attach_gear("gear_keeper_pad_right.glb", ft["c1"], ft["c2"])
    keeper_a.attach_gear("gear_keeper_glove_left.glb", ft["c1"], ft["c2"])
    keeper_a.attach_gear("gear_keeper_glove_right.glb", ft["c1"], ft["c2"])
    _hands(keeper_a, "hand_keeper_open", "hand_keeper_open")
    var spots: Array = _field_spots()
    # best fielders go to the deep spots (end of the list)
    rest.sort_custom(func(a, b): return float(a["field"]) < float(b["field"]))
    var k: int = 0
    for p in rest:
        var a = _actor_of(bowl_side, p)
        a.attach_gear("gear_cap.glb", ft["c1"], ft["c2"])
        _hands(a, "hand_relaxed", "hand_relaxed")
        a.set_mirror(false)
        fielders.append(a)
        fielder_players[a] = p
        if k < spots.size():
            field_homes[a] = spots[k]
        else:
            field_homes[a] = Vector3(-30.0, 0.0, -20.0)
        k += 1
    _place_field()


func _place_field() -> void:
    if keeper_a == null or fielders.is_empty():
        return
    var spots: Array = _field_spots()
    fielders.sort_custom(func(a, b): return float(fielder_players.get(a, {"field": 60.0})["field"]) < float(fielder_players.get(b, {"field": 60.0})["field"]))
    var rest_list: Array = fielders.duplicate()
    # re-assign spots by field order so left-handers flip the field
    var k: int = 0
    for a in rest_list:
        if k < spots.size():
            field_homes[a] = spots[k]
        k += 1
        var h: Vector3 = field_homes[a]
        _place(a, h, -h)
        _clip(a, ["field_ready_stance", "general_idle"], true, 1.0, randf() * 2.0)
        a.rate = 0.2
    _keeper_stand()
    # the bowler's slot: the best spare fielder stands where the bowler is chosen later
    if bowler_a != null and is_instance_valid(bowler_a):
        pass


## Keeper stands up to the stumps for spin, a few metres back for medium-fast and about twelve metres back for fast.
func _keeper_z() -> float:
    var bt: String = "medfast"
    if not cur_bowler.is_empty():
        bt = String(cur_bowler.get("btype", "medfast"))
    if bt == "" or not Data.BOWL_TYPES.has(bt):
        bt = "medfast"
    if bool(Data.BOWL_TYPES[bt]["spin"]):
        return 11.0
    if bt == "fast" or bt == "lafast":
        return 22.0
    return 17.0


func _keeper_stand() -> void:
    var kz: float = _keeper_z()
    _place(keeper_a, Vector3(0.0, 0.0, kz), Vector3(0.0, 0.0, -1.0))
    _clip(keeper_a, ["keeper_stance_up"] if kz < 12.0 else ["keeper_stance_back"], true)
    keeper_a.rate = 0.0


func _setup_umpires() -> void:
    _place(ump_a, Vector3(-0.35, 0.0, -11.5), Vector3(0.0, 0.0, 1.0))
    _clip(ump_a, ["umpire_idle"], true)
    ump_a.rate = 0.0
    _place(ump_b, Vector3(-17.0 * off_sign, 0.0, 8.84), Vector3(off_sign, 0.0, 0.0))
    _clip(ump_b, ["umpire_idle"], true)
    ump_b.rate = 0.2


# ================================================================== choosing the bowler

func _max_overs() -> int:
    return maxi(1, int(ceil(float(total_overs) / 5.0)))


func _eligible_bowlers() -> Array:
    var out: Array = []
    if cfg.get("nets", false) and bat_side == "user":
        var want: String = String(cfg.get("nets_type", "fast"))
        for p in teams[bowl_side]["order"]:
            var bt: String = String(p["btype"])
            if bt == "":
                continue
            var kind: String = "spin" if Data.BOWL_TYPES[bt]["spin"] else ("fast" if bt in ["fast", "lafast"] else "medium")
            if kind == want:
                out.append(p)
        if not out.is_empty():
            return out
    for p in teams[bowl_side]["order"]:
        if String(p["btype"]) == "":
            continue
        var bs: Dictionary = inn["bstats"].get(p["name"], {"b": 0})
        if int(bs["b"]) >= _max_overs() * 6:
            continue
        if p["name"] == last_bowler_name:
            continue
        out.append(p)
    if out.is_empty():
        for p in teams[bowl_side]["order"]:
            if String(p["btype"]) != "" and p["name"] != last_bowler_name:
                out.append(p)
    return out


func _choose_bowler() -> void:
    var el: Array = _eligible_bowlers()
    if el.is_empty():
        el = teams[bowl_side]["order"].duplicate()
    if bowl_side == "user":
        _show_bowler_pick(el)
    else:
        # the bot picks: pace in the first overs, then whoever is best and has overs left
        var pick: Dictionary = el[0]
        var best: float = -1.0
        for p in el:
            var sc: float = float(p["bowl"]) + randf() * 12.0
            var is_fast: bool = not Data.BOWL_TYPES[p["btype"]]["spin"] if String(p["btype"]) != "" else false
            if int(inn["balls"]) < 36 and is_fast:
                sc += 10.0
            if String(p["btype"]) == "":
                sc -= 40.0
            if sc > best:
                best = sc
                pick = p
        _set_bowler(pick)


func _show_bowler_pick(el: Array) -> void:
    var allowed: Dictionary = {}
    for p in el:
        allowed[p["name"]] = true
    var rows: Array = []
    var quota: int = _max_overs() * 6
    for p in teams[bowl_side]["order"]:
        var has_type: bool = String(p["btype"]) != ""
        if not has_type and not allowed.has(p["name"]):
            continue
        var bs: Dictionary = inn["bstats"].get(p["name"], {})
        var balls: int = int(bs.get("b", 0))
        var eco: String = "-"
        if balls > 0:
            eco = "%.2f" % (float(bs.get("r", 0)) * 6.0 / float(balls))
        var reason: String = "Unavailable"
        if balls >= quota:
            reason = "Quota complete"
        elif p["name"] == last_bowler_name:
            reason = "Bowled the last over"
        var tl: String = "Part-timer"
        if has_type:
            tl = "%s  ·  %d" % [String(Data.BOWL_TYPES[p["btype"]]["label"]), int(p["bowl"])]
        rows.append({"p": p, "name": String(p["name"]), "type": tl, "enabled": allowed.has(p["name"]), "reason": reason,
            "o": _overs_text(balls), "m": int(bs.get("m", 0)), "r": int(bs.get("r", 0)), "w": int(bs.get("w", 0)),
            "d": int(bs.get("d", 0)), "wd": int(bs.get("wd", 0)), "nb": int(bs.get("nb", 0)), "eco": eco})
    var sc: String = "%s  %d/%d" % [String(inn["code"]), int(inn["runs"]), int(inn["wkts"])]
    if inn_no == 2:
        sc += "   ·   need %d from %d" % [maxi(int(inn["target"]) - int(inn["runs"]), 0), total_overs * 6 - int(inn["balls"])]
    var info: Dictionary = {"bat": teams[bat_side]["name"], "bowl": teams[bowl_side]["name"],
        "title": "Choose the bowler for the next over", "over": "OVER %d" % (int(inn["balls"]) / 6 + 1), "score": sc}
    mui.set_msg("")
    if bp_view != null and is_instance_valid(bp_view):
        bp_view.queue_free()
    bp_view = BowlerPickS.new()
    bp_view.theme = UI.make_theme()
    bp_view.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(bp_view)
    bp_view.build(info, rows)
    bp_view.picked.connect(func(i: int) -> void:
        var chosen: Dictionary = rows[i]["p"]
        bp_view.queue_free()
        bp_view = null
        _set_bowler(chosen))


func _set_bowler(p: Dictionary) -> void:
    over_bouncers = 0
    cur_bowler = p
    last_bowler_name = String(p["name"])
    if not inn["bstats"].has(p["name"]):
        inn["bstats"][p["name"]] = {"b": 0, "r": 0, "w": 0, "m": 0, "d": 0, "wd": 0, "nb": 0}
    var bt: String = String(p["btype"])
    if bt == "":
        bt = "medfast"
    plan = {}
    # a fielder becomes the bowler
    var a = _actor_of(bowl_side, p)
    bowler_a = a
    if fielders.has(a):
        fielders.erase(a)
    # the bowler's spot is filled by the fielder who was displaced (spare actor): keep 9 fielders
    var order: Array = teams[bowl_side]["order"]
    var spare = null
    for q in order:
        var qa = _actor_of(bowl_side, q)
        if qa != keeper_a and qa != bowler_a and not fielders.has(qa):
            spare = qa
    if spare != null:
        fielders.append(spare)
        spare.attach_gear("gear_cap.glb", teams[bowl_side]["c1"], teams[bowl_side]["c2"])
        _hands(spare, "hand_relaxed", "hand_relaxed")
        fielder_players[spare] = _player_of(bowl_side, spare)
    bowler_a.remove_gear()
    _place_field()
    _prepare_bowler_actor()
    _next_ball_ready()


func _player_of(side: String, a: Node3D) -> Dictionary:
    for p in teams[side]["order"]:
        if teams[side]["actors"][p["name"]] == a:
            return p
    return teams[side]["order"][0]


func _bowl_info() -> Dictionary:
    var bt: String = "medfast"
    if not cur_bowler.is_empty():
        bt = String(cur_bowler.get("btype", "medfast"))
    if bt == "" or not Data.BOWL_TYPES.has(bt):
        bt = "medfast"
    return Data.BOWL_TYPES[bt]


func _run_len() -> float:
    var bt: String = String(cur_bowler["btype"])
    if bt == "fast" or bt == "lafast":
        return 11.0
    if bt == "medfast" or bt == "lamed" or bt == "":
        return 8.0
    return 3.2


## Metres run before the delivery action starts, on top of what the action itself covers.
## Whole run-up: fast 17-23 m, fast-medium 12-15 m, spin 4.5-5 m.
func _extra_run() -> float:
    var bt: String = String(cur_bowler["btype"])
    var q: float = clampf((_rating(cur_bowler, "bowl") - 0.5) * 2.0, 0.0, 1.0)
    if bt == "fast" or bt == "lafast":
        return 6.0 + 6.0 * q
    if bt == "medfast" or bt == "lamed" or bt == "":
        return 4.0 + 3.0 * q
    return 1.2 + 0.8 * q


func _delivery_clip() -> String:
    var bt: String = String(cur_bowler["btype"])
    if bt == "fast":
        return "bowl_fast_runup_and_delivery"
    if bt == "lafast":
        return "bowl_leftarm_fast_delivery"
    if bt == "offspin":
        return "bowl_offspin_delivery"
    if bt == "legspin":
        return "bowl_legspin_googly" if bool(plan.get("variation", false)) else "bowl_legspin_delivery"
    if bt == "lao":
        return "bowl_leftarm_orthodox_delivery"
    if bt == "lawrist":
        return "bowl_legspin_delivery"
    return "bowl_medium_fast_runup_and_delivery"


## Left-arm medium and left-arm wrist spin reuse the right-arm animation, flipped like a mirror.
func _bowl_mirror() -> bool:
    return bool(_bowl_info().get("mirror", false))


func _prepare_bowler_actor() -> void:
    var info: Dictionary = _bowl_info()
    var arm: float = float(info["arm"])
    var rnd: bool = mui.get_round() if mui.bowl_panel.visible else false
    rel_x = arm * (-0.95 if rnd else 0.45)
    ump_a.position.x = -signf(rel_x) * 0.35
    run_end = Vector3(rel_x, 0.0, -9.35)
    run_start = Vector3(rel_x, 0.0, -9.35 - _run_len())
    bowler_a.rate = 0.0
    _place(bowler_a, run_start - Vector3(0.0, 0.0, _extra_run()), Vector3(0.0, 0.0, 1.0))
    var mir: bool = _bowl_mirror()
    bowler_a.set_mirror(mir)
    var bt: String = String(cur_bowler["btype"])
    var grip: String = "hand_ball_grip_fast"
    if bt == "offspin" or bt == "lao":
        grip = "hand_ball_grip_offspin"
    elif bt == "legspin" or bt == "lawrist":
        grip = "hand_ball_grip_legspin"
    var lside: String = "left" if (arm < 0.0 and not mir) else "right"
    var oside: String = "right" if lside == "left" else "left"
    bowler_a.set_hand(lside, grip)
    bowler_a.set_hand(oside, "hand_relaxed")
    _clip(bowler_a, ["bowl_idle_mark", "general_idle"], true)
    _put_nonstriker(rel_x)
    ump_a.position = Vector3(-signf(rel_x) * 0.35, 0.0, -11.5)
    line_node.position = Vector3(rel_x, 0.03, -19.0)
    line_node.visible = true


func _next_ball_ready() -> void:
    _enforce_crease()
    st = St.WAIT
    mui.show_run_controls(false, false)
    _save_match()
    stad.reset_stumps()
    _place_field()
    land_ring.visible = false
    ball_node.visible = false
    ball_shadow.visible = false
    for t in trail:
        t.visible = false
    swung = false
    left_alone = false
    shot_pending = false
    ball_passed = false
    bot_fire_in = -1.0
    no_ball = false
    chaser = null
    second_chaser = null
    dropped.clear()
    throw_pick = ""
    catch_at = -1.0
    catch_tap = -1.0
    mui.show_throw_choice(false)
    mui.show_catch(0.0)
    stad.set_progress(float(inn["balls"]) / float(total_overs * 6))
    _update_hud()
    mui.set_speed("")
    var is_user_bowling: bool = bowl_side == "user"
    if is_user_bowling:
        mui.show_bat_controls(false, false)
        var info: Dictionary = _bowl_info()
        var bs: Dictionary = inn["bstats"][cur_bowler["name"]]
        var txt: String = "%s - %s  %s-%d-%d" % [cur_bowler["name"], info["label"], _overs_text(int(bs["b"])), int(bs["r"]), int(bs["w"])]
        var nat: float = (-1.0 if bool(info.get("away", false)) else 1.0) * off_sign
        mui.configure_bowl(bool(info["spin"]), float(info["pace_lo"]), float(info["pace_hi"]), txt, nat, off_sign)
        mui.show_bowl_panel(true)
        _sync_land_pad()
        marker.visible = true
        marker_pos.x = clampf(marker_pos.x, -1.3, 1.3)
        _update_preview()
        mui.set_hint("Aim with the pitch slider, set the swing, then press BOWL.")
        _prepare_bowler_actor()
    else:
        mui.show_bowl_panel(false)
        marker.visible = false
        preview_mesh.clear_surfaces()
        if Settings.pro_controls:
            mui.set_hint("Swipe in the direction you want to hit. Swipe when the ball is about to reach you.")
        else:
            mui.set_hint("Tap when the ball is in the green. LOFT lifts the shot.")
        mui.show_bat_controls(true, Settings.pro_controls, Settings.timing_bar, Settings.adv_buttons)
        mui.reset_toggles()
        advance_on = false
        shot_mod = 1.0
        _apply_stance()
        _prepare_bowler_actor()
        result_timer = 1.4
        next_ball_pending = true


# ================================================================== bowling

func _on_pointer(kind: String, pos: Vector2) -> void:
    if bat_side == "user" and (st == St.FLIGHT) and not Settings.pro_controls:
        # normal mode: tap = the batter picks the shot, swipe = hit it in the direction you swipe on the screen
        if kind == "press":
            swipe_start = pos
            swipe_on = true
        elif kind == "drag" and swipe_on and pos.distance_to(swipe_start) > 60.0:
            swipe_on = false
            _on_hit_pressed(_swipe_rel(pos - swipe_start))
        elif kind == "release" and swipe_on:
            swipe_on = false
            _on_hit_pressed()
    elif kind == "release":
        swipe_on = false


func _screen_to_ground(pos: Vector2) -> Variant:
    var o: Vector3 = cam.project_ray_origin(pos)
    var d: Vector3 = cam.project_ray_normal(pos)
    if absf(d.y) < 0.0001:
        return null
    var t: float = -o.y / d.y
    if t < 0.0:
        return null
    return o + d * t


func _cam_side() -> float:
    return 1.0 if cam.global_transform.basis.x.x >= 0.0 else -1.0


func _sync_land_pad() -> void:
    var vx: float = clampf(marker_pos.x / 1.45, -1.0, 1.0) * _cam_side()
    var vy: float = clampf((marker_pos.z + 5.0) / 22.0 * 2.0 - 1.0, -1.0, 1.0)
    mui.land_pad.set_val(Vector2(vx, vy))


func _on_land_moved(v: Vector2) -> void:
    if st != St.WAIT or bowl_side != "user":
        return
    marker_pos.x = clampf(v.x * 1.45 * _cam_side(), -1.45, 1.45)
    marker_pos.z = clampf(lerpf(-5.0, 17.0, (v.y + 1.0) * 0.5), -5.0, 17.0)
    _update_preview()


func _on_length_picked(z: float) -> void:
    if st == St.WAIT and bowl_side == "user":
        marker_pos.z = z
        _update_preview()


func _open_field_editor() -> void:
    if st != St.WAIT or bowl_side != "user" or field_overlay != null:
        return
    mui.show_bowl_panel(false)
    var g = preload("res://gui.gd").new("bg_menu")
    field_overlay = g
    field_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(field_overlay)
    g.label(Rect2(32, 24, 700, 44), "SET YOUR FIELD", 28)
    g.label(Rect2(32, 66, 700, 24), "DRAG THE FIELDERS, OR PICK A PRESET", 14, g.ORANGE)
    g.panel(Rect2(32, 104, 820, 584), g.PANEL, 16)
    fe_map = FieldMapS.new()
    fe_map.editable = true
    fe_map.team_col = teams[bowl_side]["c1"]
    fe_map.spots = _field_spots()
    fe_map.off_sign = off_sign
    g.stage.add_child(fe_map)
    fe_map.position = Vector2(44, 116)
    fe_map.size = Vector2(796, 560)
    g.button(Rect2(876, 104, 372, 58), "RECOMMENDED", _fe_preset.bind(_auto_preset()), false, 17)
    g.button(Rect2(876, 172, 372, 58), "ATTACKING", _fe_preset.bind("attacking"), false, 17)
    g.button(Rect2(876, 240, 372, 58), "BALANCED", _fe_preset.bind("balanced"), false, 17)
    g.button(Rect2(876, 308, 372, 58), "DEFENSIVE", _fe_preset.bind("defensive"), false, 17)
    g.panel(Rect2(876, 380, 372, 164), g.ROW, 12)
    fe_msg = g.para(Rect2(892, 392, 340, 140), "", 16, Color.WHITE)
    g.button(Rect2(876, 560, 372, 62), "DONE", _fe_done, true, 20)
    g.button(Rect2(876, 632, 372, 56), "CANCEL", _fe_close, false, 17)
    fe_map.changed.connect(_fe_changed)
    _fe_changed()


func _fe_preset(nm: String) -> void:
    var out: Array = []
    var kz: float = _keeper_z()
    for v in _preset_spots(nm):
        var p := Vector3(v.x * off_sign, 0.0, v.z)
        if p.z > 10.6 and p.z < 16.0 and absf(p.x) < 6.0:
            p.z = kz + 0.7
        out.append(p)
    fe_map.spots = out
    fe_map.queue_redraw()
    _fe_changed()


func _fe_problems() -> Array:
    return fe_map.evaluate(_max_outside())


func _fe_changed() -> void:
    var probs: Array = _fe_problems()
    var lim: int = _max_outside()
    var n: int = fe_map.outside_count()
    var txt: String = "Outside the circle: %d (allowed %d)" % [n, lim]
    if lim == 2:
        txt += "\nPowerplay: max 2 outside."
    if probs.is_empty():
        fe_msg.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
        txt += "\nField is legal."
    else:
        fe_msg.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
        txt += "\n" + "\n".join(probs)
    fe_msg.text = txt
    fe_map.queue_redraw()


func _fe_done() -> void:
    var probs: Array = _fe_problems()
    if not probs.is_empty():
        fe_msg.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
        fe_msg.text = "Can't save this field:\n" + "\n".join(probs)
        fe_map.queue_redraw()
        return
    field_custom = []
    for v in fe_map.spots:
        field_custom.append(Vector3(v.x * off_sign, 0.0, v.z))
    _place_field()
    _fe_close()


func _fe_close() -> void:
    if field_overlay != null:
        field_overlay.queue_free()
        field_overlay = null
    mui.show_bowl_panel(true)


func _update_radar(delta: float) -> void:
    radar_t += delta
    if radar == null or radar_t < 0.1:
        return
    radar_t = 0.0
    var show: bool = st != St.LOADING and st != St.TOSS and keeper_a != null and not fielders.is_empty()
    var covered: bool = (rp != null and rp.active) or (tv != null and tv.active)
    radar.visible = show and ceremony == null and not covered and field_overlay == null and (bp_view == null or not is_instance_valid(bp_view))
    if not radar.visible:
        return
    var pts: Array = []
    for f in fielders:
        if f.visible:
            pts.append(f.position)
    radar.live = pts
    radar.keeper = keeper_a.position
    if bowler_a != null:
        radar.bowler = bowler_a.position
    radar.team_col = teams[bowl_side]["c1"]
    if ball != null:
        radar.ball = ball.p
    radar.show_ball = ball_node.visible
    var rs: float = UI.ui_scale(get_viewport().get_visible_rect().size)
    radar.scale = Vector2(rs, rs)
    radar.position = Vector2(14.0, 100.0) * rs
    radar.queue_redraw()


func _update_pitch_mini() -> void:
    if pmini == null:
        return
    var on: bool = bat_side == "user" and batter_a != null and nonstriker_a != null and (st == St.PLAY or st == St.RESULT) and (not run_ph.is_empty() or st == St.PLAY) and field_overlay == null
    pmini.visible = on
    if not on:
        return
    var rs: float = UI.ui_scale(get_viewport().get_visible_rect().size)
    pmini.scale = Vector2(rs, rs)
    pmini.position = Vector2(172.0, 100.0) * rs
    pmini.striker_z = batter_a.position.z
    pmini.non_z = nonstriker_a.position.z
    pmini.ball_vis = false
    if not throw_anim.is_empty() and float(throw_anim["t"]) >= 0.0 and ball_node.visible:
        pmini.ball_vis = true
        pmini.ball_z = ball_node.position.z
    elif st == St.PLAY:
        pmini.ball_vis = true
        pmini.ball_z = ball.p.z
    var txt: String = ""
    var col := Color(1, 1, 1)
    if st == St.PLAY and run_ph.is_empty():
        txt = "Ball in play"
    elif not run_ph.is_empty():
        var left: float = float(run_ph["deadline"]) - float(run_ph["t"])
        var mode: String = String(run_ph["mode"])
        if left > 100.0:
            txt = "Ball in play - run?"
            col = Color(0.8, 0.9, 1.0)
        elif mode == "idle":
            if left > RUN_LEG + 0.35:
                txt = "Another run: SAFE"
                col = Color(0.3, 1.0, 0.4)
            elif left > RUN_LEG - 0.2:
                txt = "Another run: RISKY"
                col = Color(1.0, 0.75, 0.1)
            else:
                txt = "Another run: NO!"
                col = Color(1.0, 0.3, 0.3)
        elif mode == "run":
            var short: float = (1.0 - float(run_ph["x"])) * float(run_ph.get("leg", RUN_LEG)) - left
            if short > 0.2 and float(run_ph["x"]) < 0.6:
                txt = "Turn back!"
                col = Color(1.0, 0.3, 0.3)
            else:
                txt = "Running..."
                col = Color(0.8, 0.9, 1.0)
        else:
            txt = "Turning back"
            col = Color(1.0, 0.75, 0.1)
    pmini.status = txt
    pmini.status_col = col
    pmini.queue_redraw()


## Approximate height (m) at the batter's end of a ball that would land at z beyond the stumps:
## low near the wicket base, up to the bails (0.71 m) and a little above at the far end.
func _full_toss_height(z: float) -> float:
    return clampf(2.2 * (z - 9.35) / (z + 10.0) * 1.25, 0.08, 0.95)


func _length_name(z: float) -> String:
    if z > 9.4:
        return "FULL TOSS"
    if z > 7.6:
        return "Yorker"
    if z > 5.6:
        return "Full"
    if z > 3.4:
        return "Good length"
    if z > 1.5:
        return "Back of a length"
    return "Short"


func _make_ball(bowler: Dictionary, speed: float, target: Vector3, swing: int, spin_amt: float, variation: bool, rnd: bool, deterministic: bool) -> Dictionary:
    var info: Dictionary = Data.BOWL_TYPES[String(bowler["btype"]) if String(bowler["btype"]) != "" else "medfast"]
    var pitch: Dictionary = cfg["pitch"]
    var w: Dictionary = cfg["weather"]
    var skill: float = _rating(bowler, "bowl")
    var arm: float = float(info["arm"])
    var rx: float = arm * (-0.95 if rnd else 0.45)
    var spin: bool = bool(info["spin"])
    var rel := Vector3(rx, 2.0 if spin else 2.2, -8.9)
    var b = BallPhys.new()
    b.p = rel
    var age: float = float(inn["balls"]) / 6.0
    var wear: float = float(pitch["wear"]) + float(innings_done.size() + inn_no - 1) * 0.12 + age * 0.012
    var dew: float = 0.0
    if bool(w["night"]) and inn_no == 2:
        dew = clampf(age / 20.0, 0.0, 1.0) * 0.6
    b.wet = clampf(float(w["wet"]) + dew * 0.5, 0.0, 1.0)
    b.outfield_roll = 1.6
    var bnc: float = float(pitch["bounce"])
    if bnc > 1.08:
        bnc = 1.08 + (bnc - 1.08) * 0.25
    b.e_pitch = clampf(0.62 * bnc * (1.0 - b.wet * 0.12), 0.3, 0.72)
    b.h_keep = clampf(0.80 * float(pitch["pace"]) / 0.85, 0.66, 0.92)
    var rng_var: float = 0.0
    if not deterministic:
        rng_var = clampf(randfn(0.0, float(pitch["var"]) * (1.0 + wear)), -0.3, 0.3)
    b.bounce_var = rng_var
    var off: float = off_sign
    if not spin:
        var kind: Dictionary = _ball_type()
        # the pink ball does more once the lights take over
        var dusk: float = 1.12 if kind["name"] == "Pink ball" and bool(w["night"]) else 1.0
        var fresh: float = clampf(1.0 - age / (float(kind["shine"]) + 4.0), 0.25, 1.0)
        var base: float = 5.0 * float(kind["swing"]) * dusk * float(w["swing"]) * float(pitch["swing"]) * clampf(speed / 36.0, 0.7, 1.1) * (0.6 + 0.4 * skill)
        var rev: float = 0.0
        if age >= 12.0 and speed >= 33.0 and not bool(w["rain"]):
            rev = clampf((age - 12.0) / 6.0, 0.0, 1.0) * float(kind["reverse"])
        var amt: float = base * fresh * (1.0 - rev) - base * 0.8 * rev
        # swing: +1 = into the batter (toward his leg side), -1 = away (toward his off side)
        var dir_x: float = -off * float(swing)
        b.swing_a = dir_x * amt
        if speed > 26.0 and not deterministic:
            var sgn: float = 1.0 if randf() < 0.5 else -1.0
            if swing != 0 and randf() < 0.6:
                sgn = dir_x
            b.seam_kick = sgn * float(pitch["seam"]) * float(kind["seam"]) * dusk * randf_range(0.3, 1.1) * (0.5 + 0.5 * skill)
    else:
        var away: bool = bool(info["away"])
        var toward_off: bool = away
        if variation:
            toward_off = not toward_off
        var turn_sign: float = off if toward_off else -off
        # turn in degrees off the pitch: a few on a good batting track, about 10 at most on a crumbling one
        var turn_deg: float = spin_amt * (1.6 + 6.4 * float(pitch["turn"])) * (1.0 + wear * 0.3) * (0.6 + 0.4 * skill) * (1.0 - dew * 0.4)
        if variation:
            turn_deg *= 0.85
        b.turn_kick = turn_sign * speed * b.h_keep * tan(deg_to_rad(minf(turn_deg, 11.0)))
        b.drift = -turn_sign * 0.5 * spin_amt
        b.dip = 1.8 * spin_amt
    var vel: Vector3 = BallPhys.solve(b, rel, speed, target)
    b.v = vel
    b.t = 0.0
    var tf: float = maxf((target.z - rel.z) / speed, 0.2)
    b.flight_T = tf
    return {"ball": b, "rel": rel}


func _update_preview() -> void:
    if bowl_side != "user" or st != St.WAIT or cur_bowler.is_empty():
        return
    var rnd: bool = mui.get_round()
    var prev_rel: float = rel_x
    var info: Dictionary = _bowl_info()
    var arm: float = float(info["arm"])
    var nrx: float = arm * (-0.95 if rnd else 0.45)
    if absf(nrx - prev_rel) > 0.01:
        _prepare_bowler_actor()
    var full_toss: bool = marker_pos.z > 9.4
    if full_toss:
        # a full toss never lands on the pitch: show an upright ring in the air in front of the stumps / batter
        marker.position = Vector3(marker_pos.x, _full_toss_height(marker_pos.z), 9.7)
        marker_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
    else:
        marker.position = marker_pos
        marker_mi.rotation_degrees = Vector3.ZERO
    marker_label.text = _length_name(marker_pos.z)
    preview_mesh.clear_surfaces()


func _on_bowl_pressed() -> void:
    if st != St.WAIT or bowl_side != "user" or cur_bowler.is_empty():
        return
    var info: Dictionary = _bowl_info()
    var spin: bool = bool(info["spin"])
    var skill: float = _rating(cur_bowler, "bowl")
    var speed: float = mui.get_pace_ms()
    var fatigue: float = float(inn["bstats"][cur_bowler["name"]]["b"]) / 24.0
    var sx: float = lerpf(0.34, 0.07, skill) * (1.0 + maxf(speed - 30.0, 0.0) / 30.0) * (1.0 + fatigue * 0.3)
    var sz: float = lerpf(0.9, 0.25, skill) * (1.0 + fatigue * 0.3)
    if spin:
        sx *= 0.7
    var tgt := Vector3(marker_pos.x + randfn(0.0, sx), 0.03, marker_pos.z + randfn(0.0, sz))
    tgt.z = clampf(tgt.z, -5.0, 17.5)
    var rnd: bool = mui.get_round()
    plan = {"speed": speed, "target": tgt, "swing": mui.get_swing(), "spin": mui.get_spin(), "round": rnd,
        "variation": spin and mui.get_swing() == 1, "force_nb": mui.is_no_ball()}
    mui.show_bowl_panel(false)
    marker.visible = false
    preview_mesh.clear_surfaces()
    _start_delivery()


func _bot_bowl_plan() -> void:
    var info: Dictionary = _bowl_info()
    var spin: bool = bool(info["spin"])
    var r: float = randf()
    var lz: float
    if spin:
        lz = 6.5 if r < 0.35 else (4.2 if r < 0.85 else 2.2)
    else:
        lz = 8.2 if r < 0.12 else (6.4 if r < 0.35 else (4.0 if r < 0.75 else 2.0))
    var lx: float = [0.3, 0.3, 0.0, 0.0, -0.3, 0.6, 0.4].pick_random() * off_sign
    var speed: float = randf_range(float(info["pace_lo"]) + 1.0, float(info["pace_hi"]))
    var skill: float = _rating(cur_bowler, "bowl")
    var sx: float = lerpf(0.34, 0.07, skill) * (1.0 + maxf(speed - 30.0, 0.0) / 30.0)
    var sz: float = lerpf(0.9, 0.25, skill)
    var tgt := Vector3(clampf(lx + randfn(0.0, sx * 0.7), -0.8, 0.8), 0.03, clampf(lz + randfn(0.0, sz), -5.0, 9.6))
    if randf() < 0.05:
        # an occasional wayward delivery: beyond the wide line
        tgt.x = (1.0 if randf() < 0.5 else -1.0) * randf_range(1.3, 2.4)
        tgt.z = clampf(tgt.z, -5.0, 8.0)
    var sw: int = [-1, 0, 1].pick_random()
    var rnd: bool = randf() < 0.12
    plan = {"speed": speed, "target": tgt, "swing": sw, "spin": randf_range(0.45, 1.0), "round": rnd,
        "variation": spin and randf() < 0.18}
    if spin:
        plan["swing"] = 1 if plan["variation"] else 0


## Safety net: before every ball the striker must stand at the batting end and the non-striker at the bowler's end.
func _enforce_crease() -> void:
    if not run_ph.is_empty() or not walk_anim.is_empty():
        return
    var bad: bool = batter_a == null or nonstriker_a == null
    if not bad:
        bad = batter_a.position.z < 5.0 or nonstriker_a.position.z > -5.0 or not batter_a.visible or not nonstriker_a.visible
    if bad:
        print("[FIX] batters were not at their ends - repositioned")
        _fix_positions()
        batter_a.visible = true
        nonstriker_a.visible = true


func _start_delivery() -> void:
    if rp != null:
        rp.clear()
    _enforce_crease()
    _clip(ump_b, ["umpire_idle"], true)
    if free_hit:
        _clip(ump_a, ["umpire_signal_free_hit"], false)
    else:
        _clip(ump_a, ["umpire_idle"], true)
    mui.hide_six()
    if hat_count == 2 and hat_bowler == String(cur_bowler.get("name", "")):
        mui.set_msg("HAT-TRICK BALL!")
    celebrate_clip = ""
    mui.show_run_controls(false, false)
    _walk_finish()
    height_judged = false
    miss_roll = false
    ball_settled = false
    _place_field()
    var info: Dictionary = _bowl_info()
    var rnd: bool = bool(plan["round"])
    rel_x = float(info["arm"]) * (-0.95 if rnd else 0.45)
    run_end = Vector3(rel_x, 0.0, -9.35)
    run_start = Vector3(rel_x, 0.0, -9.35 - _run_len())
    ump_a.position = Vector3(-signf(rel_x) * 0.35, 0.0, -11.5)
    _put_nonstriker(rel_x)
    line_node.position = Vector3(rel_x, 0.03, -19.0)
    var d: Dictionary = _make_ball(cur_bowler, float(plan["speed"]), plan["target"], int(plan["swing"]), float(plan["spin"]), bool(plan["variation"]), rnd, false)
    ball = d["ball"]
    var skill: float = _rating(cur_bowler, "bowl")
    no_ball = false
    if (randf() < 0.012 + (1.0 - skill) * 0.02 or bool(plan.get("force_nb", false))) and not free_hit_blocked():
        no_ball = true
    var from: Vector3 = run_start - Vector3(0.0, 0.0, _extra_run())
    bowler_a.position = from
    bowler_a.set_mirror(_bowl_mirror())
    bowler_a.face_dir(Vector3(0.0, 0.0, 1.0))
    # he builds up speed from his mark to the pace the delivery action carries on with
    var spin: bool = bool(_bowl_info()["spin"])
    var cl: String = _delivery_clip()
    var v1: float = 2.5 if spin else (5.2 if _run_len() > 9.0 else 4.7)
    var v0: float = 1.2 if spin else 2.4
    var dist: float = _extra_run()
    approach = {"t": 0.0, "dur": 2.0 * dist / (v0 + v1), "from": from, "v0": v0, "v1": v1, "clip": cl}
    _clip(bowler_a, ["general_walk"] if spin else ["general_jog"], true, 1.0, 0.0, 0.2)
    bowler_a.rate = 0.0
    _walk_in_start()
    st = St.RUNUP
    mui.set_hint("")


## Fielders in the ring and the deep walk in a few steps as the bowler runs up.
func _walk_in_start() -> void:
    walkers = []
    for f in fielders:
        var to_bat: Vector3 = Vector3(0.0, 0.0, 9.0) - f.position
        if to_bat.length() > 20.0:
            walkers.append(f)
            f.face_dir(to_bat)
            _clip(f, ["general_walk"], true, 0.9, randf(), 0.25)


func _walk_in_step(delta: float) -> void:
    for f in walkers:
        var to_bat: Vector3 = Vector3(0.0, 0.0, 9.0) - f.position
        f.position += to_bat.normalized() * 1.25 * delta


func _walk_in_stop() -> void:
    for f in walkers:
        _clip(f, ["field_ready_stance", "general_idle"], true, 1.0, randf(), 0.2)
    walkers = []


func free_hit_blocked() -> bool:
    return false


func _release_ball() -> void:
    if rp != null:
        rp.mark("rel")
    _walk_in_stop()
    st = St.FLIGHT
    if no_ball:
        stad.show_message("NO BALL", Color(0.98, 0.75, 0.2))
        mui.set_msg("NO BALL - front foot over the line. Free hit next")
    _clip(batter_a, ["bat_stance_ready_trigger", "bat_stance_idle"], false, 1.0, 0.0, 0.2)
    ball_node.visible = true
    ball_shadow.visible = true
    ball.t = 0.0
    ball_node.position = ball.p
    var pr: Dictionary = ball.predict_to_z(BAT_Z, 2.5)
    delivery_info = {"x": pr["pos"].x, "y": pr["pos"].y, "A": float(pr["t"]), "speed": float(plan["speed"]), "pitch_z": float(plan["target"].z),
        "ok": bool(pr["ok"]), "spin": bool(_bowl_info()["spin"])}
    pitch_z = float(plan["target"].z)
    land_ring.visible = false
    if bat_side == "user" and Settings.show_landing:
        var sim = ball.duplicate_state()
        var guard: int = 0
        while sim.bounces == 0 and guard < 600:
            sim.step(1.0 / 120.0)
            guard += 1
        if sim.bounces > 0:
            land_ring.position = Vector3(sim.p.x, 0.04, sim.p.z)
            land_ring.visible = true
    mui.set_speed("%d km/h" % int(float(plan["speed"]) * 3.6))
    swung = false
    left_alone = false
    shot_pending = false
    ball_passed = false
    hit_time = 0.0
    # keeper and batter react
    if bat_side == "opp":
        _bot_plan_shot()


# ================================================================== batting

func _stance_pos() -> Vector3:
    var sv: Vector2 = mui.get_stance()
    var fwd: float = 0.9 if advance_on else 0.0
    return Vector3(-0.5 * off_sign + sv.x * 0.45, 0.0, 9.35 - fwd - maxf(sv.y, 0.0) * 0.25)


func _apply_stance() -> void:
    if bat_side != "user" or batter_a == null or st == St.PLAY or st == St.RESULT:
        return
    var p: Vector3 = _stance_pos()
    batter_a.position.x = p.x
    batter_a.position.z = p.z


func _on_advance_changed(on: bool) -> void:
    advance_on = on
    if st == St.WAIT or st == St.RUNUP or st == St.FLIGHT:
        _apply_stance()


func _on_leave_pressed() -> void:
    if bat_side != "user" or st != St.FLIGHT or swung:
        return
    swung = true
    left_alone = true
    _clip(batter_a, ["bat_leave_alone"], false)


## Simple mode: the batter picks the shot that suits the delivery (length, line, speed). Degrees, + is the off side.
func _auto_rel() -> float:
    var off_rel: float = float(delivery_info["x"]) * off_sign
    var pz: float = pitch_z
    var adv: bool = advance_on
    var rel: float
    if pz > 7.6:
        # yorker / very full: dig it out, mostly straight
        rel = clampf(off_rel * 30.0, -35.0, 35.0)
    elif pz > 6.4:
        # full: drive
        if off_rel > 0.6:
            rel = randf_range(42.0, 62.0)
        elif off_rel > 0.2:
            rel = randf_range(18.0, 36.0)
        elif off_rel > -0.25:
            rel = randf_range(-10.0, 10.0)
        else:
            rel = randf_range(-48.0, -24.0)
    elif pz > 4.6:
        # good length: push / drive / flick
        if off_rel > 0.6:
            rel = randf_range(50.0, 75.0)
        elif off_rel > 0.2:
            rel = randf_range(25.0, 45.0)
        elif off_rel > -0.25:
            rel = randf_range(-18.0, 12.0)
        else:
            rel = randf_range(-62.0, -32.0)
    elif pz > 3.4:
        # back of a length: punch / cut / flick
        if off_rel > 0.5:
            rel = randf_range(65.0, 95.0)
        elif off_rel > 0.1:
            rel = randf_range(35.0, 60.0)
        else:
            rel = randf_range(-80.0, -35.0)
    else:
        # short: cut it if it is wide, otherwise pull
        if off_rel > 0.5:
            rel = randf_range(70.0, 100.0)
        elif off_rel > -0.1:
            rel = randf_range(-85.0, -55.0)
        else:
            rel = randf_range(-110.0, -70.0)
    if adv and pz > 4.4:
        # stepping down the pitch: hit it straighter, over the bowler
        rel *= 0.45
    return rel


func _swipe_rel(v: Vector2) -> float:
    # v is the swipe on the screen (y grows downwards). Convert to the direction on the ground as the camera sees it.
    var cb: Basis = cam.global_transform.basis
    var right := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
    var fwd := Vector3(-cb.z.x, 0.0, -cb.z.z).normalized()
    var dirw: Vector3 = (right * v.x + fwd * (-v.y)).normalized()
    return rad_to_deg(atan2(dirw.x, -dirw.z)) * off_sign


func _on_hit_pressed(forced_rel: float = 999.0) -> void:
    if bat_side != "user" or st != St.FLIGHT or swung:
        return
    var loft: bool = mui.get_loft()
    var power: float = 0.3
    var aimed: bool = true
    var rel: float = 0.0
    if not Settings.pro_controls:
        # simple mode: the shot goes where the ball is pitched, LOFT only lifts it
        rel = _auto_rel() if forced_rel > 900.0 else forced_rel
        power = 0.9 if loft else 0.62
    else:
        var v: Vector2 = mui.get_dir()
        var mag: float = clampf(v.length(), 0.0, 1.0)
        aimed = mag >= 0.25
        if aimed:
            # same orientation as the field map: up = straight back past the bowler, right = right on the map
            var dirw := Vector3(-v.x, 0.0, -v.y).normalized()
            rel = rad_to_deg(atan2(dirw.x, -dirw.z)) * off_sign
            power = lerpf(0.82, 1.0, mag) if loft else lerpf(0.4, 0.7, mag)
    # length based timing help: stepping out helps on full balls, hurts on short ones
    shot_mod = 1.0
    var pz: float = pitch_z
    if advance_on:
        shot_mod *= 1.15 if pz > 4.4 else (0.8 if pz < 3.2 else 1.0)
    var sv: Vector2 = mui.get_stance()
    if sv.y > 0.3:
        shot_mod *= 1.1 if pz > 5.5 else (0.92 if pz < 3.5 else 1.0)
    elif sv.y < -0.3:
        shot_mod *= 1.1 if pz < 3.5 else (0.92 if pz > 5.5 else 1.0)
    _commit_shot(rel, power, 0.0, aimed)


func _swipe_done(v: Vector2) -> void:
    if bat_side != "user" or st != St.FLIGHT or swung:
        return
    var len_px: float = v.length()
    var vp: Vector2 = get_viewport().get_visible_rect().size
    var dirw := Vector3.ZERO
    var power: float = 0.3
    var rel: float = 0.0
    if len_px > 40.0:
        var cb: Basis = cam.global_transform.basis
        var right := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
        var fwd := Vector3(-cb.z.x, 0.0, -cb.z.z).normalized()
        dirw = (right * v.x + fwd * (-v.y)).normalized()
        power = clampf(len_px / (vp.x * 0.32), 0.3, 1.0)
        var a: float = rad_to_deg(atan2(dirw.x, -dirw.z))
        rel = a * off_sign
    else:
        rel = 0.0
    _commit_shot(rel, power, float(delivery_info["A"]) - 0.0, len_px > 40.0)


func _remaining_time() -> float:
    var pr: Dictionary = ball.predict_to_z(BAT_Z, 2.5)
    if ball.p.z >= BAT_Z:
        return -0.1
    return float(pr["t"])


## rel: degrees, + is the off side, 0 is straight, +-180 is behind the batter.
func _commit_shot(rel: float, power: float, _unused: float, aimed: bool, forced_e: float = 99.0) -> void:
    if swung:
        return
    swung = true
    var A: float = _remaining_time()
    var e: float = A - IDEAL_LEAD
    if forced_e < 90.0:
        e = forced_e
    var ae: float = absf(e) / maxf(shot_mod, 0.5)
    var length_z: float = pitch_z
    var lofted: bool = power > 0.72 and aimed
    var clip: String = _pick_shot(rel, power, lofted, length_z, bool(delivery_info["spin"]), aimed)
    var at: Vector3 = ball.predict_to_z(BAT_Z, 2.5)["pos"]
    var faced: int = int(inn["stats"][int(inn["striker"])].get("balls", 0))
    var rating: float = _rating(teams[bat_side]["order"][int(inn["striker"])], "bat")
    var settled: float = clampf(1.35 - float(faced) * 0.025, 0.9, 1.35) * lerpf(1.3, 0.85, rating)
    var res: Dictionary = ContactS.judge({"e": e / maxf(shot_mod, 0.5), "line": (at.x - batter_a.position.x) * off_sign, "height": at.y,
        "pitch_z": length_z, "speed": float(delivery_info["speed"]), "away": (ball.turn_kick + ball.seam_kick) * off_sign,
        "swing": ball.swing_a * off_sign, "clip": clip, "power": power, "lofted": lofted, "rel": rel, "set": settled,
        "var": float(cfg["pitch"]["var"])})
    shot = {"rel": rel, "power": power, "e": e, "clip": clip, "lofted": lofted, "aimed": aimed, "res": res}
    var connects: bool = String(res["type"]) != "miss" or bool(res["helmet"])
    if connects and A > 0.03:
        # swing the bat so that contact meets the ball
        shot_pending = true
        var cont: float = 0.7
        if batter_a.has_clip(clip):
            batter_a.play(clip, false, 1.0, 0.0, 0.05)
            cont = batter_a.contact_time()
            if cont < 0.1:
                cont = 0.6
            var lead: float = 0.25
            var start: float = maxf(cont - lead, 0.0)
            var spd: float = 1.0
            var avail: float = A
            if avail < lead:
                spd = clampf((cont - start) / maxf(avail, 0.05), 1.0, 2.2)
            # put the bat where the model says the ball strikes it (edges and toe show as such)
            var mid: Vector3 = at - Vector3(float(res["across"]) * off_sign, clampf(float(res["along"]), -0.25, 0.25), 0.0)
            var reach: Array = [Vector3.ZERO, Vector3.ZERO]
            if String(res["type"]) != "miss":
                reach = batter_a.reach_for(clip, cont, mid)
            batter_a.play(clip, false, spd, start, 0.12)
            batter_a.step = reach[0]
            batter_a.aim = reach[1]
            batter_a.aim_t = cont
    else:
        # a swing and a miss: the bat swings now, the ball passes
        shot_pending = false
        var miss_clip: String = clip if (batter_a.has_clip(clip) and aimed) else "bat_miss_play_and_miss"
        if power < 0.38 and not aimed:
            miss_clip = "bat_leave_alone"
        _clip(batter_a, [miss_clip, "bat_miss_play_and_miss"], false, 1.2, maxf(batter_a.contact_time() - 0.3, 0.0), 0.12)
        if e > 0.12:
            mui.set_msg("Too early!")
        elif e < -0.12:
            mui.set_msg("Too late!")
        else:
            mui.set_msg("Beaten!")


func lofted_shot_back(d: Vector3) -> bool:
    return d.z < -0.6 and d.y > 0.0


func _pick_shot(rel: float, power: float, lofted: bool, pz: float, spin: bool, aimed: bool) -> String:
    var short: bool = pz < 3.0
    var full: bool = pz > 6.4
    var a: float = absf(rel)
    var c: String = "bat_drive_straight"
    if not aimed or power < 0.38:
        return "bat_defensive_back" if short else "bat_defensive_forward"
    if short:
        if rel > 35.0:
            if a < 110.0:
                c = "bat_cut_upper" if lofted else "bat_cut_square"
            else:
                c = "bat_cut_late"
        elif rel < -15.0:
            c = "bat_pull_hook" if lofted else "bat_pull_short"
        else:
            c = "bat_pull_short"
        return c
    if rel >= 0.0:
        if a < 18.0:
            c = "bat_drive_lofted_straight" if lofted else "bat_drive_straight"
        elif a < 38.0:
            c = "bat_drive_lofted_cover" if lofted else "bat_drive_off"
        elif a < 68.0:
            c = "bat_drive_lofted_cover" if lofted else "bat_drive_cover"
        elif a < 112.0:
            if spin and full and not lofted and a > 85.0:
                c = "bat_sweep_reverse"
            else:
                c = "bat_cut_square" if pz < 5.2 else "bat_drive_square"
        elif lofted and a >= 150.0:
            c = "bat_ramp_scoop"
        else:
            c = "bat_cut_late"
    else:
        if a < 18.0:
            c = "bat_drive_lofted_straight" if lofted else "bat_drive_straight"
        elif a < 45.0:
            c = "bat_sweep_slog" if lofted else "bat_drive_on"
        elif a < 100.0:
            if spin and full and not lofted:
                c = "bat_sweep"
            else:
                c = "bat_sweep_slog" if lofted else "bat_flick_leg"
        elif lofted and a >= 120.0:
            c = "bat_ramp_scoop"
        elif a >= 140.0 and not lofted:
            c = "bat_paddle"
        else:
            c = "bat_glance_fine_leg"
    return c


func _bot_plan_shot() -> void:
    var p: Dictionary = teams[bat_side]["order"][int(inn["striker"])]
    var s: float = _rating(p, "bat")
    var pitch: Dictionary = cfg["pitch"]
    var diff: float = 1.0
    var sigma: float = lerpf(0.12, 0.04, s) * (0.75 + float(delivery_info["speed"]) / 80.0) * (1.0 + float(pitch["var"]) * 1.5) * diff
    var e: float = clampf(randfn(0.0, sigma), -0.3, 0.3)
    var off_rel: float = float(delivery_info["x"]) * off_sign
    var rel: float
    if off_rel > 0.45:
        rel = randf_range(25.0, 110.0)
    elif off_rel < -0.35:
        rel = randf_range(-100.0, -20.0)
    else:
        rel = randf_range(-40.0, 40.0)
    var overs_frac: float = float(inn["balls"]) / float(total_overs * 6)
    var pressure: float = overs_frac * overs_frac
    if inn_no == 2:
        var balls_left: int = total_overs * 6 - int(inn["balls"])
        var need: int = int(inn["target"]) - int(inn["runs"])
        var rrr: float = float(need) / maxf(float(balls_left) / 6.0, 0.2)
        pressure = clampf(rrr / 11.0, 0.0, 1.2)
    var aggr: float = clampf(0.45 + 0.5 * pressure + randf_range(-0.1, 0.2) - float(inn["wkts"]) * 0.025, 0.1, 1.0)
    var power: float = clampf(lerpf(0.3, 1.0, aggr) + randf_range(-0.12, 0.12), 0.3, 1.0)
    var leave: bool = absf(off_rel) > 1.15 and randf() < 0.75
    if float(delivery_info["pitch_z"]) > 7.8 and randf() < 0.4 + 0.3 * (1.0 - aggr):
        power = 0.3
    var fire: float = float(delivery_info["A"]) - (IDEAL_LEAD + e)
    bot_shot = {"rel": rel, "power": power, "e": e, "leave": leave, "aimed": power >= 0.38}
    bot_fire_in = maxf(fire, 0.02)


func _apply_shot_at_contact() -> void:
    # called when the ball reaches the bat plane and a swing is pending
    shot_pending = false
    marker.visible = false    # the ball has arrived: the pitching spot has done its job
    land_ring.visible = false
    if rp != null:
        rp.mark("hit")
    _judge_height()
    var res: Dictionary = shot["res"]
    var kind: String = String(res["type"])
    var c: Vector3 = ball.p
    if bool(res["helmet"]):
        _helmet_hit()
        return
    # safety: nothing that is out of the bat's reach can be hit
    var line: float = (c.x - batter_a.position.x) * off_sign
    if kind == "miss" or line > SHOT_REACH_OFF or line < -SHOT_REACH_LEG or c.y > 1.9:
        mui.set_msg("Beaten!")
        return
    var defensive: bool = String(res["fam"]) == "defend"
    var edge: bool = kind in ["edge_out", "edge_in", "top", "bottom", "leading", "splice"]
    var lofted_s: bool = bool(shot["lofted"])
    var a: float = deg_to_rad(float(res["rel"]) * off_sign)
    var dir := Vector3(sin(a), 0.0, -cos(a))
    var spd: float = float(res["spd"])
    var up: float = float(res["up"])
    var label: String = String(res["label"])
    var q: float = 1.0 if kind == "middle" else (0.7 if kind == "good" else 0.3)
    if bool(res["played_on"]) and not (no_ball or free_hit):
        Sfx.play("bat_edge")
        stad.hit_stumps("bat")
        mui.set_msg("Played on!")
        _wicket("bowled")
        return
    ball.is_hit = true
    if defensive and edge:
        _clip(batter_a, ["bat_edge_nick_defensive"], false, 1.0, 0.0, 0.05)
    Sfx.play("bat_edge" if edge else ("bat_defend" if defensive else ("bat_hit_hard" if q >= 0.75 else "bat_hit_soft")))
    ball.bounces = 0
    ball.swing_a = 0.0
    ball.drift = 0.0
    ball.dip = 0.0
    ball.p = Vector3(c.x, maxf(c.y, 0.3), BAT_Z)
    ball.v = dir * spd + Vector3(0.0, up, 0.0)
    shot["final_label"] = label
    hit_time = 0.0
    hit_origin = ball.p
    if not defensive and not edge:
        _clip(ump_b, ["umpire_run_to_square_leg"], false, 1.0, 0.0, 0.2)
        if lofted_shot_back(dir):
            _clip(ump_a, ["umpire_run_back_to_stumps"], false, 1.0, 0.0, 0.2)
    _clip(nonstriker_a, ["general_turn_180"], false, 1.0, 0.0, 0.15)
    st = St.PLAY
    mui.set_msg(label)
    _start_chase()
    if bat_side == "user":
        # the RUN button is available the instant the ball leaves the bat (edges included)
        mui.show_bat_controls(false, false)
        mui.show_run_controls(true, false)
        mui.set_hint("Tap RUN to go as soon as it is safe. The small pitch shows both batters.")
    var kk: Node3D = keeper_a
    if kind == "edge_out":
        _clip(kk, ["keeper_take_ball_chest"], false)


## A short ball through the pull shot: it smacks into the helmet and drops.
func _helmet_hit() -> void:
    Sfx.play("ball_hits_pad")
    stad.set_crowd_excite(1.2)
    ball_node.visible = false
    ball_shadow.visible = false
    mui.set_msg("Hit on the helmet!")
    _clip(batter_a, ["general_disappointed_head_down"], false, 1.0, 0.0, 0.1)
    if no_ball:
        _finish_ball({"runs": 0, "noball": true, "text": "NO BALL - hit on the helmet", "legal": false})
    elif randf() < 0.3:
        _finish_ball({"runs": 1, "bye": true, "text": "Off the helmet - 1 leg bye", "leg": true, "legal": true})
    else:
        _finish_ball({"runs": 0, "text": "Hit on the helmet - dot ball", "legal": true})


func _start_chase() -> void:
    catch_at = -1.0
    catch_tap = -1.0
    # find who can reach the ball first by following the ball's path
    var sim = ball.duplicate_state()
    var best_t: float = 1e9
    chaser = null
    second_chaser = null
    var second_t: float = 1e9
    var t: float = 0.0
    var pts: Array = []
    for i in 50:
        for k in 12:
            sim.step(1.0 / 120.0)
        t += 0.1
        pts.append([sim.p, t, sim.p.y, sim.bounces])
        if Vector2(sim.p.x, sim.p.z).length() > BOUNDARY:
            break
    var all_f: Array = fielders.duplicate()
    if bowler_a != null:
        all_f.append(bowler_a)
    for f in all_f:
        var p: Dictionary = fielder_players.get(f, {"field": 60.0})
        var sp: float = 5.5 + float(p["field"]) / 100.0 * 2.5
        for pt in pts:
            var bp: Vector3 = pt[0]
            var tt: float = float(pt[1])
            if float(pt[2]) > 3.0:
                continue
            var d: float = Vector2(f.position.x - bp.x, f.position.z - bp.z).length()
            if int(pt[3]) == 0 and float(pt[2]) > 0.75 and float(pt[2]) < 2.6 and d <= sp * tt + 1.0 and tt > 0.5:
                if catch_at < 0.0 or hit_time + tt < catch_at:
                    catch_at = hit_time + tt
            if d <= sp * tt + 0.5:
                var arrive: float = maxf(tt, d / sp)
                if arrive < best_t:
                    second_chaser = chaser
                    second_t = best_t
                    best_t = arrive
                    chaser = f
                    chase_target = bp
                elif arrive < second_t and f != chaser:
                    second_t = arrive
                    second_chaser = f
                break
    if chaser == null:
        var nearest: float = 1e9
        var endp: Vector3 = pts[pts.size() - 1][0]
        for f in all_f:
            var d2: float = Vector2(f.position.x - endp.x, f.position.z - endp.z).length()
            if d2 < nearest:
                nearest = d2
                chaser = f
        chase_target = endp
    if chaser != null:
        chaser.rate = 0.0
        _clip(chaser, ["field_run_chase"], true)
    if second_chaser != null:
        second_chaser.rate = 0.0
        _clip(second_chaser, ["field_run_chase"], true)


# ================================================================== frame loop

## How long a player's pose may stay unchanged: 0 (every frame) when big on screen, a little longer
## when small in the distance, and the player's own slow rate when off screen.
func _pose_interval(view: Camera3D, a: Node3D) -> float:
    if view == null:
        return 1.0
    var chest: Vector3 = a.global_position + Vector3(0.0, 1.0, 0.0)
    if not view.is_position_in_frustum(chest):
        return 1.0
    # half the height of the view, in metres, at the player's distance
    var span: float = view.global_position.distance_to(chest) * tan(deg_to_rad(view.fov * 0.5))
    return 0.0 if span < 9.0 else 1.0 / 24.0


func _process(delta: float) -> void:
    if st == St.LOADING:
        return
    if rp != null and rp.active:
        rp.step(delta)
        if stad != null:
            stad.process_frame(delta, rp.rcam.position)
        return
    if rp != null:
        rp.record(delta)
    var view: Camera3D = get_viewport().get_camera_3d()
    for a in all_actors:
        if a.visible:
            a.tick(delta, _pose_interval(view, a))
    _update_camera(delta)
    _update_radar(delta)
    _update_pitch_mini()
    if stad != null:
        stad.process_frame(delta, tv.cam.position if tv != null and tv.active else cam.position)
    _monitor_fps(delta)


func _update_camera(delta: float) -> void:
    var idx: int = Settings.bat_cam if bat_side == "user" else Settings.bowl_cam
    var pose: Array = CAMS[idx]
    var want_pos: Vector3 = pose[0]
    var want_look: Vector3 = pose[1]
    var want_fov: float = pose[2]
    if st == St.TOSS:
        want_pos = Vector3(0.0, 1.8, -4.6)
        want_look = Vector3(0.0, 1.1, 0.0)
        if coin != null and is_instance_valid(coin) and coin.visible:
            want_look = Vector3(coin.position.x * 0.5, clampf(coin.position.y, 0.5, 2.4), 0.0)
        want_fov = 42.0
    elif st == St.PLAY and ball != null:
        var bp: Vector3 = ball.p
        want_look = Vector3(bp.x, clampf(bp.y, 0.3, 6.0) * 0.6 + 0.3, bp.z)
        var d: float = Vector2(bp.x, bp.z).length()
        want_fov = clampf(want_fov + d * 0.25, want_fov, 78.0)
    elif st == St.FLIGHT or st == St.RUNUP:
        want_look = pose[1]
    elif st == St.RESULT and ball != null and ball_node.visible:
        var bp2: Vector3 = ball.p
        want_look = Vector3(bp2.x, 0.6, bp2.z).lerp(pose[1], 0.4)
    # bowling-end views: start behind the bowler at his mark and follow him in, as the TV camera does
    var pz: float = want_pos.z
    var follow: float = 3.0
    if pz < -10.0 and bowler_a != null and not cur_bowler.is_empty():
        if st == St.WAIT or st == St.RUNUP:
            var back: float = minf(pz, bowler_a.position.z - 14.0)
            var k: float = maxf((9.35 - pz) / (9.35 - back), 0.86)
            want_pos = Vector3(want_pos.x, want_pos.y + (pz - back) * 0.07, back)
            want_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(want_fov) * 0.5) * k))
            follow = 5.0 if st == St.RUNUP else 3.0
        elif st == St.FLIGHT:
            # hold still while the ball is coming, so timing is easy to read
            want_pos = cam.position
            want_fov = cam_fov
    cam.position = cam.position.lerp(want_pos, 1.0 - exp(-follow * delta))
    cam_look = cam_look.lerp(want_look, 1.0 - exp(-6.0 * delta))
    cam_fov = lerpf(cam_fov, want_fov, 1.0 - exp(-3.0 * delta))
    cam.fov = cam_fov
    if cam.position.distance_to(cam_look) > 0.5:
        cam.look_at(cam_look, Vector3.UP)


func _physics_process(delta: float) -> void:
    if get_tree().paused:
        return
    if rp != null and rp.active:
        return
    if reviewing:
        return
    if st == St.WAIT:
        if next_ball_pending and bowl_side == "opp":
            result_timer -= delta
            if result_timer <= 0.0:
                next_ball_pending = false
                _bot_bowl_plan()
                _start_delivery()
    elif st == St.RUNUP:
        _runup_step(delta)
    elif st == St.FLIGHT:
        _flight_step(delta)
    elif st == St.PLAY:
        _play_step(delta)
    elif st == St.RESULT:
        _result_step(delta)


func _runup_step(delta: float) -> void:
    _walk_in_step(delta)
    if not approach.is_empty():
        _approach_step(delta)
        return
    var tt: float = bowler_a.t
    var f: float = clampf(tt / release_t, 0.0, 1.0)
    bowler_a.position = run_start.lerp(run_end, f)
    if tt >= release_t or bowler_a.finished:
        _release_ball()


func _approach_step(delta: float) -> void:
    approach["t"] = float(approach["t"]) + delta
    var dur: float = float(approach["dur"])
    var t: float = minf(float(approach["t"]), dur)
    var v0: float = float(approach["v0"])
    var acc: float = (float(approach["v1"]) - v0) / dur
    var from: Vector3 = approach["from"]
    bowler_a.position = from + Vector3(0.0, 0.0, v0 * t + 0.5 * acc * t * t)
    # legs keep pace with the ground: walk, then jog, then sprint
    var v: float = v0 + acc * t
    var cl: String = "general_walk"
    var natural: float = 1.4
    if v > 4.3:
        cl = "general_sprint"
        natural = 6.0
    elif v > 2.0:
        cl = "general_jog"
        natural = 3.3
    if bowler_a.clip_name != cl:
        _clip(bowler_a, [cl, "general_jog"], true, v / natural, 0.0, 0.2)
    bowler_a.speed = v / natural
    if float(approach["t"]) < dur:
        return
    bowler_a.position = run_start
    var cn: String = String(approach["clip"])
    approach = {}
    _clip(bowler_a, [cn, "bowl_fast_runup_and_delivery"], false, 1.0, 0.0, 0.2)
    release_t = bowler_a.release_time()
    if release_t < 0.0:
        release_t = 1.6


func _sub_step_ball(delta: float) -> void:
    var n: int = int(ceil(delta * 120.0))
    var dt: float = delta / float(n)
    var b0: int = ball.bounces
    var sp0: float = ball.v.length()
    for i in n:
        ball.step(dt)
    if ball.bounces > b0:
        land_ring.visible = false
        Sfx.play("ball_bounce_pitch" if absf(ball.p.x) < 1.6 and absf(ball.p.z) < 10.2 else "ball_bounce_grass", clampf(sp0 / 30.0 - 1.0, -10.0, -2.0))
    ball_node.position = ball.p
    ball_shadow.position = Vector3(ball.p.x, 0.02, ball.p.z)
    ball_shadow.visible = ball.p.y > 0.2 and ball.p.y < 12.0
    # trail
    for i in range(trail.size() - 1, 0, -1):
        trail[i].position = trail[i - 1].position
        trail[i].visible = trail[i - 1].visible
        trail[i].scale = Vector3.ONE * (1.0 - float(i) / float(trail.size()))
    trail[0].position = ball.p
    trail[0].visible = true


func _flight_step(delta: float) -> void:
    if bowler_a.finished and bowler_a.clip_name != "bowl_idle_mark":
        var bcn: String = bowler_a.clip_name
        var bt2: String = String(cur_bowler.get("btype", ""))
        if bcn.ends_with("follow_through"):
            _clip(bowler_a, ["bowl_walk_back"], true, 1.0, 0.0, 0.25)
        elif bcn.find("delivery") >= 0 or bcn.find("runup") >= 0:
            if bt2 == "fast" or bt2 == "lafast":
                _clip(bowler_a, ["bowl_fast_follow_through", "bowl_walk_back"], false, 1.0, 0.0, 0.2)
            elif bt2 == "medium" or bt2 == "":
                _clip(bowler_a, ["bowl_medium_follow_through", "bowl_walk_back"], false, 1.0, 0.0, 0.2)
            else:
                _clip(bowler_a, ["bowl_walk_back"], true, 1.0, 0.0, 0.25)
    _sub_step_ball(delta)
    if bat_side == "user" and not swung:
        mui.set_timing(0.5 + clampf((_remaining_time() - IDEAL_LEAD) / 0.5, -1.0, 1.0) * 0.5)
    if ball.p.z > -2.0:
        keeper_a.position.x = move_toward(keeper_a.position.x, clampf(ball.p.x, -3.2, 3.2), 4.8 * delta)
    if bot_fire_in >= 0.0:
        bot_fire_in -= delta
        if bot_fire_in <= 0.0:
            bot_fire_in = -1.0
            if bool(bot_shot["leave"]):
                swung = true
                left_alone = true
                _clip(batter_a, ["bat_leave_alone"], false)
            else:
                _commit_shot(float(bot_shot["rel"]), float(bot_shot["power"]), 0.0, bool(bot_shot["aimed"]), float(bot_shot["e"]))
    if shot_pending and ball.p.z >= BAT_Z:
        _apply_shot_at_contact()
        return
    if ball.p.z >= BAT_Z and not ball_passed:
        ball_passed = true
        _ball_passes_batter()
        if _body_hit():
            return
    if ball.p.z >= STUMP_Z and ball_passed and st == St.FLIGHT:
        var hit: bool = absf(ball.p.x) < 0.17 and ball.p.y < 0.8
        if hit and not swung_hit():
            stad.hit_stumps("bat")
            _wicket("bowled")
            return
    if ball.p.z >= keeper_a.position.z - 0.4 and ball_passed and st == St.FLIGHT:
        _keeper_takes()


func swung_hit() -> bool:
    return false


func _judge_height() -> void:
    # ICC T20: a full toss above waist height is a no ball; so is a second bouncer (above shoulder) in the same over
    if height_judged:
        return
    height_judged = true
    if no_ball:
        return
    if ball.bounces == 0 and ball.p.y > 1.1:
        no_ball = true
        mui.set_msg("NO BALL! High full toss")
    elif ball.bounces >= 1 and ball.p.y > 1.55 and ball.p.y <= 2.3:
        over_bouncers += 1
        if over_bouncers > 1:
            no_ball = true
            mui.set_msg("NO BALL! Second bouncer")


func _ball_passes_batter() -> void:
    if rp != null and not rp.marked("hit"):
        rp.mark("hit")
    _judge_height()
    x_at_bat = ball.p.x
    y_at_bat = ball.p.y
    if ball.v.z > 0.5:
        # judge at the popping crease (z = 8.84), not at the batter's stance
        x_at_bat -= ball.v.x / ball.v.z * (ball.p.z - 8.84)
    if not swung:
        # the batter did not play: maybe a leave
        _clip(batter_a, ["bat_leave_alone"], false, 1.0, 0.0, 0.1)


func _is_wide() -> bool:
    if absf(x_at_bat) > WIDE_X or y_at_bat > 2.3:
        return true
    # passed behind the batter (leg side, beyond his body line) without being played: also a wide
    var rel_leg: float = (x_at_bat - batter_a.position.x) * off_sign
    return rel_leg < -0.3 and x_at_bat * off_sign < -0.3


## An unplayed ball can strike the batter's pads / body. It then drops near him: dot, leg bye, or LBW.
func _body_hit() -> bool:
    if absf(x_at_bat - batter_a.position.x) > 0.3 or y_at_bat > 1.05 or y_at_bat < 0.0:
        return false
    if ball.v.z < 0.5 or randf() > 0.85:
        return false
    # where would it have gone? straight to the stumps?
    var xs: float = x_at_bat + ball.v.x / ball.v.z * (10.06 - 8.84)
    var in_line: bool = absf(xs) < 0.17 and y_at_bat < 0.75
    var tgt_x: float = float(plan.get("target", Vector3.ZERO).x)
    var pitched_leg: bool = tgt_x * off_sign < -0.11
    var facts: Dictionary = _lbw_facts()
    Sfx.play("ball_hits_pad")
    ball_node.visible = false
    ball_shadow.visible = false
    _clip(batter_a, ["bat_forward_block_pad_in_front", "bat_defensive_forward"], false, 1.0, 0.0, 0.05)
    # the fielding side appeals when it looks close
    var close_call: bool = not bool(facts["never"]) or (absf(x_at_bat) < 0.2 and randf() < 0.3)
    if close_call and not no_ball and not free_hit and not cfg.get("nets", false):
        _clip(bowler_a, ["bowl_appeal"], false)
        _clip(keeper_a, ["keeper_appeal"], false)
        Sfx.play("appeal_shout", -3.0)
        _lbw_appeal(facts)
    elif bool(facts["plumb"]) and not no_ball and not free_hit:
        _wicket("lbw")
    else:
        _after_pad_not_out(false, bool(facts["played"]))
    return true


func _keeper_misses() -> void:
    # the ball is too wide or too high for the keeper: it runs away for byes (or wide + runs)
    var spd: float = Vector2(ball.v.x, ball.v.z).length()
    var boundary: bool = spd >= 20.0
    var extra: int = 4 if boundary else (2 if spd >= 12.0 else 1)
    var kdx: float = ball.p.x - keeper_a.position.x
    _clip(keeper_a, ["keeper_dive_catch_right" if kdx > 0.0 else "keeper_dive_catch_left"], false)
    var wide: bool = _is_wide() and not free_hit_blocked()
    miss_roll = boundary
    if not boundary:
        ball_node.visible = false
        ball_shadow.visible = false
    if boundary:
        stad.set_crowd_excite(1.5)
    if wide:
        _finish_ball({"runs": 0, "wide": true, "extra_runs": extra, "text": "WIDE + %d! Keeper can't reach it" % extra, "legal": false, "no_anim": true})
    else:
        var t: String = ("FOUR byes! Keeper beaten" if boundary else "%d bye%s" % [extra, "" if extra == 1 else "s"])
        _finish_ball({"runs": extra, "bye": true, "text": t, "legal": true, "no_anim": boundary})


func _keeper_takes() -> void:
    if absf(ball.p.x - keeper_a.position.x) > 1.3 or ball.p.y > 2.4:
        _keeper_misses()
        return
    Sfx.play("ball_into_keeper_gloves")
    ball_node.visible = false
    ball_shadow.visible = false
    var info: Array = ["keeper_take_ball_chest", "keeper_take_ball_low"]
    var kdx: float = ball.p.x - keeper_a.position.x
    if absf(kdx) > 0.9:
        _clip(keeper_a, ["keeper_dive_catch_right" if kdx > 0.0 else "keeper_dive_catch_left"], false)
    elif absf(kdx) > 0.45 and ball.p.x * off_sign < 0.0:
        _clip(keeper_a, ["keeper_take_leg_side_right" if kdx > 0.0 else "keeper_take_leg_side_left", info[0]], false)
    else:
        _clip(keeper_a, [info[0] if ball.p.y > 0.6 else info[1]], false)
        if keeper_a.position.z < 12.5 and ball.p.y > 0.6:
            get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
                if st == St.RESULT:
                    _clip(keeper_a, ["keeper_stand_up"], false))
    # ICC T20: wide if it passes beyond the wide line (either side, including down the leg side past the batter)
    # or above head height and the bat does not touch it (a swing and a miss is still a wide). A ball hit or edged is always legal.
    var wide: bool = _is_wide()
    if bat_side == "user" and not wide and not no_ball and not free_hit and keeper_a.position.z < 12.5:
        # how far short of his crease he is, and how long the keeper needs to sweep the ball into the stumps
        var out_m: float = CREASE - batter_a.position.z + (1.0 if advance_on and swung and not left_alone else 0.0)
        var kt: float = 0.3 + 0.4 * minf(absf(ball.p.x), 1.2) + 0.3 * (1.0 - float(_player_of(bowl_side, keeper_a)["field"]) / 100.0)
        var short: float = out_m - (maxf(kt - 0.25, 0.0) * 2.2 + 0.6)
        if out_m > 0.0 and short > -REFER_M:
            _stumping(short, kt)
            return
    if swung and not left_alone and not wide and not no_ball and not free_hit and not cfg.get("nets", false) and absf(x_at_bat - batter_a.position.x) < 0.75 and y_at_bat < 1.5 and randf() < 0.07:
        _caught_behind_appeal()
        return
    if wide and not free_hit_blocked():
        _finish_ball({"runs": 0, "wide": true, "text": "WIDE", "legal": false})
    elif no_ball:
        _finish_ball({"runs": 0, "noball": true, "text": "NO BALL", "legal": false})
    else:
        _finish_ball({"runs": 0, "text": "Dot ball", "legal": true})


const RUN_M := 17.7    # metres between the two popping creases
const CREASE := 8.84   # popping crease, metres from the middle of the pitch
const BAT_REACH := 0.9    # how far ahead of his body an upright batter can ground the bat
const DIVE_REACH := 1.3   # and stretched out in a dive
const REFER_M := 0.45     # closer than this the umpire sends it upstairs


## He missed and is out of his ground: the keeper whips the bails off while he scrambles back.
func _stumping(short: float, kt: float) -> void:
    st = St.RESULT
    result_timer = 99.0
    ball_node.visible = true
    var back_z: float = CREASE - short - 0.6
    var tw := create_tween().set_parallel(true)
    tw.tween_property(keeper_a, "position", Vector3(clampf(ball.p.x, -0.5, 0.5), 0.0, 10.55), kt * 0.7)
    tw.tween_property(ball_node, "position", Vector3(0.0, 0.6, 10.1), kt)
    tw.tween_property(batter_a, "position:z", back_z, kt)
    _clip(keeper_a, ["keeper_stumping"], false, 1.0, 0.0, 0.1)
    await get_tree().create_timer(kt, false).timeout
    _break_wicket("k", keeper_a)
    var out: bool = short > 0.0
    var referred: bool = absf(short) < REFER_M and not cfg.get("nets", false)
    if referred:
        await _refer_crease("stumping", short, true)
        skip_replay = true
    if out:
        _wicket("stumped", _keeper_name())
    else:
        await get_tree().create_timer(0.0 if referred else 0.7, false).timeout
        _finish_ball({"runs": 0, "text": "Not out - his bat was back in time", "legal": true, "no_anim": true})
    skip_replay = false


func _break_wicket(end: String, by: Node3D) -> void:
    var nm: String = "bat" if end == "k" else "bowl"
    stad.hit_stumps(nm)
    break_end = nm
    if rp != null:
        rp.mark("break")
    ball_node.visible = true
    ball_node.position = Vector3(0.0, 0.6, 10.1 if end == "k" else -10.1)
    if by != null and by.clip_name != "keeper_stumping":
        _clip(by, ["keeper_run_out_stumps_hit"], false, 1.0, 0.0, 0.1)
    Sfx.play("ball_hits_stumps_bails")


func _play_step(delta: float) -> void:
    _sub_step_ball(delta)
    if not run_ph.is_empty():
        _run_phase_step(delta)
        if st != St.PLAY:
            return
    hit_time += delta
    _move_fielders(delta)
    _field_controls()
    _bot_running()
    var gp := Vector2(ball.p.x, ball.p.z)
    # catches first
    var all_f: Array = fielders.duplicate()
    all_f.append(keeper_a)
    all_f.append(bowler_a)
    # only a ball lifted above waist height can be caught; ground shots are fielded, not caught
    var edged: bool = not shot.is_empty() and shot.has("res") and String(shot["res"]["type"]) == "edge_out"
    if edged and ball.bounces == 0 and ball.v.z > 0.0:
        keeper_a.position.x = move_toward(keeper_a.position.x, ball.p.x, 4.5 * delta)
    if ball.bounces == 0 and ball.p.y > (0.2 if edged else 0.75) and ball.p.y < 2.6:
        for f in all_f:
            if dropped.has(f):
                continue
            var d: float = Vector2(f.position.x - ball.p.x, f.position.z - ball.p.z).length()
            if d < 1.15 and ball.v.y < 8.0:
                var fp: Dictionary = fielder_players.get(f, {"field": 65.0, "name": "keeper"})
                var chance: float = clampf(0.55 + float(fp["field"]) / 260.0 - maxf(0.0, ball.v.length() - 18.0) * 0.028, 0.15, 0.94)
                if f == keeper_a:
                    fp = _player_of(bowl_side, f)
                elif bowl_side == "user" and catch_tap >= 0.0:
                    # hands up at the right moment help, snatching at it early does not
                    chance = clampf(chance + (0.2 if catch_tap <= 0.5 else -0.2), 0.05, 0.97)
                mui.show_catch(0.0)
                if randf() < chance:
                    _catch(f)
                    return
                dropped[f] = true
                mui.set_msg("Dropped!")
                Sfx.play("crowd_groan", -3.0)
                _clip(bowler_a, ["bowl_dejected_dropped_catch"], false)
                _clip(f, ["field_dropped_catch_disappointed", "field_catch_low"], false)
    # boundary
    if gp.length() >= BOUNDARY and not (ball.bounces == 0 and ball.p.y > 2.5 and false):
        if ball.bounces == 0:
            _boundary(6)
        else:
            _boundary(4)
        return
    # fielding on the ground
    if ball.bounces > 0 or ball.p.y < 0.3:
        for f in all_f:
            var d2: float = Vector2(f.position.x - ball.p.x, f.position.z - ball.p.z).length()
            if d2 < 0.9 and ball.p.y < 0.5:
                _fielded(f)
                return
    if ball.bounces > 0 and Vector2(ball.v.x, ball.v.z).length() < 0.6:
        var nearest = chaser
        if nearest == null:
            var best: float = 1e9
            for f in fielders + [bowler_a, keeper_a]:
                var dn: float = Vector2(f.position.x - ball.p.x, f.position.z - ball.p.z).length()
                if dn < best:
                    best = dn
                    nearest = f
        if Vector2(nearest.position.x - ball.p.x, nearest.position.z - ball.p.z).length() < 1.2:
            _fielded(nearest)
        else:
            chaser = nearest
            chase_target = Vector3(ball.p.x, 0.0, ball.p.z)
            if nearest.clip_name != "field_run_chase":
                nearest.rate = 0.0
                _clip(nearest, ["field_run_chase"], true)


func _move_fielders(delta: float) -> void:
    for f in [chaser, second_chaser]:
        if f == null:
            continue
        var target: Vector3 = chase_target
        if f == second_chaser:
            target = Vector3(ball.p.x + 2.5, 0.0, ball.p.z + 2.5)
        var cur: Vector3 = f.position
        var tv := Vector3(target.x, 0.0, target.z)
        var fp: Dictionary = fielder_players.get(f, {"field": 60.0})
        var sp: float = 5.5 + float(fp["field"]) / 100.0 * 2.5
        var dist: float = cur.distance_to(tv)
        if dist > 0.7:
            f.position = cur.move_toward(tv, sp * delta)
            var want: float = atan2(tv.x - cur.x, tv.z - cur.z)
            var yaw: float = lerp_angle(atan2(f.basis.z.x, f.basis.z.z), want, clampf(delta * 9.0, 0.0, 1.0))
            f.face_dir(Vector3(sin(yaw), 0.0, cos(yaw)))
            if f.clip_name != "field_run_chase":
                _clip(f, ["field_run_chase"], true)
        elif f.clip_name != "field_ready_stance":
            _clip(f, ["field_ready_stance", "general_idle"], true)
        # keep people from standing inside each other
        for g2 in fielders + [keeper_a, bowler_a]:
            if g2 == f or g2 == null or not g2.visible:
                continue
            var dd: Vector3 = f.position - g2.position
            dd.y = 0.0
            var l: float = dd.length()
            if l < 1.0 and l > 0.001:
                f.position += dd / l * (1.0 - l) * 0.5
    # when the ball is on the ground, the chaser keeps following it
    if chaser != null and ball.bounces > 0:
        chase_target = Vector3(ball.p.x, 0.0, ball.p.z)


func _clear_early_run() -> void:
    mui.show_run_controls(false, false)
    mui.show_throw_choice(false)
    mui.show_catch(0.0)
    if run_ph.is_empty():
        return
    run_ph = {}
    throw_anim = {}
    mui.show_run_controls(false, false)
    # the ball is dead (boundary / catch): the batters stop where they are and stop running on the spot
    _clip(batter_a, ["general_idle"], true, 1.0, 0.0, 0.2)
    _clip(nonstriker_a, ["general_idle"], true, 1.0, 0.0, 0.2)


## Taken inches off the grass: the umpires ask whether it carried. It did if the ball was still clear of the turf.
func _refer_low_catch(f: Node3D) -> void:
    var h: float = ball.p.y
    var carried: bool = h >= 0.27
    _clear_early_run()
    reviewing = true
    st = St.RESULT
    result_timer = 99.0
    ball_node.visible = false
    ball_shadow.visible = false
    _stop_chasers(f)
    f.position = Vector3(ball.p.x, 0.0, ball.p.z)
    _clip(f, ["field_catch_low"], false, 1.0, 0.0, 0.1)
    mui.set_msg("Low catch - did it carry?")
    await _third_umpire({"title": "UMPIRE REVIEW  ·  CATCH", "note": "CLEAN CATCH CHECK", "diagram": "catch", "height": h,
        "lines": ["FRONT FOOT: FAIR DELIVERY"],
        "rows": [["HEIGHT WHEN TAKEN", "%d CM" % int(h * 100.0), Color("1f9d55") if carried else Color("e02d3c")], ["BALL ON THE GRASS", "NO" if carried else "YES", Color("1f9d55") if carried else Color("e02d3c")]],
        "decision": "OUT" if carried else "NOT OUT"})
    reviewing = false
    if carried:
        skip_replay = true
        _catch(f, true)
        skip_replay = false
    else:
        _finish_ball({"runs": 0, "text": "Not out - it did not carry", "legal": true, "fielded_by": f, "no_anim": true})


func _catch(f: Node3D, checked: bool = false) -> void:
    if not checked and ball.p.y < 0.45 and f != keeper_a and not free_hit and not no_ball and not cfg.get("nets", false):
        _refer_low_catch(f)
        return
    if not (free_hit or no_ball):
        _clear_early_run()
    st = St.RESULT
    Sfx.play("ball_into_fielder_hands")
    ball_node.visible = false
    ball_shadow.visible = false
    var nm: String = "keeper" if f == keeper_a else String(fielder_players.get(f, {"name": "fielder"})["name"])
    if f == keeper_a:
        nm = "†" + String(_player_of(bowl_side, f)["name"])
    elif f == bowler_a:
        nm = String(cur_bowler["name"])
    _stop_chasers(f)
    var moved: float = Vector2(f.position.x - ball.p.x, f.position.z - ball.p.z).length()
    var side_dx: float = ball.p.x - f.position.x
    f.position = Vector3(ball.p.x, 0.0, ball.p.z)
    var h: float = ball.p.y
    var cn: String = "field_catch_waist"
    if h > 1.6:
        cn = "field_catch_high"
    elif h < 0.8:
        cn = "field_catch_low"
    if Vector2(ball.p.x, ball.p.z).length() >= BOUNDARY - 3.0:
        cn = "field_catch_boundary_rope_lean"
    elif moved > 4.0 and h < 1.6:
        cn = "field_catch_diving_right" if side_dx > 0.0 else "field_catch_diving_left"
    elif moved > 2.2:
        cn = "field_catch_running"
    _clip(f, [cn], false, 1.0, 0.0, 0.1)
    catcher_cele = f if not (free_hit or no_ball) else null
    if free_hit or no_ball:
        # not out, but the ball is live: the batters may run (ICC) - the fielder now has the ball
        mui.set_msg("Caught - but not out! Run if you can")
        _fielded(f)
        return
    _wicket("caught", nm)


## The ball has been fielded: everyone else stops chasing and drops back to the ready stance.
func _stop_chasers(keep: Node3D) -> void:
    var all: Array = fielders.duplicate()
    all.append(bowler_a)
    all.append(keeper_a)
    for o in all:
        var oa: Node3D = o
        if oa != null and oa != keep and oa.clip_name == "field_run_chase":
            _clip(oa, ["field_ready_stance", "general_idle"], true, 1.0, 0.0, 0.2)
    chaser = null
    second_chaser = null


## Fielder gets to the ball: a dive for a fast one far away, a slide for a medium one, otherwise a normal pickup.
func _pickup(f: Node3D) -> void:
    _stop_chasers(f)
    var moved: float = Vector2(f.position.x - ball.p.x, f.position.z - ball.p.z).length()
    var sp: float = Vector2(ball.v.x, ball.v.z).length()
    var dx: float = ball.p.x - f.position.x
    f.position = Vector3(ball.p.x, 0.0, ball.p.z)
    if moved > 4.5 and sp > 12.0:
        _clip(f, ["field_dive_stop_right" if dx > 0.0 else "field_dive_stop_left"], false, 1.0, 0.0, 0.1)
    elif moved > 3.0 and sp > 8.0:
        _clip(f, ["field_slide_stop", "field_pickup_ground_two_hands"], false, 1.0, 0.0, 0.1)
    else:
        _clip(f, ["field_pickup_ground_two_hands", "field_pickup_ground_one_hand"], false, 1.0, 0.0, 0.1)


func _fielded(f: Node3D) -> void:
    st = St.RESULT
    marker.visible = false
    land_ring.visible = false
    if Vector2(ball.p.x, ball.p.z).length() > BOUNDARY - 2.0:
        stad.show_message("SAVED - NO FOUR", Color(0.35, 0.95, 0.55))
        mui.set_msg("Boundary check: stopped inside the rope")
    mui.show_catch(0.0)
    _begin_run_phase(f)


## Gather (0.9 s), then throw. Somebody gets to the stumps at that end to take it, and from deep in
## the field it goes through a relay man.
func _start_throw(f: Node3D, end: String) -> float:
    var dest: Vector3 = _end_pos(end)
    var col: Node3D = keeper_a
    if end == "b":
        col = bowler_a
        if col == f:
            var best: float = 1e9
            for o in fielders:
                var od: float = o.position.distance_to(dest)
                if o != f and od < best:
                    best = od
                    col = o
    var dist: float = Vector2(f.position.x - dest.x, f.position.z - dest.z).length()
    var tdur: float = clampf(dist / 28.0 + 0.3, 0.4, 3.4)
    throw_anim = {"from": ball.p, "t": -0.9, "dur": tdur, "fielder": f, "end": end, "collector": col}
    if dist > 45.0:
        var mid := Vector3(lerpf(f.position.x, dest.x, 0.5), 0.0, lerpf(f.position.z, dest.z, 0.5))
        var relay: Node3D = null
        var near: float = 22.0
        for o in fielders + [bowler_a]:
            var md: float = o.position.distance_to(mid)
            if o != f and o != col and md < near:
                near = md
                relay = o
        if relay != null:
            var at: Vector3 = relay.position.move_toward(mid, 8.0)
            var d1: float = Vector2(f.position.x - at.x, f.position.z - at.z).length() / 30.0 + 0.25
            var d2: float = Vector2(at.x - dest.x, at.z - dest.z).length() / 30.0 + 0.25
            throw_anim["dur"] = d1
            throw_anim["relay"] = relay
            throw_anim["relay_at"] = Vector3(at.x, 1.3, at.z)
            throw_anim["dur2"] = d2
            return d1 + 0.4 + d2
    return tdur


func _on_throw_end_picked(end: String) -> void:
    throw_pick = end
    if throw_anim.is_empty() or bool(throw_anim.get("thrown", false)) or String(throw_anim["end"]) == end:
        return
    # still in the fielder's hands: he changes his mind
    var held: float = float(throw_anim["t"])
    var total: float = _start_throw(throw_anim["fielder"], end)
    throw_anim["t"] = held
    if not run_ph.is_empty():
        run_ph["end"] = end
        run_ph["deadline"] = float(run_ph["t"]) - held + total + 0.35


func _on_catch_pressed() -> void:
    if catch_at >= 0.0 and catch_tap < 0.0:
        catch_tap = maxf(catch_at - hit_time, 0.0)


## While the ball is live and the user is fielding: the throwing end, and the timing for a catch.
func _field_controls() -> void:
    if bowl_side != "user" or st != St.PLAY:
        return
    mui.show_throw_choice(hit_time > 0.25)
    var left: float = catch_at - hit_time
    mui.show_catch(left if catch_at >= 0.0 and catch_tap < 0.0 and left > 0.0 and ball.bounces == 0 else 0.0)


## The computer's batters judge a run: will they be home before the ball is?
func _bot_running() -> void:
    if bat_side == "user":
        return
    if st == St.PLAY and run_ph.is_empty():
        if hit_time < 0.4 or chaser == null or (ball.bounces == 0 and ball.p.y > 2.0):
            return
    if not run_ph.is_empty() and (String(run_ph["mode"]) != "idle" or int(run_ph["legs"]) >= 3):
        return
    var left: float = 0.0
    if not run_ph.is_empty() and run_ph.get("fielder") != null:
        left = float(run_ph["deadline"]) - float(run_ph["t"])
    elif chaser != null:
        var sp: float = 5.5 + float(fielder_players.get(chaser, {"field": 60.0})["field"]) / 100.0 * 2.5
        var reach: float = chaser.position.distance_to(chase_target) / sp
        left = reach + 0.9 + Vector2(chase_target.x, absf(chase_target.z) - 10.4).length() / 28.0 + 0.3
    # only with time to spare over a flat-out run: 2.65 seconds a leg
    if left < 2.9:
        return
    if run_ph.is_empty():
        run_ph = {"t": 0.0, "deadline": 999.0, "legs": 0, "mode": "idle", "x": 0.0, "queued": false, "fielder": null}
    run_ph["sprint"] = left < 3.5
    _start_leg()


# ------------------------------------------------------------------ interactive running (user batting)
func _throw_end(from: Vector3) -> String:
    # both batters are the same distance from home, so the quickest end is the one nearer the fielder
    return "k" if from.z >= 0.0 else "b"


func _end_pos(end: String) -> Vector3:
    return Vector3(0.0, 0.7, -10.4) if end == "b" else Vector3(0.0, 0.7, 10.4)


func _begin_run_phase(f: Node3D) -> void:
    _pickup(f)
    var end: String = throw_pick if throw_pick != "" else _throw_end(f.position)
    var early: bool = not run_ph.is_empty()
    var tdur: float = _start_throw(f, end)
    if early:
        # the batters are already running: they only get what is left of the throw
        run_ph["fielder"] = f
        run_ph["end"] = end
        run_ph["deadline"] = float(run_ph["t"]) + 0.9 + tdur + 0.35
    else:
        run_ph = {"t": 0.0, "deadline": 0.9 + tdur + 0.35, "legs": 0, "mode": "idle", "x": 0.0, "queued": false, "fielder": f, "end": end}
        mui.show_bat_controls(false, false)
        if bat_side == "user":
            mui.show_run_controls(true, false)
            mui.set_msg("RUN?")
            mui.set_hint("Tap RUN to go. SPRINT is faster, DIVE gets the bat in further, CANCEL RUN turns back.")
    if bowl_side == "user":
        mui.show_throw_choice(true)


func _on_run_pressed() -> void:
    if run_ph.is_empty() and st == St.PLAY and bat_side == "user":
        # running straight after contact, before anyone has the ball
        run_ph = {"t": 0.0, "deadline": 999.0, "legs": 0, "mode": "idle", "x": 0.0, "queued": false, "fielder": null}
        _start_leg()
        return
    if run_ph.is_empty() or float(run_ph["t"]) >= float(run_ph["deadline"]):
        return
    var mode: String = String(run_ph["mode"])
    if mode == "idle" and float(run_ph.get("down", 0.0)) <= 0.0:
        _start_leg()
    else:
        run_ph["queued"] = true


func _on_dive_pressed() -> void:
    if run_ph.is_empty() or bool(run_ph.get("dived", false)):
        return
    var mode: String = String(run_ph["mode"])
    var x: float = float(run_ph["x"])
    # only once the crease is within a dive's reach
    if (mode == "run" and x < 0.6) or (mode == "back" and x > 0.4) or mode == "idle":
        return
    run_ph["dived"] = true
    _clip(batter_a, ["bat_dive_to_crease"], false, 1.0, 0.0, 0.1)


func _on_cancel_run() -> void:
    if run_ph.is_empty() or String(run_ph["mode"]) != "run" or bool(run_ph.get("dived", false)):
        return
    run_ph["mode"] = "back"
    run_ph["queued"] = false
    mui.show_run_controls(false, false)
    mui.set_msg("Turning back!")
    _run_face(true)
    var tclip: String = "bat_run_turn_ground_bat" if randf() < 0.5 else "bat_run_turn_and_return"
    _clip(batter_a, [tclip, "bat_run_turn_and_return"], false, 1.4, 0.0, 0.08)
    _clip(nonstriker_a, [tclip, "bat_run_turn_and_return"], false, 1.4, 0.0, 0.08)


func _ends() -> Array:
    var even: bool = int(run_ph["legs"]) % 2 == 0
    return [9.35 if even else -8.6, -8.6 if even else 9.35]


func _run_face(back: bool) -> void:
    var e: Array = _ends()
    var dz: float = signf(float(e[1]) - float(e[0]))
    if back:
        dz = -dz
    batter_a.face_dir(Vector3(0.0, 0.0, dz))
    nonstriker_a.face_dir(Vector3(0.0, 0.0, -dz))


func _start_leg() -> void:
    run_ph["mode"] = "run"
    run_ph["queued"] = false
    run_ph["x"] = 0.0
    run_ph["dived"] = false
    # the user decides when to go flat out; the computer does it when it is tight
    var sprint: bool = mui.get_sprint() if bat_side == "user" else bool(run_ph.get("sprint", false))
    var leg: float = _leg_time(sprint)
    run_ph["leg"] = leg
    _leg_clips(sprint, leg)
    _run_face(false)
    if bat_side == "user":
        mui.show_run_controls(true, true)
    mui.set_msg("Running!")


func _leg_time(sprint: bool) -> float:
    if sprint:
        return 2.65
    return 3.2 if int(run_ph["legs"]) == 0 else RUN_LEG


func _leg_clips(sprint: bool, leg: float) -> void:
    run_ph["sprinting"] = sprint
    var rc: Array = ["general_sprint"] if sprint else ["bat_run_between_wickets_v2", "bat_run_between_wickets", "general_run"]
    var rate: float = (RUN_M / leg) / (6.5 if sprint else 5.6)
    _clip(batter_a, rc, true, rate, 0.0, 0.1)
    _clip(nonstriker_a, rc, true, rate, 0.0, 0.1)


func _run_idle_pose() -> void:
    var e: Array = _ends()
    batter_a.position.z = float(e[0])
    nonstriker_a.position.z = float(e[1])
    _clip(batter_a, ["bat_stance_idle", "general_idle"], true)
    _clip(nonstriker_a, ["general_idle"], true)
    batter_a.face_dir(Vector3(0.0, 0.0, -1.0 if float(e[0]) > 0.0 else 1.0))
    nonstriker_a.face_dir(Vector3(0.0, 0.0, -1.0 if float(e[1]) > 0.0 else 1.0))


func _run_phase_step(delta: float) -> void:
    run_ph["t"] = float(run_ph["t"]) + delta
    var mode: String = String(run_ph["mode"])
    var x: float = float(run_ph["x"])
    var leg: float = float(run_ph.get("leg", RUN_LEG))
    if float(run_ph.get("down", 0.0)) > 0.0:
        # picking himself up after a dive
        run_ph["down"] = float(run_ph["down"]) - delta
        if float(run_ph["down"]) <= 0.0:
            _run_idle_pose()
            if bool(run_ph["queued"]) and float(run_ph["t"]) < float(run_ph["deadline"]):
                _start_leg()
                mode = String(run_ph["mode"])
                x = 0.0
                leg = float(run_ph["leg"])
    elif mode == "idle" and bat_side != "user":
        _bot_running()
        mode = String(run_ph["mode"])
        x = float(run_ph["x"])
        leg = float(run_ph.get("leg", RUN_LEG))
    if mode == "run":
        if bat_side == "user" and mui.get_sprint() != bool(run_ph.get("sprinting", false)) and not bool(run_ph.get("dived", false)):
            leg = _leg_time(mui.get_sprint())
            run_ph["leg"] = leg
            _leg_clips(mui.get_sprint(), leg)
        x += delta / leg
        # the computer dives when the throw is on its way and it is tight
        var to_go: float = (1.0 - x) * leg
        if bat_side != "user" and x >= 0.8 and x < 1.0 and not bool(run_ph.get("dived", false)) and float(run_ph["deadline"]) - float(run_ph["t"]) < to_go + 0.2:
            run_ph["dived"] = true
            _clip(batter_a, ["bat_dive_to_crease"], false, 1.0, 0.0, 0.1)
        if x >= 1.0:
            run_ph["legs"] = int(run_ph["legs"]) + 1
            x = 0.0
            run_ph["x"] = 0.0
            if bool(run_ph.get("dived", false)):
                # flat on the ground: no second run until he is up
                run_ph["mode"] = "idle"
                run_ph["down"] = 0.9
                run_ph["dived"] = false
                batter_a.position.z = float(_ends()[0])
                nonstriker_a.position.z = float(_ends()[1])
                _clip(nonstriker_a, ["general_idle"], true)
                if bat_side == "user":
                    mui.show_run_controls(true, false)
            elif bool(run_ph["queued"]) and float(run_ph["t"]) < float(run_ph["deadline"]):
                _start_leg()
            else:
                run_ph["mode"] = "idle"
                _run_idle_pose()
                if bat_side == "user":
                    mui.show_run_controls(true, false)
                    mui.set_msg("%d run%s - RUN again?" % [int(run_ph["legs"]), "" if int(run_ph["legs"]) == 1 else "s"])
            mode = String(run_ph["mode"])
    elif mode == "back":
        x -= delta / leg
        if x <= 0.0:
            x = 0.0
            run_ph["mode"] = "idle"
            if bool(run_ph.get("dived", false)):
                run_ph["down"] = 0.9
            else:
                _run_idle_pose()
            if bat_side == "user":
                mui.show_run_controls(true, false)
                mui.set_msg("Back in the crease")
            mode = "idle"
    run_ph["x"] = x
    if mode == "run" or mode == "back":
        var e: Array = _ends()
        batter_a.position.z = lerpf(float(e[0]), float(e[1]), x)
        nonstriker_a.position.z = lerpf(float(e[1]), float(e[0]), x)
    # the ball is taken at the stumps (the computer's batters are never left waiting for a ball nobody has)
    if float(run_ph["t"]) >= float(run_ph["deadline"]):
        if String(run_ph["mode"]) == "idle":
            _end_run_phase()
        else:
            _decide_run_out()


## Law 30 and 38: the batter nearer the broken wicket is the one in danger, and he is home only if
## his bat or body is grounded behind that end's popping crease.
func _decide_run_out() -> void:
    var ph: Dictionary = run_ph
    var end: String = String(ph["end"])
    var s: float = 1.0 if end == "k" else -1.0
    var victim: Node3D = batter_a if absf(batter_a.position.z - s * CREASE) <= absf(nonstriker_a.position.z - s * CREASE) else nonstriker_a
    var short: float = CREASE - s * victim.position.z - (DIVE_REACH if bool(ph.get("dived", false)) else BAT_REACH)
    var out: bool = short > 0.0
    var col: Node3D = keeper_a if end == "k" else bowler_a
    if not throw_anim.is_empty():
        col = throw_anim["collector"]
    throw_anim = {}
    var running: bool = String(ph["mode"]) == "run"
    var referred: bool = absf(short) < REFER_M and not cfg.get("nets", false)
    run_ph = {}
    mui.show_run_controls(false, false)
    _break_wicket(end, col)
    if not out:
        if running:
            ph["legs"] = int(ph["legs"]) + 1
    if referred:
        await _refer_crease("run out", short, end == "k")
        skip_replay = true
    if out:
        _wicket("runout", _name_of(ph["fielder"]), int(ph["legs"]), victim, end == "k")
    else:
        run_ph = ph
        _end_run_phase()
    skip_replay = false


func _name_of(a: Node3D) -> String:
    for p in teams[bowl_side]["order"]:
        if _actor_of(bowl_side, p) == a:
            return String(p["name"])
    return String(teams[bowl_side]["order"][0]["name"])


## The ball is dead with both batters safe: count the completed runs.
func _end_run_phase() -> void:
    var ph: Dictionary = run_ph
    var legs: int = int(ph["legs"])
    _run_idle_pose()
    run_ph = {}
    mui.show_run_controls(false, false)
    var txt: String = "%d run%s" % [legs, "" if legs == 1 else "s"] if legs > 0 else "Dot ball"
    _finish_ball({"runs": legs, "text": txt, "legal": true, "fielded_by": ph["fielder"], "no_anim": true})


## Carry of a six: horizontal distance from the bat to where the ball would first land (gravity and drag, same as the game's ball).
func _six_distance() -> float:
    var p: Vector3 = ball.p
    var v: Vector3 = ball.v
    for i in 400:
        v.y -= 9.81 * 0.02
        var sp: float = v.length()
        if sp > 0.01:
            v -= v / sp * (0.0069 * sp * sp * 0.02)
        p += v * 0.02
        if p.y <= 0.05 and v.y < 0.0:
            break
    return clampf(Vector2(p.x - hit_origin.x, p.z - hit_origin.z).length(), 55.0, 140.0)


func _boundary(r: int) -> void:
    _clear_early_run()
    st = St.RESULT
    ball_node.visible = false
    ball_shadow.visible = false
    stad.set_crowd_excite(3.0)
    if r == 6:
        Sfx.play("ball_over_boundary_rope")
        Sfx.play("crowd_roar_six", -2.0)
    else:
        Sfx.play("crowd_cheer_four", -2.0)
    if r == 6:
        var dm: float = _six_distance()
        best_six = maxf(best_six, dm)
        mui.show_six(dm, best_six)
    _clip(bowler_a, ["general_disappointed_head_down"], false)
    if r == 6:
        _clip(batter_a, ["general_celebrate_run"], false)
    var signal_clip: String = "umpire_signal_six" if r == 6 else "umpire_signal_four"
    _clip(ump_a, [signal_clip], false)
    _finish_ball({"runs": r, "boundary": true, "text": "SIX!" if r == 6 else "FOUR!", "legal": true})


# ================================================================== achievements

func _award(id: String) -> void:
    if cfg.get("nets", false):
        return
    var title: String = Ach.unlock(id)
    if title == "":
        return
    Sfx.play("achievement_unlocked_fanfare", -3.0)
    var l: Label = UI.hud_label(mui, 28)
    l.text = "★ Achievement: " + title
    l.add_theme_color_override("font_color", UI.ACCENT)
    l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    l.grow_horizontal = Control.GROW_DIRECTION_BOTH
    l.position.y = 96.0 + 36.0 * float(get_tree().get_nodes_in_group("ach_toast").size())
    l.add_to_group("ach_toast")
    get_tree().create_timer(3.0).timeout.connect(func():
        if is_instance_valid(l):
            l.queue_free())


# ================================================================== scoring

func _keeper_name() -> String:
    var order: Array = teams[bowl_side]["order"]
    for p in order:
        if String(p["role"]) == "wk":
            return String(p["name"])
    return String(order[0]["name"])


## Bowled (or hit on the pad) on a free hit / no ball: not out, the ball runs on and the batters take byes.
func _live_stumps_hit() -> void:
    var roll: float = randf()
    var r: int = 0 if roll < 0.4 else (1 if roll < 0.75 else (2 if roll < 0.93 else 3))
    var t: String = "Bowled - but not out! " + ("No runs" if r == 0 else "%d bye%s" % [r, "" if r == 1 else "s"])
    _finish_ball({"runs": r, "bye": r > 0, "text": t, "legal": not no_ball})


func _wicket(kind: String, by: String = "", runs_before: int = 0, victim: Node3D = null, at_striker_end: bool = true) -> void:
    mui.show_throw_choice(false)
    mui.show_catch(0.0)
    st = St.RESULT
    var out_text: String = ""
    var bn: String = String(cur_bowler["name"])
    if (no_ball or free_hit) and (kind == "bowled" or kind == "lbw"):
        _live_stumps_hit()
        return
    if no_ball and kind != "runout":
        _finish_ball({"runs": 0, "noball": true, "text": "NO BALL - not out!", "legal": false})
        return
    if free_hit and kind != "runout":
        _finish_ball({"runs": 0, "text": "Free hit - not out!", "legal": true})
        return
    Sfx.play("crowd_wicket_roar", -2.0)
    if kind == "bowled":
        out_text = "b " + bn
        Sfx.play("ball_hits_stumps_bails")
    elif kind == "lbw":
        out_text = "lbw b " + bn
        Sfx.play("ball_hits_pad")
        Sfx.play("appeal_shout", -3.0)
        _clip(ump_a, ["umpire_signal_out_finger"], false)
    elif kind == "runout":
        out_text = "run out (%s)" % by
        Sfx.play("ball_hits_stumps_bails")
    elif kind == "stumped":
        out_text = "st %s b %s" % [by, bn]
        Sfx.play("ball_hits_stumps_bails")
    else:
        out_text = "c %s b %s" % [by, bn]
    if kind == "runout":
        _clip(ump_a, ["umpire_signal_review_T", "umpire_signal_out_finger"], false)
    elif kind != "lbw":
        _clip(ump_a, ["umpire_signal_out_finger"], false)
    if kind == "stumped":
        _clip(keeper_a, ["keeper_stumping"], false)
    _finish_ball({"runs": 0, "wicket": true, "kind": kind, "text": "OUT! " + out_text, "out_text": out_text, "legal": true, "runs_before": runs_before,
        "out_i": int(inn["non"]) if victim != null and victim == nonstriker_a else int(inn["striker"]), "striker_end": at_striker_end})


func _finish_ball(r: Dictionary) -> void:
    mui.show_throw_choice(false)
    mui.show_catch(0.0)
    st = St.RESULT
    marker.visible = false
    land_ring.visible = false
    result_data = r
    var runs: int = int(r.get("runs", 0))
    var legal: bool = bool(r.get("legal", true))
    var is_w: bool = bool(r.get("wicket", false))
    var bs: Dictionary = inn["bstats"][cur_bowler["name"]]
    var ss: Dictionary = inn["stats"][int(inn["striker"])]
    var msg: String = String(r.get("text", ""))
    if "autofull" in OS.get_cmdline_user_args():
        var res: Dictionary = shot.get("res", {})
        print("[BALL] side=%s contact=%s swing=%s up=%.1f spd=%.1f e=%.2f runs=%d %s" % [bat_side, String(res.get("type", "-")), String(res.get("fam", "-")),
            float(res.get("up", 0.0)), float(res.get("spd", 0.0)), float(shot.get("e", 0.0)), runs, msg])
    if bool(r.get("wide", false)):
        inn["runs"] = int(inn["runs"]) + 1
        inn["extras"] = int(inn["extras"]) + 1
        bs["r"] = int(bs["r"]) + 1
        var xr: int = int(r.get("extra_runs", 0))
        if xr > 0:
            inn["runs"] = int(inn["runs"]) + xr
            inn["extras"] = int(inn["extras"]) + xr
            bs["r"] = int(bs["r"]) + xr
        inn["over_log"].append("Wd" if xr == 0 else "Wd+%d" % xr)
        inn["over_runs"] = int(inn["over_runs"]) + 1 + xr
        bs["wd"] = int(bs.get("wd", 0)) + 1
        _clip(ump_a, ["umpire_wide_arms_both_sides" if xr > 0 else "umpire_signal_wide", "umpire_signal_wide"], false)
    elif bool(r.get("noball", false)):
        bs["nb"] = int(bs.get("nb", 0)) + 1
        inn["runs"] = int(inn["runs"]) + 1
        inn["extras"] = int(inn["extras"]) + 1
        bs["r"] = int(bs["r"]) + 1
        inn["over_log"].append("Nb")
        _clip(ump_a, ["umpire_signal_no_ball"], false)
        free_hit = true
        inn["over_runs"] = int(inn["over_runs"]) + 1
        msg = "NO BALL - free hit next!"
    else:
        var nb_play: bool = no_ball
        if nb_play:
            # a no ball that was played: the runs count, plus one extra, and the next ball is a free hit
            inn["runs"] = int(inn["runs"]) + 1
            inn["extras"] = int(inn["extras"]) + 1
            bs["r"] = int(bs["r"]) + 1
            inn["over_runs"] = int(inn["over_runs"]) + 1
            _clip(ump_a, ["umpire_signal_no_ball"], false)
            free_hit = true
            bs["nb"] = int(bs.get("nb", 0)) + 1
            msg = "NO BALL! " + msg
        else:
            if (is_w or bool(r.get("bye", false)) or runs == 0):
                bs["d"] = int(bs.get("d", 0)) + 1
            free_hit = false
            inn["balls"] = int(inn["balls"]) + 1
            inn["legal_in_over"] = int(inn["legal_in_over"]) + 1
            bs["b"] = int(bs["b"]) + 1
            if not (is_w and String(r.get("kind", "")) != "runout"):
                hat_count = 0
        ss["balls"] = int(ss["balls"]) + 1
        if is_w:
            var out_i: int = int(r.get("out_i", inn["striker"]))
            var os: Dictionary = inn["stats"][out_i]
            inn["wkts"] = int(inn["wkts"]) + 1
            if String(r.get("kind", "")) != "runout":
                bs["w"] = int(bs["w"]) + 1
                var bnm: String = String(cur_bowler["name"])
                hat_count = hat_count + 1 if hat_bowler == bnm else 1
                hat_bowler = bnm
                if hat_count >= 3:
                    msg = "HAT-TRICK! " + msg
                    hat_count = 0
                    stad.set_crowd_excite(3.0)
                    Sfx.play("crowd_roar_six", -2.0)
                    celebrate_hat = true
            var rb: int = int(r.get("runs_before", 0))
            if rb > 0:
                inn["runs"] = int(inn["runs"]) + rb
                ss["runs"] = int(ss["runs"]) + rb
                bs["r"] = int(bs["r"]) + rb
                inn["over_runs"] = int(inn["over_runs"]) + rb
            os["out"] = String(r["out_text"])
            os["in"] = false
            inn["over_log"].append("W")
            inn["fow"].append("%d-%d (%s, %s)" % [int(inn["runs"]), int(inn["wkts"]), teams[bat_side]["order"][out_i]["name"], _overs_text(int(inn["balls"]))])
            stad.set_crowd_excite(2.5)
        elif bool(r.get("bye", false)):
            inn["runs"] = int(inn["runs"]) + runs
            inn["extras"] = int(inn["extras"]) + runs
            inn["over_log"].append(("Nb+%d" % runs) if no_ball else "%db" % runs)
        else:
            inn["runs"] = int(inn["runs"]) + runs
            var ss_old: int = int(ss["runs"])
            ss["runs"] = int(ss["runs"]) + runs
            if ss_old < 100 and int(ss["runs"]) >= 100:
                celebrate_clip = "general_helmet_off_salute"
                Sfx.play("crowd_clap_fifty", -2.0)
            elif ss_old < 50 and int(ss["runs"]) >= 50:
                celebrate_clip = "general_bat_raise_fifty_hundred"
                Sfx.play("crowd_clap_fifty", -2.0)
            bs["r"] = int(bs["r"]) + runs
            if runs == 4 and bool(r.get("boundary", false)):
                ss["fours"] = int(ss["fours"]) + 1
            if runs == 6 and bool(r.get("boundary", false)):
                ss["sixes"] = int(ss["sixes"]) + 1
            inn["over_log"].append(("Nb+%d" % runs if runs > 0 else "Nb") if no_ball else str(runs))
        inn["over_runs"] = int(inn["over_runs"]) + runs
    if no_ball:
        pass
    var lab: String = String(shot.get("final_label", "")) if (shot_used() and bat_side == "user") else ""
    if bool(r.get("bye", false)) and runs > 0 and not is_w:
        _clip(ump_a, ["umpire_signal_leg_bye" if bool(r.get("leg", false)) else "umpire_signal_bye"], false)
    mui.set_msg(msg, lab if not is_w else "")
    if is_w:
        _clip(nonstriker_a if int(r.get("out_i", -1)) == int(inn["non"]) else batter_a, ["bat_bowled_reaction_v2" if String(r.get("kind", "")) == "bowled" else "", "bat_bowled_stumps_hit_reaction" if String(r.get("kind", "")) == "bowled" else ("bat_lbw_reaction" if String(r.get("kind", "")) == "lbw" else ("bat_run_out_fall" if String(r.get("kind", "")) == "runout" else "bat_caught_reaction"))], false)
    if cfg.get("nets", false) and bat_side == "user" and legal:
        var cf := ConfigFile.new()
        cf.load("user://fox_nets.cfg")
        cf.set_value("nets", "balls", int(cf.get_value("nets", "balls", 0)) + 1)
        cf.set_value("nets", "runs", int(cf.get_value("nets", "runs", 0)) + (0 if is_w else runs))
        cf.save("user://fox_nets.cfg")
    if bat_side == "user":
        if bool(r.get("boundary", false)) and (runs == 4 or runs == 6):
            _award("first_four" if runs == 4 else "first_six")
        if int(ss["runs"]) >= 50:
            _award("fifty")
        if int(ss["runs"]) >= 100:
            _award("hundred")
    elif is_w:
        if String(r.get("kind", "")) != "runout":
            _award("wicket")
        if msg.begins_with("HAT-TRICK!"):
            _award("hattrick")
    shot = {}
    _update_hud()
    # bowler celebrates / drops head
    if is_w:
        _clip(bowler_a, ["general_celebrate_arms_up" if celebrate_hat else "bowl_celebrate_wicket", "bowl_celebrate_wicket"], false)
        celebrate_hat = false
        if String(r.get("kind", "")) == "caught" and catcher_cele != null:
            catcher_cele_t = 0.9
    if is_w and tv != null:
        _tv_play([tv.close(bowler_a, 5.5, 1.6, 1.2, 30.0, 2.1 if String(r.get("kind", "")) == "lbw" else 1.2)])
    var rr: int = runs if not is_w else 0
    # run animation (batters swap) for 1 and 3 etc. and when not a boundary
    run_anim = {}
    if rr > 0 and not bool(r.get("boundary", false)) and not bool(r.get("no_anim", false)):
        run_anim = {"runs": rr, "t": 0.0, "dur": float(rr) * RUN_LEG}
        _clip(batter_a, ["bat_run_between_wickets_v2", "bat_run_between_wickets", "general_run"], true, 1.0, 0.0, 0.1)
        _clip(nonstriker_a, ["bat_run_between_wickets_v2", "bat_run_between_wickets", "general_run"], true, 1.0, 0.0, 0.1)
    result_timer = 2.4 if not is_w else 3.0
    if not run_anim.is_empty():
        result_timer = maxf(result_timer, float(run_anim["dur"]) + 0.6)
    if rp != null and not skip_replay:
        var kd: String = String(r.get("kind", ""))
        if is_w:
            rp.event("wicket", kd, "WICKET!", String(r.get("out_text", "")))
        elif bool(r.get("boundary", false)) and runs == 6:
            rp.event("six", "", "SIX!", String(ss.get("name", "")) if ss.has("name") else "")
        elif bool(r.get("boundary", false)) and runs == 4:
            rp.event("four", "", "FOUR!", "")
        elif bool(r.get("noball", false)):
            rp.event("noball", "", "NO BALL", "")
        elif celebrate_clip != "":
            rp.event("milestone", "", "MILESTONE", "")


# ================================================================== third umpire (ICC protocol)

func _reviews_left(side: String) -> int:
    if not inn.has("reviews"):
        inn["reviews"] = {"user": 2, "opp": 2}
    return int(inn["reviews"][side])


## The third umpire: the footage and the checks in order, then the decision on the big screen.
func _third_umpire(d: Dictionary) -> void:
    mui.show_bat_controls(false, false)
    mui.show_bowl_panel(false)
    mui.show_run_controls(false, false)
    mui.set_hint("")
    mui.set_msg("Third umpire")
    stad.show_message("DECISION PENDING", Color(0.98, 0.75, 0.2))
    Sfx.play("drs_review_sting")
    _clip(ump_a, ["umpire_signal_review_T"], false)
    # a moment more of recording, so the footage runs past the incident
    await get_tree().create_timer(0.9, false).timeout
    if rv_view == null:
        rv_view = preload("res://drs.gd").new()
        add_child(rv_view)
    mui.visible = false
    rv_view.open(d, self)
    await rv_view.done
    mui.visible = true
    _clip(ump_a, ["umpire_signal_out_finger" if String(d["decision"]) == "OUT" else "umpire_signal_dead_ball"], false)


## The aggrieved side decides whether to use a review. `good` = the technology would overturn it.
func _wants_review(side: String, good: bool, call_text: String) -> bool:
    var left: int = _reviews_left(side)
    if left <= 0:
        return false
    if side != "user" or "autotest" in OS.get_cmdline_user_args() or "autofull" in OS.get_cmdline_user_args():
        await get_tree().create_timer(1.4, false).timeout
        return randf() < (0.65 if good else 0.1)
    mui.ask("review", "On field: %s" % call_text, "Review the decision? You have %d review%s left in this innings. 15 seconds to decide." % [left, "" if left == 1 else "s"], ["Review it", "Accept the decision"])
    get_tree().create_timer(15.0, false).timeout.connect(func() -> void:
        if mui.ask_panel.visible and mui.ask_tag == "review":
            mui._on_ask_button(1))
    var answer: Array = await mui.answered
    return String(answer[0]) == "review" and int(answer[1]) == 0


## Where the ball pitched, where it struck and whether it was going on to hit.
func _lbw_facts() -> Dictionary:
    var target: Vector3 = plan.get("target", Vector3(x_at_bat, 0.0, 6.0))
    var played: bool = swung and not left_alone
    var pr: Dictionary = ball.predict_to_z(10.06)
    var xs: float = x_at_bat + (ball.v.x / maxf(ball.v.z, 1.0)) * (10.06 - 8.84)
    var ys: float = float((pr["pos"] as Vector3).y) if bool(pr["ok"]) else y_at_bat
    var side: float = target.x * off_sign
    var pitching: String = "OUTSIDE LEG" if side < -0.115 else ("OUTSIDE OFF" if side > 0.115 else "IN LINE")
    var impact: String = "IN LINE"
    if absf(x_at_bat) >= 0.15:
        impact = "OUTSIDE OFF" if x_at_bat * off_sign > 0.0 else "OUTSIDE LEG"
    elif absf(x_at_bat) >= 0.105:
        impact = "UMPIRE'S CALL"
    var wickets: String = "MISSING"
    if absf(xs) < 0.095 and ys < 0.67:
        wickets = "HITTING"
    elif absf(xs) < 0.15 and ys < 0.76:
        wickets = "UMPIRE'S CALL"
    # outside off is out only when no shot was offered
    var never: bool = pitching == "OUTSIDE LEG" or wickets == "MISSING" or (impact == "OUTSIDE LEG") or (impact == "OUTSIDE OFF" and played)
    var plumb: bool = not never and impact != "UMPIRE'S CALL" and wickets == "HITTING"
    return {"pitching": pitching, "impact": impact, "wickets": wickets, "never": never, "plumb": plumb,
        "px": target.x, "pz": target.z, "ix": x_at_bat, "iz": 8.84, "xs": xs, "ys": ys, "rx": float(delivery_info.get("rx", rel_x)), "off": off_sign, "played": played}


## Appeal for LBW: the umpire decides (and can be wrong), then either side may review.
func _lbw_appeal(f: Dictionary) -> void:
    reviewing = true
    st = St.RESULT
    result_timer = 99.0
    var given: bool = randf() < (0.82 if bool(f["plumb"]) else (0.06 if bool(f["never"]) else 0.45))
    var overturn: bool = bool(f["never"]) if given else bool(f["plumb"])
    mui.set_msg("HOWZAT! The umpire says %s" % ("OUT" if given else "NOT OUT"))
    if given:
        _clip(ump_a, ["umpire_signal_out_finger"], false)
    var side: String = bat_side if given else bowl_side
    var reviewed: bool = await _wants_review(side, overturn, "OUT" if given else "NOT OUT")
    var out: bool = given
    if reviewed:
        var marginal: bool = not bool(f["never"]) and not bool(f["plumb"])
        out = (not given) if overturn else given
        if not overturn and not marginal:
            inn["reviews"][side] = _reviews_left(side) - 1
        var colour := func(v: String, bad: String) -> Color:
            return Color("fa8c1f") if v == "UMPIRE'S CALL" else (Color("1f9d55") if v == bad else Color("e02d3c"))
        var d := f.duplicate()
        d.merge({"title": "%s REVIEW  ·  LBW" % String(teams[side]["name"]).to_upper(), "note": "LBW BALL TRACKING", "diagram": "track",
            "lines": ["FRONT FOOT: FAIR DELIVERY", "ULTRA EDGE: NO BAT OR GLOVE"], "reviews": _reviews_left(side),
            "rows": [["PITCHING", f["pitching"], Color("e02d3c") if f["pitching"] == "OUTSIDE LEG" else Color("1f9d55")],
                ["IMPACT", f["impact"], colour.call(f["impact"], "OUTSIDE LEG") if f["impact"] != "IN LINE" else Color("1f9d55")],
                ["HITTING WICKETS", f["wickets"], colour.call(f["wickets"], "MISSING")]],
            "decision": "OUT" if out else "NOT OUT",
            "result": ("OVERTURNED: " if overturn else ("UMPIRE'S CALL: " if marginal else "DECISION STANDS: ")) + ("OUT" if out else "NOT OUT")}, true)
        await _third_umpire(d)
    reviewing = false
    if out:
        skip_replay = reviewed
        _wicket("lbw")
        skip_replay = false
    else:
        _after_pad_not_out(given and reviewed, bool(f["played"]))


## The ball came off the body and it is not out. Leg byes need a shot, or a try to get out of the way.
func _after_pad_not_out(overturned: bool, played: bool) -> void:
    if no_ball:
        _finish_ball({"runs": 0, "noball": true, "text": "NO BALL - hit the pad", "legal": false})
    elif overturned:
        _finish_ball({"runs": 0, "text": "NOT OUT after review", "legal": true})
    elif not (played or y_at_bat > 0.9):
        _clip(ump_a, ["umpire_signal_dead_ball"], false)
        _finish_ball({"runs": 0, "text": "Hit the pad with no shot played - no leg byes", "legal": true})
    elif randf() < 0.4:
        _finish_ball({"runs": 1, "bye": true, "text": "Off the pad - 1 leg bye", "leg": true, "legal": true, "no_anim": false})
    else:
        _finish_ball({"runs": 0, "text": "Off the pad - dot ball", "legal": true})


## The keeper and bowler go up for a nick that was not there. The bat never touched it, so the edge
## meter will be flat; the umpire sometimes gets it wrong.
func _caught_behind_appeal() -> void:
    reviewing = true
    st = St.RESULT
    result_timer = 99.0
    var given: bool = randf() < 0.22
    _clip(keeper_a, ["keeper_appeal"], false)
    _clip(bowler_a, ["bowl_appeal"], false)
    Sfx.play("appeal_shout", -3.0)
    mui.set_msg("Appeal for caught behind! The umpire says %s" % ("OUT" if given else "NOT OUT"))
    if given:
        _clip(ump_a, ["umpire_signal_out_finger"], false)
    var side: String = bat_side if given else bowl_side
    var reviewed: bool = await _wants_review(side, given, "OUT" if given else "NOT OUT")
    var out: bool = given
    if reviewed:
        out = false
        if not given:
            inn["reviews"][side] = _reviews_left(side) - 1
        await _third_umpire({"title": "%s REVIEW  ·  CAUGHT BEHIND" % String(teams[side]["name"]).to_upper(), "note": "CAUGHT BEHIND CHECK",
            "diagram": "edge", "spike": false, "lines": ["FRONT FOOT: FAIR DELIVERY"], "reviews": _reviews_left(side),
            "rows": [["ULTRA EDGE", "NO SPIKE", Color("1f9d55")], ["BAT OR GLOVE", "NOT TOUCHED", Color("1f9d55")]],
            "decision": "NOT OUT", "result": "OVERTURNED: NOT OUT" if given else "DECISION STANDS: NOT OUT"})
    reviewing = false
    if out:
        _wicket("caught", _keeper_name())
    else:
        _finish_ball({"runs": 0, "text": "NOT OUT" if reviewed else "Dot ball - not out", "legal": true})


## Run outs and stumpings: the on-field umpire refers them, and the third umpire looks square-on.
func _refer_crease(kind: String, gap: float, bat_end: bool) -> void:
    reviewing = true
    st = St.RESULT
    result_timer = 99.0
    var out: bool = gap >= 0.0
    mui.set_msg("HOWZAT! The umpire asks the third umpire")
    var what: String = "BAT / FOOT"
    await _third_umpire({"bowl_end": not bat_end,
        "title": "UMPIRE REVIEW  ·  %s" % kind.to_upper(), "note": "%s CHECK" % kind.to_upper(), "diagram": "crease", "gap": gap,
        "lines": ["FRONT FOOT: FAIR DELIVERY"] if kind == "stumping" else [],
        "rows": [["WICKET BROKEN", "BAILS OFF", Color("e02d3c")], [what + " AT THE LINE", "SHORT" if out else "GROUNDED BEHIND", Color("e02d3c") if out else Color("1f9d55")]],
        "decision": "OUT" if out else "NOT OUT"})
    reviewing = false


func shot_used() -> bool:
    return false


## Called when a replay has finished: show the crowd and the batter after a boundary, as TV does.
func after_replay(kind: String) -> void:
    if st != St.RESULT:
        return
    if kind != "four" and kind != "six":
        # a wicket: go straight from the replay to the walk off
        if bool(result_data.get("wicket", false)):
            result_timer = minf(result_timer, 0.2)
        return
    if tv == null:
        return
    mui.set_msg("")
    mui.hide_six()
    var out_dir := Vector3(ball.p.x, 0.0, ball.p.z).normalized() if ball != null else Vector3(1, 0, 0)
    var ss: Dictionary = inn["stats"][int(inn["striker"])]
    var order: Array = teams[bat_side]["order"]
    _tv_play([
        tv.wide(out_dir * 40.0 + Vector3(0, 3.0, 0), out_dir * 72.0 + Vector3(0, 6.0, 0), 42.0, 1.3),
        tv.close(batter_a, 5.0, 1.7, 0.9, 26.0, 1.6, {"title": order[int(inn["striker"])]["name"], "sub": "%d (%d)   4s %d   6s %d" % [int(ss["runs"]), int(ss["balls"]), int(ss["fours"]), int(ss["sixes"])]}),
    ])
    result_timer = maxf(result_timer, 2.9)


func _tv_play(shots: Array) -> void:
    mui.show_bowl_panel(false)
    mui.show_bat_controls(false, false)
    mui.set_hint("")
    tv.play(shots)


## The viewer tapped through a cutaway: don't make them wait out the walk either.
func _tv_skipped() -> void:
    if not walk_anim.is_empty():
        walk_anim["t"] = float(walk_anim["dur"])
    elif st == St.RESULT:
        result_timer = minf(result_timer, 0.4)


func _result_step(delta: float) -> void:
    if miss_roll:
        _sub_step_ball(delta)
        if Vector2(ball.p.x, ball.p.z).length() >= BOUNDARY or Vector2(ball.v.x, ball.v.z).length() < 0.6:
            miss_roll = false
            ball_node.visible = false
            ball_shadow.visible = false
    if not throw_anim.is_empty():
        throw_anim["t"] = float(throw_anim["t"]) + delta
        var f: float = clampf(float(throw_anim["t"]) / float(throw_anim["dur"]), 0.0, 1.0)
        var from: Vector3 = throw_anim["from"]
        var to: Vector3 = _end_pos(String(throw_anim["end"]))
        var col: Node3D = throw_anim["collector"]
        var stumps_z: float = to.z
        if throw_anim.has("relay"):
            to = throw_anim["relay_at"]
            var rm: Node3D = throw_anim["relay"]
            var spot := Vector3(to.x, 0.0, to.z)
            if rm.position.distance_to(spot) > 0.3:
                rm.face_dir(spot - rm.position)
                rm.position = rm.position.move_toward(spot, 7.5 * delta)
                if rm.clip_name != "general_sprint":
                    _clip(rm, ["general_sprint", "field_run_chase"], true, 1.0, 0.0, 0.1)
        # the man taking the throw runs up to the stumps while the ball is being gathered
        var at := Vector3(0.45, 0.0, stumps_z + 0.25 * signf(stumps_z))
        if col.position.distance_to(at) > 0.25:
            col.face_dir(at - col.position)
            col.position = col.position.move_toward(at, 7.0 * delta)
            if col.clip_name != "general_sprint":
                _clip(col, ["general_sprint", "field_run_chase"], true, 1.0, 0.0, 0.1)
        elif col.clip_name == "general_sprint":
            col.face_dir(Vector3(-0.3, 0.0, -signf(stumps_z)))
            _clip(col, ["field_ready_stance", "general_idle"], true, 1.0, 0.0, 0.15)
        if not bool(throw_anim.get("thrown", false)) and float(throw_anim["t"]) >= 0.0:
            throw_anim["thrown"] = true
            var tf: Node3D = throw_anim.get("fielder")
            if tf != null:
                var td: float = Vector2(tf.position.x - to.x, tf.position.z - to.z).length()
                var tcl: Array = ["field_throw_flat_hard"]
                if tf == keeper_a:
                    tcl = ["keeper_throw_to_bowler"] if String(throw_anim.get("end", "k")) == "b" else []
                elif tf == bowler_a:
                    tcl = ["bowl_run_out_underarm_throw", "field_throw_underarm_quick"]
                elif td > 45.0:
                    tcl = ["field_relay_throw", "field_throw_overarm"]
                elif td > 30.0:
                    tcl = ["field_throw_overarm"]
                elif td < 12.0:
                    tcl = ["field_throw_underarm_quick", "field_throw_flat_hard"]
                if not tcl.is_empty():
                    _clip(tf, tcl, false, 1.1, 0.0, 0.05)
        # until he has gathered it the ball stays in the fielder's hands
        ball_node.visible = float(throw_anim["t"]) >= 0.0
        ball_node.position = from.lerp(to, f) + Vector3(0.0, sin(f * PI) * 2.0, 0.0)
        ball_shadow.visible = false
        if f >= 1.0 and throw_anim.has("relay"):
            var r: Node3D = throw_anim["relay"]
            _clip(r, ["field_catch_waist"], false, 1.0, 0.0, 0.08)
            r.face_dir(Vector3(-to.x, 0.0, stumps_z - to.z))
            throw_anim = {"from": to, "t": -0.4, "dur": throw_anim["dur2"], "fielder": r, "end": throw_anim["end"], "collector": col}
            ball_node.position = to
        elif f >= 1.0:
            _clip(col, ["keeper_take_ball_chest" if col == keeper_a else "field_catch_waist"], false, 1.0, 0.0, 0.08)
            throw_anim = {}
            ball_node.position = to
            ball_node.visible = not run_ph.is_empty()
    if not run_ph.is_empty():
        _run_phase_step(delta)
        return
    if catcher_cele != null and catcher_cele_t > 0.0:
        catcher_cele_t -= delta
        if catcher_cele_t <= 0.0:
            _clip(catcher_cele, ["field_celebrate_catch", "general_celebrate_arms_up"], false, 1.0, 0.0, 0.15)
            catcher_cele = null
    if not run_anim.is_empty():
        run_anim["t"] = float(run_anim["t"]) + delta
        var rt: float = float(run_anim["t"])
        var n: int = int(run_anim["runs"])
        var seg: float = clampf(rt / RUN_LEG, 0.0, float(n))
        var leg: int = mini(int(seg), n - 1)
        var fr: float = seg - float(leg)
        var za: float = 9.35
        var zb: float = -8.6
        var goes_back: bool = (leg % 2) == 0
        var zs: float = lerpf(za, zb, fr) if goes_back else lerpf(zb, za, fr)
        var zn: float = lerpf(zb, za, fr) if goes_back else lerpf(za, zb, fr)
        if rt >= float(n) * RUN_LEG:
            if batter_a.clip_name != "general_idle":
                _clip(batter_a, ["general_idle"], true, 1.0, 0.0, 0.25)
                _clip(nonstriker_a, ["general_idle"], true, 1.0, 0.0, 0.25)
            zs = zb if n % 2 == 1 else za
            zn = za if n % 2 == 1 else zb
        batter_a.position.z = zs
        nonstriker_a.position.z = zn
        var fd: float = -1.0 if goes_back else 1.0
        if rt < float(n) * RUN_LEG:
            batter_a.face_dir(Vector3(0.0, 0.0, fd))
            nonstriker_a.face_dir(Vector3(0.0, 0.0, -fd))
    if not walk_anim.is_empty():
        _walk_step(delta)
        return
    if celebrate_clip != "":
        var cc: String = celebrate_clip
        celebrate_clip = ""
        batter_a.position.z = clampf(batter_a.position.z, -9.0, 9.35)
        if _clip(batter_a, [cc, "general_bat_raise_fifty_hundred", "general_celebrate_arms_up"], false, 1.0, 0.0, 0.15):
            result_timer = maxf(result_timer, 2.8)
            mui.set_msg("CENTURY!" if cc == "general_helmet_off_salute" else "FIFTY!")
            if tv != null:
                var ms: Dictionary = inn["stats"][int(inn["striker"])]
                _tv_play([tv.close(batter_a, 4.6, 1.7, 1.0, 28.0, 2.8, {"title": teams[bat_side]["order"][int(inn["striker"])]["name"], "sub": "%d off %d balls" % [int(ms["runs"]), int(ms["balls"])]})])
    result_timer -= delta
    if result_timer <= 0.0:
        _after_ball()


func _after_ball() -> void:
    if ball_settled:
        return
    ball_settled = true
    run_anim = {}
    var r: Dictionary = result_data
    var runs: int = int(r.get("runs", 0))
    var legal: bool = bool(r.get("legal", true))
    var is_w: bool = bool(r.get("wicket", false))
    _update_hud()
    # reset visuals
    ball_node.visible = false
    ball_shadow.visible = false
    for t in trail:
        t.visible = false
    chaser = null
    second_chaser = null
    mui.set_msg("")
    var order: Array = teams[bat_side]["order"]
    if is_w:
        _handle_wicket()
        return
    # strike change on odd runs
    if runs % 2 == 1:
        _swap_strike()
    else:
        _fix_positions()
    _check_end_conditions()


func _swap_strike() -> void:
    var tmp: int = int(inn["striker"])
    inn["striker"] = int(inn["non"])
    inn["non"] = tmp
    _fix_positions()


func _fix_positions() -> void:
    run_anim = {}
    _put_batter()
    _put_nonstriker(rel_x)
    nonstriker_a.rate = 0.1


func _handle_wicket() -> void:
    _walk_finish()
    if cfg.get("nets", false):
        # practice: the same batter carries on
        var s: Dictionary = inn["stats"][int(inn["striker"])]
        s["out"] = ""
        s["in"] = true
        _fix_positions()
        _check_end_conditions()
        return
    if int(inn["wkts"]) >= 10:
        _innings_end()
        return
    var order: Array = teams[bat_side]["order"]
    var out_i: int = int(result_data.get("out_i", inn["striker"]))
    var survivor: int = int(inn["non"]) if out_i == int(inn["striker"]) else int(inn["striker"])
    # the new batter takes the end where the wicket went down
    var to_strike: bool = bool(result_data.get("striker_end", true))
    var out_a = _actor_of(bat_side, order[out_i])
    var nxt: int = int(inn["next"])
    inn["next"] = nxt + 1
    if nxt >= 11:
        _innings_end()
        return
    inn["striker"] = nxt if to_strike else survivor
    inn["non"] = survivor if to_strike else nxt
    inn["stats"][nxt]["in"] = true
    var new_a = _actor_of(bat_side, order[nxt])
    # the dismissed batter walks off while the next one walks in, both facing where they are going
    var from: Vector3 = Vector3(out_a.position.x, 0.0, out_a.position.z)
    var off_dir: Vector3 = Vector3(-1.0, 0.0, -0.3).normalized()
    out_a.rate = 0.0
    _clip(out_a, ["general_walk_off_dejected", "general_walk"], true, 1.5, 0.0, 0.3)
    out_a.face_dir(off_dir)
    new_a.remove_gear()
    _bat_gear(new_a)
    new_a.rate = 0.0
    var to := Vector3(-0.5 * (-1.0 if order[nxt]["left"] else 1.0), 0.0, 9.35) if to_strike else Vector3(1.9, 0.0, -8.5)
    if to_strike:
        _put_nonstriker(rel_x)
    else:
        _put_batter()
    var start := Vector3(-9.0, 0.0, 6.0)
    _place(new_a, start, to - start)
    _clip(new_a, ["general_walk"], true, 1.6)
    walk_anim = {"t": 0.0, "dur": 7.0, "out": out_a, "new": new_a, "out_from": from, "out_to": from + off_dir * 6.3,
        "new_from": start, "new_to": to}
    mui.set_msg("")
    _update_hud()
    if tv != null:
        var st_o: Dictionary = inn["stats"][out_i]
        var balls: int = int(st_o["balls"])
        var fig: String = "%d (%d)   4s %d   6s %d   SR %.1f" % [int(st_o["runs"]), balls, int(st_o["fours"]), int(st_o["sixes"]), int(st_o["runs"]) * 100.0 / balls if balls > 0 else 0.0]
        var mid := Vector3(0.0, 0.0, 2.0)
        _tv_play([
            tv.close(out_a, 6.0, 1.6, 1.4, 28.0, 2.9, {"title": order[out_i]["name"], "sub": String(result_data.get("out_text", "")), "line": fig}),
            tv.wide(Vector3(19.0, 7.0, -16.0), mid, 40.0, 1.6, {"title": "%s %d/%d" % [inn["code"], int(inn["runs"]), int(inn["wkts"])], "sub": "%s overs" % _overs_text(int(inn["balls"]))}),
            tv.close(new_a, 6.0, 1.6, -1.4, 28.0, 2.5, {"title": order[nxt]["name"], "sub": "New batter - %s handed" % ("left" if order[nxt]["left"] else "right")}),
        ])


func _walk_step(delta: float) -> void:
    walk_anim["t"] = float(walk_anim["t"]) + delta
    var f: float = clampf(float(walk_anim["t"]) / float(walk_anim["dur"]), 0.0, 1.0)
    var o: Node3D = walk_anim["out"]
    var n: Node3D = walk_anim["new"]
    var ofr: Vector3 = walk_anim["out_from"]
    var oto: Vector3 = walk_anim["out_to"]
    var nfr: Vector3 = walk_anim["new_from"]
    var nto: Vector3 = walk_anim["new_to"]
    o.position = ofr.lerp(oto, f)
    n.position = nfr.lerp(nto, f)
    n.face_dir((nto - nfr).normalized())
    if f >= 1.0:
        _walk_finish()
        _check_end_conditions()


func _walk_finish() -> void:
    if walk_anim.is_empty():
        return
    var o: Node3D = walk_anim["out"]
    o.visible = false
    walk_anim = {}
    mui.set_msg("")
    # the batter who was next (ready spot) is now in: the new "next" batter steps to the ready spot
    _refresh_pavilion()
    _put_batter()
    _fix_positions()


func _refresh_pavilion() -> void:
    var order: Array = teams[bat_side]["order"]
    var nx: int = int(inn["next"])
    if nx < 11:
        var a = _actor_of(bat_side, order[nx])
        a.remove_gear()
        _bat_gear(a)
        a.visible = false


func _check_end_conditions() -> void:
    var balls: int = int(inn["balls"])
    var over_done: bool = int(inn["legal_in_over"]) >= 6
    if inn_no == 2 and int(inn["runs"]) >= int(inn["target"]):
        _innings_end()
        return
    if (int(inn["wkts"]) >= 10 and not cfg.get("nets", false)) or balls >= total_overs * 6:
        _innings_end()
        return
    var limit: int = int(cfg.get("nets_balls", 0))
    if cfg.get("nets", false) and limit > 0 and balls >= limit:
        st = St.BREAK
        mui.ask("nets_done", "Practice done", "%d runs from %d balls" % [int(inn["runs"]), balls], ["Go again", "Main menu"], 60.0)
        return
    if over_done:
        _over_complete()
        return
    _next_ball_ready()


func _over_complete() -> void:
    var runs: int = int(inn["over_runs"])
    var bs: Dictionary = inn["bstats"][cur_bowler["name"]]
    if runs == 0:
        bs["m"] = int(bs["m"]) + 1
    var over_balls: String = "  ".join(PackedStringArray(inn["over_log"]))
    inn["legal_in_over"] = 0
    inn["over_runs"] = 0
    inn["over_log"] = []
    Sfx.play("umpire_whistle_over", -4.0)
    _clip(ump_a, ["umpire_signal_over"], false)
    _clip(ump_b, ["umpire_count_balls"], false)
    _swap_strike()
    if tv != null:
        _tv_play([tv.wide(Vector3(-30.0, 20.0, -38.0), Vector3(0.0, 0.0, 2.0), 46.0, 2.8, {"title": "END OF OVER %d   %s %d/%d" % [int(inn["balls"]) / 6, inn["code"], int(inn["runs"]), int(inn["wkts"])],
            "sub": "%d run%s:  %s" % [runs, "" if runs == 1 else "s", over_balls], "line": "%s  %d-%d  (%s ov)" % [cur_bowler["name"], int(bs["w"]), int(bs["r"]), _overs_text(int(bs["b"]))]}),
            tv.close(batter_a, 5.0, 1.7, 0.9, 27.0, 2.0, {"title": teams[bat_side]["order"][int(inn["striker"])]["name"], "sub": "%d (%d) on strike" % [int(inn["stats"][int(inn["striker"])]["runs"]), int(inn["stats"][int(inn["striker"])]["balls"])]}),
            tv.close(bowler_a, 5.5, 1.6, -1.2, 29.0, 1.8, {"title": cur_bowler["name"], "sub": "%d-%d in %s overs" % [int(bs["w"]), int(bs["r"]), _overs_text(int(bs["b"]))]})])
        # a tap skips the cutaways, so do not keep him waiting after that
        var waited: float = 0.0
        while waited < 6.6 and (waited < 0.4 or (tv.active and tv.enabled)):
            await get_tree().create_timer(0.1, false).timeout
            waited += 0.1
    else:
        mui.set_msg("End of over %d" % (int(inn["balls"]) / 6), "%s %d/%d" % [inn["code"], int(inn["runs"]), int(inn["wkts"])])
        await get_tree().create_timer(1.6, false).timeout
    mui.set_msg("")
    _choose_bowler()


func _innings_end() -> void:
    st = St.BREAK
    _clip(ump_b, ["umpire_walk"], true)
    ball_node.visible = false
    mui.show_bowl_panel(false)
    marker.visible = false
    line_node.visible = false
    _update_hud()
    innings_done.append(inn.duplicate(true))
    var summary: String = "%s: %d/%d in %s overs" % [inn["team"], int(inn["runs"]), int(inn["wkts"]), _overs_text(int(inn["balls"]))]
    if inn_no == 1:
        break_text = "%s\n\n%s need %d runs to win." % [summary, teams[bowl_side]["name"], int(inn["runs"]) + 1]
        _save_match("break")
        _ask_break()
    else:
        _match_over()


func _match_over() -> void:
    st = St.DONE
    _clear_save()
    var a: Dictionary = innings_done[0]
    var b: Dictionary = innings_done[1]
    var txt: String = ""
    if int(b["runs"]) > int(a["runs"]):
        var wl: int = 10 - int(b["wkts"])
        var bl: int = total_overs * 6 - int(b["balls"])
        txt = "%s won by %d wicket%s (%d balls left)" % [b["team"], wl, "" if wl == 1 else "s", bl]
    elif int(b["runs"]) < int(a["runs"]):
        var m: int = int(a["runs"]) - int(b["runs"])
        txt = "%s won by %d run%s" % [a["team"], m, "" if m == 1 else "s"]
    else:
        txt = "The match is tied!"
    result_text = txt
    if cfg.has("tour"):
        var full: int = total_overs * 6
        var ia: int = int(teams[a["side"]]["idx"])
        var ib: int = int(teams[b["side"]]["idx"])
        if Tour.record(cfg["tour"], ia, int(a["runs"]), full if int(a["wkts"]) >= 10 else int(a["balls"]), ib, int(b["runs"]), full if int(b["wkts"]) >= 10 else int(b["balls"])):
            _award("champion")
    var user_name: String = teams["user"]["name"]
    var head: String = "You won!" if txt.begins_with(user_name) else ("Match tied" if txt.begins_with("The match") else "You lost")
    Sfx.play("win_jingle" if head == "You won!" else "lose_jingle")
    if head == "You won!":
        _award("win")
    mui.set_msg("")
    done_head = head
    done_body = "%s\n%s %d/%d (%s)\n%s %d/%d (%s)" % [txt, a["team"], int(a["runs"]), int(a["wkts"]), _overs_text(int(a["balls"])), b["team"], int(b["runs"]), int(b["wkts"]), _overs_text(int(b["balls"]))]
    _ask_done()


# ================================================================== answers & pause

func _on_answered(tag: String, idx: int) -> void:
    if tag == "toss_flip":
        toss_state["call_heads"] = randf() < 0.5
        mui.set_msg("%s calls %s" % [teams["opp"]["name"], "heads" if toss_state["call_heads"] else "tails"])
        _flip_coin()
    elif tag == "toss_call":
        toss_state["call_heads"] = idx == 0
        mui.set_msg("You called %s" % ("heads" if idx == 0 else "tails"))
        _flip_coin()
    elif tag == "toss_choice":
        _after_toss(idx == 0)
    elif tag == "toss_info":
        var c: String = String(toss_state["ai_choice"])
        _after_toss(c == "bowl")
    elif tag == "bowler":
        var lst: Array = toss_state["bowler_list"]
        _set_bowler(lst[idx])
    elif tag == "break":
        if idx == 0:
            _start_innings()
        else:
            _open_scorecard(_ask_break)
    elif tag == "nets_done":
        if idx == 0:
            inn["balls"] = 0
            inn["runs"] = 0
            inn["wkts"] = 0
            inn["extras"] = 0
            inn["legal_in_over"] = 0
            inn["over_runs"] = 0
            inn["over_log"] = []
            _update_hud()
            _choose_bowler()
        else:
            exit_to_menu.emit()
    elif tag == "done":
        if idx == 0:
            _open_scorecard(_ask_done)
        else:
            exit_to_menu.emit()
    elif tag == "pause":
        if idx == 0:
            get_tree().paused = false
        elif idx == 1:
            _open_scorecard(_show_pause)
        elif idx == 2:
            settings_requested.emit()
        else:
            get_tree().paused = false
            exit_to_menu.emit()


func _on_pause() -> void:
    if st == St.LOADING or st == St.DONE:
        return
    get_tree().paused = true
    _show_pause()


func _show_pause() -> void:
    mui.ask("pause", "Paused", "%s %d/%d" % [inn.get("code", ""), int(inn.get("runs", 0)), int(inn.get("wkts", 0))], ["Resume", "Scorecard", "Settings", "Quit match"], 40.0)


func resume_from_settings() -> void:
    _show_pause()


func _ask_break() -> void:
    mui.ask("break", "Innings break", break_text, ["Start the second innings", "View scorecard"], 120.0)


var presented: bool = false
var ceremony: Node3D = null


## The presentation on the field, then the result screen.
func _present() -> void:
    presented = true
    var best: Dictionary = SummaryS.best_player(_scorecard_data(), result_text)
    var win_side: String = ""
    for side in ["user", "opp"]:
        if result_text.begins_with(String(teams[side]["name"]) + " won"):
            win_side = side
    var star_side: String = win_side
    for side in ["user", "opp"]:
        if not best.is_empty() and String(teams[side]["name"]) == String(best["team"]):
            star_side = side
    if best.is_empty() or star_side == "" or not teams[star_side]["actors"].has(String(best["full"])):
        _ask_done()
        return
    var first: String = win_side if win_side != "" else star_side
    var second: String = "opp" if first == "user" else "user"
    mui.visible = false
    if radar != null:
        radar.visible = false
    for a in all_actors:
        a.visible = false
    var winners: Array = []
    for p in teams[first]["order"]:
        winners.append(_actor_of(first, p))
    var line: String = "  ·  ".join(PackedStringArray([best["bat"], best["bowl"]].filter(func(t): return t != "")))
    var losers: Array = []
    for pl in teams[second]["order"]:
        losers.append(_actor_of(second, pl))
    # the match awards: most runs and most wickets
    var top_bat: Dictionary = {}
    var top_bowl: Dictionary = {}
    var card: Array = _scorecard_data()
    for i in card.size():
        for b in card[i]["batters"]:
            if top_bat.is_empty() or int(b["r"]) > int(top_bat["r"]):
                top_bat = {"r": b["r"], "name": SummaryS._plain(String(b["name"])), "team": card[i]["team"], "line": "%d off %d balls" % [int(b["r"]), int(b["b"])]}
        for w in card[i]["bowlers"]:
            if card.size() > 1 and (top_bowl.is_empty() or int(w["w"]) * 1000 - int(w["r"]) > int(top_bowl["w"]) * 1000 - int(top_bowl["r"])):
                top_bowl = {"w": w["w"], "r": w["r"], "name": SummaryS._plain(String(w["name"])), "team": card[1 - i]["team"], "line": "%d for %d" % [int(w["w"]), int(w["r"])]}
    var awards: Array = []
    for pair in [["BEST BATTER", top_bat], ["BEST BOWLER", top_bowl]]:
        var d: Dictionary = pair[1]
        if d.is_empty():
            continue
        for side in ["user", "opp"]:
            if String(teams[side]["name"]) == String(d["team"]):
                awards.append({"title": pair[0], "name": d["name"], "line": d["line"], "actor": teams[side]["actors"].get(String(d["name"]))})
    var first_batted: bool = String(card[0]["team"]) == String(teams[first]["name"])
    var win_quote: String = "\"We put the runs on the board and the bowlers defended them.\"" if first_batted else "\"We knew the target and we paced the chase.\""
    var lose_quote: String = "\"We could not defend it. Credit to them.\"" if not first_batted else "\"We were short with the bat. Credit to them.\""
    if win_side == "":
        win_quote = "\"A tie. Nobody deserved to lose that one.\""
        lose_quote = "\"Right down to the last ball. What a game.\""
    ceremony = preload("res://ceremony.gd").new()
    add_child(ceremony)
    ceremony.done.connect(func() -> void:
        ceremony.queue_free()
        ceremony = null
        for a in all_actors:
            a.visible = false
        cam.current = true
        mui.visible = true
        _ask_done())
    ceremony.start(self, {"winners": winners, "losers": losers, "awards": awards, "win_quote": win_quote, "lose_quote": lose_quote, "captain_w": _actor_of(first, _captain(first)), "captain_l": _actor_of(second, _captain(second)),
        "star": teams[star_side]["actors"][String(best["full"])], "star_name": String(best["full"]), "star_line": line, "result": result_text,
        "winner_name": String(teams[first]["name"]), "loser_name": String(teams[second]["name"]), "presenter": referee,
        "final": cfg.has("tour") and int(cfg["tour"].get("round", 0)) < 0 and win_side != ""})


func _ask_done() -> void:
    if ceremony != null:
        return
    if bp_view != null and is_instance_valid(bp_view):
        bp_view.queue_free()
        bp_view = null
    if not presented and not cfg.get("nets", false) and not "autofull" in OS.get_cmdline_user_args():
        _present()
        return
    mui.hide_board()
    if sum_view != null:
        sum_view.queue_free()
    sum_view = SummaryS.new()
    sum_view.theme = UI.make_theme()
    sum_view.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(sum_view)
    var logos: Array = [Assets.logo(String(teams[innings_done[0]["side"]]["id"])), Assets.logo(String(teams[innings_done[1]["side"]]["id"]))]
    sum_view.build(_scorecard_data(), result_text, logos)
    sum_view.scorecard_pressed.connect(_summary_scorecard)
    sum_view.menu_pressed.connect(_summary_menu)


func _summary_scorecard() -> void:
    if sum_view != null:
        sum_view.queue_free()
        sum_view = null
    _open_scorecard(_ask_done)


func _summary_menu() -> void:
    if sum_view != null:
        sum_view.queue_free()
        sum_view = null
    exit_to_menu.emit()


func _open_scorecard(back: Callable) -> void:
    if sc_view != null:
        sc_view.queue_free()
    sc_view = ScorecardS.new()
    sc_view.theme = UI.make_theme()
    sc_view.process_mode = Node.PROCESS_MODE_ALWAYS
    layer.add_child(sc_view)
    sc_view.build(_scorecard_data(), result_text)
    sc_view.closed.connect(_close_scorecard.bind(back))


func _close_scorecard(back: Callable) -> void:
    if sc_view != null:
        sc_view.queue_free()
        sc_view = null
    back.call()


func _scorecard_data() -> Array:
    var out: Array = []
    var list: Array = innings_done.duplicate()
    if not inn.is_empty() and (innings_done.is_empty() or innings_done[innings_done.size() - 1]["side"] != inn["side"] or int(innings_done[innings_done.size() - 1]["balls"]) != int(inn["balls"])):
        list.append(inn)
    for iv in list:
        var order: Array = teams[iv["side"]]["order"]
        var batters: Array = []
        var dnb: Array = []
        for i in 11:
            var s: Dictionary = iv["stats"][i]
            var nm: String = String(order[i]["name"])
            if bool(order[i]["captain"]):
                nm += " (c)"
            if String(order[i]["role"]) == "wk":
                nm += " †"
            if not bool(s["in"]) and String(s["out"]) == "":
                dnb.append(String(order[i]["name"]))
                continue
            var how: String = String(s["out"]) if String(s["out"]) != "" else "not out"
            var sr: String = "0.0"
            if int(s["balls"]) > 0:
                sr = "%.1f" % (float(s["runs"]) * 100.0 / float(s["balls"]))
            batters.append({"name": nm, "how": how, "r": s["runs"], "b": s["balls"], "f": s["fours"], "s": s["sixes"], "sr": sr})
        var bowlers: Array = []
        for k in iv["bstats"].keys():
            var b: Dictionary = iv["bstats"][k]
            var eco: String = "0.00"
            if int(b["b"]) > 0:
                eco = "%.2f" % (float(b["r"]) * 6.0 / float(b["b"]))
            bowlers.append({"name": String(k), "o": _overs_text(int(b["b"])), "m": b["m"], "r": b["r"], "w": b["w"], "eco": eco,
                "d": int(b.get("d", 0)), "wd": int(b.get("wd", 0)), "nb": int(b.get("nb", 0))})
        out.append({"title": "%s %d/%d" % [iv["code"], int(iv["runs"]), int(iv["wkts"])], "team": iv["team"], "runs": iv["runs"], "wkts": iv["wkts"],
            "overs": _overs_text(int(iv["balls"])), "extras": iv["extras"], "batters": batters, "dnb": ", ".join(PackedStringArray(dnb)),
            "bowlers": bowlers, "fow": ", ".join(PackedStringArray(iv["fow"]))})
    return out


func _scorecard_text() -> String:
    var lines: Array = []
    var list: Array = innings_done.duplicate()
    if not inn.is_empty() and (innings_done.is_empty() or innings_done[innings_done.size() - 1]["side"] != inn["side"] or int(innings_done[innings_done.size() - 1]["balls"]) != int(inn["balls"])):
        list.append(inn)
    for iv in list:
        lines.append("=== %s  %d/%d  (%s overs) ===" % [iv["team"], int(iv["runs"]), int(iv["wkts"]), _overs_text(int(iv["balls"]))])
        var order: Array = teams[iv["side"]]["order"]
        for i in 11:
            var s: Dictionary = iv["stats"][i]
            if not s["in"] and String(s["out"]) == "":
                continue
            var how: String = String(s["out"]) if String(s["out"]) != "" else "not out"
            lines.append("%s  %s   %d (%d)  4x%d  6x%d" % [order[i]["name"], how, int(s["runs"]), int(s["balls"]), int(s["fours"]), int(s["sixes"])])
        lines.append("Extras: %d" % int(iv["extras"]))
        var bside: String = "opp" if iv["side"] == "user" else "user"
        lines.append("Bowling (%s):" % teams[bside]["name"])
        for k in iv["bstats"].keys():
            var b: Dictionary = iv["bstats"][k]
            lines.append("%s  %s-%d-%d-%d" % [k, _overs_text(int(b["b"])), int(b["m"]), int(b["r"]), int(b["w"])])
        if iv["fow"].size() > 0:
            lines.append("Fall of wickets: " + ", ".join(PackedStringArray(iv["fow"])))
        lines.append("")
    return "\n".join(PackedStringArray(lines))


# ================================================================== HUD

func _short(nm: String) -> String:
    var parts: PackedStringArray = nm.split(" ")
    return parts[parts.size() - 1].to_upper()


func _update_hud() -> void:
    if inn.is_empty():
        return
    var bt: Dictionary = teams[bat_side]
    var order: Array = bt["order"]
    var d: Dictionary = {}
    d["logo"] = Assets.logo(String(bt["id"]))
    var ot: Dictionary = teams[bowl_side]
    d["opp_logo"] = Assets.logo(String(ot["id"]))
    d["code"] = bt["code"]
    d["team_name"] = bt["name"]
    d["bowl_name"] = ot["name"]
    d["user_bowls"] = bowl_side == "user"
    d["opp_code"] = ot["code"]
    d["runs"] = int(inn["runs"])
    d["wkts"] = int(inn["wkts"])
    var balls: int = int(inn["balls"])
    d["overs"] = _overs_text(balls)
    d["balls"] = balls
    d["target"] = int(inn["target"]) if inn_no == 2 else 0
    d["left"] = total_overs * 6 - balls
    var ia: int = mini(int(inn["striker"]), int(inn["non"]))
    var ib: int = maxi(int(inn["striker"]), int(inn["non"]))
    var lst: Array = []
    for k in [ia, ib]:
        var s: Dictionary = inn["stats"][k]
        var star: String = "> " if k == int(inn["striker"]) else "  "
        lst.append([star + _short(String(order[k]["name"])), int(s["runs"]), int(s["balls"])])
    if lst.size() == 2 and String(order[ia]["name"]).split(" ")[-1] == String(order[ib]["name"]).split(" ")[-1]:
        # two batters share a surname: show the first initial so the names never look swapped
        for q in 2:
            var kk: int = ia if q == 0 else ib
            var cur: String = String(lst[q][0])
            lst[q][0] = cur.substr(0, 2) + String(order[kk]["name"]).substr(0, 1).to_upper() + ". " + cur.substr(2)
    d["bats_list"] = lst
    if not cur_bowler.is_empty() and inn["bstats"].has(cur_bowler["name"]):
        var b: Dictionary = inn["bstats"][cur_bowler["name"]]
        d["bowler"] = _short(String(cur_bowler["name"]))
        d["fig"] = "%d-%d  %s" % [int(b["w"]), int(b["r"]), _overs_text(int(b["b"]))]
        d["over_log"] = inn["over_log"].duplicate()
    else:
        d["bowler"] = ""
        d["fig"] = ""
        d["over_log"] = []
    if inn_no == 2:
        var need: int = int(inn["target"]) - int(inn["runs"])
        var left: int = total_overs * 6 - balls
        d["chase"] = "Need %d runs from %d balls" % [maxi(need, 0), left]
    else:
        d["chase"] = ""
    mui.set_scoreboard(d)
    if stad != null and stad.has_method("update_screens"):
        stad.update_screens(d)


func _monitor_fps(delta: float) -> void:
    pass
