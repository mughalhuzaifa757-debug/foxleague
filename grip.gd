extends RefCounted
## Two-handed bat grip for the 206-bone body. The bat hangs from the right hand, so after a
## clip has posed the skeleton this puts the left (top) hand on the handle with 2-bone IK.
## When the left arm cannot reach, both hands come in toward the body; the bat angle is kept.

const GRIP_OFF := Vector3(0.0, -0.02, 0.03)   # bat attach offset in the hand (gear.json)
const BAT_PITCH := 1.4137167                  # bat attach rotation about X (gear.json)
const SPACING := 0.085                        # top hand this far up the handle
const CARPALS := ["Capitate", "Hamate", "Trapezium", "Trapezoid", "Scaphoid", "Lunate", "Triquetrum", "Pisiform"]


## True for clips where the batter holds the bat with both hands.
static func two_handed(clip: String) -> bool:
    if not clip.begins_with("bat_"):
        return false
    for k in ["run", "dive", "reaction"]:
        if clip.contains(k):
            return false
    return true


static func _g(s: Skeleton3D, n: String) -> Transform3D:
    return s.get_bone_global_pose(s.find_bone(n))


static func _q(s: Skeleton3D, n: String) -> Quaternion:
    return _g(s, n).basis.get_rotation_quaternion()


static func _put(s: Skeleton3D, n: String, q: Quaternion, w: float) -> void:
    var i: int = s.find_bone(n)
    var v: Quaternion = q.normalized()
    if w < 0.999:
        v = s.get_bone_pose_rotation(i).slerp(v, w)
    s.set_bone_pose_rotation(i, v)


## `shift` (skeleton space) moves the whole grip, so the bat can reach for the ball.
static func apply(s: Skeleton3D, w: float, shift: Vector3 = Vector3.ZERO) -> void:
    if w <= 0.001 or s.find_bone("Capitate_R") < 0:
        return
    var keep: Array = []
    if w < 0.999:
        for i in s.get_bone_count():
            keep.append(s.get_bone_pose_rotation(i))
    var qr: Quaternion = _q(s, "Capitate_R")
    if shift.length() > 0.001:
        _arm(s, "R", -1.0, _g(s, "Capitate_R").origin + shift, qr, 0.0)
    var grip: Vector3 = _g(s, "Capitate_R").origin + qr * GRIP_OFF
    var axis: Vector3 = (qr * Quaternion(Vector3.RIGHT, BAT_PITCH)) * Vector3(0.0, -1.0, 0.0)
    axis = axis.normalized()
    var up_arm: Vector3 = s.get_bone_rest(s.find_bone("Radius_L")).origin
    var fore_arm: Vector3 = s.get_bone_rest(s.find_bone("Capitate_L")).origin
    var reach: float = (up_arm.length() + fore_arm.length()) * 0.97

    # The left clavicle reaches toward the handle first.
    var top: Vector3 = grip - axis * SPACING
    var sh: Vector3 = _g(s, "Humerus_L").origin
    var short: float = (top - sh).length() - reach
    if short > -0.05:
        var cl: Vector3 = _g(s, "Clavicle_L").origin
        var turn := Quaternion((sh - cl).normalized(), (top - cl).normalized())
        var ang: float = turn.get_angle()
        var k: float = minf(1.0, 0.5 / maxf(ang, 0.000001)) * minf(1.0, (short + 0.05) / 0.15)
        var parent_q: Quaternion = _q(s, "Sternum")
        _put(s, "Clavicle_L", parent_q.inverse() * (Quaternion.IDENTITY.slerp(turn, k) * _q(s, "Clavicle_L")), 1.0)
        sh = _g(s, "Humerus_L").origin

    var g: Vector3 = grip
    var hand: Quaternion = qr
    var wrist := Vector3.ZERO
    for pass_i in 4:
        var h: Array = _top_hand(s, g, axis, qr)
        hand = h[0]
        wrist = h[1]
        var over: float = (wrist - sh).length() - reach
        if over <= 0.002:
            break
        g += (sh - wrist).normalized() * over
    if (g - grip).length() > 0.003:
        _arm(s, "R", -1.0, g - qr * GRIP_OFF, qr, 0.0)
        g = _g(s, "Capitate_R").origin + _q(s, "Capitate_R") * GRIP_OFF
        var h2: Array = _top_hand(s, g, axis, qr)
        hand = h2[0]
        wrist = h2[1]
    _arm(s, "L", 1.0, wrist, hand, 0.6)

    if w < 0.999:
        for i in s.get_bone_count():
            var full: Quaternion = s.get_bone_pose_rotation(i)
            var base: Quaternion = keep[i]
            if not full.is_equal_approx(base):
                s.set_bone_pose_rotation(i, base.slerp(full, w))


