extends RefCounted
## Home, Tournament hub, Nets, Achievements, Report a bug and Coming Soon, laid out as in the UI designs.

const Gui := preload("res://gui.gd")
const Ach := preload("res://achievements.gd")
const Tour := preload("res://tournament.gd")
const NETS_PATH := "user://fox_nets.cfg"
const ISSUES := "https://github.com/mughalhuzaifa757-debug/foxleague/issues/new"

var sc: Control   # the screens node
var home: Control
var tour: Control
var nets: Control
var ach: Control
var bug: Control
var soon: Control
var bug_text: TextEdit
var bug_msg: Label
var tab: String = "Table"
var nets_bowl: bool = false
var nets_type: String = "fast"
var nets_balls: int = 12
var new_team: int = 0
var new_overs: int = 1


func _init(screens: Control) -> void:
    sc = screens


func _panel(id: String, bg: String = "bg_menu") -> Control:
    var g := Gui.new(bg)
    sc.add_child(g)
    sc.panels[id] = g
    g.visible = false
    return g


func build() -> void:
    home = _panel("menu", "bg_home")
    tour = _panel("tournament")
    nets = _panel("nets")
    ach = _panel("achievements")
    bug = _panel("bug")
    soon = _panel("soon")
    _draw_home()
    _draw_bug()


func refresh_home() -> void:
    _draw_home()


# ------------------------------------------------------------------ home

func _unlocked() -> int:
    var n: int = 0
    for a in Ach.LIST:
        if Ach.has(a[0]):
            n += 1
    return n


func _draw_home() -> void:
    var g = home
    g.clear()
    var n: int = _unlocked()
    g.panel(Rect2(32, 32, 340, 72))
    g.icon(Rect2(44, 40, 56, 56), "fox")
    g.label(Rect2(112, 40, 240, 26), "PLAYER", 19)
    g.label(Rect2(112, 68, 64, 20), "%d / %d" % [n, Ach.LIST.size()], 13, Gui.ORANGE)
    g.panel(Rect2(180, 73, 172, 10), Color(1, 1, 1, 0.14), 5, Color(0, 0, 0, 0))
    if n > 0:
        g.panel(Rect2(180, 73, 172.0 * n / Ach.LIST.size(), 10), Gui.ORANGE, 5, Color(0, 0, 0, 0))
    for c in [[868, 144, "ic_coin", Color("f5c542")], [1024, 124, "ic_gem", Color("48d1ff")]]:
        g.button(Rect2(c[0], 36, c[1], 56), "", open_soon)
        g.icon(Rect2(c[0] + 14, 50, 28, 28), c[2], c[3])
        g.label(Rect2(c[0] + 50, 36, c[1] - 60, 56), "0", 18)
    g.button(Rect2(1160, 36, 88, 56), "", sc._on_settings_from_menu)
    g.icon(Rect2(1190, 50, 28, 28), "ic_settings")
    var tiles: Array = [["PRACTICE NETS", "ic_practice_nets", open_nets, false], ["TOURNAMENT", "ic_trophy", open_tournament, false],
        ["ONLINE", "ic_online", open_soon, true], ["CAREER", "ic_career", open_soon, true],
        ["ACHIEVEMENTS", "ic_achievements", open_achievements, false], ["TEAMS", "ic_team", sc._on_play, false]]
    for i in tiles.size():
        var y: float = 132.0 + 78.0 * i
        var t: Array = tiles[i]
        g.button(Rect2(32, y, 300, 64), "", t[2])
        g.icon(Rect2(46, y + 18, 28, 28), t[1], Gui.ORANGE)
        g.label(Rect2(84, y, 200, 64), t[0], 16)
        if t[3]:
            g.panel(Rect2(220, y + 19, 98, 26), Color(0.98, 0.55, 0.12, 0.18), 13, Color(0.98, 0.55, 0.12, 0.55))
            g.label(Rect2(220, y + 19, 98, 26), "COMING SOON", 9, Gui.ORANGE, 1)
        if t[0] == "ACHIEVEMENTS" and n > 0:
            g.panel(Rect2(284, y + 18, 34, 28), Color("e02d3c"), 14, Color(0, 0, 0, 0))
            g.label(Rect2(284, y + 18, 34, 28), str(n), 14, Color.WHITE, 1)
    _draw_next(g)
    g.panel(Rect2(32, 620, 360, 68))
    g.icon(Rect2(48, 638, 32, 32), "ic_gift", Gui.ORANGE)
    g.label(Rect2(92, 620, 180, 68), "DAILY REWARD", 16)
    g.button(Rect2(276, 626, 108, 56), "Claim", open_soon, true, 15)
    g.button(Rect2(592, 600, 420, 88), "", sc._on_play, true)
    g.icon(Rect2(620, 620, 48, 48), "ic_ball")
    g.label(Rect2(684, 612, 300, 40), "PLAY MATCH", 28)
    g.label(Rect2(684, 652, 300, 22), "FOX LEAGUE T20", 13)
    sc.btn_resume = g.button(Rect2(1028, 600, 220, 88), "      RESUME MATCH", func(): sc.resume_match.emit(), false, 15)
    g.icon(Rect2(1050, 632, 24, 24), "ic_play", Gui.ORANGE, sc.btn_resume).position = Vector2(22, 32)
    sc.btn_resume.visible = FileAccess.file_exists("user://match_save.dat")
    sc.lbl_bench = g.label(Rect2(392, 40, 460, 24), "", 13, Gui.DIM, 1, false)
    g.label(Rect2(1040, 692, 208, 24), "APK build %d" % Settings.BUILD_NO, 12, Gui.DIM, 2, false)
    if not Assets.ok:
        g.label(Rect2(352, 560, 700, 24), "Warning: the character packs did not load, so simple shapes will be used.", 15)


