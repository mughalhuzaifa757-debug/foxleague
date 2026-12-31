extends Node
## Loads the packed game assets (characters, gear, animations, logos) at run time.

const GearMesh := preload("res://gearmesh.gd")
const ActorScript := preload("res://actor.gd")
const ROW := 87   # floats per animation frame: 3 hips position + 21 bone rotations x 4

var ok: bool = false
var log_lines: Array = []
var chars_file: FileAccess = null
var chars_index: Dictionary = {}
var chars_base: int = 0
var misc_file: FileAccess = null
var misc_index: Dictionary = {}
var misc_base: int = 0
var char_info: Array = []
var clips: Dictionary = {}
var stump_anim: Dictionary = {}
var bones: Array = []
var floats: PackedFloat32Array = PackedFloat32Array()
var hands: Dictionary = {}
var gear_info: Dictionary = {}
var logos: Dictionary = {}


func _ready() -> void:
    _load_all()


func note(s: String) -> void:
    log_lines.append(s)
    print("[FOX] ", s)


func _open_container(path: String) -> Array:
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        note("Missing file " + path)
        return [null, {}, 0]
    var n: int = f.get_32()
    var hdr: String = f.get_buffer(n).get_string_from_utf8()
    var idx = JSON.parse_string(hdr)
    if typeof(idx) != TYPE_DICTIONARY:
        note("Bad header in " + path)
        return [null, {}, 0]
    return [f, idx, 4 + n]


func _entry(f: FileAccess, idx: Dictionary, base: int, name: String) -> PackedByteArray:
    if not idx.has(name):
        return PackedByteArray()
    var e: Array = idx[name]
    f.seek(base + int(e[0]))
    return f.get_buffer(int(e[1]))


func _load_all() -> void:
    var a: Array = _open_container("res://chars.dat")
    chars_file = a[0]
    chars_index = a[1]
    chars_base = a[2]
    var b: Array = _open_container("res://misc.dat")
    misc_file = b[0]
    misc_index = b[1]
    misc_base = b[2]
    if chars_file == null or misc_file == null:
        note("Asset packs not found. Using simple shapes.")
        return
    var cj = JSON.parse_string(_entry(chars_file, chars_index, chars_base, "characters.json").get_string_from_utf8())
    if typeof(cj) == TYPE_ARRAY:
        char_info = cj
    var clj = JSON.parse_string(_misc_bytes("clips.json").get_string_from_utf8())
    if typeof(clj) == TYPE_DICTIONARY:
        bones = clj["bones"]
        clips = clj["clips"]
    floats = _misc_bytes("clips.bin").to_float32_array()
    if misc_index.has("stumps_shatter.json"):
        var sj = JSON.parse_string(_misc_bytes("stumps_shatter.json").get_string_from_utf8())
        if typeof(sj) == TYPE_DICTIONARY:
            stump_anim = sj
    var hj = JSON.parse_string(_misc_bytes("hands.json").get_string_from_utf8())
    if typeof(hj) == TYPE_DICTIONARY:
        hands = hj
    var gj = JSON.parse_string(_misc_bytes("gear.json").get_string_from_utf8())
    if typeof(gj) == TYPE_ARRAY:
        for g in gj:
            var fn: String = String(g["file"]).get_file()
            gear_info[fn] = g
    ok = char_info.size() > 0 and clips.size() > 0 and floats.size() > 0
    note("Assets loaded: %d characters, %d clips, %d hand poses." % [char_info.size(), clips.size(), hands.size()])


func _misc_bytes(name: String) -> PackedByteArray:
    return _entry(misc_file, misc_index, misc_base, name)


func logo(team_id: String) -> Texture2D:
    if logos.has(team_id):
        return logos[team_id]
    var by: PackedByteArray = _misc_bytes("logo_%s.png" % team_id)
    if by.size() == 0:
        return null
    var img := Image.new()
    if img.load_png_from_buffer(by) != OK:
        return null
    var tex := ImageTexture.create_from_image(img)
    logos[team_id] = tex
    return tex


func load_glb(bytes: PackedByteArray) -> Node:
    if bytes.size() == 0:
        return null
    var doc := GLTFDocument.new()
    var st := GLTFState.new()
    var err: int = doc.append_from_buffer(bytes, "", st)
    if err != OK:
        note("GLB read error %d" % err)
        return null
    return doc.generate_scene(st)


func find_type(root: Node, type_name: String) -> Node:
    if root.get_class() == type_name:
        return root
    for c in root.get_children():
        var r: Node = find_type(c, type_name)
        if r != null:
            return r
    return null


