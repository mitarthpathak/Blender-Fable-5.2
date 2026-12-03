# Inside the Halden mill (branch `claude/enterable-factory`)

The mill at the end of Mill Road used to be a closed shell. Now the middle
dock door of the receiving facade stands open, its roller shutter jammed
halfway, and behind it the whole mill can be walked: three rooms, all inside
the mill's outside walls, about 2,600 square metres of floor.

![The spinning hall, looking up through the fallen roof](../game/screenshots/mill/spinning_up_high.png)

## Getting there

Down Mill Road, past the gas station, through the gap in the barricade, down
the county road into the valley and through the open leaf of the north gate
into the receiving yard. The middle of the three loading docks is open: up
the three concrete steps, under the shutter.

## The rooms

| | Where | What |
| --- | --- | --- |
| **A  Receiving bay** | behind the dock facade, under the tin loading shed (x -9.7..15.7, z 138.3..142.7) | Wool bales and crates, a seized roller conveyor, lockers with one door hanging, a failing fluorescent tube. The time clock stopped at 22:10 and its racks: every card punched IN on 30 Oct 1995, none OUT. A clipboard by the door. A steel fire door into the mill. |
| **B  Spinning hall** | the four-storey spinning block (x -11.7..19.7, z 143.3..156.7, 18 m high) | Its floors have fallen in: what is left are ledges along both walls on three levels, broken off, with bent rails and spinning frames still standing on them. A hole in the roof lets a shaft of moonlight down the full height. A crane hook on its chain over the way through. The goods lift, its car stuck at the second floor, and the tag on its gate. |
| **C  Weaving shed** | under the sawtooth roof (x -43.7..37.7, z 157.3..182.7, 82 m by 26 m) | About a hundred and forty looms in seven rows, cast-iron columns, line shafts with their pulleys and belts, moonlight through the north glass of every roof span, long sheets of cloth hanging from the beams. A row of dress forms in the main aisle with their backs to you, "THEY NEVER CLOCKED OUT" across the end wall. The roof has come down in the west corner (rubble, a fallen truss, rain coming in). The foreman's office in the east corner, a lamp and a radio still on. The boiler room door, chained, a red lamp over it. |

Things to read (E): the delivery clipboard, the time clock, the tag on the
lift gate, the foreman's log, and the county's missing notice for Elian Vale
pinned up in the office. They follow on from the town's own notices (Elian
Vale's two dates, the last mill bus on 31 October 1995, "await the second
tone").

## What happens

Nothing can hurt the player; the mill is about being watched
(`scripts/mill/mill_horror.gd`):

- **The watcher.** A tall, thin figure stands where you will look up and see
  it: on the old second floor of the spinning hall at first. It never moves
  while it is seen. Hold the flashlight on it, stare at it, or walk up to it,
  and it is gone with a sting of sound and the lamps stuttering. Later it is
  back, somewhere you were not looking: at the end of an aisle, between the
  looms, in the office doorway. A heartbeat rises while it is near.
- **The second tone.** Walking into the weaving shed sounds the shift horn.
  The lamps down the aisle come on one by one, hold, and burst; the power
  goes with a thump; the last lamp stays, failing. Then a loom somewhere
  starts working by itself, and stops dead when you get close.
- **The dress forms** in the aisle stand with their backs turned. Walk past
  them, look away, and when you look back they all face you.
- **The boiler door.** Go near it and something on the other side hammers on
  it, and the red lamp flares.
- **The foreman's log.** Put it down and the radio dies, the horn sounds once
  more, and the watcher is in the office doorway behind you.
- Between all that: far bangs, steps on the floors above, chains, whispers,
  water dripping through the roof.

It is very dark inside: the flashlight (F) is the player's light. A hint
says so the first time.

## How it is made

Everything is built in code when the town loads (about 0.6 s), like the rest
of the town (`scripts/town.gd` calls `MillInterior.attach(self)`):

