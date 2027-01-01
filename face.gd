extends RefCounted
## Faces for the fox body. tools/face_bake.py leaves clean skin (alpha of the texture = hair);
## the shader below draws eyes, brows and beard, and the mesh is nudged for hair, nose, ears and jaw.
## Everything stays on the same skeleton.

const OPTIONS := {
    "hair": ["Short", "Crew cut", "Shaved", "Quiff", "Thick", "Curly"],
    "haircol": ["Black", "Dark brown", "Brown", "Light brown", "Blond", "Grey"],
    "eyes": ["Normal", "Narrow", "Wide"],
    "eyecol": ["Dark brown", "Brown", "Hazel", "Green", "Blue", "Grey"],
    "brows": ["Natural", "Thick", "Thin", "Arched", "Straight"],
    "beard": ["Clean shaven", "Stubble", "Short beard", "Full beard", "Moustache", "Goatee"],
    "nose": ["Normal", "Broad", "Narrow", "Long", "Button"],
    "ears": ["Normal", "Small", "Large", "Sticking out"],
    "jaw": ["Normal", "Broad jaw", "Slim face"],
}
const LABELS := {"hair": "HAIR", "haircol": "HAIR COLOUR", "eyes": "EYES", "eyecol": "EYE COLOUR", "brows": "EYEBROWS",
    "beard": "BEARD", "nose": "NOSE", "ears": "EARS", "jaw": "FACE"}
## How often each choice turns up among players who have not been edited.
const ODDS := {
    "hair": [40, 20, 5, 15, 12, 8], "haircol": [55, 28, 10, 4, 1, 2], "eyes": [60, 20, 20], "eyecol": [50, 30, 10, 4, 3, 3],
    "brows": [35, 25, 12, 14, 14], "beard": [22, 26, 22, 14, 9, 7], "nose": [40, 18, 16, 14, 12], "ears": [55, 18, 17, 10], "jaw": [50, 25, 25],
}
const HAIR_COLOURS := [Color(0.115, 0.1, 0.095), Color(0.18, 0.125, 0.09), Color(0.3, 0.2, 0.12), Color(0.46, 0.33, 0.19), Color(0.72, 0.57, 0.33), Color(0.52, 0.51, 0.5)]
const EYE_COLOURS := [Color(0.19, 0.1, 0.05), Color(0.34, 0.19, 0.08), Color(0.45, 0.35, 0.13), Color(0.27, 0.42, 0.25), Color(0.27, 0.45, 0.66), Color(0.45, 0.5, 0.55)]
const X0 := -0.004

