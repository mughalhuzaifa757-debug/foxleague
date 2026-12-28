# New clips, tested on the new player (not wired into the game yet)
batting.json: 31 shots and reactions. bowling.json: 15 bowling clips.
field_general_keeper_umpire.json: the other 69 (fielding 20, general and batter running 18, keeper 13, umpire 18). All 115 clips are here.
Format: page format on the 0.86 skeleton (root = offset from rest). For fox_clips.json use root = [0,0.895,0]+offset*(0.895/0.86).
Rebuild batting: python3 tools/bat_fix.py raw.json out.json clip_targets.csv (run from the repo root).
Known weak spots: reverse sweep and ramp scoop arms, muted dismissal reactions, a few one-frame arm snaps in follow-throughs; bowling arms pass into the body on some follow-throughs.
Also weak: umpire review T (not a clear T), umpire four (little arm sweep), bat raise for fifty/hundred (arm does not go high).
