extends Node
## Automatic play-test used only by the cloud build (launched with: -- autotest).
## Takes screenshots of the screens and of a match, and plays some balls, so problems can be seen.

var main: Node
var dir: String = "/tmp/shots"
var n: int = 0
var game: Node3D = null


func _ready() -> void:
    main = get_parent()
    var d: String = OS.get_environment("SHOT_DIR")
    if d != "":
        dir = d
    DirAccess.make_dir_recursive_absolute(dir)
    # reproduce a phone on the Low graphics preset (960x540 viewport)
    Settings.preset = 0
    if main.has_method("_apply_graphics"):
        main._apply_graphics()
    run()


func shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var img: Image = get_viewport().get_texture().get_image()
    n += 1
    img.save_png("%s/%02d_%s.png" % [dir, n, label])
    print("[AUTOTEST] shot ", label)


func wait(s: float) -> void:
    await get_tree().create_timer(s).timeout


func wait_real(s: float) -> void:
    await get_tree().create_timer(s, true, false, true).timeout


## Plays a whole 20 over match (bowling one innings, batting the other) and logs what happens.
func run_full() -> void:
    await wait_real(1.5)
    var sc: Control = main.screens
    sc.cfg["user_team"] = 0
    sc.cfg["opp_team"] = 1
    sc.user_order = Data.auto_order(Data.squads[Data.TEAMS[0]["id"]])
    sc._refresh_setup()
    var want_overs: int = int(OS.get_environment("OVERS")) if OS.get_environment("OVERS") != "" else 20
    sc.opt_overs.select(maxi(Data.OVER_CHOICES.find(want_overs), 0))
    sc.show_panel("setup")
    sc._on_go_toss()
    Engine.time_scale = float(OS.get_environment("TIME_SCALE")) if OS.get_environment("TIME_SCALE") != "" else 6.0
    var t0: int = Time.get_ticks_msec()
    var last_key: String = ""
    var last_change: int = Time.get_ticks_msec()
    var last_over: int = -1
    var tick: int = 0
    var asks: int = 0
    var swings: int = 0
    var bowled: int = 0
    var got_bat_shot: bool = false
    var got_mini: bool = false
    var did_resume: bool = false
    var did_bp_shot: bool = false
    var got_bowl_shot: bool = false
    while Time.get_ticks_msec() - t0 < 6000000:
        await wait_real(0.25)
        game = main.game
        if game == null:
            continue
        var mui: Control = game.mui
        if mui == null:
            continue
        if not did_resume and game.st == game.St.WAIT and game.inn.size() > 0 and int(game.inn["balls"]) >= 8 and int(game.inn["legal_in_over"]) >= 2 and int(game.inn["wkts"]) >= 1:
            did_resume = true
            game._save_match()
            var rf := FileAccess.open("user://match_save.dat", FileAccess.READ)
            var sv = rf.get_var(false)
            rf.close()
            print("[FULL] RESUME test: loading saved match")
            game._resume_match(sv)
            await get_tree().create_timer(2.5, false).timeout
            await shot("resumed")
        if game.st == game.St.PLAY and game.bat_side == "user" and game.run_ph.is_empty() and randf() < 0.25:
            game._on_run_pressed()
            print("[FULL] EARLY RUN pressed in play")
        if not game.run_ph.is_empty() and not got_mini:
            got_mini = true
            await shot("run_mini")
        if not game.run_ph.is_empty():
            var rm: String = String(game.run_ph["mode"])
            if rm == "idle" and int(game.run_ph["legs"]) < 2 and randf() < 0.7:
                game._on_run_pressed()
                print("[FULL] RUN pressed legs=", game.run_ph["legs"])
            elif rm == "run" and randf() < 0.08:
                game._on_cancel_run()
                print("[FULL] CANCEL pressed")
        if game.bp_view != null and is_instance_valid(game.bp_view):
            if not did_bp_shot:
                did_bp_shot = true
                await shot("bowler_pick")
            if game.bp_view != null and is_instance_valid(game.bp_view):
                game.bp_view.auto_pick()
            continue
        if mui.ask_panel.visible:
            var tag: String = mui.ask_tag
            var pick: int = 0
            if tag == "toss_choice":
                pick = 1
            elif tag == "bowler":
                pick = asks % 3
                asks += 1
            elif tag == "break":
                await shot("innings_break")
            elif tag == "done":
                pick = 1
            mui._on_ask_button(pick)
            continue
        if game.sum_view != null and is_instance_valid(game.sum_view):
            await shot("summary_real")
            print("[FULL] RESULT: ", game.result_text)
            print("[FULL] SCORECARD\n", game._scorecard_text())
            break
        var st: int = game.st
        if not game.inn.is_empty():
            var ov: int = int(game.inn["balls"]) / 6
            if ov != last_over:
                last_over = ov
                print("[FULL] inn%d over %d: %d/%d extras %d bowler=%s keeper_z=%.1f outside=%d/%d t=%ds" % [game.inn_no + 1, ov, int(game.inn["runs"]), int(game.inn["wkts"]), int(game.inn["extras"]), String(game.cur_bowler.get("btype", "-")), game.keeper_a.position.z, game._count_outside(), game._max_outside(), (Time.get_ticks_msec() - t0) / 1000])
                if ov % 7 == 3:
                    await shot("over_%d" % ov)
        var key: String = "%d|%d|%d" % [st, int(game.inn.get("balls", 0)) if not game.inn.is_empty() else 0, game.inn_no]
        if key != last_key:
            last_key = key
            last_change = Time.get_ticks_msec()
        elif Time.get_ticks_msec() - last_change > 45000:
            print("[FULL] STUCK in state ", st, " bat_side=", game.bat_side)
            await shot("stuck")
            break
        if st == game.St.WAIT:
            if game.bat_side == "opp":
                if game.cur_bowler.is_empty():
                    continue
                if not got_bowl_shot:
                    got_bowl_shot = true
                    await wait_real(0.5)
                    await shot("bowl_ui")
                    var oc := Camera3D.new()
                    oc.far = 600.0
                    oc.fov = 70.0
                    game.add_child(oc)
                    if game.bp_view != null and is_instance_valid(game.bp_view):
                        game.bp_view.visible = false
                    var views: Array = [["over_a", Vector3(-30, 45, 0), Vector3(60, 5, 0)], ["over_b", Vector3(40, 30, -30), Vector3(-60, 8, 20)], ["over_c", Vector3(0, 25, 55), Vector3(0, 15, -80)]]
                    for v in views:
                        oc.position = v[1]
                        oc.look_at(v[2], Vector3.UP)
                        oc.current = true
                        await wait_real(0.6)
                        await shot(String(v[0]))
                    game.cam.current = true
                    oc.queue_free()
                game._on_bowl_pressed()
                bowled += 1
        elif st == game.St.FLIGHT and game.bat_side == "user":
            if not got_bat_shot:
                got_bat_shot = true
                await shot("bat_ui")
            if randf() < 0.9:
                var guard: int = 0
                while game.st == game.St.FLIGHT and game._remaining_time() > game.IDEAL_LEAD + 0.03 and guard < 200:
                    await wait_real(0.02)
                    guard += 1
                var ang: float = randf_range(-1.2, 1.2)
                game.mui.dir_pad.val = Vector2(sin(ang), cos(ang)) * randf_range(0.45, 1.0)
                game.mui.btn_loft.set_on(randf() < 0.25)
                game._on_hit_pressed()
                swings += 1
    print("[FULL] finished bowled=%d swings=%d total_s=%d" % [bowled, swings, (Time.get_ticks_msec() - t0) / 1000])
    get_tree().quit()


