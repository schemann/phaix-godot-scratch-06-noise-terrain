# Noise Terrain from Scratch

Project files for tutorial 06 of the Godot From Scratch series by Phaix on YouTube (https://www.youtube.com/@Phaix).

Noise terrain from scratch in Godot 4: value noise, smoothing, gradient (Perlin) noise and octaves written in GDScript, a SurfaceTool mesh with colors by height and slope, a collision to walk on, and FastNoiseLite as the measured comparison.

![Screenshot](screenshot.png)

## Steps

Every step of the video is its own folder in `steps/`, the exact state at the end of that
part. Open the project in Godot 4.8, then open `steps/<step>/main.tscn` and press F6 to run
that step. The project's main scene is the final step.

| Folder | Part of the video |
|---|---|
| `steps/step_00_start` | Starting point (the project the video starts from) |
| `steps/step_01_value_noise` | Step 1 - Value noise |
| `steps/step_02_smoothing` | Step 2 - Smoothing |
| `steps/step_03_gradient_noise` | Step 3 - Gradient noise |
| `steps/step_04_octaves` | Step 4 - Octaves |
| `steps/step_05_mesh` | Step 5 - Mesh |
| `steps/step_06_colors` | Step 6 - Colors |
| `steps/step_07_walk` | Step 7 - Walk |
| `steps/step_08_fast_noise_lite` | Step 8 - FastNoiseLite |

## Controls

- R makes the next map; the same map number always gives the same map.
- From `step_07_walk`: W, A, S, D or the arrow keys run, a click into the game catches the mouse and it turns the camera, Escape lets it go, C switches between the player and the overview.
- In `step_08_fast_noise_lite`, F switches between our noise and FastNoiseLite. There is no gamepad input.

## Tests

```sh
godot --headless --path . -s res://tests/run_tests.gd
```

## Support

Support the channel: https://ko-fi.com/phaix or https://github.com/sponsors/schemann

## License

Code and scenes: MIT (see LICENSE).
The figure: Animated Characters Protagonists by Kenney (www.kenney.nl, https://kenney.nl/assets/animated-characters-protagonists), CC0, see character/License.txt.
The scenery: Nature Kit by Kenney (www.kenney.nl, https://kenney.nl/assets/nature-kit), CC0, recoloured, see assets/nature-kit/License.txt.
