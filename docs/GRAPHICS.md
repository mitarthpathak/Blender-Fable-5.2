# Graphics and details (branch `claude/graphics-details`)

An image-quality and detail pass over both worlds. Everything is in
`game/scripts/graphics/` and switched on by one line at the end of
`main.gd`'s `_setup_environment()` (`GraphicsExtras.attach(self)`).
No textures are added to the repository: the few it needs are drawn in code
at load (about 0.3 s).

![Mist on the street at night, High](../game/screenshots/graphics/street_mist_high.png)

| | High | Low |
| --- | --- | --- |
| Post-processing: film grain in the shadows, vignette, split tone, gentle contrast curve | yes | yes |
| Chromatic aberration at the edges of the frame | a trace | no |
| Flashlight beam pattern | yes | yes |
| Ground mist drifting in patches | yes (volumetric) | no |
| Dust in the house's rooms, cobwebs, the television's static, breath in the cold | yes | yes |
| Depth of field: the far street softens; aiming down the sight blurs the rifle | yes | no |
| Anisotropic filtering | 16x | 4x |
| Ambient occlusion, indirect light, reflections | high quality | medium / low |
| Volumetric fog resolution | 96 x 96 | (off) |

## What each part does

- **Post-processing** (`post_fx.gdshader`, a full-screen pass under every HUD
  and menu): grain that is new every frame and lives mostly in the darks;
  a soft vignette; shadows a touch cool and lights a touch warm, which is
  how the art bible's moonlight and sodium lamps already sit; a small
  S-curve. On High, red and blue part very slightly towards the corners, as
  through a real lens.
- **The flashlight** (`light_projector`): a hot centre, a slightly darker
  band, the bright ring of the reflector, a dim spill beyond it, faint
  ripples, and the smudges of a lens that has been in a pocket. The beam is a
  little wider and longer, and its edge is shaped by the pattern rather than
  a hard cone.
- **Ground mist** (`ground_mist.gdshader`, three FogVolumes): patches of mist
  in the first metre or two above the ground, drifting slowly, over the
  streets and yards, Mill Road and down the county road to the mill yard
  (the shader knows the road falls 4.5 cm a metre). Thick on a foggy night,
  thin on a clear day. A fourth volume takes it out of the house.
- **Dust** in the hall, living room, kitchen, landing, bedroom and bathroom:
  specks that hang and drift, lit like everything else, so they show in a
  lamp's light or the flashlight's beam and nowhere else.
- **Cobwebs** in ten ceiling corners of the house: threads fanning out from
  the corner and a sagging spiral, torn in places, drawn in code.
- **The television** in the living room shows snow, scan lines and a slow
  rolling bar, flickering with the set's light (`tv_static.gdshader`).
- **Breath**: outdoors, every few seconds (more often after a run), a faint
  puff at the player's mouth that drifts and spreads; it only shows where a
  light catches it.
- **Depth of field** (High): the street past about 35 m softens a little,
  and in first person, aiming down the sight blurs the rifle in front of the
  eye.

## Checks

```bash
godot --headless --path game -- --gfx-selftest                  # house world
godot --headless --path game -- --world=town --gfx-selftest     # town
godot --path game -- --world=town --gfx-shots --preset=0300_foggy --quality=high
```

The self-test checks that everything is made (flashlight pattern, mist
volumes, dust in six rooms, ten cobwebs, the television's screen, the
post-processing pass) and that switching to High turns on depth of field,
mist and 16x filtering and Low turns them off. `--gfx-shots` saves views of
the hallway by flashlight, the living room's television, a cobwebbed
corner, the street and the county road in mist, and the player's breath, to
`game/screenshots/graphics/`.