## Pick the top hand's roll around the handle that bends the wrist least (smoothly blended).
static func _top_hand(s: Skeleton3D, g: Vector3, axis: Vector3, base: Quaternion) -> Array:
    var target: Vector3 = g - axis * SPACING
    var elbow: Vector3 = _g(s, "Radius_L").origin
    var costs: Array = []
    var low: float = 1000.0
    for i in range(-12, 13):
        var phi: float = float(i) * PI / 12.0
        var q: Quaternion = Quaternion(axis, phi) * base
        var fore: Vector3 = (target - q * GRIP_OFF - elbow).normalized()
        var c: float = acos(clampf(fore.dot(q * Vector3.RIGHT), -1.0, 1.0)) + 0.25 * absf(phi)
        costs.append([c, phi])
        low = minf(low, c)
    var sx: float = 0.0
    var cx: float = 0.0
    for e in costs:
        var weight: float = exp(-(float(e[0]) - low) * 4.0)
        sx += weight * sin(float(e[1]))
        cx += weight * cos(float(e[1]))
    var out: Quaternion = Quaternion(axis, atan2(sx, cx)) * base
    return [out, target - out * GRIP_OFF]


## Two-bone IK: bring the wrist of one arm to `target` with the hand rotated to `hand`.
static func _arm(s: Skeleton3D, side: String, sg: float, target: Vector3, hand: Quaternion, share: float) -> void:
    var sh: Vector3 = _g(s, "Humerus_" + side).origin
    var elbow: Vector3 = _g(s, "Radius_" + side).origin
    var a: Vector3 = s.get_bone_rest(s.find_bone("Radius_" + side)).origin
    var b: Vector3 = s.get_bone_rest(s.find_bone("Capitate_" + side)).origin
    var v: Vector3 = target - sh
    var dist: float = clampf(v.length(), 0.14, (a.length() + b.length()) * 0.995)
    var n: Vector3 = v.normalized()
    var lo: float = 0.0
    var hi: float = 2.6
    for i in 24:
        var m: float = (lo + hi) * 0.5
        if (a + Quaternion(Vector3.UP, -sg * m) * b).length() > dist:
            lo = m
        else:
            hi = m
    var bend := Quaternion(Vector3.UP, -sg * lo)
    var end: Vector3 = (a + bend * b).normalized()
    var pole: Vector3 = (elbow - sh) / a.length() + Vector3(sg * 0.5, -0.7, 0.0)
    pole -= n * pole.dot(n)
    if pole.length() < 0.0001:
        pole = Vector3(sg, -1.0, 0.0)
    pole = pole.normalized()
    var q1 := Quaternion(end, n)
    var ap: Vector3 = q1 * a
    ap -= n * ap.dot(n)
    var upper: Quaternion = Quaternion(n, atan2(ap.cross(pole).dot(n), ap.dot(pole))) * q1
    var lower: Quaternion = upper * bend
    # Share the forearm twist so the wrist does not pinch.
    var local: Quaternion = lower.inverse() * hand
    var tax: Vector3 = b.normalized()
    var th: float = 2.0 * atan2(Vector3(local.x, local.y, local.z).dot(tax), local.w)
    var c0: float = 0.35 * sg
    th = fposmod(th - c0 + PI, TAU) - PI + c0
    var radius: Quaternion = lower * Quaternion(tax, th * share)
    _put(s, "Humerus_" + side, _q(s, "Scapula_" + side).inverse() * upper, 1.0)
    _put(s, "Radius_" + side, upper.inverse() * radius, 1.0)
    _put(s, "Ulna_" + side, upper.inverse() * (lower * Quaternion(tax, th * 0.3)), 1.0)
    for c in CARPALS:
        _put(s, String(c) + "_" + side, radius.inverse() * hand, 1.0)
