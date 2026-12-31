extends SubViewportContainer
## Small 3D preview of one player, used in the player editor.

var vp: SubViewport
var actor: Node3D = null
var cam: Camera3D
var face_view: bool = false


func _ready() -> void:
    stretch = true
    custom_minimum_size = Vector2(300, 400)
    vp = SubViewport.new()
    vp.size = Vector2i(300, 400)
    vp.own_world_3d = true
    vp.transparent_bg = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(vp)
    var env := Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.8, 0.8, 0.85)
    env.ambient_light_energy = 0.8
    var we := WorldEnvironment.new()
    we.environment = env
    vp.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-35.0, 25.0, 0.0)
    vp.add_child(sun)
    cam = Camera3D.new()
    vp.add_child(cam)
    _aim()
    cam.current = true


## Close in on the head for the face choices, or show the whole player.
func zoom_face(on: bool) -> void:
    face_view = on
    _aim()


func _aim() -> void:
    if cam == null:
        return
    var h: float = float(actor.body_height) if actor != null else 1.75
    var at := Vector3(0.0, h * 0.92, 0.0) if face_view else Vector3(0.0, 0.9, 0.0)
    cam.fov = 13.0 if face_view else 38.0
    cam.position = Vector3(0.0, at.y if face_view else 1.0, 1.9 if face_view else 3.3)
    cam.look_at(at, Vector3.UP)


func show_player(char_index: int, c1: Color, c2: Color, left: bool, look: Dictionary = {}) -> void:
    if actor != null:
        actor.queue_free()
        actor = null
    var opts: Dictionary = look.duplicate()
    opts["left_handed"] = left
    opts["lod"] = "m"
    actor = Assets.make_actor(char_index, c1, c2, opts)
    vp.add_child(actor)
    actor.face_dir(Vector3(sin(0.35), 0.0, cos(0.35)))
    if actor.has_method("play"):
        actor.play("general_idle", true, 1.0, 0.0, 0.0)
    _aim()


func _process(delta: float) -> void:
    if actor != null and visible and actor.has_method("tick"):
        actor.tick(delta)