func _measure() -> void:
    var b: Node3D = game.batter_a
    var off: float = game.off_sign
    var keep: String = b.clip_name
    for n in ["bat_defensive_front_foot","bat_defensive_back_foot","bat_drive_cover","bat_drive_off","bat_drive_straight","bat_drive_on","bat_drive_square","bat_drive_lofted_straight","bat_drive_lofted_cover","bat_cut_square","bat_cut_late","bat_cut_upper","bat_pull_short","bat_pull_hook","bat_flick_leg","bat_glance_fine_leg","bat_sweep","bat_sweep_slog","bat_sweep_reverse","bat_paddle","bat_ramp_scoop"]:
        if not b.has_clip(n):
            continue
        b.play(n, false, 1.0, 0.0, 0.0)
        var c: float = b.contact_time()
        var h: float = 0.5
        if n.contains("cut"):
            h = 0.9
        elif n.contains("pull"):
            h = 1.1
        elif n.contains("sweep"):
            h = 0.35
        var tg := Vector3(b.position.x + 0.5 * off, h, game.BAT_Z)
        var r: Array = b.reach_for(n, c, tg)
        b.play(n, false, 1.0, c, 0.0)
        var raw: float = (tg - b.sweet_spot()).length()
        b.step = r[0]
        b.aim = r[1]
        b.aim_t = c
        b._apply(0.0)
        print("REACH %s contact=%.2f raw=%.2f left=%.2f" % [n, c, raw, (tg - b.sweet_spot()).length()])
    b.play(keep, true)


