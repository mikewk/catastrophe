# Healing beams

`HealingBeam` (`sun x y` in a room's decor file): sunlight to heal in, for a
breather before or after a hard stretch without going back to a cat bed.

## What it does

- Standing still in it on the ground, the cat gains half a heart every 0.75 s
  (`HALF_HEART`). Moving, jumping, attacking or being hit pauses that
  (`Player.is_still`); leaving starts the half heart in progress again. What's
  gained is kept.
- Skills and equipment can change how fast: `GameState.set_beam_healing_modifier(source,
  bonus)`, one fractional bonus for each source, added together (0.5 is 50%
  faster, -0.5 half as fast), and 0 takes it off. Whatever grants one sets it
  again when a game's loaded or a new one starts, which clear them all.
- As often as it likes. It saves nothing, refills no energy, and brings no
  enemies back: those are for [cat beds](save-points.md).

## How it looks

| Where | Beam | The cat, healing | Hearts full |
| --- | --- | --- | --- |
| Outdoors: Alley, Rooftop, Park, Dark Forest | A shaft of sun, narrow at the top | A sheen sweeps up it | A flash, a ring and a burst of hearts |
| Indoors: House, Basement, Sewer, Barn | A curtain of light, rippling | Ripples rise through it | A flash and a burst of hearts |

The cat gets a bright edge, its hearts show over its head and small ones float
up either side. With no hearts to heal the beam's dimmer, and brightens once
the cat's hurt.

Straight up and down, with crisp edges or moving folds, so it isn't taken for
the House's and Barn's soft, slanted window beams (`Sunbeam` props), which do
nothing. Each zone has its light in `LIGHTS`; the Sewer's is pale gold, since
green there is slime. A new zone needs a line there, and one in `CURTAINS` if
it's indoors.

The light is `healing_beam.gdshader`, part tint and part light so it shows on
pale walls too. The cat's glow is in `cat_palette.gdshader`, on both coats'
materials, off unless a beam turns it on.

## Placing them

- 2 tiles of flat floor either side of it, clear of hazards, and at least 5
  tiles of height. The baker makes it reach the ceiling if that's within 12
  tiles, or else fades it out overhead.
- **No enemy within its attack distance**, the same rule as cat beds
  (`SpawnRules.is_haven`): the baker refuses the room.
- Next to a hard platforming stretch, not in the middle of a fight.

In the test world: at the bottom of the cellar's old store, and in the walled
garden by the pond. Each zone's test room has one too.
