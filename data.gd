extends Node
## FOX League game data: teams, pitches, weather, and player squads.

const TEAMS := [
    {"id": "lahore", "name": "Lahore", "code": "LHR", "c1": Color(0.66, 0.09, 0.09), "c2": Color(0.95, 0.95, 0.95), "rating": 78},
    {"id": "karachi", "name": "Karachi", "code": "KHI", "c1": Color(0.09, 0.47, 0.47), "c2": Color(0.95, 0.95, 0.95), "rating": 80},
    {"id": "hyderabad", "name": "Hyderabad", "code": "HYD", "c1": Color(0.85, 0.47, 0.09), "c2": Color(0.09, 0.09, 0.09), "rating": 72},
    {"id": "peshawar", "name": "Peshawar", "code": "PSH", "c1": Color(0.09, 0.28, 0.66), "c2": Color(0.47, 0.85, 0.03), "rating": 75},
    {"id": "quetta", "name": "Quetta", "code": "QTA", "c1": Color(0.47, 0.09, 0.09), "c2": Color(0.85, 0.66, 0.47), "rating": 74},
    {"id": "multan", "name": "Multan", "code": "MUL", "c1": Color(0.85, 0.66, 0.09), "c2": Color(0.09, 0.09, 0.47), "rating": 77},
    {"id": "islamabad", "name": "Islamabad", "code": "ISB", "c1": Color(0.09, 0.47, 0.28), "c2": Color(0.05, 0.05, 0.05), "rating": 79},
]

## Pitch: pace = speed kept after bounce, bounce = height, seam = sideways movement for fast bowlers,
## turn = grip for spinners, var = uneven bounce, swing = extra swing, wear = how much it breaks up.
const PITCHES := [
    {"name": "Hard & flat", "desc": "Good for batting. Even bounce, little help for bowlers.",
     "pace": 0.90, "bounce": 1.00, "seam": 0.15, "turn": 0.25, "var": 0.03, "swing": 0.90, "wear": 0.10, "color": Color(0.66, 0.58, 0.40)},
    {"name": "Green seamer", "desc": "Grass on top. Fast bowlers get seam and bounce.",
     "pace": 0.88, "bounce": 1.08, "seam": 0.95, "turn": 0.15, "var": 0.08, "swing": 1.25, "wear": 0.15, "color": Color(0.45, 0.58, 0.30)},
    {"name": "Dusty turner", "desc": "Dry and dusty. Spinners grip and turn sharply.",
     "pace": 0.80, "bounce": 0.85, "seam": 0.10, "turn": 1.00, "var": 0.14, "swing": 0.70, "wear": 0.60, "color": Color(0.78, 0.66, 0.46)},
    {"name": "Slow & low", "desc": "Ball keeps low and slows down. Hard to hit big shots.",
     "pace": 0.72, "bounce": 0.70, "seam": 0.20, "turn": 0.55, "var": 0.10, "swing": 0.80, "wear": 0.35, "color": Color(0.70, 0.60, 0.42)},
    {"name": "Bouncy track", "desc": "Extra bounce and pace. Short balls become dangerous.",
     "pace": 0.93, "bounce": 1.25, "seam": 0.45, "turn": 0.20, "var": 0.05, "swing": 1.00, "wear": 0.10, "color": Color(0.60, 0.52, 0.36)},
]

## Weather: swing = swing multiplier, wet = slower outfield/ball skid, light = sun strength, night = floodlights.
const WEATHERS := [
    {"name": "Sunny day", "id": "sunny", "swing": 0.85, "wet": 0.0, "night": false, "rain": false, "clouds": 0.15},
    {"name": "Cloudy", "id": "cloudy", "swing": 1.40, "wet": 0.0, "night": false, "rain": false, "clouds": 0.85},
    {"name": "Rainy", "id": "rainy", "swing": 1.25, "wet": 1.0, "night": false, "rain": true, "clouds": 1.0},
    {"name": "Night (floodlights)", "id": "night", "swing": 1.10, "wet": 0.0, "night": true, "rain": false, "clouds": 0.2},
]

## The three match balls. swing / seam = how much each moves, shine = overs before the shine has
## gone, reverse = how much it reverse swings once old.
const BALLS := [
    {"name": "White ball", "color": Color(0.97, 0.97, 0.95), "swing": 1.20, "shine": 12.0, "seam": 1.00, "reverse": 0.5,
     "desc": "Limited-overs ball. Swings a lot when new, then the movement fades quickly."},
    {"name": "Red ball", "color": Color(0.62, 0.06, 0.07), "swing": 1.00, "shine": 30.0, "seam": 1.15, "reverse": 1.0,
     "desc": "Test ball. A proud seam, steady swing that lasts, and reverse swing when it gets old."},
    {"name": "Pink ball", "color": Color(0.98, 0.33, 0.6), "swing": 1.10, "shine": 40.0, "seam": 1.10, "reverse": 0.4,
     "desc": "Day-night ball. Extra lacquer keeps it shiny; it seams and swings more under lights."},
]

