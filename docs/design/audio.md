# House audio

The first audio pass is in Game (story and test rooms). GameAudio belongs
to the session so the music and indoor ambience carry over between rooms.
Title and local Arena have no audio hookup yet.

## Playtest route

1. Start New Game in the parlour. Listen for the normal House cue and
   room tone. Push the stick gently to walk, then fully to run. Cross
   from carpet to bare boards at the right end of the floor. Jump and
   land on both finishes. Keyboard movement reaches running speed.
2. Scratch the vase before the quest. The swipe plays but the ceramic
   crash must wait for the actual break. Talk to Biscuit for a meow.
   Music and ambience drop in level during dialogue and pause.
3. Enter the kitchen with Crumbs present. The tense cue should crossfade
   in. Check the difference between a missed scratch, a hit and damage
   to the cat. Defeating Crumbs restores the normal score.
4. Break the vases and urn. Check the crash against the tea chests, which
   should have no ceramic sound. Finish Bad Cat. The energetic cue plays
   through the paused eviction scene and fades out in the alley.

## Replacing and extending clips

- The three instrumental arrangements are independent Ogg Vorbis loops in
  `assets/audio/music/house_*.ogg`. The indoor bed is `assets/audio/sfx/house_room.ogg`.
  Keep Loop enabled on import. The cues crossfade without beat synchronization.
- The twelve WAV effects in `assets/audio/sfx/` use the keys in
  `scripts/main/game_audio.gd`. Replace a file in place and reimport it.
  Tune gain in LEVELS. Each cue has a single source with slight pitch variation.
- Walk and run use two frame contacts per gait cycle. The structure atlas
  determines carpet at the cat's feet. Sofas and armchairs use carpet.
  Other House surfaces, including quarry tile, use wood for this pass.
  Other zones keep shared action cues, with material sounds and scores pending.
- The intended score for each future zone has normal, tense and energetic
  arrangements. Select these for exploration, authored danger and boss/story
  events respectively. Keep the current cue across doors when possible.
- `tools/run_tests.sh smoke intro` checks cue selection with game time. A dummy
  audio device skips playback. Check the actual mix on a device with audio.
