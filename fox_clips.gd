extends RefCounted
## Per-bone clips (fox_clips.json). A clip found here replaces the channel clip of the same
## name on the 206-bone body. Gameplay timing still comes from the channel clip.

static var _data: Dictionary = {}
static var _loaded: bool = false


static func get_clip(clip_name: String) -> Dictionary:
    if not _loaded:
        _loaded = true
        var txt: String = FileAccess.get_file_as_string("res://fox_clips.json")
        var parsed: Variant = JSON.parse_string(txt) if txt != "" else null
        if parsed is Dictionary:
            _data = parsed["clips"]
        else:
            push_error("fox_clips.json missing or unreadable")
    return _data.get(clip_name, {})


static func _quat(a: Array) -> Quaternion:
    return Quaternion(a[0], a[1], a[2], a[3]).normalized()


static func seconds(c: Dictionary) -> float:
    return float(c["frames"]) / float(c["fps"])


## Pose the whole skeleton at time `at` (looping). Returns the hips position (rig units).
## With w < 1 the result is blended from `from` (one rotation per bone).
static func pose(s: Skeleton3D, c: Dictionary, at: float, from: Array = [], w: float = 1.0, loop: bool = true) -> Vector3:
    var n: int = int(c["frames"])
    var fi: float = fposmod(at, seconds(c)) * float(c["fps"])
    var f0: int = int(fi) % n
    var f1: int = (f0 + 1) % n if loop else mini(f0 + 1, n - 1)
    var a: float = fi - floorf(fi)
    var bones: Dictionary = c["bones"]
    for i in s.get_bone_count():
        var q := Quaternion.IDENTITY
        var track: Variant = bones.get(s.get_bone_name(i))
        if track != null:
            q = _quat(track[f0]).slerp(_quat(track[f1]), a)
        if w < 1.0 and i < from.size():
            var fq: Quaternion = from[i]
            q = fq.slerp(q, w)
        s.set_bone_pose_rotation(i, q)
    var r0: Array = c["root"][f0]
    var r1: Array = c["root"][f1]
    return Vector3(r0[0], r0[1], r0[2]).lerp(Vector3(r1[0], r1[1], r1[2]), a)
