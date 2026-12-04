# Intertidal

By **Sidhant Mishra (@mishra-sidhant)**. Built on KanaWorks_AI's **BeachSandbox**, including the shoreline solver and foam work from **Realistic Shoreline Waves** by **REBOOT16 / Enrico K.** [BeachSandbox](https://github.com/kanaworksai-hue/beach-sandbox/tree/c2c460772f60a008a7018667605548c72230de38) · [Realistic Shoreline Waves](https://reboot16.itch.io/godot-rsw)

A deformable beach for Godot 4.7.2. Footsteps push sand into a rim, incoming waves wash over the new shape, and receding water leaves foam and darker sand behind. The beach takes its lighting and shadows from your game's scene.

[**Download the addon ZIP**](https://github.com/mishra-sidhant/Intertidal/releases/latest/download/intertidal-addon.zip) · [Release notes](https://github.com/mishra-sidhant/Intertidal/releases/latest)

![A trail of footprints in rippled wet sand, rendered in Godot](docs/media/footprint-trail.jpg)

| Wind and incoming swash | A walking rig contacting the bed |
| --- | --- |
| ![A thin wave runs up the beach as the wind changes](docs/media/wind-and-swash.gif) | ![Animated feet crossing shallow water and leaving tracks](docs/media/foot-contacts.gif) |

[Watch or download the full 1080p capture](docs/media/intertidal.mp4?raw=1) · [Asset credits](CREDITS.md)

## Install in an existing game

1. Use Godot **4.7.2**, **Forward+** and a **Vulkan-capable GPU**. This is the configuration tested on Windows. The solver requires a RenderingDevice with compute support.
2. Copy [`addons/intertidal/`](addons/intertidal/) into your project at **`res://addons/intertidal/`**. If you have the addon ZIP, extract it beside your game's `project.godot`. It already contains the `addons/` prefix. Keep the folder name because the resource paths use it.
3. Drag [`sand.tscn`](addons/intertidal/sand.tscn) into your 3D level. The default root is named `Sand`. Use unit scale. The interactive square extends from local `(0, 0)` to `(8.192, 8.192)` in X/Z metres, with the sea toward **−Z**. The surrounding beach is scenery.
4. Run the level with your camera, sky or environment, and a shadow-enabled light. The surface builds when the scene starts. For a first look with the beach at the world origin, place a camera at `(5.42, 1.57, 6.42)` looking at `(3.74, 0.04, 3.12)`.

This is a runtime scene. Copying the folder completes installation. The demo, tests and media are optional. To try the complete example, open the repository's [project.godot](project.godot) in Godot and press **F5**.

## Make a footprint

Attach this example to a level with a child named `Sand`. Call it on a foot plant. A zero heading points toward local −Z. The method returns `false` when the contact or its displaced rim would cross the edge of the simulation.

```gdscript
extends Node3D

@onready var beach = $Sand

func plant_foot(world_position: Vector3, heading_in_beach_radians: float, left: bool) -> bool:
    var local_pos: Vector3 = beach.to_local(world_position)
    return beach.footprint(Vector2(local_pos.x, local_pos.z), heading_in_beach_radians, left, 0.038)
```

For animated humans, attach a **SandContact3D** marker at the sole under each foot's **BoneAttachment3D**. Assign the beach, choose the left or right foot, and set the patch width and length in metres. Set **Forward Source** to the actor if the bone's −Z points away from its walking direction. Run the animation on physics ticks. [Working rig example](demo/walker.gd)

For a weighted prop, enable **Ground Collision** on the beach before the scene starts. Give the rigid body a collision shape and place a **SandContact3D** pad at its underside. The marker reads the rigid body's mass. Use **Load Fraction** for multiple supports, such as 0.25 for each of four equally loaded pads. Animated characters use the marker's **Mass Kg**. A moving support can also impart momentum to shallow water. The physics model covers surface indentation, erosion, slumping and shallow-water flow. Floating rigid bodies require separate buoyancy logic.

Set `beach.wind_velocity` in local X/Z metres per second and `beach.sim.tide` in metres. Wind drives short ripples, water currents and loose dry sand. The incoming swell is controlled independently by `beach.sim.waves`. For digging, piling, pouring and custom contact shapes, see the [beach API](addons/intertidal/sand.gd) and [solver methods](addons/intertidal/sim/beach_sim.gd).

![Close-up of a scallop shell and grains on the damp beach](docs/media/shell-detail.jpg)

## Tune performance

| Simulation Resolution | Sand / water cells | Sand cell width | Solver GPU median / p95 | Whole frame median / p95 |
| --- | --- | ---: | ---: | ---: |
| Full | 768² / 384² | 10.7 mm | 0.290 / 0.492 ms | 1.540 / 1.889 ms |
| Economy | 256² / 128² | 32 mm | 0.046 / 0.060 ms | 1.189 / 1.529 ms |

Measured on a desktop RTX 5070 Ti in Godot 4.7.2 Forward+, Vulkan, at 1920 × 1080. Each preset ran the same camera path for 1,800 frames after warm-up, with VSync off, one 60 Hz simulation tick per frame and a footprint every 30 frames. These timings cover the beach demo on this machine. The weather test separately exercises a walking rig and a 60 kg prop.

- **Start with the shot.** Select **Full** for sole and toe detail. Select **Economy** for distant beaches and broad contact patches. Set **Simulation Resolution** in the inspector before running. Each preset configures cell spacing and the water time step together.
- **Enable collision where gameplay uses it.** The optional ground collider uses a 128² height map with 6.4 cm spacing. At 60 physics ticks per second it can refresh ten times per second. Increasing `beach.sim.pick_every` from 6 to 12 halves readback frequency and increases latency for contacts, height queries and collision.
- **Budget active patches.** Each beach instance owns GPU grids and advances independently. Keep active patches near interactions. A distant decorative shoreline can use static geometry. Calling `beach.set_physics_process(false)` pauses that instance, including water and queued edits, until you resume it.
- **Measure rendering and simulation separately.** If solver time is already small, try a lower 3D render scale or a shorter directional shadow distance in your game and compare the image at your actual camera angle. Warm the scene before measuring and include moving bodies and your final light setup.

## Demo and checks

| Control | Action |
| --- | --- |
| 1 / 2 / 3 | Footprint trail, shell close-up, shoreline overview |
| 5 / B | Toggle the walker / drop a 60 kg sliding weight |
| W | Cycle calm, breeze and stronger opposing wind |
| F / D / P, then left mouse | Footprint, dig or pile |
| Right drag / wheel / arrows | Orbit, zoom or pan |
| Space / H | Pause simulation / show controls |

Run from the repository root with Godot on your path. The physics checks need a graphics device. They verify sand and water conservation, wind setup, object shadows, foot plants and rigid-body contact.

```sh
godot --headless --import
godot --rendering-driver vulkan --disable-vsync --audio-driver Dummy --script res://tests/review.gd -- --samples=1800
godot --rendering-driver vulkan --disable-vsync --audio-driver Dummy --script res://tests/review.gd -- --economy --samples=1800
godot --rendering-driver vulkan --disable-vsync --audio-driver Dummy --script res://tests/weather.gd
```

To create the addon-only archive, run `python tools/package_addon.py` with Python 3. The resulting `dist/intertidal-addon.zip` contains the runtime folder, import settings and notices.

## License and shipping

**Required when shipping the addon or a substantial portion of it.** Intertidal's original code and original assets are available under MIT, including for commercial and closed-source games. Preserve the applicable copyright and permission notices. The simplest way is to ship the addon's **LICENSE** and **THIRD_PARTY.txt** beside your executable or reproduce their contents in your game's third-party notices. Godot can omit plain-text files during export, so check the distributed build. [MIT license](LICENSE) · [Runtime notices](addons/intertidal/THIRD_PARTY.txt)

For an in-game notices page that reads the files from the PCK, open the export preset's **Resources** tab and add `addons/intertidal/LICENSE, addons/intertidal/THIRD_PARTY.txt` to the non-resource include filter. Your page can then read both files with `FileAccess`. [Godot export filters](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html#resource-options)

**Requested on-screen credit.** If your game has a credits screen, we'd appreciate this line. It is optional under MIT.

> Intertidal by Sidhant Mishra (@mishra-sidhant). Built on BeachSandbox by KanaWorks_AI and Realistic Shoreline Waves by REBOOT16 / Enrico K.

Lennart Demes (ambientCG) created the CC0 sand scans, and Greg Zaal (Poly Haven) created the demo's CC0 sky. We credit both by choice. Cesium created the CC BY 4.0 walker, which ships only with the demo. If you distribute the walker or footage depicting it, include its attribution and license link and identify changes. Rights to the Cesium logo are governed separately. The credits also identify David Hoskins's shader hash and the research behind the water and footprint models. [Credits and reuse by asset](CREDITS.md)
