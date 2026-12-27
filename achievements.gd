extends RefCounted
## Achievements earned in matches (not in Nets). Saved on the phone.

const PATH := "user://fox_achievements.cfg"
const LIST := [
    ["first_four", "Off the mark", "Hit your first four"],
    ["first_six", "Into the crowd", "Hit your first six"],
    ["fifty", "Half century", "Score 50 with one batter"],
    ["hundred", "Century", "Score 100 with one batter"],
    ["wicket", "Breakthrough", "Take your first wicket"],
    ["hattrick", "Hat-trick", "Take three wickets in three balls"],
    ["win", "Winner", "Win a match"],
    ["champion", "Champions", "Win the tournament"],
]


static func _file() -> ConfigFile:
    var cf := ConfigFile.new()
    cf.load(PATH)
    return cf


static func has(id: String) -> bool:
    return bool(_file().get_value("done", id, false))


## Returns the title if this is a new unlock, otherwise "".
static func unlock(id: String) -> String:
    var cf := _file()
    if bool(cf.get_value("done", id, false)):
        return ""
    cf.set_value("done", id, true)
    cf.save(PATH)
    for a in LIST:
        if a[0] == id:
            return String(a[1])
    return ""
