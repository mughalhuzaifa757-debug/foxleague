extends Node3D
## A cricketer: skinned model + custom animation player (plays packed clips on the 51-bone rig).

const REF_HIPS := 0.895
const BatGrip := preload("res://grip.gd")
const FoxClips := preload("res://fox_clips.gd")
## New realistic body: real anatomical bone names. The 21 animation channels drive chains of bones.
const ANAT_CHAINS := {"hips":[["Sacrum",1]],"spine":[["Vertebra_L5",0.2],["Vertebra_L4",0.2],["Vertebra_L3",0.2],["Vertebra_L2",0.2],["Vertebra_L1",0.2]],"chest":[["Vertebra_T12",0.111111],["Vertebra_T11",0.111111],["Vertebra_T10",0.111111],["Vertebra_T9",0.111111],["Vertebra_T8",0.111111],["Vertebra_T7",0.111111],["Vertebra_T6",0.111111],["Vertebra_T5",0.111111],["Vertebra_T4",0.111111]],"neck":[["Vertebra_C7",0.2],["Vertebra_C6",0.2],["Vertebra_C5",0.2],["Vertebra_C4",0.2],["Vertebra_C3",0.2]],"head":[["Vertebra_C2",0.5],["Vertebra_C1",0.5]],"leftShoulder":[["Clavicle_L",1]],"leftUpperArm":[["Humerus_L",1]],"leftForearm":[["Radius_L",1],["Ulna_L",0.5]],"leftHand":[["Capitate_L",1],["Hamate_L",1],["Trapezium_L",1],["Trapezoid_L",1],["Scaphoid_L",0.5],["Lunate_L",0.5],["Triquetrum_L",0.5],["Pisiform_L",0.5]],"leftUpperLeg":[["HipBone_L",0.35],["Femur_L",0.65]],"leftLowerLeg":[["Tibia_L",1],["Patella_L",0.5]],"leftFoot":[["Talus_L",1]],"leftToe":[["Toe_Hallux_Proximal_Phalanx_L",1],["Toe_Second_Proximal_Phalanx_L",1],["Toe_Third_Proximal_Phalanx_L",1],["Toe_Fourth_Proximal_Phalanx_L",1],["Toe_Fifth_Proximal_Phalanx_L",1]],"rightShoulder":[["Clavicle_R",1]],"rightUpperArm":[["Humerus_R",1]],"rightForearm":[["Radius_R",1],["Ulna_R",0.5]],"rightHand":[["Capitate_R",1],["Hamate_R",1],["Trapezium_R",1],["Trapezoid_R",1],["Scaphoid_R",0.5],["Lunate_R",0.5],["Triquetrum_R",0.5],["Pisiform_R",0.5]],"rightUpperLeg":[["HipBone_R",0.35],["Femur_R",0.65]],"rightLowerLeg":[["Tibia_R",1],["Patella_R",0.5]],"rightFoot":[["Talus_R",1]],"rightToe":[["Toe_Hallux_Proximal_Phalanx_R",1],["Toe_Second_Proximal_Phalanx_R",1],["Toe_Third_Proximal_Phalanx_R",1],["Toe_Fourth_Proximal_Phalanx_R",1],["Toe_Fifth_Proximal_Phalanx_R",1]]}
const ANAT_FINGERS := {"leftThumb1":"Metacarpal_1_L","leftThumb2":"Thumb_Proximal_Phalanx_L","leftThumb3":"Thumb_Distal_Phalanx_L","leftIndex1":"Index_Proximal_Phalanx_L","leftIndex2":"Index_Middle_Phalanx_L","leftIndex3":"Index_Distal_Phalanx_L","leftMiddle1":"Middle_Proximal_Phalanx_L","leftMiddle2":"Middle_Middle_Phalanx_L","leftMiddle3":"Middle_Distal_Phalanx_L","leftRing1":"Ring_Proximal_Phalanx_L","leftRing2":"Ring_Middle_Phalanx_L","leftRing3":"Ring_Distal_Phalanx_L","leftPinky1":"Little_Proximal_Phalanx_L","leftPinky2":"Little_Middle_Phalanx_L","leftPinky3":"Little_Distal_Phalanx_L","rightThumb1":"Metacarpal_1_R","rightThumb2":"Thumb_Proximal_Phalanx_R","rightThumb3":"Thumb_Distal_Phalanx_R","rightIndex1":"Index_Proximal_Phalanx_R","rightIndex2":"Index_Middle_Phalanx_R","rightIndex3":"Index_Distal_Phalanx_R","rightMiddle1":"Middle_Proximal_Phalanx_R","rightMiddle2":"Middle_Middle_Phalanx_R","rightMiddle3":"Middle_Distal_Phalanx_R","rightRing1":"Ring_Proximal_Phalanx_R","rightRing2":"Ring_Middle_Phalanx_R","rightRing3":"Ring_Distal_Phalanx_R","rightPinky1":"Little_Proximal_Phalanx_R","rightPinky2":"Little_Middle_Phalanx_R","rightPinky3":"Little_Distal_Phalanx_R"}
## The new body's eyes sit higher than the old one's, so the helmet and cap move up and clear them.
const HEAD_LIFT := {"gear_cap.glb": Vector3(0.0, 0.032, 0.006)}
const ANAT_ATTACH := {"rightHand":"Capitate_R","leftHand":"Capitate_L","head":"Occipital","leftLowerLeg":"Tibia_L","rightLowerLeg":"Tibia_R","leftUpperLeg":"Femur_L","rightUpperLeg":"Femur_R","chest":"Vertebra_T7"}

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
var anat: bool = false
var anat_chain: Array = []
var has_bat: bool = false
var ov: Dictionary = {}       # per-bone clip replacing the current channel clip (fox_clips.gd)
var ov_name: String = ""      # replays record ov_name and ov_t
var ov_t: float = 0.0
var ov_from: Array = []       # bone rotations to fade from when entering or leaving such a clip
var ov_rest: Array = []       # bone rotations from before it, restored afterwards
var aim: Vector3 = Vector3.ZERO      # how far the bat reaches from the clip to meet the ball (skeleton space)
var aim_t: float = 0.0               # clip time of contact
var step: Vector3 = Vector3.ZERO     # sideways step of the body toward the line of the ball (world space)
var pivot_base: Vector3 = Vector3.ZERO
var aim_now: Vector3 = Vector3.ZERO  # the part of it applied this frame (replays record it)
var grip_w: float = 0.0       # 0..1 weight of the two-handed bat grip (replays record it)