## Card above Play / Resume: the next tournament match, with the fox hopping beside it.
func _draw_next(g) -> void:
    var d: Dictionary = Tour.load_data()
    var head: String = "FOX LEAGUE TOURNAMENT"
    var line: String = "Seven cities, one trophy"
    var sub: String = "Round robin, then a final between the top two"
    var btn: String = "Start"
    if not d.is_empty():
        var o: int = Tour.opponent(d)
        btn = "Open"
        if o >= 0:
            head = "NEXT TOURNAMENT MATCH" if d["final"].is_empty() else "TOURNAMENT FINAL"
            line = "%s  v  %s" % [Data.TEAMS[int(d["user"])]["name"], Data.TEAMS[o]["name"]]
            sub = "%d overs a side" % int(d["overs"])
        else:
            var c: int = int(d["champion"])
            line = "%s are champions" % Data.TEAMS[c]["name"] if c >= 0 else "Season finished"
            sub = "Start a new tournament"
    g.panel(Rect2(592, 468, 656, 116), Gui.PANEL, 14, Gui.ORANGE)
    var fox: TextureRect = g.icon(Rect2(614, 488, 76, 76), "fox")
    var tw: Tween = fox.create_tween().set_loops()
    tw.tween_property(fox, "position:y", 476.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tw.tween_property(fox, "position:y", 488.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
    tw.tween_interval(1.4)
    g.label(Rect2(712, 482, 400, 20), head, 13, Gui.ORANGE)
    g.label(Rect2(712, 508, 400, 34), line, 24)
    g.label(Rect2(712, 548, 400, 22), sub, 13, Gui.DIM)
    g.button(Rect2(1120, 498, 108, 56), btn, open_tournament, true, 15)


# ------------------------------------------------------------------ coming soon

func open_soon(back: String = "menu") -> void:
    var g = soon
    g.clear()
    g.panel(Rect2(320, 180, 640, 360))
    g.icon(Rect2(844, 194, 96, 96), "fox")
    g.panel(Rect2(540, 220, 200, 32), Color(0.98, 0.55, 0.12, 0.18), 8, Color(0.98, 0.55, 0.12, 0.55))
    g.label(Rect2(540, 220, 200, 32), "FOX LEAGUE", 13, Gui.ORANGE, 1)
    g.label(Rect2(360, 268, 560, 50), "COMING SOON", 36, Color.WHITE, 1)
    g.label(Rect2(370, 332, 540, 60), "This feature is on the way in a future update", 19, Gui.DIM, 1, false)
    g.button(Rect2(540, 444, 200, 56), "CLOSE", func(): sc.show_panel(back), true)
    sc.show_panel("soon")


# ------------------------------------------------------------------ tournament

func open_tournament() -> void:
    _draw_tournament()
    sc.show_panel("tournament")


func _draw_tournament() -> void:
    var g = tour
    g.clear()
    var d: Dictionary = Tour.load_data()
    g.header("TOURNAMENT HUB", func(): sc.show_panel("menu"))
    g.panel(Rect2(1048, 32, 200, 56))
    g.label(Rect2(1048, 32, 200, 56), "T20 LEAGUE", 14, Gui.ORANGE, 1)
    if d.is_empty():
        _draw_new(g)
        return
    var names: Array = ["Fixtures", "Table", "Squad", "Stats", "Rules", "Rewards"]
    for i in names.size():
        var n: String = names[i]
        g.button(Rect2(32, 112 + 78 * i, 220, 64), n, func():
            if n == "Rewards":
                open_soon("tournament")
            else:
                tab = n
                _draw_tournament.call_deferred(), tab == n)
    g.panel(Rect2(276, 112, 636, 576))
    var u: int = int(d["user"])
    g.label(Rect2(298, 132, 400, 24), {"Table": "POINTS TABLE", "Fixtures": "YOUR FIXTURES", "Squad": "YOUR SQUAD", "Stats": "YOUR SEASON", "Rules": "RULES"}.get(tab, ""), 15, Gui.ORANGE)
    if tab == "Table":
        var xs: Array = [310, 352, 620, 676, 732, 784, 852]
        var ws: Array = [30, 260, 40, 40, 40, 64, 40]
        for i in 7:
            g.label(Rect2(xs[i], 168, ws[i], 34), ["#", "TEAM", "P", "W", "L", "NRR", "PTS"][i], 12, Gui.DIM)
        var st: Array = Tour.standings(d)
        for k in st.size():
            var t: Dictionary = st[k]
            var y: float = 212 + 64 * k
            var mine: bool = int(t["team"]) == u
            g.panel(Rect2(298, y, 592, 56), Gui.ROW, 10, Gui.ORANGE if mine else Gui.EDGE)
            g.panel(Rect2(354, y + 21, 14, 14), Data.TEAMS[int(t["team"])]["c1"], 3, Gui.EDGE)
            var vals: Array = [str(k + 1), "     " + String(Data.TEAMS[int(t["team"])]["name"]), str(int(t["p"])), str(int(t["w"])), str(int(t["l"])), "%+.2f" % t["nrr"], str(int(t["pts"]))]
            for i in 7:
                g.label(Rect2(xs[i], y, ws[i], 56), vals[i], 16, Gui.ORANGE if i == 6 else Color.WHITE)
    elif tab == "Fixtures":
        for r in d["rounds"].size():
            var who: String = "rest"
            for m in d["rounds"][r]:
                if int(m[0]) == u or int(m[1]) == u:
                    who = "v " + String(Data.TEAMS[int(m[1]) if int(m[0]) == u else int(m[0])]["name"])
            var state: String = "PLAYED" if r < int(d["round"]) else ("NEXT" if r == int(d["round"]) and d["final"].is_empty() else "")
            g.panel(Rect2(298, 168 + 64 * r, 592, 56), Gui.ROW, 10, Gui.ORANGE if state == "NEXT" else Gui.EDGE)
            g.label(Rect2(314, 168 + 64 * r, 140, 56), "Round %d" % (r + 1), 16, Gui.DIM)
            g.label(Rect2(460, 168 + 64 * r, 280, 56), who, 17)
            g.label(Rect2(760, 168 + 64 * r, 116, 56), state if who != "rest" else "", 13, Gui.ORANGE, 2)
    elif tab == "Squad":
        var order: Array = Data.auto_order(Data.squads[Data.TEAMS[u]["id"]])
        for i in order.size():
            var p: Dictionary = order[i]
            g.panel(Rect2(298, 166 + 46 * i, 592, 40), Gui.ROW, 8)
            g.label(Rect2(314, 166 + 46 * i, 300, 40), String(p["name"]), 16)
            g.label(Rect2(620, 166 + 46 * i, 256, 40), sc._role_text(p), 13, Gui.DIM, 2, false)
    elif tab == "Stats":
        var t: Dictionary = d["table"][u]
        var rows: Array = [["Played", int(t["p"])], ["Won", int(t["w"])], ["Lost", int(t["l"])], ["Tied", int(t["t"])], ["Points", int(t["pts"])], ["Runs scored", int(t["rf"])], ["Runs conceded", int(t["ra"])]]
        for i in rows.size():
            g.panel(Rect2(298, 168 + 64 * i, 592, 56), Gui.ROW, 10)
            g.label(Rect2(314, 168 + 64 * i, 300, 56), rows[i][0], 16, Gui.DIM)
            g.label(Rect2(740, 168 + 64 * i, 136, 56), str(rows[i][1]), 22, Color.WHITE, 2)
    else:
        g.para(Rect2(298, 172, 592, 480), "Each team plays every other team once: 2 points for a win, 1 for a tie. Teams level on points are ordered by net run rate.\n\nThe top two teams play the final. A tied final goes to the team that finished higher in the league.\n\nYour matches are played by you. The other matches are simulated.", 19)
    g.panel(Rect2(936, 112, 312, 576))
    var opp: int = Tour.opponent(d)
    var final: bool = not d["final"].is_empty()
    if int(d["champion"]) >= 0:
        g.label(Rect2(958, 134, 268, 22), "CHAMPIONS", 15, Gui.ORANGE)
        g.icon(Rect2(1032, 200, 120, 120), "ic_trophy", Gui.ORANGE)
        g.label(Rect2(958, 340, 268, 40), String(Data.TEAMS[int(d["champion"])]["name"]).to_upper(), 26, Color.WHITE, 1)
    elif opp >= 0:
        g.label(Rect2(958, 134, 268, 22), "NEXT MATCH", 15, Gui.ORANGE)
        g.label(Rect2(958, 160, 268, 20), "%s · %d OVERS" % ["THE FINAL" if final else "ROUND %d" % (int(d["round"]) + 1), int(d["overs"])], 12, Gui.DIM)
        for e in [[206, u], [326, opp]]:
            g.panel(Rect2(958, e[0], 268, 76), Gui.ROW, 10)
            var lg := TextureRect.new()
            lg.texture = Assets.logo(String(Data.TEAMS[e[1]]["id"]))
            lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            g.stage.add_child(lg)
            lg.position = Vector2(970, e[0] + 14)
            lg.size = Vector2(48, 48)
            g.label(Rect2(1030, e[0], 190, 76), String(Data.TEAMS[e[1]]["name"]).to_upper(), 18)
        g.label(Rect2(958, 292, 268, 24), "VS", 14, Gui.ORANGE, 1)
        g.button(Rect2(960, 448, 264, 88), "PLAY", func():
            var cfg: Dictionary = _match_cfg(u, opp, int(d["overs"]), randi() % Data.PITCHES.size(), randi() % Data.WEATHERS.size())
            cfg["tour"] = {"id": d["id"], "round": -1 if final else int(d["round"])}
            _start(cfg), true, 24)
    g.button(Rect2(960, 612, 264, 56), "NEW TOURNAMENT", func():
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Tour.PATH))
        _draw_tournament.call_deferred(), false, 14)


