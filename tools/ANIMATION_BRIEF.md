# New animations: brief for the implementation chat (26 Dec 2026)

## What Huzaifa asked
No old animations. Every clip new and better than Build 2. Shoulders fixed. Short replies. Game rules never change.

## True state
- NEW ANIMATIONS: none made yet. All 111 Build 2 clips are unchanged in misc.dat (4 more were added later).
- Gemini clips (AI Studio "Three.js Cricketer GLB Exporter"): do not use. Made for an invented skeleton; batting is broken.
- NEW CHARACTER: not in the repo. Drive "Document from M.Huzaifa" (GLB, 72 MB, too big for the Drive connector). He says it is still being worked on.
  Ask him to attach it to a GitHub release. Its rig is unchecked: compare bones with rig_206_spec.txt before reusing anything.
- Done: grip.gd (both hands on the bat, runs on top of any clip, also in replays); shoulder weight blend (small gain only). APK: build-65.
  Commit 4268367 (sounds, screen text) is newer than build-65.

## Contract each new clip must keep (clips_contract.csv)
Same name, dur, loop, contact time, release time and release hand, so gameplay timing does not move.
Game clips are 30 fps. Row = hips position (3) + 21 channel quaternions (87 floats). actor.gd spreads channels over the 206 bones (ANAT_CHAINS).
Hips position is scaled by hips_scale in actor.gd.

## Wiring still to write
No per-bone clip loader exists. Suggested: fox_clips.json {fps, clips:{name:{frames, loop, root:[[x,y,z]], bones:{Bone:[[x,y,z,w]]}}}}
(parent-local rotations, identity = T-pose, +Y up, +Z forward, left = +X). In actor.gd a clip found there replaces the old one by name;
record the pose for replays (replay.gd stores only channel data today, so it needs the clip name and time, or the bone rotations).
The export filter already includes *.json.

## Order
First set for his approval: stance, cover drive, straight drive, pull, fast bowling with run-up. Then the rest.
Batting poses must keep upper arms out of the chest (the main cause of the bad shoulders). An automatic elbow swivel was tried and made it worse.

## Tools (run from the repo root; need numpy and Pillow)
rig.py: real skeleton, FK, game_pose(clip, frame). ik.py: same grip solver as grip.gd. render.py: draw(pose, hips, yaw) renders the player and bat.
Playtest: gh workflow run playtest.yml --ref build3-character, then check shots/run.log on branch playtest-shots for SCRIPT ERROR
(the run shows success even when scripts fail). APK: gh workflow run build.yml --ref build3-character.
