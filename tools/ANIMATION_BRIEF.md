# New animations: brief for the implementation chat (26 Dec 2026)

## What Huzaifa asked
No old animations. Every clip new and better than Build 2. Shoulders fixed. Short replies. Game rules never change.

## True state (27 Dec)
- IN THE GAME: 10 loop clips from the Gemini generator (chase run, sprint, jog, walk, dejected walk, batter running, fielder ready, both keeper stances),
  in fox_clips.json, loaded by fox_clips.gd. Rebuild: tools/build_fox_clips.py. They play well on our skeleton (same 206 names).
- NOT IN: Gemini batting (arms behind head, bat overhead: wrong in the clip data itself), bowling (stands still, no run-up),
  several umpire signals (arms cross behind head), and all other one-shot clips (not yet checked against contact/release timing).
  Those are still the old Build 2 clips.
- NEW CHARACTER: not in the repo. Drive "Document from M.Huzaifa" (GLB, 72 MB, too big for the Drive connector); still being worked on.
  Ask him to attach it to a GitHub release, then compare its bones with rig_206_spec.txt.
- Done too: grip.gd (both hands on the bat); shoulder weight blend (small gain only).

## Contract each new clip must keep (clips_contract.csv)
Same name, dur, loop, contact time, release time and release hand, so gameplay timing does not move.
Game clips are 30 fps. Row = hips position (3) + 21 channel quaternions (87 floats). actor.gd spreads channels over the 206 bones (ANAT_CHAINS).
Hips position is scaled by hips_scale in actor.gd.

## Per-bone clips
fox_clips.json {clips:{game_clip_name:{fps, frames, root:[[x,y,z]], bones:{Bone:[[x,y,z,w]]}}}}. root is the Sacrum position in rig units (rest y 0.895).
A clip listed there replaces the old one by name (looping on its own length); timing values still come from misc.dat.
For one-shot clips, resample to the misc.dat dur and line up contact/release first.

## Order
Next: stance, cover drive, straight drive, pull, fast bowling with run-up. Then the rest.
Batting poses must keep upper arms out of the chest (the main cause of the bad shoulders). An automatic elbow swivel was tried and made it worse.

## Tools (run from the repo root; need numpy and Pillow)
rig.py: real skeleton, FK, game_pose(clip, frame). ik.py: same grip solver as grip.gd. render.py: draw(pose, hips, yaw) renders the player and bat.
Playtest: gh workflow run playtest.yml --ref build3-character, then check shots/run.log on branch playtest-shots for SCRIPT ERROR
(the run shows success even when scripts fail). APK: gh workflow run build.yml --ref build3-character.
