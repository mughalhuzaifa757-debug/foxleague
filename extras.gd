extends RefCounted
## Home screen and the Tournament, Nets, Achievements and Report a bug panels.

const UI := preload("res://ui_kit.gd")
const Ach := preload("res://achievements.gd")
const Tour := preload("res://tournament.gd")
const ISSUES := "https://github.com/mughalhuzaifa757-debug/foxleague/issues/new"

var sc: Control   # the screens node
var tour_box: VBoxContainer
var ach_box: VBoxContainer
var bug_text: TextEdit
var bug_msg: Label
var nets_team: OptionButton
var nets_opp: OptionButton
var nets_pitch: OptionButton
var new_team: OptionButton
var new_overs: OptionButton


func _init(screens: Control) -> void:
    sc = screens


func build() -> void:
    _build_home()
    tour_box = _panel("tournament", "Tournament")
    ach_box = _panel("achievements", "Achievements")
    _build_nets()
    _build_bug()


func _panel(id: String, title: String) -> VBoxContainer:
    var d: Dictionary = UI.make_panel(sc, 1000.0, true)
    sc.panels[id] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label(title, 34, UI.ACCENT))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    box.add_child(scroll)
    var inner := VBoxContainer.new()
    inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    inner.add_theme_constant_override("separation", 8)
    scroll.add_child(inner)
    box.add_child(UI.button("Back", func(): sc.show_panel("menu"), 180.0))
    return inner


func _build_home() -> void:
    var d: Dictionary = UI.make_panel(sc, 820.0)
    sc.panels["menu"] = d["panel"]
    var box: VBoxContainer = d["box"]
    box.add_child(UI.label("FOX League", 46, UI.ACCENT))
    box.add_child(UI.label("APK build %d" % Settings.BUILD_NO, 18, Color(0.7, 0.75, 0.85)))
    sc.lbl_bench = UI.wrap_label("", 18, 780.0)
    box.add_child(sc.lbl_bench)
    sc.btn_resume = UI.button("Resume match", func(): sc.resume_match.emit(), 780.0, 56.0)
    sc.btn_resume.visible = false
    box.add_child(sc.btn_resume)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 10)
    box.add_child(grid)
    for e in [["Quick match", sc._on_play], ["Tournament", open_tournament], ["Nets", open_nets], ["Achievements", open_achievements], ["Settings", sc._on_settings_from_menu], ["Report a bug", open_bug]]:
        grid.add_child(UI.button(e[0], e[1], 384.0, 72.0))
    if not Assets.ok:
        box.add_child(UI.wrap_label("Warning: the character packs did not load, so simple shapes will be used.", 18, 780.0))


func _options(names: Array, sel: int) -> OptionButton:
    var o := OptionButton.new()
    for n in names:
        o.add_item(String(n))
    o.select(sel)
    return o


func _names(list: Array) -> Array:
    return list.map(func(e): return e["name"])


func _clear(box: VBoxContainer) -> void:
    for c in box.get_children():
        box.remove_child(c)
        c.queue_free()


func _match_cfg(user: int, opp: int, overs: int, pitch: int, weather: int) -> Dictionary:
    return {"user_team": user, "opp_team": opp, "overs": overs, "pitch": Data.PITCHES[pitch], "weather": Data.WEATHERS[weather], "moon": 1,
        "user_order": Data.auto_order(Data.squads[Data.TEAMS[user]["id"]]), "opp_order": Data.auto_order(Data.squads[Data.TEAMS[opp]["id"]])}


func _start(cfg: Dictionary) -> void:
    sc.hide_all()
    sc.start_match.emit(cfg)


# ------------------------------------------------------------------ tournament

func open_tournament() -> void:
    _clear(tour_box)
    var d: Dictionary = Tour.load_data()
    if d.is_empty():
        _new_form("Each team plays every other team once. The top two play the final.")
    else:
        _show_table(d)
    sc.show_panel("tournament")


func _new_form(text: String) -> void:
    tour_box.add_child(UI.wrap_label(text, 20, 920.0))
    new_team = _options(_names(Data.TEAMS), 0)
    UI.row(tour_box, "Your team", new_team)
    new_overs = _options(Data.OVER_CHOICES.map(func(o): return "%d overs" % int(o)), 1)
    UI.row(tour_box, "Match length", new_overs)
    tour_box.add_child(UI.button("Start new tournament", func():
        Tour.create(new_team.selected, int(Data.OVER_CHOICES[new_overs.selected]))
        open_tournament(), 420.0, 60.0))


