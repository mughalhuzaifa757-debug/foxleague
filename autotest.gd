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
    run()


func shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var img: Image = get_viewport().get_texture().get_image()
    n += 1
    img.save_png("%s/%02d_%s.png" % [dir, n, label])
    print("[AUTOTEST] shot ", label)


func wait(s: float) -> void:
    await get_tree().create_timer(s).timeout


func run() -> void:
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
            if tag == "toss_choice":
                pick = 1
            if tag == "bowler":
                pick = 0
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
            else:
                pass
        elif st == game.St.FLIGHT and game.bat_side == "user":
            if shots_in_match < 40:
                await wait(0.15)
                game._swipe_done(Vector2(40.0, -260.0))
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


