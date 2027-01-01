extends Node3D
## The post-match presentation: stage and boards, presenter and captains, the Player of the Match
## collecting a cactus in a pot, and in a tournament final the winners lifting the cup.

signal done

const Gui := preload("res://gui.gd")

var g: Node                      # the match
var cam: Camera3D
var ui: CanvasLayer
var card: Control = null
var steps: Array = []
var step_i: int = -1
var t: float = 0.0
var walks: Array = []           # people on their way: {a, from, to, face, t, dur, after}
var data: Dictionary = {}
var carry: Node3D = null         # the trophy being held
var carry_by: Node3D = null
var cam_pos := Vector3.ZERO
var cam_at := Vector3.ZERO
var finished: bool = false

const SPOT := Vector3(0.0, 0.0, -24.0)    # where the stage stands, past the pitch


static func _mat(c: Color, rough: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = rough
    m.metallic = metal
    return m


static func _part(root: Node3D, mesh: Mesh, m: Material, at: Vector3) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = m
    mi.position = at
    root.add_child(mi)
    return mi


static func _box(root: Node3D, size: Vector3, c: Color, at: Vector3) -> MeshInstance3D:
    var b := BoxMesh.new()
    b.size = size
    return _part(root, b, _mat(c), at)


static func _cyl(root: Node3D, top: float, bottom: float, h: float, m: Material, at: Vector3) -> MeshInstance3D:
    var c := CylinderMesh.new()
    c.top_radius = top
    c.bottom_radius = bottom
    c.height = h
    c.radial_segments = 16
    return _part(root, c, m, at)


static func _cap(root: Node3D, r: float, h: float, m: Material, at: Vector3) -> MeshInstance3D:
    var c := CapsuleMesh.new()
    c.radius = r
    c.height = h
    c.radial_segments = 12
    return _part(root, c, m, at)


## The Player of the Match trophy: a cactus in a clay pot. The origin is the foot of the pot.
static func cactus() -> Node3D:
    var root := Node3D.new()
    var clay := _mat(Color(0.72, 0.34, 0.18), 0.85)
    var green := _mat(Color(0.20, 0.52, 0.22), 0.75)
    var spine := _mat(Color(0.95, 0.93, 0.8))
    _cyl(root, 0.088, 0.062, 0.12, clay, Vector3(0, 0.06, 0))
    _cyl(root, 0.099, 0.099, 0.028, clay, Vector3(0, 0.128, 0))
    _cyl(root, 0.084, 0.084, 0.006, _mat(Color(0.22, 0.14, 0.08), 1.0), Vector3(0, 0.143, 0))
    _cap(root, 0.045, 0.23, green, Vector3(0, 0.245, 0))
    for side in [-1.0, 1.0]:
        var y: float = 0.245 if side < 0.0 else 0.285
        _cap(root, 0.022, 0.085, green, Vector3(side * 0.052, y, 0)).rotation.z = PI * 0.5
        _cap(root, 0.022, 0.095, green, Vector3(side * 0.082, y + 0.032, 0))
    for i in 26:
        var a: float = i * 2.4
        var y2: float = 0.165 + 0.006 * i
        _cyl(root, 0.0, 0.0022, 0.012, spine, Vector3(sin(a) * 0.048, y2, cos(a) * 0.048)).rotation = Vector3(cos(a) * 1.57, 0.0, -sin(a) * 1.57)
    var flower := SphereMesh.new()
    flower.radius = 0.02
    flower.height = 0.028
    _part(root, flower, _mat(Color(0.95, 0.3, 0.55)), Vector3(0, 0.366, 0))
    return root


## The tournament winners' cup.
static func cup() -> Node3D:
    var root := Node3D.new()
    var gold := _mat(Color(0.98, 0.76, 0.22), 0.25, 0.85)
    _cyl(root, 0.085, 0.10, 0.05, _mat(Color(0.12, 0.08, 0.06)), Vector3(0, 0.025, 0))
    _cyl(root, 0.022, 0.05, 0.12, gold, Vector3(0, 0.11, 0))
    _cyl(root, 0.13, 0.045, 0.17, gold, Vector3(0, 0.255, 0))
    _cyl(root, 0.142, 0.132, 0.02, gold, Vector3(0, 0.348, 0))
    for side in [-1.0, 1.0]:
        var ring := TorusMesh.new()
        ring.inner_radius = 0.045
        ring.outer_radius = 0.06
        _part(root, ring, gold, Vector3(side * 0.13, 0.27, 0)).rotation.x = PI * 0.5
    return root


## The end of a match in broadcast order: the winning moment, handshakes, then the presentation with
## both captains, the match awards, the Player of the Match and (in a final) the cup.
## info: {winners: [actors], losers: [actors], captain_w, captain_l, star, star_name, star_line, result,
## winner_name, loser_name, final, presenter, win_quote, lose_quote, awards: [{title, name, line, actor}]}
func start(game: Node, info: Dictionary) -> void:
    g = game
    _build_stage()
    cam = Camera3D.new()
    cam.far = 420.0
    add_child(cam)
    cam.current = true
    ui = CanvasLayer.new()
    ui.layer = 30
    add_child(ui)
    data = info
    var presenter: Node3D = info["presenter"]
    var star: Node3D = info["star"]
    var capw: Node3D = info["captain_w"]
    var capl: Node3D = info["captain_l"]
    steps = [
        [4.2, Vector3(5.5, 2.4, 32.0), Vector3(0.0, 1.0, 24.0), String(info["winner_name"]), String(info["result"]), _winning_moment],
        [7.0, Vector3(8.5, 2.6, 27.0), Vector3(0.0, 0.9, 24.0), "HANDSHAKES", "The two sides meet in the middle", _handshakes],
        [3.0, Vector3(0.0, 2.6, 9.5), Vector3(0.0, 1.3, 0.0), "POST-MATCH PRESENTATION", String(info["result"]), _lineup],
        [4.2, Vector3(1.6, 1.7, 4.4), Vector3(0.2, 1.3, 0.2), "%s captain" % info["loser_name"], String(info["lose_quote"]),
            func() -> void: _come_up(capl, Vector3(0.45, 0.3, 0.1))],
        [4.2, Vector3(1.6, 1.7, 4.4), Vector3(0.2, 1.3, 0.2), "%s captain" % info["winner_name"], String(info["win_quote"]),
            func() -> void:
                _send_back(capl, Vector3(2.75, 0.0, 2.5))
                _come_up(capw, Vector3(0.45, 0.3, 0.1))],
    ]
    var last: Array = [capw]
    for aw in info.get("awards", []):
        if aw["actor"] == null or aw["actor"] == star:
            continue
        var who: Node3D = aw["actor"]
        steps.append([3.4, Vector3(1.5, 1.7, 4.6), Vector3(0.3, 1.3, 0.3), "%s: %s" % [aw["title"], aw["name"]], String(aw["line"]),
            func() -> void:
                _send_back(last[0], Vector3(-2.6, 0.0, 2.6))
                last[0] = who
                _come_up(who, Vector3(0.45, 0.3, 0.1))
                Sfx.play("crowd_clap_fifty", -4.0)])
    steps.append_array([
        [3.4, Vector3(1.4, 1.8, 5.2), Vector3(0.6, 1.1, 0.4), "PLAYER OF THE MATCH", String(info["star_name"]),
            func() -> void:
                if last[0] != star:
                    _send_back(last[0], Vector3(-2.6, 0.0, 2.6))
                _come_up(star, Vector3(0.45, 0.3, 0.1))],
        [2.6, Vector3(0.1, 1.55, 2.6), Vector3(-0.1, 1.45, 0.0), String(info["star_name"]), String(info["star_line"]),
            func() -> void: _give(cactus(), star, presenter)],
        [3.6, Vector3(1.15, 1.75, 2.5), Vector3(0.4, 1.65, 0.05), String(info["star_name"]), "Player of the Match trophy: a cactus in a pot",
            func() -> void: _raise(star)],
    ])
    if bool(info["final"]):
        steps.append([4.5, Vector3(0.0, 2.0, 6.0), Vector3(0.0, 1.5, 0.5), "CHAMPIONS", "%s win the FOX League" % info["winner_name"],
            func() -> void:
                presenter.visible = false
                if capl != null:
                    capl.visible = false
                _champions(capw, info["winners"])])
    var skip := Gui.new("")
    ui.add_child(skip)
    (skip.get_child(0) as ColorRect).visible = false
    skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    skip.button(Rect2(1088, 28, 160, 56), "SKIP  >>", _finish)
    skip.button(Rect2(912, 28, 160, 56), "NEXT  >", _next)
    _next()


func _build_stage() -> void:
    var root := Node3D.new()
    root.position = SPOT
    add_child(root)
    _box(root, Vector3(5.0, 0.3, 2.2), Color(0.08, 0.1, 0.18), Vector3(0, 0.15, -0.2))
    _box(root, Vector3(5.0, 0.04, 0.06), Color(0.98, 0.55, 0.12), Vector3(0, 0.3, 0.9))
    _box(root, Vector3(6.4, 2.6, 0.12), Color(0.07, 0.09, 0.16), Vector3(0, 1.5, -1.5))
    for i in 3:
        var lb := Label3D.new()
        lb.text = "FOX LEAGUE"
        lb.font = Gui.bold()
        lb.font_size = 72
        lb.pixel_size = 0.0035
        lb.modulate = Color(0.98, 0.55, 0.12) if i == 1 else Color(1, 1, 1, 0.8)
        lb.position = Vector3(-2.0 + 2.0 * i, 2.35, -1.42)
        root.add_child(lb)
    for x in [-3.1, 3.1]:
        _box(root, Vector3(0.14, 3.0, 0.14), Color(0.98, 0.55, 0.12), Vector3(x, 1.5, -1.45))


## Positions are given from the stage.
func _stand(a: Node3D, at: Vector3, face: Vector3) -> void:
    if a == null:
        return
    _drop_walk(a)
    a.visible = true
    a.rate = 0.0
    a.remove_gear()
    a.set_mirror(false)
    if a.pivot != null:
        a.pivot.position = a.pivot_base
    a.position = SPOT + at
    a.face_dir(face)
    a.play("general_idle", true, 1.0, randf() * 2.0, 0.0)


## Both teams on the square: the winners come together, the beaten side stands with heads down.
func _winning_moment() -> void:
    var w: Array = data["winners"]
    for i in w.size():
        var ang: float = TAU * float(i) / float(maxi(w.size(), 1))
        _stand(w[i], Vector3(sin(ang) * 5.5, 0.0, 24.0 + cos(ang) * 5.5), Vector3(-sin(ang), 0, -cos(ang)))
        _walk(w[i], Vector3(sin(ang) * 1.3, 0.0, 24.0 + cos(ang) * 1.3), Vector3(-sin(ang), 0, -cos(ang)), 1.9 + 0.05 * i,
            "general_celebrate_arms_up", "general_celebrate_run")
    var l: Array = data["losers"]
    for i in l.size():
        _stand(l[i], Vector3(-6.0 - 1.1 * (i % 3), 0.0, 19.0 + 0.9 * i), Vector3(1, 0, 0.3))
        l[i].play("general_disappointed_head_down", false, 0.7, 0.0, 0.2)
    Sfx.play("crowd_roar_six", -3.0)


## Two lines walking past each other, as the sides do after every match.
func _handshakes() -> void:
    var teams: Array = [data["winners"], data["losers"]]
    for side in 2:
        var dir: float = 1.0 if side == 0 else -1.0
        var men: Array = teams[side]
        for i in men.size():
            var z: float = 24.0 - dir * (0.6 + 0.85 * i)
            _stand(men[i], Vector3(-0.45 * dir, 0.0, z), Vector3(0, 0, dir))
            _walk(men[i], Vector3(-0.45 * dir, 0.0, z + dir * 9.5), Vector3(0, 0, dir), 7.2)


## Everybody takes his place by the stage.
func _lineup() -> void:
    walks.clear()
    var star: Node3D = data["star"]
    var capw: Node3D = data["captain_w"]
    var capl: Node3D = data["captain_l"]
    _stand(data["presenter"], Vector3(-0.7, 0.3, 0.0), Vector3(0.3, 0, 1))
    if capw != null and capw != star:
        _stand(capw, Vector3(1.75, 0.0, 2.5), Vector3(-0.4, 0, -1))
    if capl != null and capl != star:
        _stand(capl, Vector3(2.75, 0.0, 2.5), Vector3(-0.6, 0, -1))
    var n: int = 0
    for a in data["winners"]:
        if a != star and a != capw and a != capl:
            _stand(a, Vector3(-3.3 - 0.9 * (n % 2), 0.0, 0.2 + 0.55 * n), Vector3(1, 0, 0.3))
            n += 1
    for a in data["losers"]:
        if a != star and a != capw and a != capl:
            a.visible = false
    _stand(star, Vector3(3.6, 0.0, 2.0), Vector3(-1, 0, -0.3))


## Called up to the presenter.
func _come_up(a: Node3D, at: Vector3) -> void:
    if a == null:
        return
    _walk(a, at, Vector3(-1, 0, 0.45), 2.2)


func _send_back(a: Node3D, at: Vector3) -> void:
    if a == null:
        return
    _walk(a, at, Vector3(0, 0, -1), 2.0)


func _walk(a: Node3D, to: Vector3, face: Vector3, dur: float, after: String = "general_idle", gait: String = "general_walk") -> void:
    _drop_walk(a)
    a.visible = true
    a.face_dir(SPOT + to - a.position)
    a.play(gait, true, 1.0, randf(), 0.2)
    walks.append({"a": a, "from": a.position, "to": SPOT + to, "face": face, "t": 0.0, "dur": dur, "after": after})


func _drop_walk(a: Node3D) -> void:
    for i in range(walks.size() - 1, -1, -1):
        if walks[i]["a"] == a:
            walks.remove_at(i)


func _arrive(w: Dictionary) -> void:
    var a: Node3D = w["a"]
    a.position = w["to"]
    a.face_dir(w["face"])
    a.play(String(w["after"]), true, randf_range(0.9, 1.1), randf(), 0.3)
    walks.erase(w)


## The presenter holds it out, then it is the player's.
func _give(thing: Node3D, to: Node3D, from: Node3D) -> void:
    for w in walks.duplicate():
        _arrive(w)
    carry = thing
    carry_by = from
    add_child(carry)
    get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
        carry_by = to
        Sfx.play("crowd_clap_fifty", -2.0))


