# Pounce Slam and Thick Coat

The first two of the planned abilities to be built. Each opens one kind of
lock and nothing else does.

## Pounce Slam

Upgrades Pounce: the same buttons and energy, and every Pounce is a slam.

- **Cracked floors** (`CrackedFloor`, map character `K`): solid ground, drawn
  with the zone's own floor tiles, darkened, with light in the cracks and a
  pulse running out from the middle, so they suit every zone and floor. The
  light is yellow or silver, whichever stands out better on that kind of floor
  (`CrackedFloor.GLOWS`, below). Only cracked floor breaks. A slam shatters the
  whole block into pieces of its tiles and carries on straight down, through
  any others below.
- A plain Pounce shakes one and dust falls: the hint.
- Smashed, it's a world flag, so it's saved. The test rooms don't keep it.
- Landing sends a shockwave along the ground, about 2 tiles either side and no
  further than a wall: 1 damage and a push (`Player.slam_reach`, `slam_damage`,
  `slam_push`).

| Light | Floors |
| --- | --- |
| Yellow | Alley, Basement, Sewer, Park, Dark Forest, the House's terracotta |
| Silver | Barn, Rooftop, the House's floorboards and carpet |

Yellow gets lost in wood and in gold or orange trim, silver on greys. A new
zone, or a new finish for a zone's floor, needs a line in `GLOWS` (the tests
check): try both and pick by eye.

Placing them: at least 2 cells wide, 3 is comfortable, open below. Leave a full
jump of open air above (4.5 tiles): under a shelf, the cat lands on the shelf.
To gate a room below, put one over an opening in the bottom border. One slam
through several: line them up, each a little wider than the last.

## Thick Coat

Always on. Brambles, stinging nettles and potted cacti (`Spikes.PRICKLY`) stop
hurting: no red haze or glint, they rustle as the cat passes, and they count as
safe ground. Everything else still hurts, thorn walls still block, and so does
a fungus_blood. The banner pictures the three; a hazard added to `PRICKLY` goes
in `AbilityBanner.PICTURES` too. Keep the list short.

**Rule: a zone with a prickly hazard has another for the same surfaces that
always hurts**, for hard stops and platforming. Map character `!`:

| Zone | `^` floors | `^` walls, ceilings | `!` |
| --- | --- | --- | --- |
| House | Toy bricks | Potted cacti (soft) | Mirror shards on walls and ceilings |
| Park | Nettles (soft) | Brambles (soft) | Broken railings anywhere |
| Dark Forest | Sticky sap | Brambles (soft) | Void crystals on walls and ceilings |

Elsewhere `!` is the same as `^`.

Gating with them: a hazard only stings near its base, so a tall tunnel can be
crossed in the air. Make it 2 tiles high, lined top and bottom, at least 9
long. A `hazard <zone> <Art> x0 y0 x1 y1` decor line dresses hazards as another
zone's (brambles grown into a House room).

## In the test world

| | Shrine | What it opens |
| --- | --- | --- |
| Pounce Slam | Attic (needs Double Jump) | The cellar (Basement), through the kitchen floor |
| Thick Coat | Study, above the hub | The walled garden (Park), through brambles in the music room |

The cellar has two more cracked floors over an old store, with a healing beam
at the bottom.