const CODE := """
shader_type spatial;
render_mode CULL;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tone : source_color = vec4(1.0);
uniform vec4 hair_col : source_color;
uniform vec4 eye_col : source_color;
uniform float eye_open = 1.0;
uniform float eye_w = 1.0;
uniform float brow_thick = 1.0;
uniform float brow_arch = 1.0;
uniform float brow_slope = 0.0;
uniform float hair_cover = 1.0;
uniform float beard_cheek = 0.0;
uniform float beard_chin = 0.0;
uniform float beard_tache = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float grain(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float inside(float d, float soft) { return 1.0 - smoothstep(-soft, soft, d); }
// colours written as screen (sRGB) values, whichever space the renderer lights in
vec3 paint(vec3 c, bool srgb) { return srgb ? c : pow(c, vec3(2.2)); }

void fragment() {
    vec4 t = texture(albedo_tex, UV);
    vec3 col = t.rgb * tone.rgb;
    float v = (OUTPUT_IS_SRGB ? t.r : pow(max(t.r, 0.0), 0.4545)) * 255.0 / 60.0;
    vec3 hair = hair_col.rgb * (OUTPUT_IS_SRGB ? v : v * v);
    col = mix(col, hair, t.a * hair_cover);

    vec2 p = UV2;
    float x = p.x;
    float y = p.y;
    float ax = abs(x);
    float aa = max(fwidth(x) + fwidth(y), 0.00025) * 0.7;
    float face = COLOR.r;
    if (face > 0.01 && ax < 0.075 && y > 1.43 && y < 1.61) {
        vec3 dark = mix(hair_col.rgb, paint(vec3(0.09, 0.06, 0.05), OUTPUT_IS_SRGB), 0.35);

        // beard and moustache
        float skin_only = 1.0 - t.a * hair_cover;
        float lips = inside(length(vec2(x / 0.027, (y - 1.491) / 0.0105)) - 1.0, 0.18);
        float tache = inside(length(vec2(x / 0.029, (y - 1.5015 + ax * ax * 9.0) / 0.0052)) - 1.0, 0.3);
        float chin = inside(length(vec2(x / 0.031, (y - 1.464) / 0.019)) - 1.0, 0.3);
        float line = 1.486 + max(ax - 0.026, 0.0) * 1.35;
        float cheek = inside(y - line, 0.006) * smoothstep(1.438, 1.452, y);
        float g = grain(p * 2100.0);
        float strands = 0.72 + 0.56 * grain(vec2(x * 1500.0, y * 600.0));
        float b = max(max(cheek * beard_cheek, chin * beard_chin), tache * beard_tache);
        float cover = b >= 0.5 ? b * clamp(0.8 + 0.4 * g, 0.0, 1.0) : b * (0.65 + 0.7 * g);   // stubble is a shadow, not dots
        col = mix(col, dark * strands, clamp(cover, 0.0, 0.97) * (1.0 - lips) * skin_only * face);

        // eyebrows
        float bx = (ax - 0.0325) / 0.02;
        float by = 1.5705 + brow_arch * 0.0032 * (1.0 - bx * bx) + brow_slope * (ax - 0.03);
        float bt = 0.0034 * brow_thick * (1.0 - 0.5 * smoothstep(0.034, 0.052, ax));
        float brow = inside(abs(y - by) - bt, 0.0011 + aa) * smoothstep(0.009, 0.015, ax) * (1.0 - smoothstep(0.047, 0.054, ax));
        float hairs = 0.55 + 0.75 * grain(vec2((x - y * sign(x)) * 1400.0, (y + ax * 0.5) * 3800.0));
        col = mix(col, dark, clamp(brow * hairs, 0.0, 0.93) * face);

        // eyes
        float w = 0.0122 * eye_w;
        float dx = ax - 0.0303;
        float dy = y - 1.5563 - dx * 0.07;
        float k = clamp(1.0 - (dx / w) * (dx / w), 0.0, 1.0);
        float up = 0.0049 * eye_open * pow(k, 0.7);
        float low = 0.0034 * eye_open * k;
        float span = inside(abs(dx) - w, aa);
        float open = inside(dy - up, aa) * inside(-dy - low, aa) * span;
        // lids: a soft crease above and the shade of the socket
        col *= 1.0 - 0.3 * inside(abs(dy - up - 0.0032) - 0.0006, 0.0009) * span * k * face;
        col = mix(col, col * vec3(1.07, 1.03, 1.0), inside(abs(dy - up - 0.0014) - 0.0009, 0.0008) * span * k * face);
        vec3 eye = paint(vec3(0.80, 0.76, 0.73), OUTPUT_IS_SRGB) * (0.5 + 0.5 * smoothstep(0.0, 0.7, k));
        eye = mix(eye, paint(vec3(0.72, 0.45, 0.42), OUTPUT_IS_SRGB), smoothstep(0.0075, 0.012, -dx) * 0.6);
        vec2 ip = vec2(dx + 0.0001, y - 1.5568);
        float r = length(ip);
        vec3 iris = eye_col.rgb * (0.75 + 0.5 * grain(vec2(atan(ip.y, ip.x) * 9.0, 0.0)));
        iris *= 1.0 - 0.6 * smoothstep(0.0034, 0.0047, r);
        eye = mix(eye, iris, inside(r - 0.0046, aa));
        eye = mix(eye, vec3(0.004), inside(r - 0.0019, aa));
        float shine = inside(length(vec2(x - sign(x) * 0.0303 - 0.0015, y - 1.5583)) - 0.0008, aa);
        eye = mix(eye, vec3(0.75), shine);
        eye *= 1.0 - 0.45 * smoothstep(up - 0.0024, up, dy);
        col = mix(col, eye, open * face);
        float lash = inside(abs(dy - up - 0.0003) - 0.00075, aa) * inside(abs(dx) - w - 0.0008, aa);
        col = mix(col, paint(vec3(0.11, 0.07, 0.05), OUTPUT_IS_SRGB), lash * 0.92 * face);
        float under = inside(abs(dy + low + 0.0002) - 0.00035, aa) * span;
        col = mix(col, paint(vec3(0.36, 0.2, 0.16), OUTPUT_IS_SRGB), under * 0.55 * face);
    }
    ALBEDO = col;
    ROUGHNESS = 0.9;
    SPECULAR = 0.35;
}
"""