func _raise(a: Node3D) -> void:
    carry_by = a
    a.face_dir(Vector3(0.15, 0, 1))
    a.play("general_bat_raise_fifty_hundred", false, 0.8, 0.0, 0.25)
    Sfx.play("achievement_unlocked_fanfare")


func _champions(captain: Node3D, team: Array) -> void:
    if carry != null:
        carry.queue_free()
    carry = cup()
    add_child(carry)
    _stand(captain, Vector3(0.0, 0.3, 0.3), Vector3(0, 0, 1))
    carry_by = captain
    captain.play("general_celebrate_arms_up", true, 0.8, 0.0, 0.2)
    var k: int = 0
    for a in team:
        if a == captain:
            continue
        var side: float = -1.0 if k % 2 == 0 else 1.0
        _stand(a, Vector3(side * (0.75 + 0.6 * (k / 2)), 0.3 if k < 6 else 0.0, -0.1 if k < 6 else 1.4), Vector3(0, 0, 1))
        a.play("general_celebrate_arms_up" if k % 3 != 1 else "general_celebrate_run", true, randf_range(0.85, 1.1), randf(), 0.2)
        k += 1
    var confetti := CPUParticles3D.new()
    confetti.amount = 160
    confetti.lifetime = 4.0
    confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
    confetti.emission_box_extents = Vector3(3.0, 0.1, 1.0)
    confetti.gravity = Vector3(0, -0.8, 0)
    confetti.angle_max = 360.0
    var q := QuadMesh.new()
    q.size = Vector2(0.05, 0.08)
    var m := _mat(Color(0.98, 0.7, 0.2))
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    q.material = m
    confetti.mesh = q
    confetti.position = SPOT + Vector3(0, 3.6, 0.3)
    add_child(confetti)
    Sfx.play("crowd_roar_six")


