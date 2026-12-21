# Scratch reach

Measure scratch reach from the collision centre, nine pixels above the feet.

| Direction | Base reach | Near edge | Width across swing | Range bonuses and penalties |
| --- | --- | --- | --- | --- |
| Side | 68 px | 10 px | 22 px | Yes |
| Up | 45 px | 8 px | 42 px | Yes |
| Airborne down | 45 px | 8 px | 24 px | No |

Both vertical attacks reach 150% of the original 30 px. Downward reach
stays fixed so equipment cannot change pogo spacing. The overhead attack
draws three parallel arcs centred on the cat, extending 21 px to either side.
Its width is 150% of the typical 28 px idle silhouette, independent of
animation frame and reach modifiers.

GameState.set_scratch_range_modifier(source, bonus) sets a fractional
bonus for one StringName source. For example, 0.25 and -0.10 from
different sources add up to +15%. Reusing a source replaces its value.
Zero removes it. Bonuses reset with player stats. Talents and trinkets
are future consumers.

Player samples bonuses at the start of each swing, rounds the outer
edge to a pixel and keeps at least one pixel of hitbox depth. CatVisual
uses that rectangle for the shader and follows turns during the attack.
The fading trail lasts 0.06 seconds after the active window.

## Vertical effects

Both vertical attacks use vertical_claws.gdshader. The three arcs are
visual only and share one hitbox. A landed downward hit replaces the
normal impact with five sparks (pogo_splash.gdshader) lasting 0.18 s.
They stay in world space at the target centre clamped to the hitbox.
A missed attack produces no splash.

## Possible future overhead animation

Upward concept C (backhand sweep) is selected for future sprite work.
The downward pose is still under review, with three compact hind-leg kick
variants. The overhead attack currently uses the regular movement pose. A dedicated
pose could use a non-looping left-facing sheet in assets/sprites/player/
with 80×64 cells and the feet at y=48. Register it in tools/build_cat_frames.gd,
regenerate resources/sprites/cat_frames.tres and start it in CatVisual
when the upward scratch begins. Keep the arc in the shader so it still
matches modified reach. Test both facings on the ground and in the air,
including interruption by damage and landing during recovery.