func all_meshes(root: Node, out: Array) -> void:
    if root is MeshInstance3D:
        out.append(root)
    for c in root.get_children():
        all_meshes(c, out)


## Give every surface its own material copy and colour it with team colours.
func tint(root: Node, c1: Color, c2: Color, is_char: bool) -> void:
    var list: Array = []
    all_meshes(root, list)
    for mi in list:
        var mesh: Mesh = mi.mesh
        if mesh == null:
            continue
        for i in mesh.get_surface_count():
            var m: Material = mesh.surface_get_material(i)
            if m == null:
                continue
            var nm: String = m.resource_name
            var dup: Material = m.duplicate()
            if dup is StandardMaterial3D:
                var sm: StandardMaterial3D = dup
                if nm == "kit_primary":
                    sm.albedo_color = c1
                elif nm == "kit_secondary":
                    sm.albedo_color = c2
                elif is_char and nm == "shirt":
                    sm.albedo_color = c1
                elif is_char and nm == "trousers":
                    sm.albedo_color = c1.darkened(0.35)
                sm.roughness = 0.9
            mi.set_surface_override_material(i, dup)


const FaceS := preload("res://face.gd")
const SKIN_TONES := [Color(1.55, 1.4, 1.3), Color(1.35, 1.22, 1.12), Color(1.15, 1.07, 1.02), Color(1.0, 1.0, 1.0), Color(0.75, 0.7, 0.7), Color(0.5, 0.47, 0.5)]


## Shift the one realistic head/body toward the player's skin tone.
func tone_skin(root: Node, tone: int) -> void:
    var list: Array = []
    all_meshes(root, list)
    for mi in list:
        var mesh: Mesh = mi.mesh
        if mesh == null:
            continue
        for i in mesh.get_surface_count():
            var m: Material = mi.get_surface_override_material(i)
            if m is StandardMaterial3D and m.resource_name == "skin":
                (m as StandardMaterial3D).albedo_color = SKIN_TONES[clampi(tone, 0, SKIN_TONES.size() - 1)]


## Gear made in code (gearmesh.gd) rather than loaded from the pack.
const BUILT_GEAR := {
    "gear_helmet.glb": {"attachBone": "head"},
    "gear_keeper_glove_left.glb": {"attachBone": "leftHand"},
    "gear_keeper_glove_right.glb": {"attachBone": "rightHand"},
}


func gear_node(file_name: String, c1: Color, c2: Color) -> Node3D:
    if file_name == "gear_helmet.glb":
        return GearMesh.helmet(c1)
    if file_name.begins_with("gear_keeper_glove_"):
        return GearMesh.glove(c1, 1.0 if file_name.ends_with("left.glb") else -1.0)
    if not misc_index.has(file_name):
        return null
    var scene: Node = load_glb(_misc_bytes(file_name))
    if scene == null:
        return null
    tint(scene, c1, c2, false)
    var holder := Node3D.new()
    holder.add_child(scene)
    return holder


## How far the surface moves along its normals for each body shape (metres). The skeleton is untouched.
const SHAPE_OFFSET := {"slim": -0.009, "medium": 0.0, "heavy": 0.022}
## Parts that keep their size whatever the build: head, hands and feet.
const KEEP_BONES := ["Occipital", "Phalanx", "Metacarpal", "Capitate", "Talus", "Toe_"]
var _shape_cache: Dictionary = {}


## Makes a slimmer or heavier copy of the body mesh. Bones and weights are the same, so every animation still fits.
func shape_body(root: Node, lod_name: String, shape: String) -> void:
    var off: float = float(SHAPE_OFFSET.get(shape, 0.0))
    if off == 0.0:
        return
    var list: Array = []
    all_meshes(root, list)
    var n: int = 0
    for mi in list:
        var key: String = "%s:%s:%d" % [lod_name, shape, n]
        n += 1
        if not _shape_cache.has(key):
            _shape_cache[key] = _offset_mesh(mi as MeshInstance3D, off)
        (mi as MeshInstance3D).mesh = _shape_cache[key]


