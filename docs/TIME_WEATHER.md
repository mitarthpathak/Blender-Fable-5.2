# Time of day and weather

Free roam has six times and four weathers (Sunny, Normal, Hazy, Foggy):
twenty-four looks. Sunny and Foggy are one `LightingPreset` file each per time in
`game/presets/` (Sunny is the `_clear` file), which can be opened in the
Godot inspector and tuned by hand. Normal and Hazy are made from those two when the
game starts (see [Weather](#weather-sunny-normal-hazy-foggy)); `game/scripts/lighting_preset.gd` documents
every field. `game/scripts/lighting_presets.gd` applies them.

![All eight looks on Low: front door, junction, living room](../game/screenshots/time_weather/sheet_all.jpg)

(In each pair of rows: 03:00 Clear, 03:00 Foggy, 06:00 Clear, 06:00 Foggy,
then 10:00 Clear, 10:00 Foggy, 17:00 Clear, 17:00 Foggy. The sheet was made
before 13:00 and 20:00 were added.)

## Where and when

Halden Ridge is in the north-eastern United States, about 42° north. The
date is late October (sun declination about -12°), still on daylight time,
and the town lies east in its time zone: the sun is due south at about 12:15
by the clock, rises about 07:00 and sets about 17:35.
`LightingPresets.sun_angles(hours)` works the sun out from these with the
standard solar formula, and the presets' angles are its values:

| Time | Sun | What lights the scene |
| --- | --- | --- |
| 03:00 | far below the horizon | the moon, high in the south |
| 06:00 | 11° below the horizon, in the east (azimuth 97°): an hour before sunrise | the first grey-blue glow of the eastern sky |
| 10:00 | 27.5° up, in the south-east (azimuth 142°) | the sun |
| 13:00 | 35° up, just west of south (azimuth 193.5°): the highest it gets | the sun, at its whitest |
| 17:00 | 5.5° up, in the west-south-west (azimuth 248.5°): half an hour before sunset | a low orange sun |
| 20:00 | 27° below the horizon: full night, two hours after sunset | the moon, just risen in the east |

The moon is the same moon at both night times: high in the south-south-west
at 03:00, so it rose in the east in the evening and stands 14° up there
(azimuth 95°) at 20:00.

**With the clock running**, between two daylight times (10:00, 13:00 and
17:00) the sun is not a straight blend of the two presets: it is put where
`sun_angles()` says it is at that minute, so it climbs, crosses the south
and sinks along its real path. The rest of the look (sky, fog, colours,
lamps) still blends between the two nearest presets.

Azimuth is the compass direction the light comes from (0 north, 90 east,
180 south: the street side of the house). The presets store it as
`key_elevation_deg` and `key_azimuth_deg`.

One directional light does all of this. It is the moon at night and the
sun by day, always dynamic, with live shadows. At 06:00 the sun is still
below the horizon, so the key light stands in for the glow of the sky: low
in the east (10° up), weak, very soft, no shadows.

Its shadows reach 26 m from the camera: right for the house and for the
town at night, where the dark ends them sooner. Out in the town while the
sun is up they reach 110 m on High and 60 m on Low (`SUN_SHADOW_REACH` in
`lighting_presets.gd`), with the cascades blended on High. At 26 m the cut
showed by day: houses, poles and trees a few lots away stood in full sun
and their shadows slid in as the player walked up to them.

At 03:00 the moon keeps the direction it has in the house model (high in
the south, through the front windows), because the interior was lit for it
and 03:00 Foggy must stay exactly the old Night.

## The twelve looks in the files (Sunny and Foggy)

| File | Sky | Fog | Key light | Street lights | Porch lights | Lamps in the house | Neighbours' lit windows |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `0300_clear` | deep blue-black gradient, a visible moon | thin: you see the whole street | moon, cold blue, sharp shadows | on | on | on | on |
| `0300_foggy` | the fog's own colour | thick: 20 to 30 m | moon, cold blue, soft in the fog | on, each in a halo | on | on | on |
| `0600_clear` | dark blue above, a pale band on the horizon | thin | pre-dawn sky glow, no shadows | on | on | on | on |
| `0600_foggy` | grey-blue, flat | thick, lifting to grey | pre-dawn sky glow, no shadows | on, in halos | on | on | on |
| `1000_clear` | blue, paler at the horizon | a little haze | sun, warm white, clear shadows | off | off | off | off (a trace) |
| `1000_foggy` | pale grey, flat | heavy: the classic foggy-town day | sun through fog: soft, shadowless | off | off | off | off (a trace) |
| `1300_clear` | deep blue, pale at the horizon | a little haze | the midday sun, white, the shortest shadows | off | off | off | off (a trace) |
| `1300_foggy` | pale grey, flat | heavy | sun through fog, a little brighter than 10:00 | off | off | off | off (a trace) |
| `1700_clear` | blue above, orange on the horizon | a little warm haze | low orange sun, long shadows | on | on | on | on |
| `1700_foggy` | violet-brown, flat | medium, violet | low sun, weaker, warm | on | on | on | on |
| `2000_clear` | deep blue-black, stars, the moon low in the east | thin | moon, cold blue, low and long | on | on | on, brighter (people still up) | on, brighter |
| `2000_foggy` | the fog's own colour | thick | moon, cold, soft in the fog | on, in halos | on | on, brighter | on, brighter |

**03:00 Foggy is the old Night.** It holds exactly the values `main.gd` and
`house_lights.gd` use by themselves. `-- --preset-check` applies it over the
untouched scene and compares 64 values; all must be identical, on High and
Low. The old Foggy Overcast Day became 10:00 Foggy, Dusk became 17:00
Foggy and Clear Day became 10:00 Clear; the old names are still accepted in
settings files and on the command line.

### Which lights are on

Street lights, porch lights and house lamps are on at 03:00, 06:00, 17:00
and 20:00 and off at 10:00 and 13:00. Each preset decides, with these fields:

| Field | Lights |
| --- | --- |
| `street_lights_on`, `street_energy_scale` | every light named `*sodium*` or `street_*`, and the lamp heads' glow |
| `porch_lights_on`, `porch_energy_scale` | every light named `*porch*` |
| `lamp_energy_scale` | the lamps inside the player's house (0 at 10:00 and 13:00) |
| `window_glow_scale` | the neighbours' lit windows and the lamps behind them |

When a look changes, lights do not snap: their energy fades with everything
else.

## Weather: Sunny, Normal, Hazy, Foggy

| Weather | Files | What it is |
| --- | --- | --- |
| Sunny | `<time>_clear.tres` | clear sky, a little haze, sharp sun shadows by day; at night a clear sky with the moon and stars |
| Normal | none: made at load | an ordinary autumn day: the sky half covered in cloud, some haze and a little fog in the distance, the sun a little softer and its disc veiled; shadows still on by day |
| Hazy | none: made at load | a white overcast: a flat sheet of light cloud, a milky pale haze that whitens the distance, a dim, very soft sun that still casts faint shadows, bright lifted shade and washed-out colour. `--preset=1300_hazy` (alias `hazy_day`) is the hazy autumn afternoon |
| Foggy | `<time>_foggy.tres` | the foggy town: thick fog, a flat sky, soft shadowless light by day |

Normal is `LightingPresets.normal_of(clear, foggy)`: every number and colour
30 % of the way from Sunny to Foggy (`NORMAL_MIX`), then more cloud
(`sky_clouds` + 0.25), a dimmer sun disc and fewer stars, and a softer sun.
The lights (street, porch, house lamps, lit windows) and the sun's angle are
Sunny's. Tuning Sunny or Foggy tunes Normal with them; `--look-selftest`
checks that every Normal look lies between the two.

Hazy is `LightingPresets.hazy_of(clear, foggy)`: every number and colour
45 % of the way to Foggy (`HAZY_MIX`; the fog densities only 20 %,
`HAZY_FOG`, so the far end of a street still shows), then the haze, horizon and fog colours
greyed and brightened by `HAZY_LIFT` (1.25) so the distance goes white
instead of grey, a near-full cloud cover (`sky_clouds` 0.95), the sun at
40 % of the way to Foggy's energy with five times Sunny's softness, ambient
a little above the brighter of the two, and saturation and contrast below
both. The lights and the sun's angle are Sunny's.

The menus show Sunny / Normal / Hazy / Foggy. Settings files and the command line
use `clear`, `normal`, `hazy` and `foggy` (`--weather=normal`, `--preset=1300_normal`).

## Changing the look

- **F4** opens the World menu: the six times, Sunny / Normal / Hazy / Foggy, brightness,
  graphics Low / High, and FREEZE TIME.
- **F2** steps to the next time.
- A change cross-fades over 4 seconds: sky, fog, ambient, exposure, the
  key light's colour, strength and direction, and every lamp.
- **The clock.** With FREEZE TIME off, one game hour takes two real minutes
  (a day in 48 minutes). Between two of the six times the look is a blend
  of them, so morning arrives gradually, and by day the sun follows its
  real path. The clock is frozen by default.
- **F6** is a free camera for screenshots and film framing: it starts from
  the current view and flies through anything. W A S D move, Q and E go down
  and up, Shift is fast, Ctrl slow, the mouse wheel changes speed, + and -
  change the lens. F6 again returns to the player, who has not moved.
- Time, weather, frozen and brightness are kept in the build's settings
  file under `[lighting]`; graphics quality stays under `[graphics]`.

Command line: `--preset=1000_clear`, or `--time=10 --weather=clear`;
`--clock` starts with time running; `--look-selftest` fades through all
twenty-four looks, checks that Normal lies between Sunny and Foggy, checks the sun (due south at 12:15, rising about 07:00 and
setting about 17:35), runs the clock and toggles the camera and the menu.

## Indoors and outdoors

Every preset has two sets of fog, key-light, ambient and exposure values.
The house world uses the plain ones. The town world (`world_town.tscn`)
uses the **Outdoors** group, because values that suit a room light the
whole street's fog at once. That is why 03:00 Foggy can be exactly the old
Night indoors and still be tuned for the street.

Indoors, clear weather uses a gradient sky (`sky_gradient`, `sky_top_color`,
`sky_horizon_color`); foggy weather uses the flat `background_color`,
because in thick fog the sky is the fog. Colours in the files are sRGB.

Outdoors (the town) every look, fog included, uses `scripts/sky.gdshader`
with the preset's **Sky (town world only)** values:

| Value | What it does |
| --- | --- |
| `sky_top_color`, `sky_horizon_color` | the gradient; the outdoor fog colour is the haze it fades into at the horizon |
| `sky_clouds` | how much is cloud (0 clear, 1 overcast); the cover varies across the sky, so there are gaps and banks |
| `sky_cloud_lit`, `sky_cloud_shade` | the clouds' side towards the sun or moon, and the side away |
| `sky_light_glow` | the brightness round the sun or moon, also as a bright patch through thick cloud |
| `sky_sun_disc`, `sky_moon_disc` | draw the key light as the sun or as the moon (with markings and a halo) |
| `sky_stars` | stars in the gaps, fainter low down and near the moon; they twinkle |
| `sky_town_glow` | the street lights on the haze and the cloud base, low all round (night) |
| `outdoor_sky_fog` | how much the fog covers the sky outdoors (`fog_sky_affect`, and the volumetric fog's) |

The clouds drift with `SKY_WIND` (`scripts/lighting_presets.gd`). The
shader works out the clouds at half resolution and the discs and stars at
full resolution; the reflection cubemap (wet roads, windows) gets the
clouds only and updates a little each frame. `tools/sky_views.gd` renders
every look's sky from three places in the street.

## Lightmaps

The sun and the moon are one dynamic light (`BAKE_DYNAMIC`): direct light
and shadows are computed live, which is what lets the time change. Only
what does not change should be baked: the bounce light of the fixed lamps
and the shape of the rooms. The trade-off is the same as before, and
bigger now that there are eight looks: a bake holds the bounce of one
moment (the editor bakes with 03:00 Foggy's lights), so at 10:00 Clear the
direct sun is right but the baked bounce is still the night's. The presets'
ambient colour, the room probes' ambient and, on High, SDFGI carry the
difference. A lightmap per time would fix it at four times the memory and a
swap on every change; it is not done.

## Frame rate

Low, Intel HD Graphics 620, 1600x900, town world (`--town-perf --preset=<id>`):

| Look | Front door | Junction | Mill Road |
| --- | --- | --- | --- |
| 03:00 Clear | 34 | 43 | 45 |
| 03:00 Foggy | 34 | 37 | 46 |
| 06:00 Clear | 34 | 43 | 50 |
| 06:00 Foggy | 38 | 46 | 51 |
| 10:00 Clear | 33 | 40 | 49 |
| 10:00 Foggy | 39 | 51 | 61 |
| 17:00 Clear | 33 | 38 | 46 |
| 17:00 Foggy | 33 | 41 | 49 |

All eight hold 30 FPS or more. Clear weather costs a few frames (the
whole street is visible and nothing fades into fog); 10:00 Foggy is the
cheapest because every lamp is off.

## The build

`Halden Ridge Day` (feature tags `town,dayroam`) starts at 10:00 Clear on
Low, through `scripts/build_flavor.gd`. Builds are made locally and not
committed:

```bash
godot --headless --path game --export-release "Halden Ridge Day" build_town/HaldenRidgeDay.exe
game/build_town/HaldenRidgeDay.exe --headless -- --selftest
game/build_town/HaldenRidgeDay.exe --headless -- --town-selftest
game/build_town/HaldenRidgeDay.exe --headless -- --world=house --preset-check
game/build_town/HaldenRidgeDay.exe --headless -- --look-selftest
```

## Tuning a look

Open the `.tres` in the inspector, change a value, run the game with
`-- --world=town --preset=<id>`. To see all eight side by side:

```bash
godot --path game -- --world=town --preset-shots --quality=low --views=front_door,junction,living_room --out=res://screenshots/time_weather
```
