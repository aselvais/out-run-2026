# Sundown Run

A fast arcade driving game in the spirit of mid-80s sprite-scaling racers, built in Godot 4.
The road, hills and camera are real 3D; everything else is pixel art placed in the 3D scene and
rendered at one-third resolution, so it looks like an old arcade cabinet but with true depth.

![Title screen](docs/screenshots/menu.png)

## The stage

Stage 1 is a single run of about 24 km against the clock, through three zones that fade into
each other.

| Palm Coast | Rock Canyon | Flower Fields |
| --- | --- | --- |
| ![Palm Coast](docs/screenshots/palm-coast.png) | ![Rock Canyon](docs/screenshots/rock-canyon.png) | ![Flower Fields](docs/screenshots/flower-fields.png) |
| Beach, ocean and palm avenues under a striped sunset. | Cliff walls close on both sides, cacti and warning signs. | Oak avenues, hay bales, fences, windmills and flowered meadow. |

## How it plays

- You start with 60 seconds. Each of the two checkpoints (at the entrance to the canyon and to
  the fields) adds 20 seconds. Cross the goal before the timer runs out.
- Two gears: LO pulls hard but tops out early; HI reaches top speed but is sluggish from low
  speed, so shift back down after a crash.
- Bends push the car toward the outside. Going off-road slows you down, hitting scenery spins
  you out, and rear-ending traffic costs you speed.
- The car turns through five drawn views, and its sprite is cut into 16 depth layers so it has
  real parallax as it yaws.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Accelerate | Up / W | A |
| Brake | Down / S | B |
| Steer | Left, Right / A, D | Left stick or D-pad |
| Shift LO / HI | Space / Shift | X |
| Sound on / off | M | |
| Restart stage | R | |
| Back to menu | Esc | Back |
| Jump to coast / canyon / fields (preview) | 1 / 2 / 3 | |

Sound can also be switched from the main menu; the choice is saved between sessions.

## Running it

1. Install [Godot 4.7](https://godotengine.org/) or newer.
2. Open `project.godot` in the editor.
3. Press F5. The main scene is `scenes/menu.tscn`.

## Project layout

| Path | What it holds |
| --- | --- |
| `scenes/` | `menu.tscn` and `level1.tscn`; both are thin and build themselves from script. |
| `scripts/level.gd` | The stage: car physics, traffic, scenery zones, camera, checkpoints. |
| `scripts/track.gd` | Builds the 3D road from a list of segments (length, turn, height change). |
| `scripts/hud.gd`, `scripts/menu.gd` | HUD overlay and title screen. |
| `scripts/controls.gd` | Input actions and the saved sound setting. |
| `scripts/engine_audio.gd` | Synthesised engine, skid and crash sound; there are no audio files. |
| `shaders/` | Road stripes, zone-blended ground, and the scrolling horizon. |
| `assets/` | Pixel art: cars, roadside props and horizon backdrops. |
| `addons/godot_ai/` | Third-party editor plugin used during development (see its own licence). |

To change the course, edit `SEGMENTS` at the top of `scripts/level.gd`.

## Credits

- Pixel art generated with [SpriteLab](https://spritelab.dev); the car was recoloured by hand.
- An original game inspired by the 1986 arcade driving genre. It uses no assets from any
  existing game.
