extends RefCounted
## Gear built in code: a batting helmet with its parts (shell, peak, steel grille, ear cover,
## stem guard) and wicketkeeping gloves. Sizes are in metres around the bone each one hangs from.

# measured on the body, up from the head bone: chin -0.017, nose tip 0.05, eyes 0.084, eyebrows 0.10
const BRIM_Y := 0.118          # front edge of the shell, just above the eyebrows
const CENTRE := Vector3(0.0, 0.118, 0.008)
const RAD := Vector3(0.108, 0.110, 0.122)
const STEEL := Color(0.62, 0.65, 0.7)


static func _mat(c: Color, rough: float = 0.55, metal: float = 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = rough
    m.metallic = metal
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m


static func _add(root: Node3D, mesh: Mesh, m: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = m
    mi.position = at
    root.add_child(mi)
    return mi


## A rod from a to b with rounded ends.
static func _rod(root: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
    var cap := CapsuleMesh.new()
    cap.radius = r
    cap.height = a.distance_to(b) + r * 2.0
    cap.radial_segments = 6
    cap.rings = 2
    var mi := _add(root, cap, m, (a + b) * 0.5)
    var up: Vector3 = (b - a).normalized()
    if absf(up.dot(Vector3.UP)) < 0.999:
        mi.basis = Basis(Quaternion(Vector3.UP, up))


static func _blob(root: Node3D, at: Vector3, size: Vector3, m: Material) -> void:
    var s := SphereMesh.new()
    s.radius = 1.0
    s.height = 2.0
    s.radial_segments = 14
    s.rings = 7
    _add(root, s, m, at).scale = size


## A sheet between two rows of points of equal length.
static func _strip(st: SurfaceTool, top: Array, low: Array) -> void:
    for i in top.size() - 1:
        for v in [top[i], low[i], top[i + 1], top[i + 1], low[i], low[i + 1]]:
            st.add_vertex(v)


static func _commit(root: Node3D, st: SurfaceTool, m: Material) -> void:
    st.index()
    st.generate_normals()
    _add(root, st.commit(), m)


## Point on the shell. a = angle round the head (0 = front), y = height.
static func _on_shell(a: float, y: float) -> Vector3:
    var c: float = clampf((y - CENTRE.y) / RAD.y, -1.0, 1.0)
    var s: float = sqrt(1.0 - c * c)
    return Vector3(CENTRE.x + RAD.x * s * sin(a), y, CENTRE.z + RAD.z * s * cos(a))


## Lower edge of the shell: high over the face, down over the ears and the back of the head.
static func _edge_y(a: float) -> float:
    var d: float = absf(wrapf(a, -PI, PI))
    var side: float = smoothstep(deg_to_rad(52.0), deg_to_rad(78.0), d)
    return lerpf(BRIM_Y, 0.046, side)


static func helmet(c1: Color) -> Node3D:
    var root := Node3D.new()
    var shell := _mat(c1, 0.35)
    var trim := _mat(c1.darkened(0.35), 0.5)
    var steel := _mat(STEEL, 0.3, 0.8)

    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var n := 32
    var rings := 9
    var prev: Array = []
    for k in rings + 1:
        var row: Array = []
        for i in n + 1:
            var a: float = TAU * i / n
            var low: float = acos(clampf((_edge_y(a) - CENTRE.y) / RAD.y, -1.0, 1.0))
            var phi: float = low * k / rings
            row.append(_on_shell(a, CENTRE.y + RAD.y * cos(phi)))
        if k > 0:
            _strip(st, prev, row)
        prev = row
    _commit(root, st, shell)

    # peak
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var inner: Array = []
    var outer: Array = []
    for i in 17:
        var a: float = deg_to_rad(-64.0 + 8.0 * i)
        var p: Vector3 = _on_shell(a, BRIM_Y + 0.004)
        inner.append(p)
        var reach: float = 0.042 * maxf(cos(a * 1.35), 0.0)
        outer.append(p + Vector3(sin(a) * reach * 0.4, -0.008 * cos(a), cos(a) * reach))
    _strip(st, inner, outer)
    _commit(root, st, trim)

    # grille: the top bar sits under the eyes, so the gap below the peak is what the batter looks
    # through; it is narrower than a ball. Three more bars guard the nose, mouth and chin.
    var bar_y: Array = [0.058, 0.033, 0.008, -0.017]
    var reach_z: Array = [0.146, 0.148, 0.140, 0.116]
    var last: int = bar_y.size() - 1
    var bars: Array = []
    for k in bar_y.size():
        var pts: Array = []
        for i in 11:
            var a: float = deg_to_rad(-80.0 + 16.0 * i)
            var y: float = float(bar_y[k]) + 0.008 * (1.0 - cos(a))
            pts.append(Vector3(0.108 * sin(a), y, CENTRE.z + (float(reach_z[k]) - CENTRE.z) * cos(a)))
        for i in 10:
            _rod(root, pts[i], pts[i + 1], 0.0026, steel)
        bars.append(pts)
    for k in last:
        for i in [3, 5, 7]:
            _rod(root, bars[k][i], bars[k + 1][i], 0.0022, steel)
    for i in [0, 10]:
        var hinge: Vector3 = _on_shell(deg_to_rad(-80.0 + 16.0 * i), 0.098)
        _rod(root, hinge, bars[0][i], 0.003, steel)
        _rod(root, bars[0][i], bars[last][i], 0.003, steel)

    # stem guard at the back of the neck
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var top: Array = []
    var bottom: Array = []
    for i in 11:
        var a: float = deg_to_rad(125.0 + 11.0 * i)
        top.append(_on_shell(a, 0.048))
        bottom.append(Vector3(0.088 * sin(a), 0.006, CENTRE.z + 0.098 * cos(a)))
    _strip(st, top, bottom)
    _commit(root, st, trim)

    # ear vents and the badge on the front
    for s in [-1.0, 1.0]:
        for k in 3:
            _blob(root, _on_shell(s * deg_to_rad(92.0), 0.08 + 0.012 * k) , Vector3(0.004, 0.0035, 0.014), trim)
    _blob(root, _on_shell(0.0, 0.175), Vector3(0.018, 0.018, 0.005), _mat(Color(0.95, 0.95, 0.95)))
    return _merge(root)


## A short tube along the arm (x axis), flattened top to bottom, wider at one end.
static func _cuff(root: Node3D, x0: float, x1: float, r0: float, r1: float, flat: float, m: Material) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var near: Array = []
    var far: Array = []
    for i in 25:
        var a: float = TAU * i / 24.0
        near.append(Vector3(x0, sin(a) * r0 * flat, cos(a) * r0))
        far.append(Vector3(x1, sin(a) * r1 * flat, cos(a) * r1))
    _strip(st, near, far)
    _commit(root, st, m)


## One mesh per material, so a detailed piece of gear is still cheap to draw.
static func _merge(parts: Node3D) -> Node3D:
    var tools := {}
    for c in parts.get_children():
        var mi: MeshInstance3D = c
        var m: Material = mi.material_override
        if not tools.has(m):
            tools[m] = SurfaceTool.new()
            (tools[m] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
        (tools[m] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
    var out := Node3D.new()
    for m in tools:
        _add(out, (tools[m] as SurfaceTool).commit(), m)
    parts.free()
    return out


## A wicketkeeping glove for one hand. side: +1 = left hand, -1 = right hand (fingers point that way).
## Its parts: a long flared cuff, a padded back, a dimpled rubber palm that forms a cup, four thick
## fingers with rubber caps, and the webbing between the thumb and the first finger.
static func glove(c1: Color, side: float) -> Node3D:
    var root := Node3D.new()
    var leather := _mat(Color(0.93, 0.91, 0.85), 0.65)
    var trim := _mat(c1, 0.55)
    var rubber := _mat(Color(0.93, 0.66, 0.12), 0.9)
    var seam := _mat(Color(0.13, 0.13, 0.15), 0.8)
    var s: float = side

    # cuff, flaring out towards the elbow, with two bands of team colour and a wrist strap
    _cuff(root, -0.085 * s, 0.012 * s, 0.066, 0.050, 0.66, leather)
    _cuff(root, -0.087 * s, -0.068 * s, 0.0685, 0.064, 0.67, trim)
    _cuff(root, -0.046 * s, -0.030 * s, 0.0610, 0.0580, 0.68, trim)
    _cuff(root, -0.012 * s, 0.002 * s, 0.0540, 0.0522, 0.70, seam)

    # hand: padded leather on the back, rubber on the palm with a raised rim round the cup
    _blob(root, Vector3(0.055 * s, 0.006, 0.004), Vector3(0.062, 0.028, 0.064), leather)
    _blob(root, Vector3(0.050 * s, 0.028, 0.004), Vector3(0.036, 0.010, 0.040), trim)
    _blob(root, Vector3(0.062 * s, -0.012, 0.004), Vector3(0.052, 0.014, 0.054), rubber)
    for i in 16:
        var a: float = TAU * i / 16.0
        var b: float = TAU * (i + 1) / 16.0
        _rod(root, Vector3((0.062 + 0.048 * cos(a)) * s, -0.022, 0.004 + 0.050 * sin(a)),
            Vector3((0.062 + 0.048 * cos(b)) * s, -0.022, 0.004 + 0.050 * sin(b)), 0.0085, rubber)
    # dimples on the rubber
    for i in 5:
        for k in 4:
            _blob(root, Vector3((0.034 + 0.014 * i) * s, -0.0262, -0.020 + 0.016 * k + 0.008 * (i % 2)), Vector3(0.0038, 0.0024, 0.0038), rubber)

    # four fingers, close together
    var z: Array = [0.042, 0.014, -0.014, -0.041]
    var tip: Array = [0.158, 0.170, 0.163, 0.142]
    for i in 4:
        var from := Vector3(0.090 * s, 0.002, float(z[i]) * 0.92)
        var to := Vector3(float(tip[i]) * s, -0.008, float(z[i]) * 1.1)
        _rod(root, from, to, 0.0172, leather)
        _rod(root, from.lerp(to, 0.68), to, 0.0182, rubber)
        _rod(root, from.lerp(to, 0.34) + Vector3(0.0, 0.0172, -0.008), from.lerp(to, 0.34) + Vector3(0.0, 0.0172, 0.008), 0.0026, seam)
        _rod(root, from.lerp(to, 0.05) + Vector3(0.0, 0.017, 0.0), from.lerp(to, 0.28) + Vector3(0.0, 0.017, 0.0), 0.006, trim)

    # thumb
    var root_t := Vector3(0.030 * s, -0.002, 0.052)
    var knuckle := Vector3(0.068 * s, -0.006, 0.086)
    var end := Vector3(0.108 * s, -0.008, 0.102)
    _rod(root, root_t, knuckle, 0.021, leather)
    _rod(root, knuckle, end, 0.0185, leather)
    _rod(root, knuckle.lerp(end, 0.5), end, 0.0195, rubber)

    # webbing: a laced panel from the thumb to the first finger, with its crossed straps
    var finger := Vector3(0.140 * s, -0.006, 0.047)
    var base := Vector3(0.088 * s, -0.004, 0.050)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _strip(st, [end, knuckle], [finger, base])
    _commit(root, st, leather)
    _rod(root, end, finger, 0.0055, trim)
    _rod(root, knuckle.lerp(end, 0.5), base.lerp(finger, 0.5), 0.004, trim)
    _rod(root, knuckle, base, 0.004, trim)
    return _merge(root)
