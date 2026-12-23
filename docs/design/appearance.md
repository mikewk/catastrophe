# Appearance

Title and pause share OptionsMenu. Appearance opens first. The second
section is the [binding editor](control-hints.md). By default LB and RB, Q and E, or tapping a tab
switch sections. Back restores the previous menu and keeps the map paused.

The Sam and Rosie cards share one clock. They cycle through all seventeen
poses without animation labels. Left and right select a coat directly,
accept toggles, and tapping a card applies it. GameState stores the
selection locally in user://appearance.cfg across runs. Sam is the default. Sam uses the original ginger art and Rosie uses the tuxedo art. The saved coat indices and eye palettes are unchanged.
Changing coats preserves the current pose, frame, and playback progress.
Neither skin changes collision, attacks, abilities, or other gameplay.

The Tuxedo sheets in assets/sprites/player/tuxedo/ match the original
left-facing 80×64 cells. Use the same animation names, timing, frame count
and pivot. After importing changes, run
`godot --headless --script res://tools/build_cat_frames.gd -- --tuxedo`
to regenerate resources/sprites/tuxedo_frames.tres.

## Eye color

Up/down chooses the coat or eye row. Left/right selects a cat or cycles
through Blue, Ice Blue, Green, Emerald, Amber, Gold, Yellow, Violet and
Crimson. Accept advances the active row. Tapping a swatch applies it to
the selected cat. Each coat has an independent, saved palette name in
the eyes section of appearance.cfg, keyed by coat index. Older saves and
unknown colors default to Blue.

The player, animated preview, and enlarged idle face share one shader
material per coat. Reserve #0069AA and #0098DC for dark and light eye
pixels in all player art. Keep nearest filtering and lossless imports.
The shader replaces these keys before applying gameplay tints. The title
smoke test compares key positions across coats and checks counts, including
eyes hidden during hurt and upward scratch frames.

## Resting

In a cat bed `curl` (4 cells, picked in code over 0.5 s: sitting, eyes
closing, lying down, head down) leads into `sleep` (8 cells at 3 FPS,
breathing, one ear flick). `tools/art/cat_rest_art.py` draws both for each
coat from its own IDLE head. Eye keys show only in the first `curl` cell.
The sprite is raised 7 px onto the fleece, and the bed's front rim is drawn
over it.

## Wall movement

Both moving climbs use eight left-facing cells per coat. Normal climbing uses
`wall_climb` (alternating grips).
Upward movement faster than climb_speed uses `wall_sprint` (spring).
Scale both 14 FPS loops by speed relative to climb_speed. Keep the wall
offset and mirror horizontally. At rest, wall_hang plays the relaxed grip (24 frames at 0.12 s each).
The eyes close on frame 17. Both previews allow three seconds for this loop.

Passive slides and controlled descents use the braced `wall_slide` loop for both coats. Keep
the 24 frames at 20 FPS to match the approved 1.2-second preview. The
upright art shares the climb offset. With Wall Climb, releasing down resumes the hang. Ladders use
independent rear-view art. All five wall poses appear in both Options menus.

During stamina lockout, an upward attempt shows wall_strain for 0.18 s.
The first half includes the two-pixel body lift in the art, with the rear
paws anchored. The second half settles back. Gameplay retains the red
flash. Both coat cards show the attempt during the hang without status tint.

The ladder uses the refined rear shoulder roll, 64 frames at 25 FPS in Options.
Both coats face away with no visible eye pixels. In play, each paw
travels 10 pixels during its planted half-cycle. Match one body stride to
20 pixels of vertical travel (five cycles/s at 100 px/s), reversing on descent. The head and ears complete one cycle every two strides (40 pixels). Hold frame
0 at rest and at the top. Keep the usual horizontal facing mirror.
