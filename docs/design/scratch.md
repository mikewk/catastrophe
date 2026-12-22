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
normal impact with a 0.24 s effect (pogo_splash.gdshader). The default
is a double golden shockwave. Set the player's Visual node's pogo_impact
to PogoImpact.SPARK_SHOWER for eleven gold stars on subsequent hits.
This is a cosmetic hook with no unlock or menu yet. Both effects stay in world space at the target centre clamped to the hitbox.
A missed attack produces no splash.

## Vertical poses

Upward C is the backhand sweep (ATTACK_UP.png). Downward B from the
compact kick variations rotates upright and kicks with both hind legs
(ATTACK_DOWN.png). The 80×64 cells face left. The kick stays anchored
to the airborne player so physics controls the fall and rebound.

Both sheets play once at 25 fps for six frames (0.24 s). The extended
poses coincide with the triple arcs. Recovery finishes before the 0.28 s
cooldown. The 0.16 s damage window remains independent of the animation.
After importing updated sheets, rebuild resources/sprites/cat_frames.tres
with `godot --headless --script res://tools/build_cat_frames.gd`.
