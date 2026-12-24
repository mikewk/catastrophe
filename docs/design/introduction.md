# The introduction

New Game, up to the cat being thrown out of the house. Its files are the
story's: `data/quests.json`, `data/npcs/biscuit.json`, the `house_*` rooms and
`alley_yard`.

## What happens

The cat wants out. Biscuit, an old basset hound asleep in the hall, knows how
it's done, but wants something first. His quests:

1. **Crumbs** (`crumbs`): a rat (`rat_grey`, normal) in the kitchen, the first
   fight. Moving, jumping, talking, the map and journal, climbing shelves,
   scratching. Handed in to Biscuit. Until then the three vases can't be broken:
   they rock, and say why not (`when` and `early` in `breakables`).
2. **Bad Cat** (`three_vases`): the front door opens for good dogs, slowly, and
   for bad cats all at once. Three vases to break, in any order:

| Vase | Where | Teaches |
| --- | --- | --- |
| The blue vase | The parlour's mantelpiece | Scratching things over |
| The green vase | The landing, up the hall's shelves, in the linen cupboard | Cat beds (one's on the way), dropping through |
| The urn | The dining room, through the kitchen | Pounce: through the tea chests in the old serving shaft, then onto the urn |

Biscuit has a hint every time he's asked, for the first of blue, green and urn
that's still standing (`hint_blue`, `hint_green`, `hint_urn`).

With all three gone, the cat asks him what's next. "Now I tell them where you
are, and you're finally out of my hair": he barks, and that's the quest done,
with the milestone `thrown_out`. `ThrownOut` plays (about twelve seconds; any
press after the first half second skips it): he goes on barking, the owner comes
("Good boy, Biscuit."), carries the cat past what's left of the urn and throws it
out among the bins. The
cat's put in the yard, by its bed, the game's saved, and `ChapterCard` says To Be
Continued: back to the title, or stay and look round. Later, going on from the
yard replaces the card (`Game._throw_out`).

A game saved between that and the scene goes on to the scene. It's only the
once (`scene:thrown_out`).

## Rules it keeps

- Crumbs is the only enemy, and nothing else hurts. Spin's left for the alley.
- Every jump that's needed is a single one. A Pounce takes energy, which comes
  back by itself, so nobody can be stuck.
- Lessons are in the rooms, not pop-ups, and go once they've been learned.
- The owner is legs, slippers, a sleeve and a voice. Never a face, never a name.

## Shut, for now

Seen from the start, and for later (the House again, in Act 3):

| Where | Needs |
| --- | --- |
| The parlour's gallery and its door | Double Jump |
| The landing's attic stairs, the sardines on the way | Double Jump |
| The shelf up the dining room's bare wall | Wall Climb |
| The high shelves in the landing and dining room | High Pounce |
| The coal hole in the kitchen, and the cream in it | Dig |
| The cellar door, the dining room's side door | The story |

The quest was `bad_cat` in v0.1.44, with the vases in order. A game saved in the
middle of that starts again at Crumbs; vases already broken still count.

The `intro` test checks a single jump doesn't reach the ledges.

## The climb to the landing

From the hall the cat climbs through the portrait gallery and the library
before reaching the landing. Each adds 40 × 34 tiles. The seven house maps
total 8,220 tiles, up from 5,500 in the five-room layout, including walls
and gated ledges. Both routes work with single jumps. A ladder in the
library gives a second way up. An old picture and an atlas hint at the park.

The owner walks using a twelve-frame stride keyed to distance. The reach,
bend and lift use game time. Rebuild the sheet with tools/art/breakable_art.py.

## Biscuit

Friendly, sleepy, and better at getting a cat thrown out than an old dog should
be. He lets a few things slip: a drawing of a park under his blanket, and that
any big cats out there with deep voices should be treated politely. What he's
hiding isn't decided; those lines leave it open, and `biscuit.json` is the place
to sharpen them.
