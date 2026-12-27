extends RefCounted
## League of all teams (each plays each once), then a final between the top two. Saved on the phone.
## Your matches are played; the other matches are simulated from team ratings.

const PATH := "user://fox_tournament.json"


static func load_data() -> Dictionary:
    if not FileAccess.file_exists(PATH):
        return {}
    var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
    return d if typeof(d) == TYPE_DICTIONARY else {}


static func save_data(d: Dictionary) -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(d))


## Circle method: with an odd number of teams one team rests each round.
static func _rounds(n: int) -> Array:
    var ids: Array = []
    for i in n:
        ids.append(i)
    if n % 2 == 1:
        ids.append(-1)
    var m: int = ids.size()
    var out: Array = []
    for r in m - 1:
        var games: Array = []
        for i in m / 2:
            var a: int = ids[i]
            var b: int = ids[m - 1 - i]
            if a >= 0 and b >= 0:
                games.append([a, b])
        out.append(games)
        ids.insert(1, ids.pop_back())
    return out


static func create(user: int, overs: int) -> Dictionary:
    var table: Array = []
    for i in Data.TEAMS.size():
        table.append({"p": 0, "w": 0, "l": 0, "t": 0, "pts": 0, "rf": 0, "bf": 0, "ra": 0, "bb": 0})
    var d: Dictionary = {"id": str(Time.get_unix_time_from_system()), "user": user, "overs": overs, "round": 0,
        "rounds": _rounds(Data.TEAMS.size()), "table": table, "final": [], "champion": -1, "last": ""}
    _skip_rest_rounds(d)
    save_data(d)
    return d


## The user's next opponent, or -1 when there is no match left.
static func opponent(d: Dictionary) -> int:
    var u: int = int(d["user"])
    if int(d["champion"]) >= 0:
        return -1
    var games: Array = [d["final"]] if not d["final"].is_empty() else d["rounds"][int(d["round"])]
    for g in games:
        if int(g[0]) == u:
            return int(g[1])
        if int(g[1]) == u:
            return int(g[0])
    return -1


static func _nrr(t: Dictionary) -> float:
    var f: float = float(t["rf"]) * 6.0 / maxf(1.0, float(t["bf"]))
    var a: float = float(t["ra"]) * 6.0 / maxf(1.0, float(t["bb"]))
    return f - a


static func standings(d: Dictionary) -> Array:
    var out: Array = []
    for i in d["table"].size():
        var t: Dictionary = d["table"][i].duplicate()
        t["team"] = i
        t["nrr"] = _nrr(t)
        out.append(t)
    out.sort_custom(func(a, b): return a["pts"] > b["pts"] if a["pts"] != b["pts"] else a["nrr"] > b["nrr"])
    return out


## Adds one league result. Balls of an all-out side count as the full overs.
static func _add(d: Dictionary, a: int, ar: int, ab: int, b: int, br: int, bb: int) -> void:
    for x in [[a, ar, ab, br, bb], [b, br, bb, ar, ab]]:
        var t: Dictionary = d["table"][x[0]]
        t["p"] = int(t["p"]) + 1
        t["rf"] = int(t["rf"]) + x[1]
        t["bf"] = int(t["bf"]) + x[2]
        t["ra"] = int(t["ra"]) + x[3]
        t["bb"] = int(t["bb"]) + x[4]
        var key: String = "w" if x[1] > x[3] else ("l" if x[1] < x[3] else "t")
        t[key] = int(t[key]) + 1
        t["pts"] = int(t["pts"]) + (2 if key == "w" else (1 if key == "t" else 0))


static func _sim_score(team: int, overs: int) -> int:
    var rr: float = 8.0 + (float(Data.TEAMS[team]["rating"]) - 76.0) * 0.12 + randfn(0.0, 1.4)
    return int(round(clampf(rr, 4.0, 13.0) * overs))


static func _sim_round(d: Dictionary) -> void:
    var u: int = int(d["user"])
    var ov: int = int(d["overs"])
    for g in d["rounds"][int(d["round"])]:
        var a: int = int(g[0])
        var b: int = int(g[1])
        if a != u and b != u:
            _add(d, a, _sim_score(a, ov), ov * 6, b, _sim_score(b, ov), ov * 6)


static func _end_league(d: Dictionary) -> void:
    var s: Array = standings(d)
    d["final"] = [s[0]["team"], s[1]["team"]]
    if opponent(d) < 0:
        # you did not qualify: the final is simulated
        var a: int = int(d["final"][0])
        var b: int = int(d["final"][1])
        d["champion"] = a if _sim_score(a, 20) >= _sim_score(b, 20) else b


static func _next_round(d: Dictionary) -> void:
    d["round"] = int(d["round"]) + 1
    if int(d["round"]) >= d["rounds"].size():
        _end_league(d)


static func _skip_rest_rounds(d: Dictionary) -> void:
    while d["final"].is_empty() and opponent(d) < 0:
        _sim_round(d)
        _next_round(d)


## Records your finished match. a batted first. Returns true if you just became champion.
static func record(tag: Dictionary, a: int, a_runs: int, a_balls: int, b: int, b_runs: int, b_balls: int) -> bool:
    var d: Dictionary = load_data()
    if d.is_empty() or String(d["id"]) != String(tag.get("id", "")) or int(d["champion"]) >= 0:
        return false
    if int(tag.get("round", -2)) != (-1 if not d["final"].is_empty() else int(d["round"])):
        return false
    var u: int = int(d["user"])
    if not d["final"].is_empty():
        # a tied final goes to the side that finished higher in the league
        var win: int = a if a_runs > b_runs else (b if b_runs > a_runs else int(d["final"][0]))
        d["champion"] = win
        save_data(d)
        return win == u
    _sim_round(d)
    _add(d, a, a_runs, a_balls, b, b_runs, b_balls)
    _next_round(d)
    _skip_rest_rounds(d)
    save_data(d)
    return false