static var _shaders: Dictionary = {}
static var _meshes: Dictionary = {}
static var _images: Dictionary = {}


## The face of a squad look: the same player always gets the same one; `chosen` overrides parts.
static func face_of(char_index: int, chosen: Dictionary = {}) -> Dictionary:
    var out: Dictionary = {}
    var n: int = 0
    for key in OPTIONS:
        n += 1
        var odds: Array = ODDS[key]
        var total: int = 0
        for o in odds:
            total += int(o)
        var roll: int = absi(("%d:%s:%d" % [char_index * 7919, key, n * 31]).hash()) % total
        var pick: int = 0
        while roll >= int(odds[pick]):
            roll -= int(odds[pick])
            pick += 1
        if chosen.has(key):
            pick = clampi(int(chosen[key]), 0, (OPTIONS[key] as Array).size() - 1)
        out[key] = pick
    return out


static func apply(root: Node, lod_name: String, shape: String, f: Dictionary, hatted: bool) -> void:
    var list: Array = []
    _meshes_under(root, list)
    var n: int = 0
    for node in list:
        var mi := node as MeshInstance3D
        var mesh := mi.mesh as ArrayMesh
        if mesh == null:
            continue
        for i in mesh.get_surface_count():
            var m: Material = mi.get_surface_override_material(i)
            if not (m is StandardMaterial3D) or m.resource_name != "skin":
                continue
            var std := m as StandardMaterial3D
            var tex: Texture2D = std.albedo_texture
            if tex == null:
                continue
            var hair: int = int(f["hair"])
            if hatted and hair >= 3:
                hair = 0     # nothing may poke through a helmet or cap
            var key: String = "%s:%s:%d:%d:%d:%d:%d" % [lod_name, shape, n, hair, int(f["nose"]), int(f["ears"]), int(f["jaw"])]
            if not _meshes.has(key):
                _meshes[key] = _morph(mesh, i, _image(lod_name, tex), hair, int(f["nose"]), int(f["ears"]), int(f["jaw"]))
            mi.mesh = _meshes[key]
            mi.set_surface_override_material(i, _material(std, tex, f, hair))
        n += 1


static func _meshes_under(node: Node, out: Array) -> void:
    if node is MeshInstance3D:
        out.append(node)
    for c in node.get_children():
        _meshes_under(c, out)


static func _image(lod_name: String, tex: Texture2D) -> Image:
    if not _images.has(lod_name):
        var img: Image = tex.get_image()
        if img.is_compressed():
            img.decompress()
        _images[lod_name] = img
    return _images[lod_name]


static func _material(std: StandardMaterial3D, tex: Texture2D, f: Dictionary, hair: int) -> ShaderMaterial:
    var cull: String = "cull_disabled" if std.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back"
    if not _shaders.has(cull):
        var sh := Shader.new()
        sh.code = CODE.replace("render_mode CULL;", "render_mode %s;" % cull)
        _shaders[cull] = sh
    var m := ShaderMaterial.new()
    m.shader = _shaders[cull]
    m.resource_name = "skin"
    m.set_shader_parameter("albedo_tex", tex)
    m.set_shader_parameter("tone", std.albedo_color)
    m.set_shader_parameter("hair_col", HAIR_COLOURS[int(f["haircol"])])
    m.set_shader_parameter("eye_col", EYE_COLOURS[int(f["eyecol"])])
    var eyes: int = int(f["eyes"])
    m.set_shader_parameter("eye_open", [1.0, 0.7, 1.28][eyes])
    m.set_shader_parameter("eye_w", [1.0, 1.02, 1.06][eyes])
    var brows: int = int(f["brows"])
    m.set_shader_parameter("brow_thick", [1.0, 1.45, 0.66, 0.95, 1.1][brows])
    m.set_shader_parameter("brow_arch", [1.0, 0.8, 1.0, 1.9, 0.1][brows])
    m.set_shader_parameter("brow_slope", [0.0, 0.02, 0.0, 0.04, -0.02][brows])
    m.set_shader_parameter("hair_cover", [1.0, 0.86, 0.3, 1.0, 1.0, 1.0][hair])
    var beard: int = int(f["beard"])
    m.set_shader_parameter("beard_cheek", [0.0, 0.3, 0.72, 1.0, 0.0, 0.0][beard])
    m.set_shader_parameter("beard_chin", [0.0, 0.32, 0.75, 1.0, 0.0, 0.85][beard])
    m.set_shader_parameter("beard_tache", [0.0, 0.34, 0.78, 1.0, 0.9, 0.85][beard])
    return m


