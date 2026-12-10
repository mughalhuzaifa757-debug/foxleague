extends Node3D
## A cricketer: skinned model + custom animation player (plays packed clips on the 51-bone rig).

const REF_HIPS := 0.895

var skel: Skeleton3D = null
var pivot: Node3D = null
var body_height: float = 1.75
var bone_idx: Array = []
var finger_idx: Dictionary = {}
var hips_scale: float = 1.0
var clip: Dictionary = {}
var clip_name: String = ""
var t: float = 0.0
var speed: float = 1.0
var looping: bool = false
var finished: bool = true
var rate: float = 0.0          # 0 = update every frame; otherwise seconds between updates
var acc: float = 0.0
var fade: float = 0.0
var fade_t: float = 0.0
var prev_q: Array = []
var prev_h: Vector3 = Vector3.ZERO
var cur_q: Array = []
var cur_h: Vector3 = Vector3.ZERO
var has_pose: bool = false
var fallback_body: MeshInstance3D = null
var gear_nodes: Array = []


func setup(scene: Node, h: float) -> void:
    pivot = scene as Node3D
    add_child(scene)
    body_height = h
    skel = Assets.find_type(scene, "Skeleton3D") as Skeleton3D
    if skel == null:
        Assets.note("No skeleton in character")
        return
    for bn in Assets.bones:
        bone_idx.append(skel.find_bone(String(bn)))
    for i in skel.get_bone_count():
        var nm: String = skel.get_bone_name(i)
        if "Thumb" in nm or "Index" in nm or "Middle" in nm or "Ring" in nm or "Pinky" in nm:
            finger_idx[nm] = i
    var hi: int = int(bone_idx[0])
    if hi >= 0:
        var rest_y: float = skel.get_bone_rest(hi).origin.y
        if rest_y > 0.2:
            hips_scale = rest_y / REF_HIPS
        else:
            hips_scale = h / 1.75
    for i in 21:
        cur_q.append(Quaternion.IDENTITY)
        prev_q.append(Quaternion.IDENTITY)


func build_fallback(c: Color) -> void:
    var mi := MeshInstance3D.new()
    var cap := CapsuleMesh.new()
    cap.radius = 0.28
    cap.height = 1.7
    cap.radial_segments = 8
    cap.rings = 2
    mi.mesh = cap
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    mi.material_override = m
    mi.position = Vector3(0.0, 0.85, 0.0)
    add_child(mi)
    fallback_body = mi


func attach_gear(file_name: String, c1: Color, c2: Color) -> void:
    if skel == null or not Assets.gear_info.has(file_name):
        return
    var info: Dictionary = Assets.gear_info[file_name]
    var bone: String = String(info.get("attachBone", ""))
    if bone == "" or bone == "null" or skel.find_bone(bone) < 0:
        return
    var g: Node3D = Assets.gear_node(file_name, c1, c2)
    if g == null:
        return
    var off: Array = info.get("localOffsetM", [0, 0, 0])
    var rot: Array = info.get("localRotationEulerRad", [0, 0, 0])
    g.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
    g.rotation = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
    var ba := BoneAttachment3D.new()
    ba.bone_name = bone
    skel.add_child(ba)
    ba.add_child(g)
    gear_nodes.append(ba)


func remove_gear() -> void:
    for g in gear_nodes:
        if is_instance_valid(g):
            g.queue_free()
    gear_nodes.clear()


## Pose the fingers of one side ("left" or "right") using a named hand pose.
func set_hand(side: String, pose_name: String) -> void:
    if skel == null or not Assets.hands.has(pose_name):
        return
    var pose: Dictionary = Assets.hands[pose_name]
    for k in pose.keys():
        var nm: String = String(k)
        if nm.begins_with(side) and finger_idx.has(nm):
            var q: Array = pose[k]
            skel.set_bone_pose_rotation(int(finger_idx[nm]), Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])))


func face_dir(d: Vector3) -> void:
    if d.length() > 0.001:
        rotation.y = atan2(d.x, d.z)


func has_clip(n: String) -> bool:
    return Assets.clips.has(n)


## Start a clip. start = seconds into the clip to begin at; blend = crossfade seconds.
func play(n: String, loop: bool = false, spd: float = 1.0, start: float = 0.0, blend: float = 0.15) -> bool:
    if skel == null or not Assets.clips.has(n):
        return false
    if has_pose and blend > 0.0:
        prev_q = cur_q.duplicate()
        prev_h = cur_h
        fade = blend
        fade_t = 0.0
    else:
        fade = 0.0
    clip = Assets.clips[n]
    clip_name = n
    t = start
    speed = spd
    looping = loop
    finished = false
    acc = 0.0
    _apply(0.0)
    return true


func duration() -> float:
    if clip.is_empty():
        return 0.0
    return float(clip["dur"])


func contact_time() -> float:
    if clip.is_empty() or clip.get("contact") == null:
        return -1.0
    return float(clip["contact"])


func release_time() -> float:
    if clip.is_empty() or clip.get("release") == null:
        return -1.0
    return float(clip["release"])


func tick(delta: float) -> void:
    if skel == null or clip.is_empty():
        return
    acc += delta
    if rate > 0.0 and acc < rate:
        return
    var dt: float = acc
    acc = 0.0
    _apply(dt)


func _apply(dt: float) -> void:
    t += dt * speed
    var dur: float = float(clip["dur"])
    if t >= dur:
        if looping:
            t = fmod(t, dur)
        else:
            t = dur
            finished = true
    var frames: int = int(clip["frames"])
    var fi: float = t * 30.0
    var f0: int = clampi(int(fi), 0, frames - 1)
    var f1: int = f0 + 1
    if f1 >= frames:
        f1 = 0 if looping else frames - 1
    var a: float = clampf(fi - float(f0), 0.0, 1.0)
    var base: int = int(int(clip["off"]) / 4)
    var r0: int = base + f0 * Assets.ROW
    var r1: int = base + f1 * Assets.ROW
    var fl: PackedFloat32Array = Assets.floats
    var w: float = 1.0
    if fade > 0.0:
        fade_t += dt
        w = clampf(fade_t / fade, 0.0, 1.0)
        w = w * w * (3.0 - 2.0 * w)
        if fade_t >= fade:
            fade = 0.0
    var h0 := Vector3(fl[r0], fl[r0 + 1], fl[r0 + 2])
    var h1 := Vector3(fl[r1], fl[r1 + 1], fl[r1 + 2])
    var hp: Vector3 = h0.lerp(h1, a)
    if w < 1.0:
        hp = prev_h.lerp(hp, w)
    cur_h = hp
    for i in 21:
        var o: int = 3 + i * 4
        var q0 := Quaternion(fl[r0 + o], fl[r0 + o + 1], fl[r0 + o + 2], fl[r0 + o + 3])
        var q1 := Quaternion(fl[r1 + o], fl[r1 + o + 1], fl[r1 + o + 2], fl[r1 + o + 3])
        var q: Quaternion = q0.slerp(q1, a)
        if w < 1.0:
            var pq: Quaternion = prev_q[i]
            q = pq.slerp(q, w)
        cur_q[i] = q
        var bi: int = int(bone_idx[i])
        if bi >= 0:
            skel.set_bone_pose_rotation(bi, q)
    var hi: int = int(bone_idx[0])
    if hi >= 0:
        skel.set_bone_pose_position(hi, hp * hips_scale)
    has_pose = true