const MOON_PHASES := ["Quarter moon", "Half moon", "Full moon"]
const OVER_CHOICES := [2, 5, 10, 20]

const BOWL_TYPES := {
    "fast": {"label": "Fast", "pace_lo": 33.0, "pace_hi": 41.5, "spin": false, "arm": 1},
    "medfast": {"label": "Fast-medium", "pace_lo": 28.0, "pace_hi": 34.0, "spin": false, "arm": 1},
    "offspin": {"label": "Off spin", "pace_lo": 17.0, "pace_hi": 24.0, "spin": true, "arm": 1, "away": false},
    "legspin": {"label": "Leg spin", "pace_lo": 18.0, "pace_hi": 25.0, "spin": true, "arm": 1, "away": true},
    "lao": {"label": "Left-arm spin", "pace_lo": 17.0, "pace_hi": 24.0, "spin": true, "arm": -1, "away": true},
    "lafast": {"label": "Left-arm fast", "pace_lo": 32.0, "pace_hi": 40.0, "spin": false, "arm": -1},
    "lamed": {"label": "Left-arm fast-medium", "pace_lo": 28.0, "pace_hi": 34.0, "spin": false, "arm": -1, "mirror": true},
    "lawrist": {"label": "Left-arm wrist spin", "pace_lo": 18.0, "pace_hi": 25.0, "spin": true, "arm": -1, "away": false, "mirror": true},
}

const FIRST_NAMES := ["Ali", "Hamza", "Usman", "Bilal", "Faisal", "Zain", "Saad", "Imran", "Kashif", "Adnan", "Rizwan", "Shahid",
    "Talha", "Haris", "Danish", "Fahad", "Waqar", "Junaid", "Asad", "Omer", "Salman", "Yasir", "Noman", "Arslan",
    "Hassan", "Taimoor", "Zeeshan", "Shoaib", "Moin", "Farhan", "Rehan", "Sami", "Daniyal", "Ammar", "Kamran", "Tariq"]
const LAST_NAMES := ["Khan", "Malik", "Butt", "Raza", "Ahmed", "Qureshi", "Shah", "Baig", "Niazi", "Chaudhry", "Gill", "Abbasi",
    "Siddiqui", "Mirza", "Rana", "Javed", "Sheikh", "Hashmi", "Lodhi", "Awan", "Bhatti", "Dar", "Mehmood", "Zaidi"]

var squads: Dictionary = {}   # team id -> Array of player dictionaries (always the same for each team)


func _ready() -> void:
    for i in TEAMS.size():
        squads[TEAMS[i]["id"]] = _make_squad(i)
    _load_edits()


func team_index(id: String) -> int:
    for i in TEAMS.size():
        if TEAMS[i]["id"] == id:
            return i
    return 0


func _make_squad(ti: int) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = 7000 + ti * 131
    var roles := ["bat", "bat", "bat", "bat", "wk", "ar", "ar", "fast", "fast", "spin", "spin"]
    var bowl_types := ["", "", "", "", "", "medfast", "offspin", "fast", "lafast", "legspin", "lao"]
    var out: Array = []
    var used_names := {}
    for k in 11:
        var role: String = roles[k]
        var p := {}
        var nm := ""
        while true:
            nm = "%s %s" % [FIRST_NAMES[rng.randi() % FIRST_NAMES.size()], LAST_NAMES[rng.randi() % LAST_NAMES.size()]]
            if not used_names.has(nm):
                used_names[nm] = true
                break
        p["name"] = nm
        p["char"] = (ti * 7 + k * 4 + ti) % 50
        p["role"] = role
        var base: float = 60.0 + float(TEAMS[ti]["rating"] - 75) * 1.2
        var bat: float = base
        var bowl: float = 25.0
        if role == "bat":
            bat += rng.randf_range(2.0, 14.0)
        elif role == "wk":
            bat += rng.randf_range(-2.0, 8.0)
        elif role == "ar":
            bat -= rng.randf_range(0.0, 6.0)
            bowl = base - rng.randf_range(2.0, 10.0)
        else:
            bat -= rng.randf_range(14.0, 28.0)
            bowl = base + rng.randf_range(0.0, 14.0)
        p["bat"] = clampf(bat, 20.0, 97.0)
        p["bowl"] = clampf(bowl, 10.0, 97.0)
        p["field"] = clampf(base + rng.randf_range(-12.0, 12.0), 30.0, 95.0)
        p["btype"] = bowl_types[k]
        p["left"] = rng.randf() < 0.28
        p["captain"] = (k == 2)
        out.append(p)
    return out