func _draw_new(g) -> void:
    g.panel(Rect2(276, 112, 728, 576))
    g.label(Rect2(300, 132, 600, 24), "NEW TOURNAMENT", 15, Gui.ORANGE)
    g.label(Rect2(300, 176, 300, 24), "YOUR TEAM", 13, Gui.DIM)
    for i in Data.TEAMS.size():
        g.button(Rect2(300 + 170 * (i % 4), 208 + 76 * (i / 4), 160, 64), String(Data.TEAMS[i]["name"]), func():
            new_team = i
            _draw_tournament.call_deferred(), new_team == i)
    g.label(Rect2(300, 380, 300, 24), "MATCH LENGTH", 13, Gui.DIM)
    for i in Data.OVER_CHOICES.size():
        g.button(Rect2(300 + 170 * i, 412, 160, 64), "%d overs" % int(Data.OVER_CHOICES[i]), func():
            new_overs = i
            _draw_tournament.call_deferred(), new_overs == i)
    g.button(Rect2(300, 560, 670, 96), "START TOURNAMENT", func():
        Tour.create(new_team, int(Data.OVER_CHOICES[new_overs]))
        tab = "Table"
        _draw_tournament.call_deferred(), true, 24)


func _match_cfg(user: int, opp: int, overs: int, pitch: int, weather: int) -> Dictionary:
    return {"user_team": user, "opp_team": opp, "overs": overs, "pitch": Data.PITCHES[pitch], "weather": Data.WEATHERS[weather], "moon": 1,
        "user_order": Data.auto_order(Data.squads[Data.TEAMS[user]["id"]]), "opp_order": Data.auto_order(Data.squads[Data.TEAMS[opp]["id"]])}


