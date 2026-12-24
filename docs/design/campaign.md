# Campaign outline and pacing

## Playable opening (v0.1.44)

New Game opens the existing appearance picker before writing a slot. The living
room bed is the first rest point. No abilities are granted. Biscuit the beagle
offers **An Open Invitation**. Scratch Crumbs in the kitchen, then knock over
the three vases in any order. A victory before accepting the quest counts.
The third vase triggers the owner's intervention after the completion banner.
The cat lands outside and the alley bed becomes the Continue point. This is
the current end of playable story content. The cellar and upstairs landing
are return routes for Pounce Slam and Double Jump. Fast travel stays off.

This supersedes the earlier suggestion of no combat. The opening is designed
for one basic fight. The original pacing estimate was 15–25 minutes for a
first-time player, with 4–7 for exploration and meeting the dog, 4–6 learning
controls, 5–9 for the vases and 2–3 for the removal sequence. These are
planning estimates from Cat-astrophe-Playtime-Estimate.docx. The current
removal scene takes seconds. Measure first-play time before expanding it.
The larger plan allows roughly 14 hours to credits and 24 for completion,
with about four hours in Act I and five each in Acts II and III.

## World workflow

Use `CAT_CAMPAIGN=1 python3 tools/world_editor.py` for the campaign. Its
source is tools/world/campaign.json and its room maps use the intro_ prefix.
Bake changed maps as usual. Use `CAT_CAMPAIGN=1 python3 tools/world.py build`
to rebuild data/campaign/world.json. The campaign quest and NPC files are in
data/campaign. An object ending in _vase uses the scratchable vase scene.
Run `tools/run_tests.sh smoke intro` to check both datasets and the opening.

Without the environment variable the editor and build tools still use the
original test world. To play that fixture locally, set Game.start_room to
test_world_hub.tscn and leave save_slot at 0. Old user://saves files are
untouched. New runs use user://campaign_saves. Test Rooms remains separate.

## Original story notes

The following outline comes from Cat story notes.md. Later acts are plans.
The playable opening above takes precedence where details differ.

## Introduction

* Start in a small portion of the house, with most of the house blocked off by ability gates or closed doors
  * Cat is trying to get out of the house because it's a cat
  * Talks with a pet dog NPC that convinces to do mischief
  * Knock over three vases or something similar
  * Introduces controls as part of the quest progression. No combat (maybe)
* Cat gets thrown out to the Alley way

## First Act

* Encounters some 'alley cats' that we can't see their faces (but they're actually dogs)
* The "alley cats" convince our cat that it should collect objects from nearby areas to create a magic spell
* The PC cat is told that the magic spell will allow cats everywhere to rule the world
* The first act stays in three zones:
  * Alley way
  * Basement
  * Sewer
* There are two objects to collect in each zone:
  * 2 scraps of magic paper from the alleyway
  * Magical string from the basement
  * Undecided item from the basement
  * 2 items from the sewers
* Some of these items may require side quests from other NPCs and other collectables
*  NPCs:
  * Talking rat in the sewer
    * Wants cheese from the basement
    * Gives one of the sewer items for the main quest in exchange for cheese
  * Spider NPC in the basement
    * Wants us to kill a bird in the alley way that keeps trying to eat it
    * Gives us the magical string
* Bosses
  * Bird from Spider Quest in Alley
  * Rat King in Sewers
  * Spider Queen in Basement
* Bringing them back to the alley cats ends the first act
* Abilities to unlock:
  * Dash
  * Wall jump
  * Dig

## Second Act

* Alley cats send PC cat to the park to perform the spell with the items
* Encounters another cat that tries to stop him
* The park zone is a lot of puzzles and sidequests to overcome this new cat
* New cat and PC cat fight in 2 mini battles throughout the park
  * PC cat loses first fight, triggering a set of quests to gain more powerful attacks and defenses
  * Potentially to gain a dodge/parry ability to counter attacks
* PC cat encounters town of npcs in the Barn zone to get quests from that unlock new areas of the park via abilities
* Second act largely occurs in park and barn zones which are on the larger side
* Some quests will go back to previous zones with new abilities to access new areas
* PC cat eventually beats the new cat and gets access to the spell site
* Spell backfires and we find out that the alley cats are actually dogs and the spell, if completed, will let dogs rule over cats
* Abilities to unlock:
  * Wall Climb
  * Double Jump
  * Thick Coat
  * High Pounce
* Combat abilities to unlock
  * Larger attack range
  * Parry
  * Dodge with iframes

## Third Act (major wip)

* Stopping the dogs
* We work with the cat we encountered in second act to stop the dogs
* Rooftop and dark forest zones are the main areas
* Revisiting the House to uncover secrets of the dog they started us on this adventure.
* Unlocking the rest of the abilities
* The new cat ally is aloof and sarcastic, helps unlock areas periodically while taunting us.
* A more mystical/dark act
* Recruiting the help of NPCs we had helped earlier gives bonuses that make the final fight easier.
* Multiple endings depending on how many NPCs helped and if The Secret is discovered.
