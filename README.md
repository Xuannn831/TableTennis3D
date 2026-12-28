# Rally · First person

Open project.godot in Godot 4.2 or later and press F5. The scene is assembled at runtime. Simplified Chinese is the default. Select English from the menu or pause panel to switch. Press F11 to toggle fullscreen. The bundled Noto Sans CJK SC subset is licensed under the SIL Open Font License in fonts/OFL.txt. See [Quick start in Chinese and English](docs/Quickstart.txt).

## Play

Start with **Free practice**. The red player serves again after a miss. There is no scoring in practice. Match play uses a single game to 11, win by two. Service changes every two points and every point from 10–10. A valid let replays the point. The game checks bounces, volleys, net faults and outs. It does not attempt to adjudicate concealed serves or hand contact with the table.

The small ellipse predicts the bounce. Place the paddle at the center of the large brackets and block. As they turn green, try a short stroke. Look at the upper right for incoming spin and the lower left for the last return. The predictor copies the actual 240 Hz trajectory once per incoming shot. Late net and edge contacts may change its accuracy.

| Input | Action |
| --- | --- |
| Move mouse | Move the blade in the reachable area, no button needed |
| R | Toggle absolute position and captured relative motion |
| Wheel up / down / middle click | Close / open / reset blade angle |
| Short upward or downward brush | Topspin or backspin |
| Left or right swipe | Direction and sidespin. Diagonals combine spins |
| Slight downward touch | Take pace off for a shorter ball |
| Fast forward stroke on a high ball | Smash |
| Open by about 10° and brush upward | Lob |
| Space / Enter | Start match or quick serve |
| Click or tap then swipe through descending ball | Manual serve |
| Esc | Pause, release cursor, set assistance, relative sensitivity, body view, restart or change mode |
| G / H / M / C | Toggle guides / diagnostics / sound / ball color |
| P | Toggle full or 60% internal 3D resolution. UI stays at native resolution |

Touch drag is supported for compatible input devices. The release targets Windows x64. No mobile build or physical touchscreen test is included.

## Mechanics

The fixed camera sits at (0, 1.61, 2.13) m and looks down 24°. The local head is culled. The full-body mode runs legs, hips, both arms and shoulder motion. The lighter view hides the torso, off arm and legs. Both use the same collision paddle. The arm solves a two-link chain with an external elbow pole, a rotating grip and automatic forehand/backhand crossover. The turn of the wrist is visual. The double-sided blade remains available during crossover.

A mouse ray intersects the sloped swing plane. The reachable rectangle is clamped to ±1.03 m laterally and 0.866–1.53 m in height. Physical paddle speed is capped at 9 m/s. Four rolling 1/60 s samples at 240 Hz measure gesture velocity separately from assistance. Mouse sensitivity scales relative input. The assist slider defaults to 0.72. Zero disables proximity correction and lateral centering. All levels keep the semi-simulation launch model.

The ball uses a 20 mm radius, gravity, quadratic drag, spin decay and a Magnus term. A swept sphere tests table, cord, fabric, posts and moving blade. Impact uses a friction impulse for a thin spherical shell and 0.88 restitution on the table. The player's outgoing velocity combines that contact with a calibrated launch elevation, blade normal, incoming spin and stroke velocity. Once released the ball follows free flight. Player serve and AI strokes have their own launch model. These are gameplay approximations. Speeds and spin are simulated quantities without laboratory calibration.

The red paddle forecasts after 260 / 150 / 75 ms on Easy / Medium / Hard. It has finite acceleration, variable spin estimates and placement errors. Free practice uses a quicker recovery and controlled feeds including sidespin. The camera, lighting, textures, court, athlete meshes, trail, impact pools and sound buffers are generated locally.

## Reproduce the checks

Run from the project root. The headless checks exercise gameplay logic. Only the last command below measures real rendered frame times and requires a graphical session.

```sh
godot --headless --quit-after 60
godot --headless -s tests/verify.gd
godot --headless -s tests/athletes.gd
godot --headless -s tests/match.gd
godot --headless -s tests/feedback.gd
godot --headless --fixed-fps 60 -s tests/live.gd
godot --headless --fixed-fps 60 -s tests/inputs.gd
godot --headless -s tests/flight.gd
godot --headless -s tests/strokes.gd
godot --headless -s tests/accuracy.gd -- 0.72
godot --headless --fixed-fps 60 -s tests/rallies.gd -- relative
godot --headless --fixed-fps 60 -s tests/rallies.gd -- matches
godot --disable-vsync --resolution 1280x720 -s tests/rallies.gd -- bench
```

Flight and stroke logs are saved as flight.csv and strokes.csv under Godot's user data directory. The stroke fixture uses a real viewport pointer sequence and a reproducible post-bounce ball. The rally driver uses viewport inputs and reads the on-screen aid with a programmed delay. It does not set ball velocity. Match mode introduces deliberate position errors. Results do not measure human skill.

For the Windows Desktop preset install matching export templates, create a build directory and run the command below. The EXE embeds the game data. Copy docs/Quickstart.txt to build/README.txt and fonts/OFL.txt to build/OFL.txt for distribution.

```sh
godot --headless --export-release "Windows Desktop" build/TableTennis3D.exe
```