static func _bump(d: Vector3, r: Vector3) -> float:
    var q: float = Vector3(d.x / r.x, d.y / r.y, d.z / r.z).length_squared()
    return exp(-q)


## A copy of the mesh with face coordinates on the skin surface and the chosen shapes applied.
static func _morph(src: ArrayMesh, skin_surface: int, img: Image, hair: int, nose: int, ears: int, jaw: int) -> ArrayMesh:
    var out := ArrayMesh.new()
    var w: int = img.get_width()
    var h: int = img.get_height()
    for s in src.get_surface_count():
        var a: Array = src.surface_get_arrays(s)
        var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        if s == skin_surface:
            var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
            var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
            var uv2 := PackedVector2Array()
            var col := PackedColorArray()
            uv2.resize(v.size())
            col.resize(v.size())
            # vertices split along texture seams move together, so no cracks open up
            var sum: Dictionary = {}
            var mask: Dictionary = {}
            for i in v.size():
                if v[i].y < 1.43:
                    continue
                var alpha: float = img.get_pixel(clampi(int(uv[i].x * w), 0, w - 1), clampi(int(uv[i].y * h), 0, h - 1)).a
                sum[v[i]] = (sum.get(v[i], Vector3.ZERO) as Vector3) + nor[i]
                mask[v[i]] = maxf(float(mask.get(v[i], 0.0)), alpha)
            for i in v.size():
                var p: Vector3 = v[i]
                var x: float = p.x - X0
                uv2[i] = Vector2(x, p.y)
                col[i] = Color(smoothstep(0.03, 0.055, p.z) if p.y > 1.43 and p.y < 1.66 else 0.0, 0.0, 0.0)
                if p.y < 1.43:
                    continue
                var n: Vector3 = (sum[p] as Vector3).normalized()
                var hm: float = float(mask[p])
                var d := Vector3.ZERO
                match hair:
                    1:
                        d -= n * 0.008 * hm
                    2:
                        d -= n * 0.013 * hm
                    3:
                        d.y += 0.022 * hm * smoothstep(1.625, 1.665, p.y) * smoothstep(-0.02, 0.07, p.z)
                    4:
                        d += n * 0.011 * hm
                    5:
                        var curl: float = sin(p.x * 420.0) * sin(p.y * 390.0) * sin(p.z * 450.0)
                        d += n * (0.011 + 0.007 * curl) * hm
                var tip: float = _bump(Vector3(x, p.y - 1.521, p.z - 0.128), Vector3(0.02, 0.022, 0.028))
                match nose:
                    1:
                        d.x += x * 0.34 * tip
                    2:
                        d.x -= x * 0.3 * tip
                    3:
                        d += Vector3(0.0, -0.005, 0.006) * tip
                    4:
                        d += Vector3(x * 0.08, 0.004, -0.007) * tip
                if ears != 0 and absf(x) > 0.064:
                    var c := Vector3(signf(x) * 0.068 + X0, 1.539, -0.003)
                    var near: float = clampf(1.4 - ((p - c) / Vector3(0.04, 0.042, 0.03)).length(), 0.0, 1.0)
                    match ears:
                        1:
                            d += (c - p) * 0.22 * near
                        2:
                            d += (p - c) * 0.24 * near
                        3:
                            d.x += signf(x) * maxf(absf(x) - 0.068, 0.0) * 0.5 * near
                if jaw != 0:
                    var low: float = smoothstep(1.445, 1.475, p.y) * (1.0 - smoothstep(1.52, 1.56, p.y))
                    d.x += x * (0.09 if jaw == 1 else -0.08) * low
                v[i] = p + d
            a[Mesh.ARRAY_VERTEX] = v
            a[Mesh.ARRAY_TEX_UV2] = uv2
            a[Mesh.ARRAY_COLOR] = col
        var flags: int = src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
        # no material on the shared mesh: it would keep the first player's textures in memory;
        # every surface already has the player's own override material
        out.surface_set_name(s, src.surface_get_name(s))
    return out
