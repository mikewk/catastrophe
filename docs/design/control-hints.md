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

## Future customization

Rebinding is not implemented. A binding editor should update InputMap and
emit ControlHints.changed after applying the full set. Debug mode temporarily
removes pad bindings and restores them on exit. Account for these overrides
when editing or saving defaults. Convert any newly configurable hardcoded
shortcuts to actions and use their binding names in the UI. Check long
custom labels, keyboard layouts and conflicts with menu shortcuts.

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
