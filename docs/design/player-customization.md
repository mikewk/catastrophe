# Player customization development plan

December 23, 2026 · Astra

Sam, Rosie and nine eye palettes are implemented. See [Appearance](appearance.md).
[Save points](save-points.md) are built. Equipment, transmog and expanded animations are planned.
Start with the [three parallel design handoffs](customization-handoffs.md).

## Approved decisions

| Scope | Data | Player access |
| --- | --- | --- |
| Current save | Owned gear and one equipped hat, collar and pair of boots shared by both cats | Equip, swap or remove only at a save point ([cat beds](save-points.md)). |
| Player profile | Appearance unlocks across saves | Discovering gear unlocks its look across saves. |
| Each cat on the profile | Separate transmog choices for Sam and Rosie | Change via the outfit menu at any time, including over an empty equipment slot. |

Switching cats or outfits preserves equipped powers. A new save can use a
previously unlocked look without acquiring its power. Most items reward
secret areas or tricky platforming. Pickups cannot auto-equip in the field.

Late-game gear should generally be more desirable while preserving reasons
to use early specialists. For example, a later item could combine damage
and reach at slightly lower values than each earlier single-effect item.
Avoid straight numerical upgrades. Some items grant unique effects in
place of numerical bonuses. Specific effects and values remain open.

Mix grounded and fantasy designs. Use fixed accessory colors for visibility
and subtle animation. One boots slot covers all four paws. Front and rear
designs may differ. Defer curated outfits. Keep the existing eye choices.

## Parallel design work

These three tasks can start together. Agree on the outputs below before
integrating code. Technical approaches and sample items remain proposals.

| Design | Output for other teams |
| --- | --- |
| Equipment and progression | Sample catalog, effect rules, save-point interaction, persistence boundaries, stable item IDs and the rules for resolving a displayed look |
| Character animations | State-to-pose inventory for both cats with pose names, timing, frame counts, pivots, orientation and held-frame behavior |
| Accessory attachments and tooling | Art format, pixel coordinates, item references, preview workflow and validation plan using existing poses first |

## Development checklist

### A. Equipment, powers and save points

- [ ] Define item records with ID, slot, name, description, icon, art reference and effects. Validate duplicates, missing IDs and wrong slots.
- [x] Design and implement save points and progression saves. See [save points](save-points.md). Pickups and equipment changes join them through `GameState.snapshot`.
- [x] Preserve [portal respawns and difficulty rules](../../README.md#spawn-points-dying-and-difficulty) on Easy and Normal. Approved change: on Hard, dying goes back to the last save point.
- [ ] Track per-save ownership and shared equipment. Enforce the save-point restriction in equipment logic and UI.
- [ ] Define stacking, limits and cleanup for numerical and unique effects. Reapply once on load or stat reset. Check for duplicate event handlers.
- [ ] Respect [scratch reach](scratch.md), including fixed downward reach for pogo spacing. [Healing beams](healing-beams.md) take bonuses too. Check movement bonuses against ability gates and timed routes.
- [ ] Persist profile unlocks and per-cat preferences separately. Handle older profiles, unavailable items and new saves.

### B1. Replace reused character animations first
See the [approved animation task list and wall pose study](character-animations.md) for production order, frame conventions and review status.

- [ ] Audit wall climb, ladder climb, wall slide, spin, pounce, pounce landing, dash attack, death, being held, trap escape and pushing against walls. Document transitions and intentional holds.
- [ ] Plan dedicated artwork for both cats. Preserve left-facing 80×64 cells where possible, matching pivots, eye keys and timing across coats.
- [ ] Produce sheets, regenerate frame resources and update gameplay and preview selection. Preserve hitboxes, attack windows and state timing.
- [ ] Verify both directions, transitions, status effects, eye visibility and changing coats mid-animation.

### B2. Evaluate additional animations separately

- [ ] Consider sprint, normal landing, skidding, extended idle or grooming, and item discovery. Review value and accessory workload before approving any. This phase does not block the first equipment release.

### C. Attachment tools, rendering and transmog

- [ ] Compare shared head and neck anchors with synchronized boot overlays. Test offsets, ears, crossed paws, masking and front/back layers.
- [ ] Design an editor with zoom, frame stepping, playback, mirrored views, both cats, marker adjustment, copying, saving and missing-frame checks.
- [ ] Support subtle motion such as a hat tip trailing during a run. Distinguish movement state from sprite name while climbing still uses run frames.
- [ ] Share rendering between gameplay and previews. Match flips, rotations, flashes, tints and fades. Keep combat cues readable.
- [ ] Resolve each slot independently. Proposed modes are follow equipped, override with an unlocked look, or hide. Confirm hiding and fallback behavior before implementation.

### D. Equipment and outfit menus

- [ ] Provide comparison, equip and removal at save points. Show powers and indicate overrides. Decide whether to allow read-only inspection elsewhere.
- [ ] Provide an anytime outfit menu with cat selection, animated preview and per-slot overrides, including empty slots.
- [ ] Show pickup benefits and appearance unlocks. Direct players to a save point to equip.
- [ ] Verify controller, keyboard, mouse and touchscreen navigation, pause behavior and preview readability.

### E. Acquisition and world integration

- [ ] Create reusable pickups with persistent collection IDs. Handle re-entry, death, reload and a second save independently of profile unlocks.
- [ ] Map rewards to secrets and platforming challenges. Check required abilities and avoid requiring a reward to reach itself.
- [ ] Use existing world generation and validation tools. Check routes with specialist, hybrid and unique items.

### F. Accessory art and content

- [ ] Prototype a crown, collar, subtly animated wizard hat and boots with distinct front and rear art. These are test candidates.
- [ ] For each approved item, create its icon, fixed palette, art, offsets and pose exceptions. Review both cats facing both ways at gameplay scale.
- [ ] Verify finalized B1 poses before expanding the collection. Record item effect, reward location and art coverage together.

## Integration order and acceptance

1. Start the three designs together. Once data and pose conventions agree, build A, B1 and C in parallel. D can use sample data and F can explore art on existing sheets.
2. Connect E to ownership and save points. Connect D to equipment and appearance rules. Validate F against B1 and C before expanding the catalog.
3. Find boots in a secret, preview them immediately, equip only at a save point, then change cats. Verify identical bonuses and independent appearances.
4. Start another save. Wear the unlocked boots over an empty slot with no power, acquire them again for that save, then reload both saves. Check for lost preferences, duplicate effects and repeated pickups.
5. For game changes, run targeted regressions during development and the full suite before pushing. Use game time for effects. For playable milestones follow [repository instructions](../../AGENTS.md) for builds and deployment verification.