func _offset_mesh(mi: MeshInstance3D, off: float) -> ArrayMesh:
    var src: ArrayMesh = mi.mesh as ArrayMesh
    var keep := {}
    if mi.skin != null:
        for i in mi.skin.get_bind_count():
            var bn: String = String(mi.skin.get_bind_name(i))
            if bn == "":
                var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
                if skel != null:
                    bn = skel.get_bone_name(mi.skin.get_bind_bone(i))
            for k in KEEP_BONES:
                if bn.contains(k):
                    keep[i] = true
    var out := ArrayMesh.new()
    for s in src.get_surface_count():
        var a: Array = src.surface_get_arrays(s)
        var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        var bones = a[Mesh.ARRAY_BONES]
        var w = a[Mesh.ARRAY_WEIGHTS]
        var per: int = bones.size() / v.size() if bones != null else 0
        # vertices split along seams move together, so no cracks open up
        var sum := {}
        for i in v.size():
            sum[v[i]] = (sum.get(v[i], Vector3.ZERO) as Vector3) + nor[i]
        for i in v.size():
            var held: float = 0.0
            for j in per:
                if keep.has(int(bones[i * per + j])):
                    held += float(w[i * per + j])
            # the head keeps its shape: pushing it out turns the nose and lips into blobs
            var neck: float = 1.0 - smoothstep(1.43, 1.49, v[i].y)
            v[i] += (sum[v[i]] as Vector3).normalized() * off * clampf(1.0 - held, 0.0, 1.0) * neck
        a[Mesh.ARRAY_VERTEX] = v
        var flags: int = src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
        out.surface_set_material(s, src.surface_get_material(s))
        out.surface_set_name(s, src.surface_get_name(s))
    return out


## Create a character. opts: left_handed (bool), gear (Array of file names),
## shape ("slim", "medium", "heavy"), height (metres), skin (0..5); empty values use the chosen look.
func make_actor(char_index: int, c1: Color, c2: Color, opts: Dictionary = {}) -> Node3D:
    var actor = ActorScript.new()
    if not ok:
        actor.build_fallback(c1)
        return actor
    var ci: int = clampi(char_index, 0, char_info.size() - 1)
    var fn: String = "char_%02d.glb" % (ci + 1)
    var new_body: bool = false
    var lod_fn: String = "fox_%s.glb" % String(opts.get("lod", "s"))
    if chars_index.has(lod_fn):
        fn = lod_fn
        new_body = true
    var scene: Node = load_glb(_entry(chars_file, chars_index, chars_base, fn))
    if scene == null:
        note("Could not build " + fn)
        actor.build_fallback(c1)
        return actor
    var ch: float = float(opts.get("height", 0.0))
    if ch <= 0.0:
        ch = float(char_info[ci].get("height", 1.75))
    if new_body:
        var shape: String = String(opts.get("shape", ""))
        if shape == "":
            shape = String(char_info[ci].get("build", "medium"))
        shape_body(scene, lod_fn, shape)
    tint(scene, c1, c2, true)
    if new_body:
        var skin: int = int(opts.get("skin", -1))
        tone_skin(scene, skin if skin >= 0 else int(char_info[ci].get("skinTone", 3)))
        var hatted: bool = false
        for g in opts.get("gear", []):
            hatted = hatted or String(g).contains("helmet") or String(g).contains("cap") or String(g).contains("hat")
        var shape_name: String = String(opts.get("shape", ""))
        if shape_name == "":
            shape_name = String(char_info[ci].get("build", "medium"))
        FaceS.apply(scene, lod_fn, shape_name, FaceS.face_of(ci, opts.get("face", {})), hatted)
        scene.scale = Vector3.ONE * (ch / 1.684)
    actor.setup(scene, ch)
    if opts.get("left_handed", false):
        actor.set_mirror(true)
    for g in opts.get("gear", []):
        actor.attach_gear(String(g), c1, c2)
    return actor


func clip_ok(name: String) -> bool:
    return clips.has(name)

var _tex_cache: Dictionary = {}


## A texture packed in misc.dat (stored as tex_<name>.png).
func env_tex(tex_name: String) -> ImageTexture:
    if _tex_cache.has(tex_name):
        return _tex_cache[tex_name]
    var b: PackedByteArray = _misc_bytes("tex_%s.png" % tex_name)
    if b.size() == 0:
        return null
    var img := Image.new()
    if img.load_png_from_buffer(b) != OK:
        return null
    img.generate_mipmaps()
    var t := ImageTexture.create_from_image(img)
    _tex_cache[tex_name] = t
    return t


## A scene packed in misc.dat (stadium, boards, scoreboard...).
func env_scene(file_name: String) -> Node:
    var b: PackedByteArray = _misc_bytes(file_name)
    if b.size() == 0:
        return null
    return load_glb(b)


func find_named(root: Node, node_name: String) -> Node:
    if String(root.name) == node_name:
        return root
    for c in root.get_children():
        var r: Node = find_named(c, node_name)
        if r != null:
            return r
    return null