func setup(scene: Node, h: float) -> void:
    pivot = scene as Node3D
    add_child(scene)
    pivot_base = pivot.position
    body_height = h
    skel = Assets.find_type(scene, "Skeleton3D") as Skeleton3D
    if skel == null:
        Assets.note("No skeleton in character")
        return
    anat = skel.find_bone("Sacrum") >= 0
    if anat:
        for bn in Assets.bones:
            var chain: Array = []
            for e in ANAT_CHAINS.get(String(bn), []):
                var bi: int = skel.find_bone(String(e[0]))
                if bi >= 0:
                    chain.append([bi, float(e[1])])
            anat_chain.append(chain)
            bone_idx.append(int(chain[0][0]) if chain.size() > 0 else -1)
        for k in ANAT_FINGERS.keys():
            var fi: int = skel.find_bone(String(ANAT_FINGERS[k]))
            if fi >= 0:
                finger_idx[k] = fi
    else:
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
    if skel == null or not (Assets.gear_info.has(file_name) or Assets.BUILT_GEAR.has(file_name)):
        return
    # gear built in code is already placed around its bone, so it takes no offset from the pack
    var info: Dictionary = Assets.BUILT_GEAR.get(file_name, Assets.gear_info.get(file_name, {}))
    var bone: String = String(info.get("attachBone", ""))
    if anat and ANAT_ATTACH.has(bone):
        bone = String(ANAT_ATTACH[bone])
    if bone == "" or bone == "null" or skel.find_bone(bone) < 0:
        return
    var g: Node3D = Assets.gear_node(file_name, c1, c2)
    if g == null:
        return
    var off: Array = info.get("localOffsetM", [0, 0, 0])
    var rot: Array = info.get("localRotationEulerRad", [0, 0, 0])
    g.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
    g.rotation = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
    if anat and HEAD_LIFT.has(file_name):
        g.position += HEAD_LIFT[file_name]
    if file_name == "gear_bat.glb":
        has_bat = true
    if file_name.begins_with("gear_keeper_glove_"):
        _tuck_fingers("L" if file_name.ends_with("left.glb") else "R", 0.2)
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
    has_bat = false
    _tuck_fingers("L", 1.0)
    _tuck_fingers("R", 1.0)


