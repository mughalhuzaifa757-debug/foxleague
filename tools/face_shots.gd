extends SceneTree
## Renders head close-ups of sample faces and walkers, to check the look on the real engine.


func _init() -> void:
    _run.call_deferred()


func _run() -> void:
    var assets: Node = root.get_node("Assets")
    var F: GDScript = load("res://face.gd")
    var vp := SubViewport.new()
    vp.size = Vector2i(400, 400)
    vp.own_world_3d = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(vp)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color(0.27, 0.31, 0.36)
    env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.environment.ambient_light_color = Color(0.8, 0.82, 0.86)
    env.environment.ambient_light_energy = 0.55
    vp.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation = Vector3(-0.6, 0.4, 0.0)
    vp.add_child(sun)
    var cam := Camera3D.new()
    cam.fov = 14.0
    vp.add_child(cam)
    cam.current = true
    var sheet := Image.create(1600, 1600, false, Image.FORMAT_RGBA8)
    var looks: Array = []
    for i in 8:
        looks.append([i * 5 + 1, {}, 0.0])
    for k in 4:
        var f: Dictionary = {}
        for key in F.OPTIONS:
            f[key] = [1, 2, 3, 5][k] % (F.OPTIONS[key] as Array).size()
        looks.append([3, f, 0.0])
    looks.append([3, {}, 0.8])
    looks.append([3, {}, 1.57])
    looks.append([3, {"beard": 0, "hair": 2, "ears": 3}, 0.0])
    looks.append([3, {"hair": 5, "beard": 3}, 0.8])
    for n in looks.size():
        var t0: int = Time.get_ticks_msec()
        var a: Node3D = assets.make_actor(int(looks[n][0]), Color(0.1, 0.35, 0.7), Color(0.9, 0.8, 0.2), {"lod": "m", "height": 1.75, "face": looks[n][1]})
        print("FACES actor built in %d ms" % (Time.get_ticks_msec() - t0))
        vp.add_child(a)
        a.face_dir(Vector3(sin(float(looks[n][2])), 0.0, cos(float(looks[n][2]))))
        a.play("general_idle", true, 1.0, 0.0, 0.0)
        a.tick(0.0)
        cam.position = Vector3(0.0, 1.61, 1.55)
        cam.rotation = Vector3.ZERO
        for i in 6:
            await process_frame
        var img: Image = vp.get_texture().get_image()
        img.convert(Image.FORMAT_RGBA8)
        sheet.blit_rect(img, Rect2i(0, 0, 400, 400), Vector2i((n % 4) * 400, (n / 4) * 400))
        a.queue_free()
        await process_frame
    sheet.save_png("res://shots/faces.png")
    print("FACES saved")
    quit()
