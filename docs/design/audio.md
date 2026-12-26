# House audio

GameAudio lives with the story or test session. Music and indoor ambience
continue across House doors. Local Arena has no audio hookup yet.

## Mix

AudioMix sets up the Master, Music, Ambience, Voices and Effects buses.
Voices includes the cats, NPCs and rat calls. Footsteps, UI cues and other
foley use Effects. Master affects every channel. Both Options menus use the
same settings in `user://audio.cfg`, separate from game saves. Adjust in 5%
steps or tap the bar. OK or a tap on the label toggles mute and restores the
last nonzero level. Automated tests use `user://test_audio.cfg`.

## Web playback

Use AudioServer.PLAYBACK_TYPE_STREAM for all players, including short WAV
effects. The browser's default sample path went silent for one-shots on
the custom buses in v0.1.54. Checking the master output with music running
can hide this regression. The headless suite checks routing and cue events.

For a local web check, mute Music and Ambience in Options, leave Master,
Effects and Voices on, and enter the parlour. After the opening conversation,
check scratch, jump and running separately. Then mute Effects and approach
Biscuit in the hall to check Voices alone. Restore the levels afterwards.
The Ambience channel alone should have a quiet clock with occasional birds
outside the window.

## Playtest route

1. Scratch to the side, up, and down in the air, a few times each: three
   different sounds, no two swings quite the same. Start Bored. Compare carpet, bare boards and upholstered landings. Listen
   for occasional creaks and the feather, jingle ball and general pickups.
   The objective tick follows a pickup. Completion takes priority over the tick.
2. In the hall approach Biscuit and wait for a snore. Talk to him. The cat
   meows, then Biscuit grunts and occasionally grumbles or barks. Pause or
   talk to hear the music and ambience duck.
3. Drop from the kitchen worktop to the quarry floor. Compare the stone steps
   with the boards in the hall. Both should have the same padded landing. Listen for a soft paw
   push-off on repeated jumps. Only conversation should trigger the meow.
   Find Crumbs and check tense music, scurrying, the dash warning,
   a landed scratch, damage and defeat. Exploration music returns on defeat.
4. Rest at a bed. Listen for settling, continuous purring, confirmation of
   a successful save and a yawn on waking. Fast travel also confirms a save.
5. Visit Maggie for Baby Talk. Check her babbling, the plush squeak on each
   pickup and the extra heart reward. Separate giggle and squeal clips are
   still pending.
6. Pounce through the tea chests and compare their crack with the ceramic
   crash. Finish Bad Cat for the alarm barking and energetic music. Skipping
   the scene or reaching the alley should stop the barking.
7. In Test World try ladder contacts, Spin, Dash attack, Pounce and its impact.
   Try the mixer while paused, then reload to check that levels persist.

## Replacing and extending clips

- The three instrumental arrangements are independent Ogg Vorbis loops in
  `assets/audio/music/house_*.ogg`. The indoor bed is `assets/audio/sfx/house_room.ogg`.
  Keep Loop enabled on import. The cues crossfade without beat synchronization.
- Scratches (picked in the Scratch sound studio, December 25, 2026): the side is
  a soft shwoop, a clawed one or a slow scratch, at random; up is a quick
  shwip; down is halfway between a shwoop and the old scratch. Each has four
  takes in `assets/audio/sfx/scratch/`. Every swing picks one, never the last
  again, and moves its pitch by up to 12% and its volume by up to 3.5 dB
  (VARIED and the constants by it). `tools/audio/scratch_sounds.py` makes
  the clips. The old scratch.wav is only kept as its raw material.
- The Spin (picked in the Spin sound studio, the same day) is Whirl or Ringing
  blades at random, varied just as much, from `assets/audio/sfx/spin/`: a rush
  of air each of the four times an arc comes by, the second with a glassy hum.
  Change the Spin's timing and `tools/audio/spin_sounds.py` wants its PASS
  times changed to match.
- The other 40 active WAV effects in `assets/audio/sfx/` use the keys in
  `scripts/main/game_audio.gd`. Replace a file in place and reimport it.
  Keep the purr on forward loop. Tune gain in LEVELS. Most cues vary
  continuously by up to 5% in pitch. Takeoff and landing use fixed pitches instead.
- Walk and run use two frame contacts per gait cycle. The structure atlas
  determines the surface at the cat's feet. Carpet and upholstered furniture
  use soft steps. Quarry tiles in the kitchen and conservatory use stone
  steps. Remaining House floors use wood with occasional creaks.
- Jump Studio playtest uses J1 Soft pad (jump.wav) and L1 Padded (land.wav)
  at equal peak gain. Each takeoff, double jump and ordinary landing rolls its
  own pitch (80% main, 10% down one semitone, 10% up one semitone).
  L1 scales linearly in amplitude with the distance below the highest point
  reached in the air. Gain starts at 20% and reaches 60% at a quarter screen. Half a screen
  (180 px at default zoom) or more gives the full -11 dB across all surfaces.
  The old land_wood, land_carpet,
  land_stone and furniture clips are retained for comparison. Pounce
  keeps its dedicated impact.
  Other zones keep shared action cues, with material sounds and scores pending.
- The intended score for each future zone has normal, tense and energetic
  arrangements. Select these for exploration, authored danger and boss/story
  events respectively. Keep the current cue across doors when possible.
- `tools/run_tests.sh smoke intro` checks cue selection with game time. A dummy
  audio device skips playback. Check the actual mix on a device with audio.
