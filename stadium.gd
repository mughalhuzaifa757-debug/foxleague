extends Node3D
## The stadium: grass, pitch, stumps, stands, crowd, pavilion, sky, moving sun, moon, floodlights, clouds, rain.

const BOUNDARY := 62.0
const STUMP_Z := 10.06

const GROUND_SHADER := """
shader_type spatial;
uniform vec3 c1 = vec3(0.13, 0.36, 0.14);
uniform vec3 c2 = vec3(0.17, 0.43, 0.17);
uniform float wet = 0.0;
uniform float use_tex = 0.0;
uniform vec3 tint = vec3(1.0);
uniform sampler2D stripes : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D worn : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    float r = length(wp.xz);
    float stripe = step(0.5, fract(wp.x / 5.0));
    float ring = step(0.5, fract(r / 7.0));
    float mow = mix(stripe, ring, smoothstep(30.0, 34.0, r));
    vec3 col = mix(c1, c2, mow * 0.8);
    float n1 = vn(wp.xz * 0.35);
    float n2 = vn(wp.xz * 2.3);
    float n3 = vn(wp.xz * 11.0);
    col *= 0.86 + 0.16 * n1 + 0.08 * n2 + 0.06 * n3;
    col = mix(col, col * vec3(1.15, 1.05, 0.7), smoothstep(0.62, 0.9, n1) * 0.35);
    if (use_tex > 0.5) {
        vec2 uv = wp.xz / 20.0;
        vec3 t = texture(stripes, uv).rgb;
        vec3 wn2 = texture(worn, uv * 0.8 + 0.3).rgb;
        float endm = (1.0 - smoothstep(4.0, 10.0, abs(wp.x))) * smoothstep(8.0, 11.0, abs(wp.z)) * (1.0 - smoothstep(14.0, 24.0, abs(wp.z)));
        vec3 tc = mix(t, wn2, endm * 0.85);
        float far = smoothstep(18.0, 40.0, r);
        tc = mix(tc, t, far * 0.0);
        col = tc * tint * (0.9 + 0.2 * n1);
    }
    col *= 1.0 - smoothstep(60.0, 66.0, r) * 0.25;
    col *= 1.0 - wet * 0.25;
    ALBEDO = col;
    ROUGHNESS = 1.0;
}
"""

const STAND_SHADER := """
shader_type spatial;
varying vec3 wp;
varying vec3 wn;
float h(float x) { return fract(sin(x * 12.9898) * 43758.5453); }
void vertex() {
    wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wn = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}
void fragment() {
    vec3 col;
    float ang = atan(wp.z, wp.x);
    if (wn.y > 0.6) {
        float blk = floor(ang * 55.0);
        float k = h(blk);
        vec3 seat = k < 0.5 ? vec3(0.12, 0.22, 0.45) : (k < 0.8 ? vec3(0.85, 0.85, 0.88) : vec3(0.7, 0.15, 0.12));
        float row = step(0.18, fract(length(wp.xz) * 0.45));
        col = seat * (0.55 + 0.45 * row);
    } else {
        float band = step(0.08, fract(wp.y * 0.5));
        col = vec3(0.42, 0.43, 0.46) * (0.7 + 0.3 * band);
        col *= 0.8 + 0.2 * h(floor(ang * 70.0));
    }
    ALBEDO = col * COLOR.rgb * 1.6;
    ROUGHNESS = 1.0;
}
"""

const PITCH_SHADER := """
shader_type spatial;
uniform vec3 base = vec3(0.7, 0.6, 0.42);
uniform float wear = 0.2;
uniform float grass = 0.0;
uniform float wet = 0.0;
uniform float use_tex = 0.0;
uniform sampler2D ptex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    vec3 col = base;
    float n = h(floor(wp.xz * 8.0));
    col *= 0.93 + 0.1 * n;
    if (use_tex > 0.5) {
        vec3 t = texture(ptex, wp.xz / 3.2).rgb;
        col = clamp(base * (t / vec3(0.80, 0.70, 0.52)), 0.0, 1.0) * (0.95 + 0.1 * n);
    }
    float crack = smoothstep(0.93, 1.0, abs(sin(wp.x * 38.0 + sin(wp.z * 5.0) * 3.0)));
    col = mix(col, col * 0.55, crack * wear);
    col = mix(col, vec3(0.28, 0.5, 0.2), grass * (0.35 + 0.3 * n));
    col *= 1.0 - wet * 0.3;
    float az = abs(wp.z);
    float line = 0.0;
    if (abs(az - 8.84) < 0.025 || abs(az - 10.06) < 0.025) line = 1.0;
    if (abs(abs(wp.x) - 1.32) < 0.025 && az > 8.84 && az < 11.0) line = 1.0;
    col = mix(col, vec3(0.95), line);
    ALBEDO = col;
    ROUGHNESS = 1.0;
}
"""

