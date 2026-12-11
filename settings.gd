extends Node
## FOX League settings. Saved on the phone. Also checks what the phone can run.

signal settings_changed

const BUILD_NO := 0   # stamped with the release number by the build
const SAVE_PATH := "user://fox_settings.cfg"
const PRESET_NAMES := ["Low", "Medium", "High"]
const CAM_NAMES := ["Broadcast (behind bowler)", "Behind batter", "Side on", "Stump cam (low)"]

var music_on: bool = true
var sfx_on: bool = true
var master_volume: float = 0.8
var music_volume: float = 0.7
var preset: int = 0
var shadows: bool = false
var fps_cap: int = 30
var bat_cam: int = 0
var bowl_cam: int = 0
var show_landing: bool = true
var pro_controls: bool = false
var timing_bar: bool = true
var adv_buttons: bool = true
var pitch_i: int = 0
var weather_i: int = 0
var overs_i: int = 1

var max_preset: int = 0
var recommended: int = 0
var device_ram_mb: int = -1
var device_text: String = ""

var bench_done: bool = false
var bench_active: bool = false
var bench_time: float = 0.0
var bench_frames: int = 0
var bench_message: String = ""


func _ready() -> void:
    _detect_device()
    _load()
    if not bench_done:
        preset = recommended
        shadows = preset >= 2
        fps_cap = 30


func _detect_device() -> void:
    var mem: Dictionary = OS.get_memory_info()
    var phys: int = int(mem.get("physical", -1))
    if phys > 0:
        device_ram_mb = int(float(phys) / 1048576.0)
    var cores: int = OS.get_processor_count()
    if device_ram_mb > 0:
        if device_ram_mb < 3000:
            max_preset = 0
        elif device_ram_mb < 6000:
            max_preset = 1
        else:
            max_preset = 2
    else:
        # RAM not reported: guess from the number of CPU cores.
        if cores >= 8:
            max_preset = 2
        elif cores >= 6:
            max_preset = 1
        else:
            max_preset = 0
    recommended = max_preset
    var ram_text: String = "unknown"
    if device_ram_mb > 0:
        ram_text = "%d MB" % device_ram_mb
    device_text = "Phone: %s\nAndroid: %s\nRAM: %s\nCPU cores: %d\nGraphics chip: %s" % [
        OS.get_model_name(), OS.get_version(), ram_text, cores,
        RenderingServer.get_video_adapter_name()]


func _load() -> void:
    var cf := ConfigFile.new()
    if cf.load(SAVE_PATH) != OK:
        return
    music_on = bool(cf.get_value("audio", "music_on", true))
    sfx_on = bool(cf.get_value("audio", "sfx_on", true))
    master_volume = float(cf.get_value("audio", "master_volume", 0.8))
    music_volume = float(cf.get_value("audio", "music_volume", 0.7))
    bench_done = bool(cf.get_value("device", "bench_done", false))
    max_preset = clampi(int(cf.get_value("device", "max_preset", max_preset)), 0, max_preset)
    recommended = mini(recommended, max_preset)
    preset = clampi(int(cf.get_value("gfx", "preset", recommended)), 0, max_preset)
    shadows = bool(cf.get_value("gfx", "shadows", false)) and preset > 0
    fps_cap = int(cf.get_value("gfx", "fps_cap", 30))
    bat_cam = clampi(int(cf.get_value("camera", "bat_cam", 0)), 0, 3)
    bowl_cam = clampi(int(cf.get_value("camera", "bowl_cam", 0)), 0, 3)
    show_landing = bool(cf.get_value("camera", "show_landing", true))
    pro_controls = bool(cf.get_value("controls", "pro", false))
    timing_bar = bool(cf.get_value("controls", "timing_bar", true))
    adv_buttons = bool(cf.get_value("controls", "adv_buttons", true))
    pitch_i = int(cf.get_value("match", "pitch_i", 0))
    weather_i = int(cf.get_value("match", "weather_i", 0))
    overs_i = int(cf.get_value("match", "overs_i", 1))
    if fps_cap != 60:
        fps_cap = 30
    if fps_cap == 60 and max_preset == 0:
        fps_cap = 30


func save() -> void:
    var cf := ConfigFile.new()
    cf.set_value("audio", "music_on", music_on)
    cf.set_value("audio", "sfx_on", sfx_on)
    cf.set_value("audio", "master_volume", master_volume)
    cf.set_value("audio", "music_volume", music_volume)
    cf.set_value("device", "bench_done", bench_done)
    cf.set_value("device", "max_preset", max_preset)
    cf.set_value("gfx", "preset", preset)
    cf.set_value("gfx", "shadows", shadows)
    cf.set_value("gfx", "fps_cap", fps_cap)
    cf.set_value("camera", "bat_cam", bat_cam)
    cf.set_value("camera", "bowl_cam", bowl_cam)
    cf.set_value("camera", "show_landing", show_landing)
    cf.set_value("controls", "pro", pro_controls)
    cf.set_value("controls", "timing_bar", timing_bar)
    cf.set_value("controls", "adv_buttons", adv_buttons)
    cf.set_value("match", "pitch_i", pitch_i)
    cf.set_value("match", "weather_i", weather_i)
    cf.set_value("match", "overs_i", overs_i)
    cf.save(SAVE_PATH)


func set_preset(p: int) -> void:
    preset = clampi(p, 0, max_preset)
    if preset == 0:
        shadows = false
    save()
    settings_changed.emit()


func set_shadows(v: bool) -> void:
    shadows = v and preset > 0
    save()
    settings_changed.emit()


func set_fps(v: int) -> void:
    fps_cap = 30
    if v == 60 and max_preset > 0:
        fps_cap = 60
    save()
    settings_changed.emit()


func use_recommended() -> void:
    preset = clampi(recommended, 0, max_preset)
    shadows = preset >= 2
    fps_cap = 60 if preset >= 1 else 30
    save()
    settings_changed.emit()


func start_benchmark() -> void:
    if bench_done or bench_active:
        return
    bench_active = true
    bench_time = 0.0
    bench_frames = 0
    Engine.max_fps = 0


func _process(delta: float) -> void:
    if not bench_active:
        return
    bench_time += delta
    if bench_time < 1.0:
        return
    bench_frames += 1
    if bench_time >= 5.0:
        _finish_benchmark()


func _finish_benchmark() -> void:
    bench_active = false
    bench_done = true
    var fps: float = float(bench_frames) / maxf(bench_time - 1.0, 0.1)
    if fps < 25.0 and max_preset > 0:
        max_preset -= 1
        recommended = max_preset
        preset = mini(preset, max_preset)
        bench_message = "Speed test: this phone is slower than expected, so a lighter setting was chosen."
    else:
        bench_message = "Speed test done: %d frames per second at %s." % [int(fps), PRESET_NAMES[preset]]
    if preset == 0:
        shadows = false
    fps_cap = 60 if (fps >= 55.0 and max_preset > 0) else 30
    save()
    settings_changed.emit()
