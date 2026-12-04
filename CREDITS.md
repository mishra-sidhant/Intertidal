# Credits and reuse

**Intertidal by Sidhant Mishra (@mishra-sidhant).** The project builds on the work credited below. The MIT license covers original Intertidal contributions, including its scripts, shaders, demo scenes and procedural mineral, variation and foam textures. Third-party works retain their respective terms. [Intertidal repository](https://github.com/mishra-sidhant/Intertidal) · [MIT license](LICENSE)

| Files | Source and changes | License |
| --- | --- | --- |
| `addons/intertidal/sim/beach_sim.gd`, `kernels.gd` | **KanaWorks_AI (kanaworksai-hue)** created *BeachSandbox*, the source of the coupled GPU sand and water simulation. Intertidal adapted its GPU orchestration, moving bed, erosion, deposition and slumping. [Pinned source](https://github.com/kanaworksai-hue/beach-sandbox/tree/c2c460772f60a008a7018667605548c72230de38) | MIT. [Full notice](addons/intertidal/THIRD_PARTY.txt) |
| Water and foam kernels in `sim/kernels.gd` | **REBOOT16 / Enrico K.** created *Realistic Shoreline Waves*. Its water step, boundary treatment and foam-source model came into Intertidal through BeachSandbox. [Original project](https://reboot16.itch.io/godot-rsw) · [BeachSandbox's attribution](https://github.com/kanaworksai-hue/beach-sandbox/blob/c2c460772f60a008a7018667605548c72230de38/THIRD_PARTY.md) | MIT. [Full notice](addons/intertidal/THIRD_PARTY.txt) |
| `hash12` in `sim/kernels.gd` | **David Hoskins**, *Hash without Sine*. The solver uses his hash to vary the local slumping threshold. [Original shader](https://www.shadertoy.com/view/4djSRW) | MIT. [Full notice](addons/intertidal/THIRD_PARTY.txt) |
| `addons/intertidal/art/fine_sand*`, `shell_bank*` and `demo/art/razor_*.obj` | Ground055S and Ground056 by Lennart Demes / ambientCG. Material channels are packed for Godot, and the razor-clam fragments derive from the shell-bank scan. [Ground055S](https://ambientcg.com/view?id=Ground055S) · [Ground056](https://ambientcg.com/view?id=Ground056) | [CC0 1.0](https://docs.ambientcg.com/license/) |
| `demo/art/blouberg.hdr` | *Blouberg Sunrise 2* by Greg Zaal / Poly Haven. The demo adjusts the brightest region so its directional light can provide the direct sun. [Original HDRI](https://polyhaven.com/a/blouberg_sunrise_2) | [CC0 1.0](https://polyhaven.com/license) |
| `demo/art/CesiumMan.glb`, `CesiumMan_0.jpg` | **Cesium** created *Cesium Man* (© 2017 Cesium), distributed through the Khronos Group's glTF Sample Assets. The GLB is unmodified. Godot extracts its embedded texture. The demo scales, animates and positions the model at runtime. Cesium retains its trademark rights in the logo. [Model and upstream credits](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CesiumMan) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [Cesium mark notice](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/main/LICENSES/LicenseRef-LegalMark-Cesium.txt) |

The screenshots and clips in `docs/media/` are native Godot captures of the demo. Intertidal's own contributions to these bundled captures are available under the project's MIT license. The walking clip and full recording depict Cesium Man and carry the model credit below. The logo remains subject to the Cesium mark notice. For your own renders, depicted assets can have their own terms. We welcome a credit if you show work made with Intertidal.

## Methods and acknowledgments

- **Alexander Kurganov and Guergana Petrova** developed the 2007 central-upwind method used by the shoreline solver. [Shallow-water paper](https://math.umd.edu/~tadmor/centpack/publications/files/KT%20positive%20SW%20CMS2007-centpack.pdf)
- **Robert W. Sumner, James F. O'Brien and Jessica K. Hodgins** described heightfield contact and material redistribution in *Animating Sand, Mud, and Snow* (1999), a design reference for Intertidal's footprints. [Paper and publication details](https://graphics.cs.cmu.edu/?p=622)
- **Bubblebird Studio** created *Sandcastle*, which KanaWorks_AI credits as visual inspiration for BeachSandbox. [Upstream acknowledgment](https://github.com/kanaworksai-hue/beach-sandbox/blob/c2c460772f60a008a7018667605548c72230de38/README.md) · [Sandcastle](https://www.sandcastlegame.com/)
- **Juan Linietsky, Ariel Manzur and the Godot Engine contributors** created the engine used here. When distributing the engine with a game, follow Godot's own license and third-party notice guidance as well. [Godot licensing](https://godotengine.org/license/)

## Credits to carry into a game

**Addon only.** Include [LICENSE](addons/intertidal/LICENSE) and [THIRD_PARTY.txt](addons/intertidal/THIRD_PARTY.txt) in your shipped notices. Both files are in the runtime ZIP.

**Optional credits-screen line**

> Intertidal by Sidhant Mishra (@mishra-sidhant). Built on BeachSandbox by KanaWorks_AI and Realistic Shoreline Waves by REBOOT16 / Enrico K.

**If you also ship or show the walking model**, the following credit describes the version bundled here. Update the changes line if you further adapt it.

> Cesium Man © 2017 Cesium. Model used under Creative Commons Attribution 4.0 International. The original model is animated and scaled in Godot. Cesium retains its rights in the logo. [Source](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CesiumMan) · [License](https://creativecommons.org/licenses/by/4.0/) · [Mark notice](https://github.com/KhronosGroup/glTF-Sample-Assets/blob/main/LICENSES/LicenseRef-LegalMark-Cesium.txt)