const MOON_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 light_dir = vec3(1.0, 0.0, 0.3);
varying vec3 wn;
void vertex() { wn = normalize((MODEL_NORMAL_MATRIX * NORMAL)); }
void fragment() {
    float l = dot(normalize(wn), normalize(light_dir));
    float lit = smoothstep(-0.05, 0.1, l);
    vec3 c = mix(vec3(0.05, 0.06, 0.09), vec3(0.95, 0.93, 0.8), lit);
    ALBEDO = c;
}
"""

const SEAT_BLOCK_SHADER := """
shader_type spatial;
uniform vec3 c1 = vec3(0.10, 0.28, 0.60);
uniform vec3 c2 = vec3(0.95, 0.52, 0.12);
uniform float dim = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
    float r = length(wp.xz);
    float ang = atan(wp.z, wp.x);
    float sec = floor(ang * 16.0 / 3.14159);
    float aisle = step(0.9, fract(ang * 16.0 / 3.14159));
    float row = fract(r / 0.85);
    vec3 col = mix(c1, c2, step(0.5, fract(sec * 0.5)));
    col *= 0.62 + 0.38 * step(0.3, row);
    col = mix(col, vec3(0.45, 0.46, 0.5), aisle);
    float wall = 1.0 - smoothstep(0.55, 0.8, NORMAL.y * 0.0 + abs(dot(normalize(NORMAL), vec3(0.0, 1.0, 0.0))));
    col = mix(col, vec3(0.42, 0.43, 0.47), wall * 0.0);
    ALBEDO = col * dim;
    ROUGHNESS = 1.0;
    EMISSION = col * dim * 0.12;
}
"""

const TERRACE_SHADER := """
shader_type spatial;
uniform float dim = 1.0;
uniform int rows3d = 2;
varying vec3 wp;
varying vec3 wn;
float hh(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
    wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
    float r = length(wp.xz);
    float ang = atan(wp.z, wp.x);
    if (ang < 0.0) { ang += 6.2831853; }
    float W = 6.2831853 / 24.0;
    float sec = floor(ang / W);
    float sa = (ang - sec * W) / W;
    float rowf = (r - 66.0) / 0.8;
    float row = floor(rowf);
    float v = fract(rowf);
    vec3 conc = vec3(0.63, 0.64, 0.67);
    vec3 col = conc;
    if (wn.y > 0.5) {
        col = conc * (0.93 + 0.07 * hh(vec2(sec, row)));
        float m = 0.045;
        if (sa < m * 0.5 || sa > 1.0 - m * 0.5) { col = vec3(0.86, 0.87, 0.9); }
        else if (sa > m && sa < 1.0 - m && row >= float(rows3d) && row < 40.0) {
            float n = floor(6.2831853 / 24.0 * (66.0 + (row + 0.5) * 0.8) * (1.0 - 2.0 * m) / 0.6);
            float uu = (sa - m) / (1.0 - 2.0 * m) * n;
            float u = fract(uu);
            float k = floor(uu);
            int pi = int(mod(sec, 4.0));
            vec3 cc = vec3(0.1, 0.32, 0.75);
            if (pi == 1) { cc = vec3(0.96, 0.52, 0.1); }
            else if (pi == 2) { cc = vec3(0.97, 0.82, 0.15); }
            else if (pi == 3) { cc = vec3(0.93, 0.93, 0.95); }
            float inx = step(0.12, u) * step(u, 0.88);
            float seat = inx * step(0.08, v) * step(v, 0.62);
            float back = inx * step(0.62, v) * step(v, 0.95);
            col = mix(col, cc, seat);
            col = mix(col, cc * 0.7, back);
            float occ = step(hh(vec2(k + sec * 41.0, row)), 0.65);
            float hs = hh(vec2(k * 3.1 + sec, row * 1.7));
            vec3 shirt = vec3(hh(vec2(hs, 1.0)), hh(vec2(hs, 2.0)), hh(vec2(hs, 3.0))) * 0.8 + 0.1;
            float body = occ * step(0.2, u) * step(u, 0.8) * step(0.12, v) * step(v, 0.55);
            col = mix(col, shirt, body);
            float head = occ * step(length(vec2(u - 0.5, (v - 0.74) * 1.2)), 0.16);
            col = mix(col, vec3(0.7, 0.5, 0.36), head);
        }
    } else {
        col = conc * 0.8;
    }
    ALBEDO = col * dim;
    ROUGHNESS = 1.0;
}
"""

const CROWD_CARD_SHADER := """
shader_type spatial;
uniform float excite = 1.0;
uniform float dim = 1.0;
varying vec4 vc;
varying vec3 shirt;
void vertex() {
    vc = COLOR;
    shirt = INSTANCE_CUSTOM.rgb;
    float ph = INSTANCE_CUSTOM.a * 40.0;
    float up = step(0.5, fract(ph * 1.37)) * abs(sin(TIME * 3.0 + ph)) * 0.22 * excite;
    VERTEX.y += up * step(0.0, VERTEX.y - 0.45) ;
}
void fragment() {
    vec3 c = vc.rgb;
    if (vc.a < 0.5) { c = shirt; }
    ALBEDO = c * dim;
    ROUGHNESS = 1.0;
}
"""

const CROWD_SHADER := """
shader_type spatial;
uniform float excite = 1.0;
void vertex() {
    float ph = float(INSTANCE_ID) * 1.713;
    VERTEX.y += abs(sin(TIME * 2.5 + ph)) * 0.16 * excite * step(0.5, fract(ph));
}
void fragment() {
    ALBEDO = COLOR.rgb;
    ROUGHNESS = 1.0;
}
"""

var quality: int = 1
var ad_boards: Node = null
var screen_faces: Array = []
var screen_labels: Array = []
var weather: Dictionary = {}
var pitch_info: Dictionary = {}
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var moon: MeshInstance3D
var moon_mat: ShaderMaterial
var rain: GPUParticles3D
var clouds: Array = []
var flood_lights: Array = []
var flood_glow: Array = []
var crowd_mat: ShaderMaterial
var seats: Array = []
var staff_spots: Array = []
var door := Vector3(-64.0, 0.0, 0.0)
var ready_spot := Vector3(-66.5, 0.0, 2.5)
var stumps := {"bat": [], "bowl": []}
var stump_home := {}
var stump_tw: Tween = null
var is_night: bool = false
var sun_base_energy: float = 1.0


func build(w: Dictionary, p: Dictionary, moon_phase: int) -> void:
    weather = w
    pitch_info = p
    quality = Settings.preset
    is_night = bool(w["night"])
    _build_sky_and_light(moon_phase)
    _build_ground()
    _build_stumps()
    _build_lines()
    if not _build_bowl():
        _build_stands()
        _build_pavilion()
        _build_floodlights()
    _build_clouds()
    if bool(w["rain"]):
        _build_rain()
    set_progress(0.0)


func _mat(c: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = 1.0
    return m


func _box(size: Vector3, c: Color, pos: Vector3, parent: Node = null) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = _mat(c)
    mi.position = pos
    if parent == null:
        add_child(mi)
    else:
        parent.add_child(mi)
    return mi


func _build_sky_and_light(moon_phase: int) -> void:
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky_mat = ProceduralSkyMaterial.new()
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    var id: String = String(weather["id"])
    var top := Color(0.25, 0.5, 0.9)
    var hor := Color(0.66, 0.8, 0.95)
    var amb := Color(0.78, 0.8, 0.85)
    var amb_e: float = 0.75
    sun_base_energy = 1.1
    var sun_col := Color(1.0, 0.96, 0.88)
    if id == "cloudy":
        top = Color(0.5, 0.55, 0.62)
        hor = Color(0.72, 0.74, 0.77)
        sun_base_energy = 0.55
        amb_e = 0.95
    elif id == "rainy":
        top = Color(0.3, 0.33, 0.38)
        hor = Color(0.46, 0.49, 0.52)
        sun_base_energy = 0.75
        amb = Color(0.78, 0.8, 0.85)
        amb_e = 1.35
        env.fog_enabled = true
        env.fog_light_color = Color(0.6, 0.63, 0.67)
        env.fog_density = 0.003
        env.adjustment_enabled = true
        env.adjustment_brightness = 1.15
        env.adjustment_contrast = 1.08
    elif id == "night":
        top = Color(0.04, 0.07, 0.18)
        hor = Color(0.12, 0.16, 0.3)
        sun_base_energy = 0.85
        sun_col = Color(0.75, 0.82, 1.0)
        amb = Color(0.5, 0.56, 0.8)
        amb_e = 1.6
        env.adjustment_enabled = true
        env.adjustment_brightness = 1.2
        env.adjustment_contrast = 1.1
        env.adjustment_saturation = 1.1
    sky_mat.sky_top_color = top
    sky_mat.sky_horizon_color = hor
    sky_mat.ground_horizon_color = hor
    sky_mat.ground_bottom_color = hor.darkened(0.3)
    var pano: Texture2D = Assets.env_tex("sky_3" if id == "night" else "sky_0")
    if pano != null:
        var pm := PanoramaSkyMaterial.new()
        pm.panorama = pano
        pm.energy_multiplier = {"sunny": 1.0, "cloudy": 0.72, "rainy": 0.5, "night": 1.0}.get(id, 1.0)
        sky.sky_material = pm
    env.ambient_light_color = amb
    env.ambient_light_energy = amb_e
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    sun = DirectionalLight3D.new()
    sun.light_color = sun_col
    sun.light_energy = sun_base_energy
    sun.directional_shadow_max_distance = 70.0
    sun.shadow_enabled = Settings.shadows
    if id == "sunny":
        sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
    else:
        sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
    add_child(sun)
    if is_night:
        moon = MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 7.0
        sm.height = 14.0
        sm.radial_segments = 24
        sm.rings = 12
        moon.mesh = sm
        moon_mat = ShaderMaterial.new()
        var sh := Shader.new()
        sh.code = MOON_SHADER
        moon_mat.shader = sh
        # phase 0 = quarter, 1 = half, 2 = full: light comes from the side, then from the camera side
        var ld := Vector3(1.0, 0.0, 0.0)
        if moon_phase == 1:
            ld = Vector3(0.75, 0.0, 0.65)
        elif moon_phase == 2:
            ld = Vector3(0.0, 0.0, 1.0)
        moon_mat.set_shader_parameter("light_dir", ld)
        moon.material_override = moon_mat
        moon.position = Vector3(-60.0, 120.0, -230.0)
        add_child(moon)


func _build_ground() -> void:
    var ground := PlaneMesh.new()
    ground.size = Vector2(400.0, 400.0)
    var gm := ShaderMaterial.new()
    var gs := Shader.new()
    gs.code = GROUND_SHADER
    gm.shader = gs
    gm.set_shader_parameter("wet", float(weather["wet"]))
    var tex_a: Texture2D = Assets.env_tex("outfield_stripes")
    var tex_b: Texture2D = Assets.env_tex("outfield_worn")
    if tex_a != null and tex_b != null:
        gm.set_shader_parameter("stripes", tex_a)
        gm.set_shader_parameter("worn", tex_b)
        gm.set_shader_parameter("use_tex", 1.0)
        if is_night:
            gm.set_shader_parameter("tint", Vector3(0.62, 0.72, 0.7))
        elif String(weather["id"]) == "rainy":
            gm.set_shader_parameter("tint", Vector3(0.85, 0.9, 0.85))
    if is_night:
        gm.set_shader_parameter("c1", Vector3(0.13, 0.38, 0.16))
        gm.set_shader_parameter("c2", Vector3(0.17, 0.45, 0.18))
    var gi := MeshInstance3D.new()
    gi.mesh = ground
    gi.material_override = gm
    add_child(gi)

    var rope := TorusMesh.new()
    rope.inner_radius = BOUNDARY - 0.25
    rope.outer_radius = BOUNDARY + 0.25
    rope.rings = 64
    rope.ring_segments = 4
    var ri := MeshInstance3D.new()
    ri.mesh = rope
    ri.material_override = _mat(Color(1, 1, 1))
    ri.position = Vector3(0.0, 0.05, 0.0)
    add_child(ri)

    # ICC: 30-yard (27.43 m) fielding circle, and a painted boundary line just inside the rope
    for rr in [[27.43, 0.09, Color(0.9, 0.95, 0.85)], [BOUNDARY - 0.9, 0.12, Color(1, 1, 1)]]:
        var cm := TorusMesh.new()
        cm.inner_radius = float(rr[0]) - float(rr[1])
        cm.outer_radius = float(rr[0]) + float(rr[1])
        cm.rings = 96
        cm.ring_segments = 3
        var cmi := MeshInstance3D.new()
        cmi.mesh = cm
        cmi.material_override = _mat(rr[2])
        cmi.position = Vector3(0.0, 0.02, 0.0)
        cmi.scale = Vector3(1.0, 0.05, 1.0)
        add_child(cmi)

    var pm := PlaneMesh.new()
    pm.size = Vector2(3.05, 22.4)
    var pmat := ShaderMaterial.new()
    var ps := Shader.new()
    ps.code = PITCH_SHADER
    pmat.shader = ps
    var pc: Color = pitch_info["color"]
    pmat.set_shader_parameter("base", Vector3(pc.r, pc.g, pc.b))
    pmat.set_shader_parameter("wear", float(pitch_info["wear"]))
    pmat.set_shader_parameter("grass", clampf(float(pitch_info["seam"]) - 0.2, 0.0, 1.0))
    pmat.set_shader_parameter("wet", float(weather["wet"]))
    var ptex: Texture2D = Assets.env_tex("pitch")
    if ptex != null:
        pmat.set_shader_parameter("ptex", ptex)
        pmat.set_shader_parameter("use_tex", 1.0)
    var pi := MeshInstance3D.new()
    pi.mesh = pm
    pi.material_override = pmat
    pi.position = Vector3(0.0, 0.012, 0.0)
    add_child(pi)


func _build_stumps() -> void:
    for end in ["bat", "bowl"]:
        var z: float = STUMP_Z if end == "bat" else -STUMP_Z
        var arr: Array = []
        for x in [-0.1, 0.0, 0.1]:
            var cm := CylinderMesh.new()
            cm.top_radius = 0.025
            cm.bottom_radius = 0.025
            cm.height = 0.71
            cm.radial_segments = 6
            var mi := MeshInstance3D.new()
            mi.mesh = cm
            mi.material_override = _mat(Color(0.93, 0.88, 0.7))
            mi.position = Vector3(x, 0.355, z)
            add_child(mi)
            arr.append(mi)
            stump_home[mi] = mi.transform
        for bx in [-0.05, 0.05]:
            var b := _box(Vector3(0.1, 0.02, 0.025), Color(0.95, 0.9, 0.75), Vector3(bx, 0.72, z))
            arr.append(b)
            stump_home[b] = b.transform
        stumps[end] = arr


## Painted lines: popping and bowling creases, return creases, and the wide guidelines.
func _build_lines() -> void:
    var white := Color(0.96, 0.96, 0.94)
    var y: float = 0.016
    for sgn in [-1.0, 1.0]:
        var pz: float = sgn * (STUMP_Z - 1.22)
        _box(Vector3(3.66, 0.003, 0.05), white, Vector3(0.0, y, pz))
        _box(Vector3(2.64, 0.003, 0.05), white, Vector3(0.0, y, sgn * STUMP_Z))
        for sx in [-1.32, 1.32]:
            _box(Vector3(0.05, 0.003, 2.4), white, Vector3(sx, y, sgn * (STUMP_Z - 0.6)))
    # wide guidelines: 0.89 m either side of the middle stump, at both ends (ICC white-ball marking)
    var guide := Color(0.98, 0.9, 0.35)
    for sgn in [-1.0, 1.0]:
        for sx in [-0.89, 0.89]:
            _box(Vector3(0.04, 0.003, 2.4), guide, Vector3(sx, y + 0.001, sgn * (STUMP_Z - 0.6)))


func hit_stumps(end: String) -> void:
    var A: Dictionary = Assets.stump_anim
    if A.is_empty():
        for n in stumps[end]:
            var tw := create_tween()
            var tgt: Vector3 = (n as Node3D).position + Vector3(randf_range(-0.5, 0.5), randf_range(0.1, 0.6), randf_range(-1.0, 1.0) * (1.0 if end == "bat" else -1.0))
            tw.set_parallel(true)
            tw.tween_property(n, "position", tgt, 0.5)
            tw.tween_property(n, "rotation", Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)), 0.5)
        return
    var dur: float = float(A.get("dur", 1.2))
    if stump_tw != null and stump_tw.is_valid():
        stump_tw.kill()
    stump_tw = create_tween()
    stump_tw.tween_method(_stump_frame.bind(end), 0.0, dur, dur)


## Plays the stumps_shatter clip (authored along x = ball travel, z = across the stumps).
func _stump_frame(t: float, end: String) -> void:
    var A: Dictionary = Assets.stump_anim
    var keys: Array = ["stump_leg", "stump_middle", "stump_off", "bail_leg", "bail_off"]
    var arr: Array = stumps[end]
    var sgn: float = 1.0 if end == "bat" else -1.0
    var dur: float = float(A.get("dur", 1.2))
    for i in keys.size():
        var k: Dictionary = A[keys[i]]
        var tr: Array = k["translation"]
        var rt: Array = k["rotation"]
        var nf: int = tr.size()
        var f: float = clampf(t / dur, 0.0, 1.0) * float(nf - 1)
        var i0: int = int(floor(f))
        var i1: int = mini(i0 + 1, nf - 1)
        var w: float = f - float(i0)
        var p0: Vector3 = Vector3(tr[i0][0], tr[i0][1], tr[i0][2])
        var p1: Vector3 = Vector3(tr[i1][0], tr[i1][1], tr[i1][2])
        var p: Vector3 = p0.lerp(p1, w) - Vector3(tr[0][0], tr[0][1], tr[0][2])
        var q0 := Quaternion(rt[i0][0], rt[i0][1], rt[i0][2], rt[i0][3])
        var q1 := Quaternion(rt[i1][0], rt[i1][1], rt[i1][2], rt[i1][3])
        var q: Quaternion = q0.slerp(q1, w)
        var n: Node3D = arr[i]
        var home: Transform3D = stump_home[n]
        n.position = home.origin + Vector3(p.z * sgn, p.y, -p.x * sgn)
        n.basis = Basis(Quaternion(q.z * sgn, q.y, -q.x * sgn, q.w))


## Where every stump and bail is now, so that replays show the wicket as it was at that moment.
func stump_pose() -> Array:
    var out: Array = []
    for end in ["bat", "bowl"]:
        for n in stumps[end]:
            out.append((n as Node3D).transform)
    return out


func set_stump_pose(pose: Array) -> void:
    var i: int = 0
    for end in ["bat", "bowl"]:
        for n in stumps[end]:
            if i < pose.size():
                (n as Node3D).transform = pose[i]
            i += 1


func finish_stumps() -> void:
    if stump_tw != null and stump_tw.is_valid():
        stump_tw.custom_step(30.0)


func reset_stumps() -> void:
    if stump_tw != null and stump_tw.is_valid():
        stump_tw.kill()
    for end in ["bat", "bowl"]:
        for n in stumps[end]:
            (n as Node3D).transform = stump_home[n]


func _build_stands() -> void:
    var seg: int = 72
    var tier_box := BoxMesh.new()
    tier_box.size = Vector3(1.0, 1.0, 1.0)
    var tiers: Array = [[70.0, 2.5, 2.2], [75.5, 5.5, 2.2], [81.0, 8.5, 2.2], [86.5, 11.5, 2.2]]
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = tier_box
    var count: int = 0
    var xf: Array = []
    var cols: Array = []
    for ti in tiers.size():
        var r: float = tiers[ti][0]
        var hgt: float = tiers[ti][1]
        for i in seg:
            var a: float = TAU * float(i) / float(seg)
            if absf(wrapf(a - PI, -PI, PI)) < 0.42:
                continue
            var pos := Vector3(cos(a) * r, hgt * 0.5, sin(a) * r)
            var b := Basis.from_euler(Vector3(0.0, -a + PI * 0.5, 0.0))
            b = b.scaled(Vector3(TAU * r / float(seg) + 0.1, hgt, 5.4))
            xf.append(Transform3D(b, pos))
            var g: float = 0.55 + 0.1 * float((i + ti) % 3)
            cols.append(Color(g, g, g * 1.02))
            count += 1
    mm.instance_count = count
    for i in count:
        mm.set_instance_transform(i, xf[i])
        mm.set_instance_color(i, cols[i])
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    var sm := ShaderMaterial.new()
    var sshader := Shader.new()
    sshader.code = STAND_SHADER
    sm.shader = sshader
    mmi.material_override = sm
    add_child(mmi)
    # roof ring over the top tier
    var roof := TorusMesh.new()
    roof.inner_radius = 72.0
    roof.outer_radius = 92.0
    roof.rings = 72
    roof.ring_segments = 3
    var rmi := MeshInstance3D.new()
    rmi.mesh = roof
    rmi.scale = Vector3(1.0, 0.06, 1.0)
    rmi.position = Vector3(0.0, 15.5, 0.0)
    rmi.material_override = _mat(Color(0.22, 0.24, 0.28))
    add_child(rmi)

    # advertising boards around the rope
    var ad := MultiMesh.new()
    ad.transform_format = MultiMesh.TRANSFORM_3D
    ad.use_colors = true
    var abox := BoxMesh.new()
    abox.size = Vector3(1.0, 1.0, 1.0)
    ad.mesh = abox
    var ads: int = 56
    ad.instance_count = ads
    var palette: Array = [Color(0.9, 0.2, 0.15), Color(0.15, 0.4, 0.9), Color(0.95, 0.75, 0.1), Color(0.2, 0.7, 0.35), Color(0.95, 0.95, 0.95)]
    for i in ads:
        var a2: float = TAU * float(i) / float(ads)
        var pos2 := Vector3(cos(a2) * (BOUNDARY + 2.5), 0.45, sin(a2) * (BOUNDARY + 2.5))
        var b2 := Basis.from_euler(Vector3(0.0, -a2 + PI * 0.5, 0.0)).scaled(Vector3(TAU * (BOUNDARY + 2.5) / float(ads) - 0.4, 0.9, 0.15))
        ad.set_instance_transform(i, Transform3D(b2, pos2))
        ad.set_instance_color(i, palette[i % palette.size()])
    var admi := MultiMeshInstance3D.new()
    admi.multimesh = ad
    var am := StandardMaterial3D.new()
    am.vertex_color_use_as_albedo = true
    am.roughness = 1.0
    if is_night:
        am.emission_enabled = true
        am.emission = Color(0.35, 0.35, 0.35)
    admi.material_override = am
    add_child(admi)

    # crowd
    var n_crowd: int = [450, 1100, 2200][quality]
    var cm := MultiMesh.new()
    cm.transform_format = MultiMesh.TRANSFORM_3D
    cm.use_colors = true
    var body := BoxMesh.new()
    body.size = Vector3(0.5, 0.8, 0.4)
    cm.mesh = body
    cm.instance_count = n_crowd
    var rng := RandomNumberGenerator.new()
    rng.seed = 99
    var shirt: Array = [Color(0.9, 0.2, 0.2), Color(0.2, 0.4, 0.9), Color(0.95, 0.8, 0.2), Color(0.2, 0.7, 0.4), Color(0.95, 0.95, 0.95), Color(0.6, 0.3, 0.8), Color(0.9, 0.5, 0.15)]
    var placed: int = 0
    var guard: int = 0
    while placed < n_crowd and guard < n_crowd * 4:
        guard += 1
        var ti2: int = rng.randi() % tiers.size()
        var a3: float = rng.randf() * TAU
        if absf(wrapf(a3 - PI, -PI, PI)) < 0.42:
            continue
        var r3: float = float(tiers[ti2][0]) - 2.0 + rng.randf() * 4.0
        var y3: float = float(tiers[ti2][1]) + 0.4
        var pos3 := Vector3(cos(a3) * r3, y3, sin(a3) * r3)
        var b3 := Basis.from_euler(Vector3(0.0, -a3 + PI * 0.5, 0.0))
        cm.set_instance_transform(placed, Transform3D(b3, pos3))
        cm.set_instance_color(placed, shirt[rng.randi() % shirt.size()])
        placed += 1
    cm.visible_instance_count = placed
    var cmi := MultiMeshInstance3D.new()
    cmi.multimesh = cm
    crowd_mat = ShaderMaterial.new()
    var cs := Shader.new()
    cs.code = CROWD_SHADER
    crowd_mat.shader = cs
    cmi.material_override = crowd_mat
    add_child(cmi)


func _build_pavilion() -> void:
    var px: float = -74.0
    _box(Vector3(12.0, 9.0, 46.0), Color(0.86, 0.82, 0.72), Vector3(px - 2.0, 4.5, 0.0))
    _box(Vector3(16.0, 0.6, 50.0), Color(0.55, 0.15, 0.12), Vector3(px + 0.5, 9.6, 0.0))
    _box(Vector3(9.0, 0.4, 40.0), Color(0.62, 0.6, 0.58), Vector3(px + 2.5, 1.0, 0.0))     # terrace
    _box(Vector3(0.8, 7.0, 1.0), Color(0.6, 0.55, 0.5), Vector3(px + 6.5, 4.5, -23.0))
    _box(Vector3(0.8, 7.0, 1.0), Color(0.6, 0.55, 0.5), Vector3(px + 6.5, 4.5, 23.0))
    # benches
    var n_seats: int = [5, 8, 10][quality]
    for i in 10:
        var z: float = -17.0 + float(i) * 3.6
        _box(Vector3(1.0, 0.5, 2.6), Color(0.3, 0.3, 0.35), Vector3(-69.5, 1.5, z))
        seats.append(Vector3(-69.3, 1.2, z))
    seats = seats.slice(0, n_seats)
    for i in 3:
        staff_spots.append(Vector3(-69.3, 1.2, 19.5 + float(i) * 1.6 if i < 1 else 18.5 + float(i) * 1.5))
    door = Vector3(-67.5, 0.0, 0.0)
    ready_spot = Vector3(-65.5, 1.2, 2.0)


func _build_floodlights() -> void:
    var count: int = 2 if quality == 0 else 4
    var angles: Array = [0.8, 2.35, 3.9, 5.5]
    for i in 4:
        var a: float = angles[i]
        var base := Vector3(cos(a) * 92.0, 0.0, sin(a) * 92.0)
        var pole := CylinderMesh.new()
        pole.top_radius = 0.5
        pole.bottom_radius = 0.8
        pole.height = 40.0
        var pi := MeshInstance3D.new()
        pi.mesh = pole
        pi.material_override = _mat(Color(0.5, 0.5, 0.55))
        pi.position = base + Vector3(0.0, 20.0, 0.0)
        add_child(pi)
        var head := _box(Vector3(7.0, 4.0, 1.0), Color(0.3, 0.3, 0.3), base + Vector3(0.0, 41.0, 0.0))
        head.look_at(Vector3(0.0, 41.0, 0.0), Vector3.UP)
        var gm := StandardMaterial3D.new()
        gm.albedo_color = Color(0.8, 0.8, 0.8)
        gm.emission_enabled = true
        gm.emission = Color(1.0, 0.97, 0.85)
        gm.emission_energy_multiplier = 4.0 if is_night else 0.0
        var glow := MeshInstance3D.new()
        var qm := BoxMesh.new()
        qm.size = Vector3(6.4, 3.4, 0.2)
        glow.mesh = qm
        glow.material_override = gm
        head.add_child(glow)
        glow.position = Vector3(0.0, 0.0, 0.6)
        flood_glow.append(gm)
        if is_night and i < count:
            var ol := OmniLight3D.new()
            ol.light_energy = 3.2
            ol.omni_range = 220.0
            ol.light_color = Color(1.0, 0.96, 0.88)
            ol.position = base + Vector3(-cos(a) * 25.0, 36.0, -sin(a) * 25.0)
            add_child(ol)
            flood_lights.append(ol)


## The new stadium model (stands, roof, floodlights, sight screens), scaled so its rope matches the real boundary.
func _build_bowl() -> bool:
    var sc: Node = Assets.env_scene("env_stadium.glb")
    if sc == null:
        return false
    var root := Node3D.new()
    root.scale = Vector3.ONE * (BOUNDARY / 70.1)
    root.rotation.y = PI
    root.add_child(sc)
    add_child(root)
    for hide_name in ["outfield", "rope"]:
        var hn: Node = Assets.find_named(sc, hide_name)
        if hn is Node3D:
            (hn as Node3D).visible = false
    _fix_bowl_materials(sc)
    var stn: Node = Assets.find_named(sc, "stands")
    if stn is Node3D:
        (stn as Node3D).visible = false
    # floodlight lamps: real lights at night
    if is_night:
        var count: int = 2 if quality == 0 else 4
        for i in 4:
            var fl: Node = Assets.find_named(sc, "flood_%d" % (i + 1))
            if fl is Node3D and i < count:
                var gp: Vector3 = (fl as Node3D).global_position
                var ol := OmniLight3D.new()
                ol.light_energy = 3.2
                ol.omni_range = 220.0
                ol.light_color = Color(1.0, 0.96, 0.88)
                add_child(ol)
                ol.global_position = Vector3(gp.x * 0.7, 36.0, gp.z * 0.7)
                flood_lights.append(ol)
    _build_boards()
    _build_screens()
    _build_terraces()
    _build_dugout()
    return true


## Make the stand textures read clearly: matte, and gently self-lit so the shaded side of the bowl is not black.
func _fix_bowl_materials(n: Node) -> void:
    if n is MeshInstance3D:
        var mi: MeshInstance3D = n
        if mi.mesh != null:
            for i in mi.mesh.get_surface_count():
                var m: Material = mi.get_active_material(i)
                if m is StandardMaterial3D:
                    var sm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
                    if sm.albedo_texture != null and not sm.emission_enabled:
                        sm.metallic = 0.0
                        sm.roughness = 1.0
                        sm.emission_enabled = true
                        sm.emission_texture = sm.albedo_texture
                        sm.emission_energy_multiplier = 0.12 if is_night else 0.14
                    mi.set_surface_override_material(i, sm)
    for c in n.get_children():
        _fix_bowl_materials(c)

## A decision or a message in large letters on the scoreboard and the giant screen.
func show_message(text: String, color: Color) -> void:
    for lbs in screen_labels:
        var lb: Label = lbs[1]
        lb.text = text
        lb.add_theme_font_size_override("font_size", 96 if text.length() < 9 else 52)
        lb.add_theme_color_override("font_color", color)


## Live match data on the scoreboard and the giant screen.
func update_screens(d: Dictionary) -> void:
    var bats: Array = d.get("bats_list", [])
    var l2: String = ""
    for e in bats:
        l2 += "%s  %d (%d)\n" % [String(e[0]), int(e[1]), int(e[2])]
    var ch: String = String(d.get("chase", ""))
    for lbs in screen_labels:
        (lbs[0] as Label).text = "%s v %s" % [d.get("code", ""), d.get("opp_code", "")]
        (lbs[1] as Label).add_theme_font_size_override("font_size", 96)
        (lbs[1] as Label).add_theme_color_override("font_color", Color.WHITE)
        (lbs[1] as Label).text = "%d-%d" % [int(d.get("runs", 0)), int(d.get("wkts", 0))]
        (lbs[2] as Label).text = "%s OVERS" % String(d.get("overs", "0.0")) + (("   " + ch.to_upper()) if ch != "" else "")
        (lbs[3] as Label).text = l2.strip_edges().replace("\n", "   |   ")

func _build_boards() -> void:
    var b: Node = Assets.env_scene("env_adboards.glb")
    if b == null:
        return
    var root := Node3D.new()
    root.scale = Vector3.ONE * (BOUNDARY / 70.1)
    root.rotation.y = PI
    root.add_child(b)
    add_child(root)
    ad_boards = b


func _screen_label(text_top: String) -> void:
    pass


func _build_screens() -> void:
    var defs: Array = [["env_scoreboard.glb", "scoreboard_face", Vector3(88.0, 11.0, 0.0), -PI * 0.5, 0.8], ["env_bigscreen.glb", "screen_face", Vector3(0.0, 11.0, -88.0), 0.0, 0.8]]
    for d in defs:
        var sc: Node = Assets.env_scene(String(d[0]))
        if sc == null:
            continue
        var holder := Node3D.new()
        holder.position = d[2]
        holder.rotation.y = float(d[3])
        holder.scale = Vector3.ONE * float(d[4])
        holder.add_child(sc)
        add_child(holder)
        var face: Node = Assets.find_named(sc, String(d[1]))
        if face is MeshInstance3D:
            var vp := SubViewport.new()
            vp.size = Vector2i(512, 288)
            vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
            vp.transparent_bg = false
            var bg := ColorRect.new()
            bg.color = Color(0.03, 0.05, 0.1)
            bg.size = Vector2(512, 288)
            vp.add_child(bg)
            var lbs: Array = []
            var specs: Array = [[Vector2(20, 14), 26, Color(0.98, 0.55, 0.12)], [Vector2(20, 60), 96, Color(1, 1, 1)], [Vector2(20, 176), 34, Color(0.85, 0.9, 1.0)], [Vector2(20, 224), 24, Color(0.7, 0.8, 1.0)]]
            for sp in specs:
                var lb := Label.new()
                lb.position = sp[0]
                lb.add_theme_font_size_override("font_size", int(sp[1]))
                lb.add_theme_color_override("font_color", sp[2])
                vp.add_child(lb)
                lbs.append(lb)
            (lbs[0] as Label).text = "FOX LEAGUE"
            (lbs[1] as Label).text = "0-0"
            add_child(vp)
            screen_labels.append(lbs)
            var m := StandardMaterial3D.new()
            m.albedo_texture = vp.get_texture()
            # the face UVs in these models run bottom-up: flip so the text reads upright
            m.uv1_scale = Vector3(1.0, -1.0, 1.0)
            m.uv1_offset = Vector3(0.0, 1.0, 0.0)
            m.emission_enabled = true
            m.emission_texture = vp.get_texture()
            m.emission_energy_multiplier = 1.2
            (face as MeshInstance3D).material_override = m
            screen_faces.append(m)


func _add_box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
    var h: Vector3 = sz * 0.5
    var f: Array = [
        [Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
        [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
        [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
        [Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
        [Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]]
    for q in f:
        for i in [0, 1, 2, 0, 2, 3]:
            st.set_color(col)
            st.add_vertex(c + (q[i] as Vector3) * h)


const TR_R0: float = 66.0
const TR_D: float = 0.8
const TR_RISE: float = 0.42
const TR_ROWS: int = 40
const TR_SECT: int = 24
const TR_MARGIN: float = 0.045
const TR_SEAT_W: float = 0.6


func _tr_seat_count(row: int) -> int:
    var w: float = TAU / float(TR_SECT)
    var rr: float = TR_R0 + (float(row) + 0.5) * TR_D
    return maxi(int(floor(w * rr * (1.0 - 2.0 * TR_MARGIN) / TR_SEAT_W)), 1)


func _chair_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var tint := Color(1, 1, 1, 0.0)
    _add_box(st, Vector3(0, 0.40, 0), Vector3(0.5, 0.06, 0.5), tint)
    _add_box(st, Vector3(0, 0.72, -0.24), Vector3(0.5, 0.6, 0.05), tint)
    _add_box(st, Vector3(0, 0.20, -0.1), Vector3(0.08, 0.4, 0.08), Color(0.3, 0.3, 0.33, 1.0))
    st.generate_normals()
    return st.commit()


func _person_mesh() -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var skin := Color(0.72, 0.52, 0.38, 1.0)
    var trou := Color(0.12, 0.13, 0.18, 1.0)
    var shirt := Color(1, 1, 1, 0.0)
    _add_box(st, Vector3(0, 0.50, 0.12), Vector3(0.34, 0.14, 0.42), trou)
    _add_box(st, Vector3(0, 0.82, -0.04), Vector3(0.42, 0.48, 0.26), shirt)
    _add_box(st, Vector3(0, 1.22, 0.0), Vector3(0.22, 0.24, 0.22), skin)
    _add_box(st, Vector3(0, 1.33, -0.02), Vector3(0.23, 0.07, 0.23), Color(0.08, 0.06, 0.05, 1.0))
    st.generate_normals()
    return st.commit()


func _terrace_mat() -> ShaderMaterial:
    var sh := Shader.new()
    sh.code = TERRACE_SHADER
    var m := ShaderMaterial.new()
    m.shader = sh
    m.set_shader_parameter("dim", 0.55 if is_night else 1.0)
    m.set_shader_parameter("rows3d", [2, 4, 6][quality])
    return m


func _poly(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
    for p in [a, b, c, a, c, d]:
        st.add_vertex(p)


## Stepped concrete terraces with colourful chairs, white railings between the sections and seated people.
func _build_terraces() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var nseg: int = TR_SECT * 3
    var da: float = TAU / float(nseg)
    for sg in nseg:
        var a0: float = float(sg) * da
        var a1: float = a0 + da
        for row in TR_ROWS:
            var r0: float = TR_R0 + float(row) * TR_D
            var r1: float = r0 + TR_D
            var y0: float = float(row) * TR_RISE
            var y1: float = y0 + TR_RISE
            var p00 := Vector3(cos(a0) * r0, y1, sin(a0) * r0)
            var p01 := Vector3(cos(a1) * r0, y1, sin(a1) * r0)
            var p10 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
            var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
            _poly(st, p00, p10, p11, p01)
            var q00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
            var q01 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
            _poly(st, q00, p00, p01, q01)
    # back wall
    var rb: float = TR_R0 + float(TR_ROWS) * TR_D
    var yt: float = float(TR_ROWS) * TR_RISE
    for sg in nseg:
        var a0: float = float(sg) * da
        var a1: float = a0 + da
        var b0 := Vector3(cos(a0) * rb, 0.0, sin(a0) * rb)
        var b1 := Vector3(cos(a1) * rb, 0.0, sin(a1) * rb)
        var t0 := Vector3(b0.x, yt + 1.2, b0.z)
        var t1 := Vector3(b1.x, yt + 1.2, b1.z)
        _poly(st, b1, b0, t0, t1)
    st.generate_normals()
    var mi := MeshInstance3D.new()
    mi.mesh = st.commit()
    mi.material_override = _terrace_mat()
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    _build_rails()
    _build_seat_instances()


## White metal railings on every section boundary, and a barrier along the front row.
func _build_rails() -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var white := Color(0.95, 0.96, 0.98, 1.0)
    var slope: float = atan2(TR_RISE, TR_D)
    var len: float = float(TR_ROWS) * TR_D / cos(slope)
    var rmid: float = TR_R0 + float(TR_ROWS) * TR_D * 0.5
    for s in TR_SECT:
        var a: float = float(s) * TAU / float(TR_SECT)
        var dir := Vector3(cos(a), 0.0, sin(a))
        var side := Vector3(-sin(a), 0.0, cos(a))
        # handrail along the slope, built from two ends
        var lo: Vector3 = dir * TR_R0 + Vector3(0.0, 1.05, 0.0)
        var hi: Vector3 = dir * (TR_R0 + float(TR_ROWS) * TR_D) + Vector3(0.0, float(TR_ROWS) * TR_RISE + 1.05, 0.0)
        for off in [-0.035, 0.035]:
            var o: Vector3 = side * float(off)
            _poly(st, lo + o + Vector3(0, -0.03, 0), hi + o + Vector3(0, -0.03, 0), hi + o + Vector3(0, 0.03, 0), lo + o + Vector3(0, 0.03, 0))
        # posts every 4 rows
        for row in range(0, TR_ROWS + 1, 4):
            var base: Vector3 = dir * (TR_R0 + float(row) * TR_D) + Vector3(0.0, float(row) * TR_RISE, 0.0)
            for fx in [-0.035, 0.035]:
                var pp: Vector3 = base + side * float(fx)
                _poly(st, pp, pp + side * 0.0 + Vector3(0, 1.08, 0), pp + dir * 0.05 + Vector3(0, 1.08, 0), pp + dir * 0.05)
    # front barrier
    var nseg: int = 96
    for sg in nseg:
        var a0: float = float(sg) * TAU / float(nseg)
        var a1: float = float(sg + 1) * TAU / float(nseg)
        var rf: float = TR_R0 - 0.1
        var f0 := Vector3(cos(a0) * rf, 0.0, sin(a0) * rf)
        var f1 := Vector3(cos(a1) * rf, 0.0, sin(a1) * rf)
        _poly(st, f1, f0, f0 + Vector3(0, 1.0, 0), f1 + Vector3(0, 1.0, 0))
        _poly(st, f0 + Vector3(0, 1.0, 0), f0 + Vector3(0, 1.0, 0) + Vector3(cos(a0), 0, sin(a0)) * 0.25, f1 + Vector3(0, 1.0, 0) + Vector3(cos(a1), 0, sin(a1)) * 0.25, f1 + Vector3(0, 1.0, 0))
    var m := StandardMaterial3D.new()
    m.albedo_color = white
    m.roughness = 0.6
    m.metallic = 0.3
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    var mi := MeshInstance3D.new()
    st.generate_normals()
    mi.mesh = st.commit()
    mi.material_override = m
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)


## Real 3D chairs and seated people on the rows nearest the pitch (the far rows are painted by the terrace shader).
func _build_seat_instances() -> void:
    var rows3: int = [2, 4, 6][quality]
    var pal: Array = [Color(0.1, 0.32, 0.75), Color(0.96, 0.52, 0.1), Color(0.97, 0.82, 0.15), Color(0.93, 0.93, 0.95)]
    var shirts: Array = [Color(0.85, 0.15, 0.15), Color(0.1, 0.55, 0.3), Color(0.95, 0.95, 0.95), Color(0.2, 0.35, 0.8), Color(0.95, 0.6, 0.1), Color(0.5, 0.15, 0.6), Color(0.1, 0.1, 0.12), Color(0.95, 0.85, 0.2)]
    var chairs: Array = []
    var folks: Array = []
    var rng := RandomNumberGenerator.new()
    rng.seed = 11
    var w: float = TAU / float(TR_SECT)
    for row in rows3:
        var n: int = _tr_seat_count(row)
        var rr: float = TR_R0 + (float(row) + 0.5) * TR_D
        var y: float = float(row + 1) * TR_RISE
        for sec in TR_SECT:
            if sec == 5 or sec == 6 or sec == 17 or sec == 18:
                continue
            var cc: Color = pal[sec % 4]
            for k in n:
                var a: float = (float(sec) + TR_MARGIN + (1.0 - 2.0 * TR_MARGIN) * (float(k) + 0.5) / float(n)) * w
                var p := Vector3(cos(a) * rr, y, sin(a) * rr)
                var yaw: float = atan2(-p.x, -p.z)
                var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)) * Basis.from_scale(Vector3.ONE * 1.1), p)
                chairs.append([xf, cc])
                if rng.randf() < 0.7:
                    folks.append([xf, shirts[rng.randi() % shirts.size()], rng.randf()])
    _spawn_mm(_chair_mesh(), chairs, false)
    _spawn_mm(_person_mesh(), folks, true)


func _spawn_mm(mesh: Mesh, items: Array, people: bool) -> void:
    if items.is_empty():
        return
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_custom_data = true
    mm.mesh = mesh
    mm.instance_count = items.size()
    for i in items.size():
        var it: Array = items[i]
        mm.set_instance_transform(i, it[0])
        var c: Color = it[1]
        mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, float(it[2]) if people else 0.0))
    var mmi := MultiMeshInstance3D.new()
    mmi.multimesh = mm
    mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var cm := ShaderMaterial.new()
    var cs := Shader.new()
    cs.code = CROWD_CARD_SHADER
    cm.shader = cs
    cm.set_shader_parameter("dim", 0.55 if is_night else 1.0)
    cm.set_shader_parameter("excite", 1.0 if people else 0.0)
    mmi.material_override = cm
    add_child(mmi)
    if people:
        crowd_mat = cm


func _build_dugout() -> void:
    var n_seats: int = [5, 8, 10][quality]
    for i in 10:
        var z: float = -17.0 + float(i) * 3.6
        var x: float = -sqrt(maxf(60.2 * 60.2 - z * z, 1.0))
        _box(Vector3(1.0, 0.5, 2.6), Color(0.3, 0.3, 0.35), Vector3(x, 0.6, z))
        seats.append(Vector3(x + 0.2, 0.4, z))
    seats = seats.slice(0, n_seats)
    for i in 3:
        var zz: float = 19.5 + float(i) * 1.6
        var xx: float = -sqrt(maxf(60.2 * 60.2 - zz * zz, 1.0))
        staff_spots.append(Vector3(xx + 0.2, 0.4, zz))
    door = Vector3(-60.5, 0.0, 0.0)
    ready_spot = Vector3(-58.5, 0.4, 2.0)


func _build_clouds() -> void:
    var n: int = int(float(weather["clouds"]) * 14.0) + 2
    if quality == 0:
        n = mini(n, 6)
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    var dark: float = 0.9
    var id: String = String(weather["id"])
    if id == "cloudy":
        dark = 0.62
    elif id == "rainy":
        dark = 0.38
    elif id == "night":
        dark = 0.12
    for i in n:
        var mi := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 1.0
        sm.height = 2.0
        sm.radial_segments = 8
        sm.rings = 4
        mi.mesh = sm
        var m := StandardMaterial3D.new()
        m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        m.albedo_color = Color(dark, dark, dark * 1.03)
        mi.material_override = m
        mi.scale = Vector3(rng.randf_range(22.0, 45.0), rng.randf_range(5.0, 9.0), rng.randf_range(14.0, 26.0))
        mi.position = Vector3(rng.randf_range(-160.0, 160.0), rng.randf_range(80.0, 115.0), rng.randf_range(-160.0, 120.0))
        add_child(mi)
        clouds.append(mi)


func _build_rain() -> void:
    rain = GPUParticles3D.new()
    rain.amount = [350, 700, 1300][quality]
    rain.lifetime = 0.8
    rain.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
    var pm := ParticleProcessMaterial.new()
    pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    pm.emission_box_extents = Vector3(24.0, 0.5, 24.0)
    pm.direction = Vector3(0.1, -1.0, 0.0)
    pm.spread = 2.0
    pm.initial_velocity_min = 26.0
    pm.initial_velocity_max = 32.0
    pm.gravity = Vector3(0.0, -4.0, 0.0)
    rain.process_material = pm
    var bm := BoxMesh.new()
    bm.size = Vector3(0.012, 0.7, 0.012)
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(0.75, 0.8, 0.9, 0.55)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    bm.material = m
    rain.draw_pass_1 = bm
    add_child(rain)


## f = 0..1 how far through the match we are. The sun climbs, then sinks, and slides across the sky.
func set_progress(f: float) -> void:
    if sun == null:
        return
    if is_night:
        sun.rotation_degrees = Vector3(-50.0, 35.0 - 70.0 * f, 0.0)
        return
    var elev: float = lerpf(22.0, 68.0, sin(PI * clampf(f, 0.0, 1.0)))
    var az: float = lerpf(-65.0, 65.0, f)
    sun.rotation_degrees = Vector3(-elev, az, 0.0)
    var warm: float = 1.0 - clampf(elev / 45.0, 0.0, 1.0)
    if String(weather["id"]) == "sunny":
        sun.light_color = Color(1.0, 0.96 - 0.2 * warm, 0.88 - 0.35 * warm)
        sun.light_energy = sun_base_energy * (0.75 + 0.35 * (1.0 - warm))


func process_frame(delta: float, cam_pos: Vector3) -> void:
    for c in clouds:
        var m: Node3D = c
        m.position.x += delta * 1.2
        if m.position.x > 190.0:
            m.position.x = -190.0
    if rain != null:
        rain.global_position = Vector3(cam_pos.x, 22.0, cam_pos.z)


func set_crowd_excite(v: float) -> void:
    if crowd_mat != null:
        crowd_mat.set_shader_parameter("excite", v)