func _start(cfg: Dictionary) -> void:
    sc.hide_all()
    sc.start_match.emit(cfg)


# ------------------------------------------------------------------ nets

func open_nets() -> void:
    _draw_nets()
    sc.show_panel("nets")


func _draw_nets() -> void:
    var g = nets
    g.clear()
    g.header("PRACTICE NETS", func(): sc.show_panel("menu"))
    for y in [112, 272, 432]:
        g.panel(Rect2(32, y, 780, 140))
    g.label(Rect2(52, 126, 240, 20), "PRACTICE MODE", 13, Gui.ORANGE)
    for e in [[52, "BATTING", "ic_bat", false], [432, "BOWLING", "ic_ball", true]]:
        var v: bool = e[3]
        g.button(Rect2(e[0], 156, 360, 76), e[1], func():
            nets_bowl = v
            _draw_nets.call_deferred(), nets_bowl == v)
        g.icon(Rect2(e[0] + 108, 182, 24, 24), e[2])
    g.label(Rect2(52, 286, 400, 20), "BOWLER TYPE" + ("  (batting only)" if nets_bowl else ""), 13, Gui.ORANGE)
    for e in [[52, 232, "FAST", "fast"], [304, 232, "MEDIUM", "medium"], [556, 236, "SPIN", "spin"]]:
        var k: String = e[3]
        var b: Button = g.button(Rect2(e[0], 316, e[1], 76), e[2], func():
            nets_type = k
            _draw_nets.call_deferred(), nets_type == k and not nets_bowl)
        b.disabled = nets_bowl
    g.label(Rect2(52, 446, 300, 20), "NUMBER OF BALLS", 13, Gui.ORANGE)
    for e in [[52, 170, 6], [240, 170, 12], [428, 170, 24], [616, 176, 0]]:
        var n: int = e[2]
        g.button(Rect2(e[0], 476, e[1], 76), str(n) if n > 0 else "UNLIMITED", func():
            nets_balls = n
            _draw_nets.call_deferred(), nets_balls == n)
    var cf := ConfigFile.new()
    cf.load(NETS_PATH)
    var shots: int = int(cf.get_value("nets", "balls", 0))
    var runs: int = int(cf.get_value("nets", "runs", 0))
    g.panel(Rect2(836, 112, 412, 248))
    g.label(Rect2(858, 130, 368, 20), "NETS STATS", 13, Gui.ORANGE)
    for e in [[166, "BALLS FACED", str(shots)], [258, "RUNS PER OVER", "%.1f" % (6.0 * runs / shots) if shots > 0 else "-"]]:
        g.panel(Rect2(858, e[0], 368, 76), Gui.ROW, 10)
        g.label(Rect2(876, e[0], 180, 76), e[1], 14, Gui.DIM)
        g.label(Rect2(1070, e[0], 136, 76), e[2], 26, Color.WHITE, 2)
    g.panel(Rect2(836, 380, 412, 180))
    g.icon(Rect2(982, 398, 120, 96), "ic_practice_nets", Gui.ORANGE)
    var what: String = "BOWLING" if nets_bowl else "BATTING · " + nets_type.to_upper()
    g.label(Rect2(856, 510, 372, 28), "%s · %s" % [what, "%d BALLS" % nets_balls if nets_balls > 0 else "UNLIMITED"], 15, Color.WHITE, 1)
    g.button(Rect2(836, 584, 412, 104), "▶  START", func():
        var me: int = 0
        var t: Dictionary = Tour.load_data()
        if not t.is_empty():
            me = int(t["user"])
        var cfg: Dictionary = _match_cfg(me, (me + 1) % Data.TEAMS.size(), 1000, 0, 0)
        cfg["nets"] = true
        cfg["nets_bowling"] = nets_bowl
        cfg["nets_type"] = nets_type
        cfg["nets_balls"] = nets_balls
        _start(cfg), true, 26)