## Default batting order: best batters first, keeper at the bottom of the middle order, fast bowlers last.
func auto_order(squad: Array) -> Array:
    var items: Array = squad.duplicate()
    items.sort_custom(func(a, b): return float(a["bat"]) > float(b["bat"]))
    var keeper: Dictionary = {}
    for p in items:
        if p["role"] == "wk":
            keeper = p
    if not keeper.is_empty():
        items.erase(keeper)
        items.insert(mini(6, items.size()), keeper)
    return items


func bowlers_of(order: Array) -> Array:
    var b: Array = []
    for p in order:
        if String(p["btype"]) != "":
            b.append(p)
    return b


func pitch_rating_text(p: Dictionary) -> String:
    var s := ""
    s += "Pace %d%%  Bounce %d%%  Seam %d%%  Spin %d%%" % [int(p["pace"] * 100), int(p["bounce"] * 100), int(p["seam"] * 100), int(p["turn"] * 100)]
    return s


## Captain's choice when the AI wins the toss. Returns "bat" or "bowl" and a reason.
func ai_toss_choice(pitch: Dictionary, weather: Dictionary) -> Array:
    var bowl_score: float = 0.0
    var why := "The captain likes batting second."
    if weather["night"]:
        bowl_score += 0.9
        why = "Dew is expected at night, so the ball will skid. They want to chase."
    if float(pitch["seam"]) >= 0.8:
        bowl_score += 1.0
        why = "There is grass on the pitch. They want the fast bowlers to use it."
    if weather["id"] == "cloudy" or weather["id"] == "rainy":
        bowl_score += 0.7
        why = "Clouds will help the ball swing. They want to bowl first."
    if float(pitch["turn"]) >= 0.8 and not weather["night"]:
        bowl_score -= 1.2
        why = "The pitch will break up and spin later. They want to bat first on the best part."
    if float(pitch["bounce"]) < 0.8:
        bowl_score -= 0.3
    if bowl_score >= 0.5:
        return ["bowl", why]
    if bowl_score <= -0.5:
        return ["bat", why]
    if randf() < 0.55:
        return ["bowl", "The captain wants to know the target before batting."]
    return ["bat", "The captain wants to put runs on the board first."]


# ---------------------------------------------------------------- player edits (saved on the phone)

const EDIT_PATH := "user://fox_squad.json"


## A player's own body choices from the editor; anything not chosen follows the preset look.
func look_of(p: Dictionary) -> Dictionary:
    return {"shape": String(p.get("shape", "")), "height": float(p.get("height", 0.0)), "skin": int(p.get("skin", -1)), "face": (p.get("face", {}) as Dictionary).duplicate()}


func save_edits() -> void:
    var out := {}
    for id in squads.keys():
        var arr: Array = []
        for p in squads[id]:
            arr.append({"name": p["name"], "char": p["char"], "left": p["left"], "role": p["role"], "btype": p["btype"], "captain": p["captain"], "bat": p["bat"], "bowl": p["bowl"],
                "shape": p.get("shape", ""), "height": p.get("height", 0.0), "skin": p.get("skin", -1), "face": p.get("face", {})})
        out[id] = arr
    var f := FileAccess.open(EDIT_PATH, FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify(out))


func _load_edits() -> void:
    if not FileAccess.file_exists(EDIT_PATH):
        return
    var f := FileAccess.open(EDIT_PATH, FileAccess.READ)
    if f == null:
        return
    var data = JSON.parse_string(f.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        return
    for id in data.keys():
        if not squads.has(id) or typeof(data[id]) != TYPE_ARRAY:
            continue
        var arr: Array = data[id]
        var sq: Array = squads[id]
        for k in mini(arr.size(), sq.size()):
            var e: Dictionary = arr[k]
            sq[k]["name"] = String(e.get("name", sq[k]["name"]))
            sq[k]["char"] = clampi(int(e.get("char", sq[k]["char"])), 0, 49)
            sq[k]["left"] = bool(e.get("left", sq[k]["left"]))
            sq[k]["role"] = String(e.get("role", sq[k]["role"]))
            sq[k]["btype"] = String(e.get("btype", sq[k]["btype"]))
            sq[k]["captain"] = bool(e.get("captain", sq[k]["captain"]))
            sq[k]["bat"] = float(e.get("bat", sq[k]["bat"]))
            sq[k]["bowl"] = float(e.get("bowl", sq[k]["bowl"]))
            sq[k]["shape"] = String(e.get("shape", ""))
            sq[k]["height"] = float(e.get("height", 0.0))
            sq[k]["skin"] = int(e.get("skin", -1))
            var fc: Variant = e.get("face", {})
            sq[k]["face"] = fc if typeof(fc) == TYPE_DICTIONARY else {}


func reset_team(id: String) -> void:
    squads[id] = _make_squad(team_index(id))
    save_edits()


func name_taken(id: String, nm: String, except: Dictionary) -> bool:
    for p in squads[id]:
        if p != except and String(p["name"]).to_lower() == nm.to_lower():
            return true
    return false
