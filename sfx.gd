extends Node
## Sound effects. Loads sfx.dat (WAV files packed together) and plays them.

const POOL := 10

var streams: Dictionary = {}
var players: Array = []
var crowd: AudioStreamPlayer = null
var next_i: int = 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for i in POOL:
        var p := AudioStreamPlayer.new()
        add_child(p)
        players.append(p)
    crowd = AudioStreamPlayer.new()
    add_child(crowd)
    _load()


func _load() -> void:
    var f := FileAccess.open("res://sfx.dat", FileAccess.READ)
    if f == null:
        print("[FOX] sfx.dat missing")
        return
    var n: int = f.get_32()
    var idx = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
    if typeof(idx) != TYPE_DICTIONARY:
        return
    var base: int = 4 + n
    for k in idx.keys():
        var e: Array = idx[k]
        f.seek(base + int(e[0]))
        var s: AudioStreamWAV = _wav(f.get_buffer(int(e[1])))
        if s != null:
            streams[String(k)] = s
    print("[FOX] sounds loaded: ", streams.size())


func _wav(b: PackedByteArray) -> AudioStreamWAV:
    if b.size() < 44:
        return null
    var pos: int = 12
    var rate: int = 44100
    var chans: int = 1
    var bits: int = 16
    var data := PackedByteArray()
    while pos + 8 <= b.size():
        var id: String = b.slice(pos, pos + 4).get_string_from_ascii()
        var sz: int = b.decode_u32(pos + 4)
        if id == "fmt ":
            chans = b.decode_u16(pos + 10)
            rate = b.decode_u32(pos + 12)
            bits = b.decode_u16(pos + 22)
        elif id == "data":
            data = b.slice(pos + 8, mini(pos + 8 + sz, b.size()))
            break
        pos += 8 + sz + (sz % 2)
    if data.size() == 0 or bits != 16:
        return null
    var s := AudioStreamWAV.new()
    s.format = AudioStreamWAV.FORMAT_16_BITS
    s.mix_rate = rate
    s.stereo = chans == 2
    s.data = data
    return s


func play(name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
    if not Settings.sfx_on or not streams.has(name):
        return
    var p: AudioStreamPlayer = players[next_i]
    next_i = (next_i + 1) % POOL
    p.stream = streams[name]
    p.volume_db = vol_db
    p.pitch_scale = pitch * randf_range(0.96, 1.04)
    p.play()


func crowd_start() -> void:
    if not streams.has("crowd_ambient_loop"):
        return
    var s: AudioStreamWAV = (streams["crowd_ambient_loop"] as AudioStreamWAV).duplicate()
    s.loop_mode = AudioStreamWAV.LOOP_FORWARD
    s.loop_begin = 0
    s.loop_end = s.data.size() / 2
    crowd.stream = s
    crowd.volume_db = -9.0
    crowd.play()


func crowd_stop() -> void:
    if crowd != null:
        crowd.stop()


func _process(_d: float) -> void:
    if crowd != null and crowd.playing and not Settings.sfx_on:
        crowd.stop()