# ------------------------------------------------------------------ achievements

func open_achievements() -> void:
    var g = ach
    g.clear()
    var n: int = _unlocked()
    g.header("ACHIEVEMENTS %d/%d" % [n, Ach.LIST.size()], func(): sc.show_panel("menu"))
    g.panel(Rect2(1040, 32, 208, 56))
    g.label(Rect2(1040, 32, 208, 56), "%d%% UNLOCKED" % int(round(100.0 * n / Ach.LIST.size())), 15, Gui.ORANGE, 1)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    g.stage.add_child(scroll)
    scroll.position = Vector2(32, 112)
    scroll.size = Vector2(1216, 576)
    var list := VBoxContainer.new()
    list.add_theme_constant_override("separation", 14)
    scroll.add_child(list)
    var icons: Array = ["ic_four", "ic_six", "ic_bat", "ic_trophy", "ic_wicket_fall", "ic_stumps", "ic_achievements", "ic_trophy"]
    for i in Ach.LIST.size():
        var a: Array = Ach.LIST[i]
        var done: bool = Ach.has(a[0])
        var card := Control.new()
        card.custom_minimum_size = Vector2(1196, 96)
        card.mouse_filter = Control.MOUSE_FILTER_PASS
        list.add_child(card)
        g.panel(Rect2(0, 0, 1196, 96), Gui.PANEL, 14, Gui.EDGE, card)
        g.panel(Rect2(18, 18, 60, 60), Gui.ROW, 10, Gui.EDGE, card)
        g.icon(Rect2(32, 32, 32, 32), icons[i], Gui.ORANGE, card)
        g.label(Rect2(96, 18, 420, 28), a[1], 19, Color.WHITE, 0, true, card)
        g.label(Rect2(96, 54, 420, 22), a[2], 14, Gui.DIM, 0, false, card)
        g.panel(Rect2(540, 44, 240, 10), Color("6ee7a0") if done else Color(1, 1, 1, 0.14), 5, Color(0, 0, 0, 0), card)
        g.label(Rect2(792, 38, 70, 22), "1/1" if done else "0/1", 14, Color.WHITE, 0, true, card)
        g.panel(Rect2(876, 32, 150, 32), Color(0.08, 0.25, 0.16) if done else Gui.ROW, 9, Color("6ee7a0") if done else Gui.EDGE, card)
        g.label(Rect2(876, 32, 150, 32), "COMPLETED" if done else "LOCKED", 13, Color("6ee7a0") if done else Gui.DIM, 1, true, card)
    sc.show_panel("achievements")


# ------------------------------------------------------------------ report a bug

func _draw_bug() -> void:
    var g = bug
    g.header("REPORT A BUG", func(): sc.show_panel("settings"))
    g.panel(Rect2(32, 112, 1216, 576))
    g.para(Rect2(56, 134, 1168, 70), "Say what went wrong. Sending opens GitHub (free account needed) and the report is public, so do not write private details. You can also copy it and send it any way you like.", 18)
    bug_text = TextEdit.new()
    bug_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    bug_text.placeholder_text = "What happened?"
    bug_text.add_theme_font_size_override("font_size", 20)
    bug_text.add_theme_stylebox_override("normal", Gui.box(Gui.ROW))
    g.stage.add_child(bug_text)
    bug_text.position = Vector2(56, 216)
    bug_text.size = Vector2(1168, 340)
    g.button(Rect2(56, 576, 320, 64), "SEND ON GITHUB", func(): _send(true), true)
    g.button(Rect2(392, 576, 280, 64), "COPY REPORT", func(): _send(false))
    bug_msg = g.label(Rect2(696, 576, 520, 64), "", 17)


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
