# Player customization design handoffs

Copy one prompt per session. All three can start independently.
The [development plan](player-customization.md) records approved decisions.

## 1. Equipment and progression

```text
Design equipment and save points for Cat-astrophe on Astra in mikewk/catastrophe.
Read AGENTS.md, README.md and docs/design/{player-customization,appearance,scratch}.md.
Inspect GameState, player stats, death, room transitions and the world tools.
This is design only. Return a proposal in chat and leave the repository unchanged.

Cover tracks A and E and the rules the menus need. Hats, collars and boots
provide shared powers for Sam and Rosie. Equip, swap or remove only at save
points, which still need to be built. Explain the discovery, save, reload and
death flow. Preserve current respawn rules pending approval. Separate per-save
gear from profile-wide appearance unlocks and per-cat transmog. Show how a
look works on an empty slot in a fresh save without granting power.

Propose a small sample catalog spanning all three slots. Include early
specialists, later combinations with weaker individual bonuses and unique
effects. Explain why a player might keep each specialist. Tie rewards to
secrets and platforming. Check stacking, removal, fixed pogo reach and
ability gates. Specify the item fields, events and rules needed by the UI
and renderer. Finish with test cases and decisions that need my input.
```

## 2. Character animation design

```text
Design the character animation expansion for Cat-astrophe on Astra in
mikewk/catastrophe. Read AGENTS.md, README.md, docs/design/player-customization.md
and docs/design/appearance.md. Inspect scripts/player/cat_visual.gd, the player
state logic, both sprite sets, tools/build_cat_frames.gd and the options preview.
This is design only. Return a proposal in chat and leave the repository unchanged.

Work through B1 first. Inventory every reused, held or transformed pose and
recommend dedicated replacements. Include climbing, sliding, special moves,
death, restraint and pushing. Distinguish deliberate timing holds from
missing art. Preserve gameplay timing, hitboxes, pivots and eye keys.

Provide a table with current state, existing pose, proposed animation name,
frame count, playback or hold rules, entry and exit behavior, facing and
rotation, and attachment implications. Estimate new artwork per cat and
recommend a production order. Give the tooling session a concrete frame and
coordinate convention it can use now. Include preview and regression checks.
Keep B2 in a separate optional backlog with its own estimates. Flag decisions
that need my input before producing any art.
```

## 3. Accessory attachments and tooling

```text
Design the accessory rendering and authoring workflow for Cat-astrophe on
Astra in mikewk/catastrophe. Read AGENTS.md, README.md, docs/design/appearance.md
and docs/design/player-customization.md. Inspect the actual Sam and Rosie
sheets, CatVisual, the palette shader, frame builder and options previews.
This is design only. Return a proposal in chat and leave the repository unchanged.

Cover tracks C and F. Compare per-frame anchors and synchronized overlays
using a rigid crown, collar, subtly trailing wizard hat and one pair of boots
with different front and rear art. Keep colors fixed. Explain ears, paw
occlusion, both facing directions, rotations, gameplay tints, eye colors
and the distinction between running and climbing with reused frames.

Propose the smallest useful editor workflow for positioning, copying,
previewing and validating attachments on both cats. Give a sample data
record, pixel origin and pivot conventions, fallback rules and a way to
detect stale data as B1 animations arrive. Show how gameplay and menus
can share the renderer while per-cat transmog stays independent of power.
Estimate authoring effort and propose a prototype and test sequence.
Identify what you need from the other two designs and what can start now.
```
