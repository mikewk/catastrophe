# Control hints

ControlHints tracks the last device used across scenes, including during pause.
Before the first input, prefer touch on mobile, then a connected gamepad,
then keyboard. A key press, pad button, axis beyond 20%, touch press or
drag changes the scheme. Ignore releases, key repeats, mouse events and
synthetic actions. This keeps emulated clicks and virtual buttons from
overriding touch. On mobile, TouchControls follows the same scheme. Switching away
from touch hides the overlay and releases virtual inputs. The overlay observes
touch presses before its visibility check so the first press works immediately.
While paused, only the pause button returns. Desktop touch input still updates
hints without enabling the mobile overlay.

Use ControlHints.binding(action) for the active device's live InputMap
labels. Pass true for the primary binding in short prompts. The Options
reference lists alternatives. Gamepad labels follow the Xbox convention.
ControlHints.pick selects between fixed instructions such as map gestures
and shortcuts handled directly by scripts. Room hint sources under
tools/rooms use {basic}, {pause} and {debug}. Bake them with bake_room.tscn.

Listen to ControlHints.changed for open UI. A modal that consumes events
in _input must call ControlHints.observe(event) before consuming them.
Repainting a hint must preserve the banner or toast timer and menu selection.

## Control customization

Bindings owns the saved device layouts. The active InputMap combines the
required primary, optional secondary and grouped stick axes. Character
and Menu use separate action names and conflict pools. Menu actions use
the nav_ prefix, including map pan and zoom. Pause opens the map during
play and Menu Back closes it. Both default to Escape or Start. Back also
defaults to B. Select defaults to Enter, Space or A.

Options uses a deep copy of all three layouts. Keep the selected device
stable while editing, even if the hint device changes. The touch page
requires a mobile device or detected touchscreen. Its permutation indexes
the shared button definitions for both input and drawing. Character and
Menu have independent stick swaps. The gamepad direction rows edit digital
inputs while the analog sticks stay grouped.

Capture consumes inputs for six seconds or until the selected device
supplies a key, button or trigger. An occupied slot is cleared with a red
warning, except Select and Back must be moved first. Only Save Bindings
validates and writes the whole draft to user://bindings.cfg. Applying it
restores the full map before reapplying debug overrides. Menu controls
remain available during debug. Invalid saved layouts fall back to defaults.
Run tools/run_tests.sh smoke bindings title world touch for focused checks.

## Touch layout

The touchscreen draft stores button_size alongside the four-button
permutation. Values 0, 1 and 2 scale the diamond and hit radii by 1,
1.25 and 1.5. Older layouts open at Small without losing any assignments.
A touch starting in the upper-right quarter owns camera look until release,
pause or an input switch. The camera uses the physical look dead zone and
easing. The stick stays inside its quadrant and measures drag from the
original contact point. It has no resting indicator. Releasing the look
finger clears camera offset immediately and leaves movement active. Both
sticks use null for no owner because web touch IDs can be negative, even -1.
Focus loss clears both sticks and held buttons.

## Hardware checks

- On a phone or tablet, switch between touch and a paired controller in
  Options and on the paused map. Verify taps, drag and pinch show touch
  instructions. Verify keyboard and gamepad input hide the overlay, then
  try the first touch on the joystick, an action button and pause. Switch
  away with two virtual controls held and check for stuck actions.
- Leave a controller idle while using the keyboard. Check for flicker,
  then use either stick or a trigger and verify prompts switch back.
- Change devices during a pickup toast and a shrine banner. Check text
  alignment, timing and dismissal with the actual device.
- In Test Rooms, toggle debug with View or F8, switch devices, and check
  arena help, then turn debug off and verify gameplay buttons return.

- Rebind a trigger and a keyboard primary, swap sticks and exchange two
  touch buttons. Save, restart and check all three devices. Check that
  unassigned primaries block saving and Cancel restores the last save.
- Try changing Select and Back, including Escape and B. Check that old
  controls navigate until Save and new controls work from title and pause.
