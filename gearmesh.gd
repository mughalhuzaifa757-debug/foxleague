extends RefCounted
## Gear built in code: a batting helmet with its parts (shell, peak, steel grille, ear cover,
## stem guard) and wicketkeeping gloves. Sizes are in metres around the bone each one hangs from.

const BRIM_Y := 0.145          # front edge of the shell, just above the eyebrows
const CENTRE := Vector3(0.0, 0.135, 0.008)
const RAD := Vector3(0.108, 0.104, 0.122)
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
    return lerpf(BRIM_Y, 0.072, side)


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

    # grille: three curved bars with the eye gap above them, joined by uprights below
    var bar_y: Array = [0.093, 0.063, 0.033]
    var reach_z: Array = [0.146, 0.148, 0.130]
    var bars: Array = []
    for k in 3:
        var pts: Array = []
        for i in 11:
            var a: float = deg_to_rad(-80.0 + 16.0 * i)
            var y: float = float(bar_y[k]) + 0.012 * (1.0 - cos(a))
            pts.append(Vector3(0.108 * sin(a), y, CENTRE.z + (float(reach_z[k]) - CENTRE.z) * cos(a)))
        for i in 10:
            _rod(root, pts[i], pts[i + 1], 0.0028, steel)
        bars.append(pts)
    for i in [3, 5, 7]:
        _rod(root, bars[0][i], bars[1][i], 0.0024, steel)
        _rod(root, bars[1][i], bars[2][i], 0.0024, steel)
    for i in [0, 10]:
        var hinge: Vector3 = _on_shell(deg_to_rad(-80.0 + 16.0 * i), 0.118)
        _rod(root, hinge, bars[0][i], 0.0032, steel)
        _rod(root, bars[0][i], bars[2][i], 0.0032, steel)

    # stem guard at the back of the neck
    st = SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var top: Array = []
    var bottom: Array = []
    for i in 11:
        var a: float = deg_to_rad(125.0 + 11.0 * i)
        top.append(_on_shell(a, 0.074))
        bottom.append(Vector3(0.088 * sin(a), 0.022, CENTRE.z + 0.098 * cos(a)))
    _strip(st, top, bottom)
    _commit(root, st, trim)

    # ear vents and the badge on the front
    for s in [-1.0, 1.0]:
        for k in 3:
            _blob(root, _on_shell(s * deg_to_rad(92.0), 0.10 + 0.012 * k) , Vector3(0.004, 0.0035, 0.014), trim)
    _blob(root, _on_shell(0.0, 0.185), Vector3(0.018, 0.018, 0.005), _mat(Color(0.95, 0.95, 0.95)))
    return root


## A wicketkeeping glove for one hand. side: +1 = left hand, -1 = right hand (fingers point that way).
static func glove(c1: Color, side: float) -> Node3D:
    var root := Node3D.new()
    var leather := _mat(Color(0.92, 0.90, 0.84), 0.7)
    var trim := _mat(c1, 0.6)
    var grip := _mat(Color(0.75, 0.55, 0.3), 0.85)
    var s: float = side
    _rod(root, Vector3(-0.045 * s, 0.0, 0.0), Vector3(0.012 * s, 0.0, 0.0), 0.047, trim)
    _blob(root, Vector3(0.066 * s, 0.0, 0.002), Vector3(0.068, 0.036, 0.062), leather)
    _blob(root, Vector3(0.066 * s, -0.022, 0.002), Vector3(0.056, 0.018, 0.05), grip)
    var z: Array = [0.04, 0.013, -0.014, -0.04]
    var tip: Array = [0.158, 0.172, 0.166, 0.144]
    for i in 4:
        var from := Vector3(0.095 * s, 0.0, float(z[i]) * 0.9)
        var to := Vector3(float(tip[i]) * s, -0.006, float(z[i]) * 1.15)
        _rod(root, from, to, 0.0165, leather)
        _blob(root, to, Vector3(0.019, 0.019, 0.018), grip)
    # thumb, with the webbing to the first finger
    _rod(root, Vector3(0.05 * s, 0.0, 0.05), Vector3(0.112 * s, -0.004, 0.092), 0.018, leather)
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    _strip(st, [Vector3(0.11 * s, -0.004, 0.09), Vector3(0.08 * s, -0.004, 0.07)], [Vector3(0.14 * s, -0.004, 0.05), Vector3(0.095 * s, -0.004, 0.045)])
    _commit(root, st, trim)
    return root
