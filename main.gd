extends Node3D
## FOX League - Build 2 root. Shows menus, starts matches, applies graphics settings.

var screens: Control = null
var game: Node3D = null
var layer: CanvasLayer
var bg: ColorRect
var err_label: Label
var loading: bool = false


func _ready() -> void:
    layer = CanvasLayer.new()
    layer.layer = 10
    add_child(layer)
    bg = ColorRect.new()
    bg.color = Color(0.05, 0.16, 0.1)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(bg)

    var bad: Array = []
    var scripts := {}
    for n in ["ui_kit", "ballphys", "stadium", "match_ui", "screens", "game"]:
        var s = load("res://%s.gd" % n)
        if s == null or not (s as GDScript).can_instantiate():
            bad.append(n + ".gd")
        else:
            scripts[n] = s
    if not Assets.ok:
        bad.append("asset packs (chars.dat / misc.dat)")
    if bad.size() > 0 and (scripts.size() < 6):
        err_label = Label.new()
        err_label.add_theme_font_size_override("font_size", 26)
        err_label.text = "FOX League could not start.\nProblem with: %s\nPlease send a screenshot of this screen." % ", ".join(PackedStringArray(bad))
        err_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        err_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        layer.add_child(err_label)
        return

    var theme_script = scripts["ui_kit"]
    screens = scripts["screens"].new()
    screens.theme = theme_script.make_theme()
    layer.add_child(screens)
    screens.start_match.connect(_on_start_match)
    screens.resume_match.connect(_on_resume_match)
    screens.settings_applied.connect(_apply_graphics)
    screens.settings_closed.connect(_on_settings_closed)
    Settings.settings_changed.connect(_apply_graphics)
    _apply_graphics()
    Settings.start_benchmark()
    if "autotest" in OS.get_cmdline_user_args() or "autofull" in OS.get_cmdline_user_args():
        Settings.bench_done = true
        var at = load("res://autotest.gd")
        if at != null:
            add_child(at.new())
    if not Assets.ok:
        screens.lbl_bench.text = "Note: asset packs missing, players are simple shapes."


func _apply_graphics() -> void:
    if Settings.bench_active:
        Engine.max_fps = 0
    else:
        Engine.max_fps = Settings.fps_cap
    var win := get_window()
    win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
    if Settings.preset == 0:
        win.content_scale_size = Vector2i(960, 540)
    elif Settings.preset == 1:
        win.content_scale_size = Vector2i(1280, 720)
    else:
        win.content_scale_size = Vector2i(1600, 900)
    if Settings.preset >= 2:
        get_viewport().msaa_3d = Viewport.MSAA_2X
    else:
        get_viewport().msaa_3d = Viewport.MSAA_DISABLED
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume, 0.0001)))
    AudioServer.set_bus_mute(0, Settings.master_volume <= 0.001)


func _on_start_match(cfg: Dictionary) -> void:
    _open_match(cfg, {})


func _on_resume_match() -> void:
    var f := FileAccess.open("user://match_save.dat", FileAccess.READ)
    if f == null:
        return
    var sv = f.get_var(false)
    f.close()
    if typeof(sv) != TYPE_DICTIONARY or not sv.has("cfg") or not sv.has("inn"):
        return
    _open_match(sv["cfg"], sv)


## Shows the loading screen, then starts (or resumes) the match behind it.
func _open_match(cfg: Dictionary, sv: Dictionary) -> void:
    if loading:
        return
    Sfx.play("menu_whoosh")
    var make := func():
        loading = false
        bg.visible = false
        screens.visible = false
        game = load("res://game.gd").new()
        add_child(game)
        game.exit_to_menu.connect(_on_exit_match)
        game.settings_requested.connect(_on_game_settings)
        if sv.is_empty():
            game.start(cfg)
        else:
            game.start(cfg, sv)
    var args := OS.get_cmdline_user_args()
    if "autotest" in args or "autofull" in args:
        make.call()
        return
    loading = true
    var ld = load("res://loading.gd").new()
    add_child(ld)
    ld.run(make)


func _on_game_settings() -> void:
    screens.process_mode = Node.PROCESS_MODE_ALWAYS
    screens.open_settings_from_pause()


func _on_settings_closed() -> void:
    if game != null:
        game.resume_from_settings()


func _on_exit_match() -> void:
    if game != null:
        game.queue_free()
        game = null
    get_tree().paused = false
    bg.visible = true
    screens.visible = true
    screens.show_panel("menu")
