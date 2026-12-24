# The introduction

New Game, up to the cat being thrown out of the house. Its files are the
story's: `data/quests.json`, `data/npcs/biscuit.json`, the `house_*` rooms and
`alley_yard`.

## What happens

The cat wants out. Biscuit, an old basset hound asleep in the hall, knows how
it's done: the front door opens for good dogs, slowly, and for bad cats all at
once. His quest, **Bad Cat**, is three things to break, each a bit more to learn:

| Step | Where | Teaches |
| --- | --- | --- |
| The blue vase | The parlour's mantelpiece | Moving, jumping, talking, scratching |
| A rest, and the green vase | The landing, up the hall's shelves; the vase is in the linen cupboard | The map and journal, climbing shelves, cat beds, dropping through |
| The urn | The dining room, through the kitchen | Pounce: through the tea chests in the old serving shaft, then onto the urn |

With the urn goes the milestone `thrown_out`, and `ThrownOut` plays (about ten
seconds; any press after the first half second skips it): the owner comes,
carries the cat past Biscuit ("Good cat.") and throws it out among the bins. The
cat's put in the yard, by its bed, the game's saved, and `ChapterCard` says To Be
Continued: back to the title, or stay and look round. Later, going on from the
yard replaces the card (`Game._throw_out`).

A game saved between the urn and the scene goes on to the scene. It's only the
once (`scene:thrown_out`).

## Rules it keeps

- No enemies and nothing that hurts. The first fight, and Spin, are the alley's.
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

The `intro` test checks a single jump doesn't reach the ledges.

## Biscuit

Friendly, sleepy, and better at getting a cat thrown out than an old dog should
be. He lets a few things slip: a drawing of a park under his blanket, and that
any big cats out there with deep voices should be treated politely. What he's
hiding isn't decided; those lines leave it open, and `biscuit.json` is the place
to sharpen them.
