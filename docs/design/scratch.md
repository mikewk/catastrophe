# Scratch reach

The basic scratch reaches twice as far from the centre of the cat, nine
pixels above its feet. Side attacks reach 68 px (previously 34), and up
and airborne down attacks reach 60 px (previously 30). The near edges
stay at 10 and 8 px respectively. Width across the swing, damage, timing
and special attacks are unchanged. Dig and pogo use the same scratch.

GameState.set_scratch_range_modifier(source, bonus) sets a fractional
bonus for one StringName source. For example, 0.25 and -0.10 from
different sources add up to +15%. Reusing a source replaces its value.
Zero removes it. Bonuses reset with player stats. Talents and trinkets
are future consumers.

Player samples bonuses at the start of each swing, rounds the outer
edge to a pixel and keeps at least one pixel of hitbox depth. CatVisual
uses that rectangle for the shader and follows turns during the attack.
The fading trail lasts 0.06 seconds after the active window.