## Shrinks the fingers so they stay inside a glove.
func _tuck_fingers(side: String, k: float) -> void:
    if skel == null:
        return
    for i in range(1, 6):
        var b: int = skel.find_bone("Metacarpal_%d_%s" % [i, side])
        if b >= 0:
            skel.set_bone_pose_scale(b, Vector3.ONE * k)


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
        _orient(atan2(d.x, d.z), basis.determinant() < 0.0)


func set_mirror(m: bool) -> void:
    var z: Vector3 = basis.z
    _orient(atan2(z.x, z.z), m)


func _orient(yaw: float, m: bool) -> void:
    basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(-1.0 if m else 1.0, 1.0, 1.0))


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
    aim = Vector3.ZERO
    step = Vector3.ZERO
    var next_ov: Dictionary = FoxClips.get_clip(n) if anat else {}
    ov_from = []
    if fade > 0.0 and (not ov.is_empty() or not next_ov.is_empty()):
        ov_from = _rotations()
    _set_override(n, next_ov)
    ov_t = start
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


## `cap` (seconds) limits the update interval this frame, so a player the camera can see is never choppy.
func tick(delta: float, cap: float = 1.0) -> void:
    if skel == null or clip.is_empty():
        return
    acc += delta
    if minf(rate, cap) > 0.0 and acc < minf(rate, cap):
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
        if anat:
            for e in anat_chain[i]:
                var fr: float = e[1]
                skel.set_bone_pose_rotation(int(e[0]), q if fr >= 0.999 else Quaternion.IDENTITY.slerp(q, fr))
        else:
            var bi: int = int(bone_idx[i])
            if bi >= 0:
                skel.set_bone_pose_rotation(bi, q)
    var hi: int = int(bone_idx[0])
    if not ov.is_empty():
        ov_t += dt * speed
        var at: float = ov_t if looping else minf(ov_t, FoxClips.seconds(ov) - 0.001)
        var root: Vector3 = FoxClips.pose(skel, ov, at, ov_from, w, looping)
        hp = prev_h.lerp(root, w) if w < 1.0 else root
        cur_h = hp
    elif w < 1.0 and not ov_from.is_empty():
        for i in skel.get_bone_count():
            var from_q: Quaternion = ov_from[i]
            skel.set_bone_pose_rotation(i, from_q.slerp(skel.get_bone_pose_rotation(i), w))
    if hi >= 0:
        skel.set_bone_pose_position(hi, hp * hips_scale)
    has_pose = true
    var want: float = 1.0 if anat and has_bat and BatGrip.two_handed(clip_name) else 0.0
    grip_w = want if dt <= 0.0 and fade <= 0.0 else move_toward(grip_w, want, dt / 0.2)
    # ease the reach in before contact and out after it
    var near: float = clampf(1.0 - absf(t - aim_t) / 0.24, 0.0, 1.0)
    aim_now = aim * near * near * (3.0 - 2.0 * near)
    # the body steps across a little earlier and recovers more slowly; only the look moves, not the batter's spot
    var far: float = clampf(1.0 - absf(t - aim_t) / 0.4, 0.0, 1.0)
    pivot.position = pivot_base + global_transform.basis.inverse() * (step * far * far * (3.0 - 2.0 * far))
    BatGrip.apply(skel, grip_w, aim_now)