| File | What it does |
| --- | --- |
| `scripts/mill/mill_interior.gd` | Cuts the doorway, builds the rooms, switches the lighting and sound as the camera goes in and out, doors, notes, prompts; the self-test and screenshots. |
| `scripts/mill/mill_build.gd` | The three rooms and everything in them, in Godot coordinates. |
| `scripts/mill/mill_props.gd` | Looms, spinning frames, columns, dress forms, the watcher, lamps, bales, pallets: each built once and placed many times (MultiMesh for the looms and columns). |
| `scripts/mill/mill_kit.gd` | A small mesh kit: boxes, oriented boxes, cylinders, turned shapes, quads; uvs projected from world space so brick courses and slabs line up; one surface per material; collision boxes. |
| `scripts/mill/mill_horror.gd` | The events above. |
| `scripts/mill/mill_pigeons.gd` | Pigeons roosting in rows on the weaving shed's valley beams and the bay's trusses, turning their heads now and then; their droppings spattered on whatever is below and streaked down the beams; feathers on the floor; one dead in the bay. One MultiMesh of 30-triangle birds. |
| `scripts/mill/mill_drips.gd` | Water falling through the roof: drops from the leaks over the spinning block's puddle, round the weaving shed's fallen corner and along the rotted valley gutters, each on its own beat, landing with a ring that spreads and fades in its puddle. Tops and floors are found by ray. 17 leaks, two small MultiMeshes moved only while the halls are shown. |
| `scripts/mill/cloth.gdshader` | The hanging sheets: a slow sway with no wind, a shudder when something passes, a torn foot. |
| `scripts/mill/shaft.gdshader` | Shafts of moonlight on Low, where there is no volumetric fog. |
| `projects/04-mill/make_assets.py` | Generates the mill's textures (painted writing, blood and drag marks, the cloth, the foreman's 1995 calendar) and all its sounds (room tone, looms, bangs, creaks, the horn, whispers, heartbeat, stingers), from fixed seeds. Nothing downloaded. |

Materials reuse the town's Poly Haven sets (factory brick, worn concrete,
rusty metal, corrugated iron, planks, plywood, cloth), with albedo, normal
and ARM maps.

**The doorway.** The facade's front and back are single big quads in
`town.gltf`. `MillInterior` rebuilds each with the doorway left out (uvs,
colours and the lightmap uvs carried over exactly from the quad's corners),
removes the middle door's slats, the far mill shell's loading-shed front
(it stood inside the wall) and the moss decal across the doorway, regenerates
the facade's collision, and opens a gap in the invisible wall along the
yard's south edge. `town.gltf` itself is not changed.

**Inside and out.** The camera decides:

| Camera | The mill's rooms B and C | Distant mill shell | Street, house | Outdoor moon | Inside moonlight | Environment |
| --- | --- | --- | --- | --- | --- | --- |
| outside | hidden | shown | shown | on | off | the presets' |
| receiving bay | shown | hidden | shown (seen through the door) | on | off | the mill's |
| deeper | shown | hidden | hidden | off | on | the mill's |

The mill's environment goes on the camera (`Camera3D.environment`), so the
lighting presets carry on with the outdoor one untouched. It follows the
graphics setting: on High volumetric fog, SDFGI, SSR and SSIL; on Low
distance fog and drawn light shafts. The falling leaves stop inside.

## Checks

```bash
godot --headless --path game -- --world=town --mill-selftest
godot --path game -- --world=town --mill-shots --flashlight --preset=0300_foggy --quality=high
python3 projects/04-mill/make_assets.py            # regenerate textures and sounds
```

The self-test walks from the yard up the dock steps and under the shutter,
is stopped by the closed fire door, opens it, crosses the spinning hall,
goes through the arch into the weaving shed (checking that the street is put
away and the inside moonlight is on), down the main aisle, reads the
foreman's log at his desk, and walks back out down the steps to the yard.