func _show_table(d: Dictionary) -> void:
    var u: int = int(d["user"])
    var opp: int = Tour.opponent(d)
    var final: bool = not d["final"].is_empty()
    if int(d["champion"]) >= 0:
        tour_box.add_child(UI.label("%s are the champions!" % Data.TEAMS[int(d["champion"])]["name"], 30, UI.ACCENT))
    elif opp >= 0:
        var what: String = "THE FINAL" if final else "Round %d of %d" % [int(d["round"]) + 1, d["rounds"].size()]
        tour_box.add_child(UI.label("%s:  %s v %s  (%d overs)" % [what, Data.TEAMS[u]["name"], Data.TEAMS[opp]["name"], int(d["overs"])], 26))
        tour_box.add_child(UI.button("Play this match", func():
            var cfg: Dictionary = _match_cfg(u, opp, int(d["overs"]), randi() % Data.PITCHES.size(), randi() % Data.WEATHERS.size())
            cfg["tour"] = {"id": d["id"], "round": -1 if final else int(d["round"])}
            _start(cfg), 420.0, 62.0))
    var grid := GridContainer.new()
    grid.columns = 7
    grid.add_theme_constant_override("h_separation", 34)
    for h in ["Team", "P", "W", "L", "T", "Pts", "NRR"]:
        grid.add_child(UI.label(h, 20, Color(0.7, 0.75, 0.85)))
    for t in Tour.standings(d):
        var col: Color = UI.ACCENT if int(t["team"]) == u else Color(1, 1, 1)
        for v in [Data.TEAMS[int(t["team"])]["name"], str(int(t["p"])), str(int(t["w"])), str(int(t["l"])), str(int(t["t"])), str(int(t["pts"])), "%+.2f" % t["nrr"]]:
            grid.add_child(UI.label(String(v), 22, col))
    tour_box.add_child(grid)
    tour_box.add_child(HSeparator.new())
    _new_form("Starting again deletes this tournament.")


# ------------------------------------------------------------------ nets

func _build_nets() -> void:
    var box: VBoxContainer = _panel("nets", "Nets")
    box.add_child(UI.wrap_label("Batting practice. Nobody gets sent off and the innings never ends. Leave from the pause button.", 20, 920.0))
    nets_team = _options(_names(Data.TEAMS), 0)
    UI.row(box, "Your team", nets_team)
    nets_opp = _options(_names(Data.TEAMS), 1)
    UI.row(box, "Bowlers from", nets_opp)
    nets_pitch = _options(_names(Data.PITCHES), 0)
    UI.row(box, "Pitch", nets_pitch)
    box.add_child(UI.button("Start practice", func():
        var opp: int = nets_opp.selected
        if opp == nets_team.selected:
            opp = (opp + 1) % Data.TEAMS.size()
        var cfg: Dictionary = _match_cfg(nets_team.selected, opp, 1000, nets_pitch.selected, 0)
        cfg["nets"] = true
        _start(cfg), 420.0, 62.0))


func open_nets() -> void:
    sc.show_panel("nets")


# ------------------------------------------------------------------ achievements

func open_achievements() -> void:
    _clear(ach_box)
    for a in Ach.LIST:
        var done: bool = Ach.has(a[0])
        ach_box.add_child(UI.label("%s  %s  -  %s" % ["★" if done else "○", a[1], a[2]], 24, UI.ACCENT if done else Color(0.65, 0.68, 0.75)))
    sc.show_panel("achievements")


# ------------------------------------------------------------------ report a bug

func _build_bug() -> void:
    var box: VBoxContainer = _panel("bug", "Report a bug")
    box.add_child(UI.wrap_label("Say what went wrong. Sending opens GitHub (free account needed) and the report is public, so do not write private details. You can also copy it and send it any way you like.", 19, 920.0))
    bug_text = TextEdit.new()
    bug_text.custom_minimum_size = Vector2(920, 130)
    bug_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    bug_text.placeholder_text = "What happened?"
    box.add_child(bug_text)
    var row := UI.hbox(box)
    row.add_child(UI.button("Send on GitHub", func(): _send(true), 300.0, 56.0))
    row.add_child(UI.button("Copy report", func(): _send(false), 300.0, 56.0))
    bug_msg = UI.label("", 20)
    box.add_child(bug_msg)


func _send(open: bool) -> void:
    var t: String = bug_text.text.strip_edges().left(1500)
    if t == "":
        bug_msg.text = "Write what happened first."
        return
    var body: String = "%s\n\n---\nAPK build %d, graphics %s\n%s" % [t, Settings.BUILD_NO, Settings.PRESET_NAMES[Settings.preset], Settings.device_text]
    DisplayServer.clipboard_set(body)
    if open:
        OS.shell_open("%s?title=%s&body=%s" % [ISSUES, ("Bug: " + t.left(60)).uri_encode(), body.uri_encode()])
        bug_msg.text = "Opening GitHub. The report is also copied."
    else:
        bug_msg.text = "Report copied."


func open_bug() -> void:
    bug_msg.text = ""
    sc.show_panel("bug")