## Where the middle of the bat is now, in world space.
func sweet_spot() -> Vector3:
    var hand: Transform3D = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Capitate_R"))
    return hand * (BatGrip.GRIP_OFF + Basis(Vector3.RIGHT, BatGrip.BAT_PITCH) * Vector3(0.0, -0.55, 0.0))


## Make clip `n` meet `target` (world space) at clip time `at`: a sideways step of up to 45 cm,
## then the arms close up to 30 cm more. Call play() for the clip afterwards
## and store the returned [step, aim]. Only the look changes; hits are judged as before.
func reach_for(n: String, at: float, target: Vector3) -> Array:
    var none: Array = [Vector3.ZERO, Vector3.ZERO]
    if not anat or not has_bat or not BatGrip.two_handed(n):
        return none
    var keep_q: Array = cur_q.duplicate()
    var keep_h: Vector3 = cur_h
    var keep_pose: Array = _rotations()
    var hips: int = int(bone_idx[0])
    var keep_pos: Vector3 = skel.get_bone_pose_position(hips) if hips >= 0 else Vector3.ZERO
    if not play(n, false, 1.0, at, 0.0):
        return none
    var gap: Vector3 = target - sweet_spot()
    cur_q = keep_q
    cur_h = keep_h
    for i in keep_pose.size():
        skel.set_bone_pose_rotation(i, keep_pose[i])
    if hips >= 0:
        skel.set_bone_pose_position(hips, keep_pos)
    if gap.length() > 1.3:
        return none
    var across: Vector3 = Vector3(gap.x, 0.0, gap.z).limit_length(0.6)
    return [across, skel.global_transform.basis.inverse() * (gap - across).limit_length(0.3)]


## Show a recorded pose (used by replays): hips position and the 21 channel rotations.
func pose_from(hp: Vector3, q: Array, grip: float = 0.0, rec_name: String = "", rec_t: float = 0.0, reach: Vector3 = Vector3.ZERO) -> void:
    if skel == null or q.size() < 21:
        return
    _set_override(rec_name, FoxClips.get_clip(rec_name) if anat and rec_name != "" else {})
    ov_t = rec_t
    for i in 21:
        var qi: Quaternion = q[i]
        if anat:
            for e in anat_chain[i]:
                var fr: float = e[1]
                skel.set_bone_pose_rotation(int(e[0]), qi if fr >= 0.999 else Quaternion.IDENTITY.slerp(qi, fr))
        else:
            var bi: int = int(bone_idx[i])
            if bi >= 0:
                skel.set_bone_pose_rotation(bi, qi)
    var hi: int = int(bone_idx[0])
    if not ov.is_empty():
        FoxClips.pose(skel, ov, ov_t, [], 1.0, false)
    if hi >= 0:
        skel.set_bone_pose_position(hi, hp * hips_scale)
    if anat:
        BatGrip.apply(skel, grip, reach)


func _rotations() -> Array:
    var out: Array = []
    for i in skel.get_bone_count():
        out.append(skel.get_bone_pose_rotation(i))
    return out


## Switch the per-bone clip on or off, keeping the hand poses that were set outside it.
func _set_override(n: String, next_ov: Dictionary) -> void:
    if not next_ov.is_empty() and ov.is_empty():
        ov_rest = _rotations()
    elif next_ov.is_empty() and not ov.is_empty():
        for i in mini(ov_rest.size(), skel.get_bone_count()):
            var rq: Quaternion = ov_rest[i]
            skel.set_bone_pose_rotation(i, rq)
    ov = next_ov
    ov_name = "" if next_ov.is_empty() else n
