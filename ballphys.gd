extends RefCounted
## Cricket ball physics: gravity, air drag, swing, spin drift and dip, pitch bounce, seam, turn.
## The same code is used for the real delivery and for predicting it (the batter and the aim marker).

const G := 9.81
const R := 0.05            # physics radius (the drawn ball is bigger so it can be seen)
const DRAG := 0.0069       # 0.5 * air density * Cd * area / mass
const STUMP_Z := 10.06
const PITCH_HALF_W := 1.6

var p := Vector3.ZERO
var v := Vector3.ZERO
var t: float = 0.0
var bounces: int = 0
var is_hit: bool = false
var in_play_rolling: bool = false

# Delivery parameters
var swing_a: float = 0.0       # sideways acceleration in the air (m/s^2), signed in world X
var flight_T: float = 0.6      # expected time to pitch (for swing ramp)
var drift: float = 0.0         # spin drift acceleration (world X)
var dip: float = 0.0           # downward Magnus acceleration for spinners
var turn_kick: float = 0.0     # sideways speed added when the ball grips the pitch
var seam_kick: float = 0.0     # sideways speed added by the seam
var e_pitch: float = 0.60      # vertical bounce keep
var h_keep: float = 0.80       # horizontal speed keep at the pitch
var bounce_var: float = 0.0    # random bounce wobble, chosen before the ball is bowled
var wet: float = 0.0           # 0..1 slippery ground
var outfield_roll: float = 1.6 # rolling deceleration on the outfield


func duplicate_state() -> RefCounted:
    var b = get_script().new()
    b.p = p
    b.v = v
    b.t = t
    b.bounces = bounces
    b.is_hit = is_hit
    b.swing_a = swing_a
    b.flight_T = flight_T
    b.drift = drift
    b.dip = dip
    b.turn_kick = turn_kick
    b.seam_kick = seam_kick
    b.e_pitch = e_pitch
    b.h_keep = h_keep
    b.bounce_var = bounce_var
    b.wet = wet
    b.outfield_roll = outfield_roll
    return b


func on_pitch() -> bool:
    return absf(p.z) <= STUMP_Z + 0.5 and absf(p.x) <= PITCH_HALF_W


func step(dt: float) -> void:
    t += dt
    var speed: float = v.length()
    # gravity and drag
    v.y -= G * dt
    if speed > 0.01:
        v -= v / speed * (DRAG * speed * speed * dt)
    if not is_hit and bounces == 0:
        var ramp: float = 0.4 + 0.6 * clampf(t / maxf(flight_T, 0.1), 0.0, 1.0)
        v.x += (swing_a * ramp + drift) * dt
        v.y -= dip * dt
    p += v * dt
    if p.y <= R:
        p.y = R
        if v.y < -0.8:
            _bounce()
        else:
            v.y = 0.0
            if on_pitch():
                _roll(dt, 0.9)
            else:
                _roll(dt, outfield_roll + wet * 1.0)
    elif p.y <= R + 0.002 and v.y == 0.0:
        _roll(dt, outfield_roll)


func _roll(dt: float, decel: float) -> void:
    var h := Vector2(v.x, v.z)
    h = h.move_toward(Vector2.ZERO, decel * dt)
    v.x = h.x
    v.z = h.y


func _bounce() -> void:
    if on_pitch() and not is_hit:
        var e: float = e_pitch * (1.0 + bounce_var) if bounces == 0 else e_pitch * 0.85
        v.y = -v.y * clampf(e, 0.15, 0.85)
        v.z *= h_keep
        v.x *= 0.96
        if bounces == 0:
            v.x += turn_kick + seam_kick
            v.z *= 1.0 - 0.1 * clampf(absf(turn_kick) / 4.0, 0.0, 1.0)
    else:
        var k: float = 0.52 - wet * 0.12
        v.y = -v.y * k
        v.x *= 0.80
        v.z *= 0.80
    bounces += 1


## Find the velocity that makes a delivery pitch at the target. speed = forward (Z) speed in m/s.
static func solve(proto: RefCounted, release: Vector3, speed: float, target: Vector3) -> Vector3:
    var vel := Vector3(0.0, 2.0, speed)
    var tf: float = maxf((target.z - release.z) / speed, 0.1)
    vel.x = (target.x - release.x) / tf
    vel.y = (0.5 * G * tf * tf - (release.y - R)) / tf
    for i in 9:
        var b = proto.duplicate_state()
        b.p = release
        b.v = vel
        b.t = 0.0
        b.bounces = 0
        b.bounce_var = 0.0
        b.flight_T = tf
        var n: int = 0
        while b.bounces == 0 and n < 400:
            b.step(1.0 / 120.0)
            n += 1
        tf = maxf(b.t, 0.1)
        var ex: float = target.x - b.p.x
        var ez: float = target.z - b.p.z
        vel.x += ex / tf
        vel.y += ez / maxf(speed * 0.2, 1.0)
        if absf(ex) < 0.01 and absf(ez) < 0.05:
            break
    return vel


## Run a copy of the ball forward until it reaches plane z. Returns {pos, vel, t, ok}.
func predict_to_z(plane_z: float, max_time: float = 3.0) -> Dictionary:
    var b = duplicate_state()
    var n: int = 0
    var limit: int = int(max_time * 120.0)
    while b.p.z < plane_z and n < limit:
        b.step(1.0 / 120.0)
        n += 1
    return {"pos": b.p, "vel": b.v, "t": b.t - t, "ok": b.p.z >= plane_z, "bounces": b.bounces}