func run() -> void:
    if "autofull" in OS.get_cmdline_user_args():
        await run_full()
        return
    await wait(1.5)
    var sc: Control = main.screens
    await shot("menu")
    sc.cfg["user_team"] = 0
    sc.cfg["opp_team"] = 1
    sc.team_step = 0
    sc._refresh_team_select()
    sc.show_panel("teams")
    await wait(0.5)
    await shot("team_select")
    sc.user_order = Data.auto_order(Data.squads[Data.TEAMS[0]["id"]])
    sc._refresh_lineup()
    sc.show_panel("lineup")
    await wait(0.5)
    await shot("lineup")
    sc._on_edit(2)
    await wait(1.0)
    await shot("editor")
    sc.show_panel("lineup")
    sc._refresh_setup()
    sc.show_panel("setup")
    await wait(0.5)
    await shot("setup")
    sc.show_panel("settings")
    await wait(0.5)
    await shot("settings")
    sc.show_panel("setup")
    sc._on_go_toss()
    var t0: int = Time.get_ticks_msec()
    var last_tag: String = ""
    var shots_in_match: int = 0
    var bowled: int = 0
    var tosses: int = 0
    while Time.get_ticks_msec() - t0 < 170000:
        await wait(0.5)
        game = main.game
        if game == null:
            continue
        var mui: Control = game.mui
        if mui == null:
            continue
        if mui.ask_panel.visible:
            var tag: String = mui.ask_tag
            if tag != last_tag:
                last_tag = tag
                await shot("ask_" + tag)
            var pick: int = 0
            mui._on_ask_button(pick)
            last_tag = ""
            tosses += 1
            continue
        var st: int = game.st
        if st == game.St.WAIT:
            if game.bat_side == "opp":
                if bowled == 0:
                    await shot("bowl_ui_first")
                    game._open_field_editor()
                    await wait(0.6)
                    await shot("field_editor")
                    game._fe_close()
                game._on_bowl_pressed()
                bowled += 1
                if bowled == 2 or bowled == 6:
                    await shot("bowling_flight")
                if bowled == 2:
                    var oc := Camera3D.new()
                    oc.far = 600.0
                    oc.fov = 70.0
                    game.add_child(oc)
                    var views: Array = [["over_a", Vector3(-30, 45, 0), Vector3(60, 5, 0)], ["over_b", Vector3(40, 30, -30), Vector3(-60, 8, 20)], ["over_c", Vector3(0, 25, 55), Vector3(0, 15, -80)], ["over_d", Vector3(-20, 5, 40), Vector3(40, 8, -30)]]
                    for v in views:
                        oc.position = v[1]
                        oc.look_at(v[2], Vector3.UP)
                        oc.current = true
                        await wait(0.5)
                        await shot(String(v[0]))
                    game.cam.current = true
                    oc.queue_free()
                    if game.bp_view != null and is_instance_valid(game.bp_view):
                        game.bp_view.visible = true
            else:
                pass
        elif st == game.St.FLIGHT and game.bat_side == "user":
            if shots_in_match < 40:
                if shots_in_match == 0 or shots_in_match == 3:
                    _measure()
                    await shot("bat_flight")
                await wait(0.15)
                game.mui.dir_pad.val = Vector2(0.2, 0.8)
                game.mui.btn_loft.set_on(shots_in_match % 3 == 0)
                game._on_hit_pressed()
                shots_in_match += 1
                await wait(0.4)
                await shot("batting_shot")
        elif st == game.St.PLAY and shots_in_match < 3:
            await wait(0.8)
            await shot("ball_in_play")
        if bowled == 1 and st == game.St.WAIT:
            await shot("bowl_ui")
        if game.inn_no >= 1 and st == game.St.WAIT and shots_in_match >= 3:
            await shot("second_innings")
            break
    await shot("final")
    game._open_scorecard(game._show_pause)
    await wait(0.8)
    await shot("scorecard")
    game.sc_view.queue_free()
    game.sc_view = null
    if game.innings_done.size() < 2:
        game.innings_done.append(game.inn.duplicate(true))
        if game.innings_done.size() < 2:
            game.innings_done.append(game.inn.duplicate(true))
    game.result_text = "Karachi won by 5 wickets (12 balls left)"
    game._ask_done()
    await wait(0.8)
    await shot("summary")
    print("[AUTOTEST] done")
    get_tree().quit()


