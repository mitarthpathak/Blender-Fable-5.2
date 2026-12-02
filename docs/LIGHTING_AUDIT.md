# Lighting audit (branch `claude/lighting-audit`)

102 renders on the software renderer: the house's nine rooms on High and
Low, eight house and town views at 03:00 Foggy, 06:00 Clear, 10:00 Clear and
17:00 Foggy on Low (and night and day on High), the mill by day, and the
post-processing on and off. Each frame was measured (mean brightness,
share of near-black and blown-out pixels).

| Problem | Measured | Fix |
| --- | --- | --- |
| Post-processing darkened every frame | 14 to 20 % darker than without it | Split tone now keeps each pixel's brightness, contrast only in the lights, vignette only in the corners: now 2 to 3 % |
| Landing and utility cupboard black on High | 97 % and 88 % near-black (other rooms about 55 %) | Moonlight fill lights there, like the other rooms (`world.tscn`): now 63 % and 34 % |
| House in the town world had no fill lights at all | every room 3 to 4 points darker than the house world | `town.gd` adds the same six fills and drives them like `world.gd` |
| House lamp bulbs and shades glowed by day with the lamps off | shade lit at 10:00 | `m_bulb_on` and `m_lampshade_lit` follow the presets' lamp switch |
| The mill's roof light was moonlight at every hour | cold blue shafts at 10:00 | Colour, strength, ambient, roof-glass glow and exposure follow the time of day and the brightness setting |
| A deprecated call warned every quality change | `environment_set_ssr_roughness_quality` | Removed (it does nothing in Godot 4.7) |

No frame was blown out anywhere. 03:00 Foggy is still exactly the original
night (`--preset-check`, 68 values). Dev Mode (F10) gains a
post-processing switch; `-- --no-post` does the same from the command line.