func _next() -> void:
    step_i += 1
    if step_i >= steps.size():
        _finish()
        return
    var s: Array = steps[step_i]
    t = 0.0
    cam_pos = SPOT + (s[1] as Vector3)
    cam_at = SPOT + (s[2] as Vector3)
    cam.position = cam_pos
    cam.fov = 40.0
    cam.look_at(cam_at, Vector3.UP)
    if card != null:
        card.queue_free()
    card = Gui.new("")
    ui.add_child(card)
    (card.get_child(0) as ColorRect).visible = false
    card.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.panel(Rect2(64, 560, 760, 108), Gui.PANEL, 14, Gui.ORANGE)
    card.label(Rect2(92, 572, 720, 44), String(s[3]).to_upper(), 30)
    card.label(Rect2(92, 620, 720, 30), String(s[4]), 17, Gui.DIM)
    if (s[5] as Callable).is_valid():
        (s[5] as Callable).call()


func _process(delta: float) -> void:
    if finished or step_i < 0:
        return
    t += delta
    cam.position = cam_pos.lerp(cam_at, minf(t * 0.015, 0.08))
    for w in walks.duplicate():
        w["t"] = float(w["t"]) + delta
        w["a"].position = (w["from"] as Vector3).lerp(w["to"], clampf(float(w["t"]) / float(w["dur"]), 0.0, 1.0))
        if float(w["t"]) >= float(w["dur"]):
            _arrive(w)
    if carry != null and is_instance_valid(carry_by):
        # held upright just above the hand, or in front of the chest while the arms are down
        var skel: Skeleton3D = carry_by.skel
        var hand: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Capitate_R")).origin
        var fwd: Vector3 = carry_by.global_transform.basis.z.normalized()
        var at: Vector3 = hand + Vector3(0, -0.04, 0) + fwd * 0.05
        if hand.y < carry_by.global_position.y + 1.1:
            at = carry_by.global_position + Vector3(0, 1.05, 0) + fwd * 0.33
        carry.global_position = carry.global_position.lerp(at, 1.0 - exp(-10.0 * delta)) if carry.global_position.distance_to(at) < 1.5 else at
    if t >= float(steps[step_i][0]):
        _next()


func _finish() -> void:
    if finished:
        return
    finished = true
    done.emit()
