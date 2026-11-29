# Bug fixes (branch `claude/fix-game-bugs`)

Found by playing the town and house worlds on the software renderer and by
reading the scripts; each fix has a check in the existing self-tests.

| Bug | What happened | Fix | Where |
| --- | --- | --- | --- |
| World menu (F4) let the game run on behind it | WASD walked the player on behind the open panel, Space jumped, and a click anywhere beside the panel captured the mouse again with the panel still open (its buttons could no longer be clicked). | `player.input_locked` while the menu is open: no movement, jump, look, fire or view toggle. | `player.gd`, `lighting_presets.gd` |
| The mouse wheel grabbed the pointer | After Esc, scrolling counted as a click and captured the mouse. | Only the left and right buttons take the mouse back. | `player.gd` |
| E in the free camera swung the house doors | E is "fly up" in the free camera (F6), and main.gd still opened or closed the door nearest the player, who stood somewhere else; the "E open door" prompt stayed on screen while flying. | Doors and the prompt only answer while the player has control. | `main.gd` |
| F6 with the World menu open | The free camera started flying under the open menu with the mouse captured. | Opening the free camera closes the menu first; the menu pauses the free camera while it is open. | `lighting_presets.gd` |
| Leaves fell inside the house | The falling-leaves particles follow the camera and pass through everything, so in the town they drifted down through the ceilings into the hall and rooms, and through the porch roof. | Hidden while the camera is under the house's roof or porch (from outside the roof hides those that pass it). | `falling_leaves.gd` |
| Milky rooms in the town on Low | On Low the town gave the street's thick, pale distance fog to the whole world, the house's rooms included (the house world fades to an indoor fog, the town did not). | Inside the house the fog eases to the preset's own indoor fog, after the presets have pushed theirs. | `town.gd` |
| Falling out of the world | Nothing caught the player if they ever dropped through a gap in the collision. | The player is put back where they last stood. | `player.gd` |

## Checks added

```bash
godot --headless --path game -- --look-selftest   # + "world menu holds the player", "free camera: E leaves the front door alone"
godot --headless --path game -- --selftest        # + "fell out of the world, put back"
```

All existing checks (`--selftest`, `--town-selftest`, `--look-selftest`)
pass unchanged.

Looked at and left alone: the import warnings about `hair_diff.png` and
`lashes_diff.png` in `character.fbx`. The FBX names each texture twice; the
character's materials already use the extracted `character_2.png` and
`character_4.png`, so the hair and lashes are textured in the game.
