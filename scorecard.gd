extends Control
## Full scorecard, laid out as in the UI design.

signal closed

const Gui := preload("res://gui.gd")

var g: Control
var data: Array = []
var result_text: String = ""


func build(innings: Array, result: String = "") -> void:
    data = innings
    result_text = result
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    g = Gui.new("")
    add_child(g)
    if data.size() > 0:
        _show_innings(data.size() - 1)


func _show_innings(i: int) -> void:
    g.clear()
    var iv: Dictionary = data[i]
    g.header("FULL SCORECARD", func(): closed.emit())
    for k in data.size():
        g.button(Rect2(804 + 224 * k if data.size() > 1 else 1028, 32, 220, 56), String(data[k]["title"]).to_upper(), func(): _show_innings.call_deferred(k), k == i, 16)
    g.panel(Rect2(32, 104, 732, 592))
    g.label(Rect2(52, 112, 500, 28), "BATTING · %s" % String(iv["team"]).to_upper(), 13, Gui.ORANGE)
    var xs: Array = [52, 252, 508, 552, 596, 636, 676]
    var ws: Array = [196, 250, 36, 36, 32, 32, 68]
    var heads: Array = ["BATTER", "DISMISSAL", "R", "B", "4s", "6s", "SR"]
    for c in 7:
        g.label(Rect2(xs[c], 144, ws[c], 24), heads[c], 11, Gui.DIM, 0 if c < 2 else 2)
    var rows: Array = []
    for b in iv["batters"]:
        rows.append([b["name"], b["how"], str(int(b["r"])) + ("*" if b["how"] == "not out" else ""), str(int(b["b"])), str(int(b["f"])), str(int(b["s"])), b["sr"]])
    if String(iv["dnb"]) != "":
        for n in String(iv["dnb"]).split(", "):
            rows.append([n, "did not bat", "-", "-", "-", "-", "-"])
    for r in mini(11, rows.size()):
        var y: float = 172 + 41 * r
        g.panel(Rect2(52, y + 39, 692, 1), Color(1, 1, 1, 0.08), 0, Color(0, 0, 0, 0))
        for c in 7:
            g.label(Rect2(xs[c], y, ws[c], 39), String(rows[r][c]), 15 if c != 1 else 13, Gui.DIM if c == 1 else Color.WHITE, 0 if c < 2 else 2, c != 1)
    g.panel(Rect2(48, 636, 700, 44), Gui.ROW, 10)
    g.label(Rect2(64, 636, 300, 44), "EXTRAS: %d" % int(iv["extras"]), 15)
    g.label(Rect2(380, 636, 352, 44), "TOTAL: %d/%d (%s OV)" % [int(iv["runs"]), int(iv["wkts"]), iv["overs"]], 16, Gui.ORANGE, 2)
    g.panel(Rect2(780, 104, 468, 412))
    g.label(Rect2(798, 112, 300, 28), "BOWLING", 13, Gui.ORANGE)
    var bx: Array = [798, 996, 1048, 1092, 1136, 1180]
    var bw: Array = [190, 44, 36, 36, 36, 52]
    var bh: Array = ["BOWLER", "O", "M", "R", "W", "ECON"]
    for c in 6:
        g.label(Rect2(bx[c], 144, bw[c], 24), bh[c], 11, Gui.DIM, 0 if c == 0 else 2)
    var list: Array = iv["bowlers"]
    for r in mini(8, list.size()):
        var b: Dictionary = list[r]
        var vals: Array = [b["name"], b["o"], str(int(b["m"])), str(int(b["r"])), str(int(b["w"])), b["eco"]]
        for c in 6:
            g.label(Rect2(bx[c], 172 + 42 * r, bw[c], 40), String(vals[c]), 14, Gui.ORANGE if c == 4 else Color.WHITE, 0 if c == 0 else 2)
    g.panel(Rect2(780, 528, 468, 168))
    g.label(Rect2(798, 534, 300, 26), "FALL OF WICKETS", 13, Gui.ORANGE)
    g.para(Rect2(798, 564, 436, 88), String(iv["fow"]) if String(iv["fow"]) != "" else "No wickets fell.", 13)
    g.label(Rect2(798, 660, 436, 28), result_text, 13, Color.WHITE, 1)
