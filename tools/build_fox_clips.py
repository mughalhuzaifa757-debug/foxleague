"""Turn the chosen generator clips into fox_clips.json (run from the repo root).
usage: python3 tools/build_fox_clips.py <folder with running.json, fielding.json, wicketkeeping.json>"""
import json, sys
exec(open('tools/rig.py').read())
MAP = {  # game clip name -> generator clip (loops only, so no gameplay event timing can move)
    'field_run_chase': 'field_chase_sprint', 'general_sprint': 'field_chase_sprint', 'general_run': 'field_chase_sprint',
    'bat_run_between_wickets': 'run_sprint_bat', 'bat_run_between_wickets_v2': 'run_sprint_bat',
    'general_jog': 'run_jog_relaxed', 'general_walk': 'field_walk_in', 'general_walk_off_dejected': 'run_walk_off_dejected',
    'field_ready_stance': 'field_crouch_ready', 'keeper_stance_back': 'keep_stance_back', 'keeper_stance_up': 'keep_stance_up'}
SRC = {}
for f in ('running', 'fielding', 'wicketkeeping'):
    SRC.update(json.load(open(sys.argv[1] + '/' + f + '.json'))['clips'])
FEET = [b for b in BONES if b.startswith(('Talus', 'Calcaneus', 'Metatarsal', 'Toe', 'Hallux'))]
base = np.array([0, 0.895, 0.])
floor = min(fk({}, base)[0][b][1] for b in FEET)
out = {}
for name, src in MAP.items():
    if name not in CL['clips']:
        continue
    c = SRC[src]; n = c['frames']
    bones = {b: a for b, a in c['bones'].items() if b in OFF and any(abs(q[3]) < 0.9999 for q in a)}
    root = [base + np.array(r, float) * (0.895 / 0.86) for r in c['root']]
    low = []
    for f in range(n):
        p = fk({b: np.array(a[f], float) for b, a in bones.items()}, root[f])[0]
        low.append(min(p[b][1] for b in FEET))
    lift = floor - min(low)
    out[name] = {'fps': 24, 'frames': n, 'source': src, 'bones': bones,
                 'root': [[round(float(r[0]), 4), round(float(r[1] + lift), 4), round(float(r[2]), 4)] for r in root]}
    seam = max(np.degrees(2 * np.arccos(min(1, abs(float(np.dot(a[0], a[-1])))))) for a in bones.values())
    print(name, '<-', src, 'frames', n, 'lift %.3f' % lift, 'loop seam %.0f deg' % seam)
json.dump({'clips': out}, open('fox_clips.json', 'w'), separators=(',', ':'))
