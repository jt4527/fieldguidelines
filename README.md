# Field Guide Lines

A Farming Simulator 25 mod (PC/Mac) for drawing straight guide lines on the ground, so fields get straight edges and exact corners.

- Click to drop markers in the construction menu, and straight lines join them up.
- Hold Left Shift to snap to clean angles. The last corner of a rectangle locks square with the first marker.
- The lines act as a boundary for the ground painting brush: it slides along them instead of crossing.
- A red dashed line marks the edge of the land you own while you draw or paint.
- Lines keep about the same thickness on screen at any zoom.
- Layouts are stored when you save the game.

## Install

1. Run `./build.sh` to make `FS25_FieldGuideLines.zip`.
2. Copy the zip to the game's `mods` folder. Keep it zipped and don't rename it.
3. Turn on **Field Guide Lines** when loading a savegame.

The tool is in the construction menu under **Landscaping > Field Guide Lines**.

## Keys

These are the defaults. They can be changed in the game's control settings. The drawing tool's own buttons (undo, delete a shape, change colour) are shown on screen.

| Keys | Where | Action |
|---|---|---|
| Left Shift (hold) | Drawing tool | Snap to clean angles |
| Left Ctrl + G | Everywhere | Show or hide the lines |
| Left Ctrl + L | Construction menu | Paint boundary on or off |
| Left Ctrl + E | Construction menu | Show or hide the edge of your land |
| Left Ctrl + Left Shift + Backspace | Construction menu | Delete all guide lines (asks first) |
| Left Ctrl + J | Driving or on foot | Place a marker where you are |
| Left Ctrl + U | Driving or on foot | Undo the last marker |
| Left Ctrl + N | Driving or on foot | Finish an open line |

## Good to know

- Use the square brush for sharp corners. A round brush can't reach into a corner without crossing the line.
- The ground is stored on a grid, so edges at odd angles can look slightly jagged.
- In multiplayer, only you see your lines. They are only saved on the computer that runs the savegame.

## Tests

The tests run the mod's scripts against a simulated game, so they can't replace a check in the real one.

```
pip install -r tests/requirements.txt
python tests/test_mod.py
```
