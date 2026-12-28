# Rally · Table Tennis 3D

Open this folder's `project.godot` in Godot 4.2 or newer and press **F5**. The scene tree is assembled at runtime. The empty 3D editor view is expected. The project uses Godot primitives, procedurally generated textures and impact sounds, and the built-in font.

## Singles

Select Easy, Medium or Hard and press **Play**. Blue serves first. A lime dot identifies the server. The match is one game to 11, win by two. Service changes every two points, then every point from 10–10. A net clip on an otherwise valid serve replays the point with the same server.

**Your first serve** — Press **Space** or select **Quick serve**. Your paddle will toss and strike automatically. Hold the left mouse button and move the paddle into the path of the returning ball after it bounces on your side.

**Manual serve** — Press just below the waiting ball and hold. Wait until it passes the top of its toss, then drag a short distance up through the falling ball. At 1280 × 720, try starting near (542, 410) and moving toward (536, 365) about half a second after pressing. A sideways brush adds sidespin. A missed toss costs a point.

| Input | Action |
| --- | --- |
| Left drag or one finger | Move the paddle and swing |
| Up or down stroke | Add topspin or backspin |
| Lateral stroke | Aim across the table and add sidespin |
| Space or Enter | Start from the menu or use Quick serve before a toss |
| Esc or Pause | Pause, resume, restart or adjust sensitivity and aim assist |
| C | Switch the ball between orange and white |
| M or Mute | Toggle all effects and point chimes, including while paused |
| H or F3 | Show FPS, speed and spin |

## Match simulation

The game models the singles scoring and bounce rules, including wrong-side service, volleys, lets, outs, net faults and double bounces. The toss starts behind the end line and the paddle can strike only on descent. The simulator controls the toss and does not adjudicate physical umpiring details such as a concealed serve or free-hand contact with the table.

Both paddles use swept collision checks. The red athlete follows the AI paddle, which runs a separate simulation of the incoming shot after its reaction delay. Incorrect spin estimates can lead to missed shots. A real blade contact is required before the AI can direct a return.

| Level | Reaction | Travel cap | Acceleration cap | Spin estimated |
| --- | --- | --- | --- | --- |
| Easy | 260 ms | 2.0 m/s | 10 m/s² | 32% |
| Medium | 150 ms | 3.4 m/s | 19 m/s² | 74% |
| Hard | 75 ms | 5.2 m/s | 33 m/s² | 99% |

## Athlete animation

Both sides use `scripts/AthleteCharacter.gd` and the procedural meshes in `scripts/athlete_kit.gd`. One local right-handed rig faces down negative Z. The opponent rotates that rig by 180°. The dominant hand follows the handle 121 mm below the blade center. The shoulder and elbow solve a fixed-length triangle with a bend direction pointing out, down and back. The feet take alternating steps as the hips shift. During very fast drags the trailing foot can slide to stay within leg reach.

The player paddle remains the physical collision source. The red paddle in `scripts/returner.gd` anticipates each stroke with an isolated copy of the ball simulation, then follows through on a swept paddle impact. The visual athletes do not participate in collisions or input picking.

The camera looks over the player's right shoulder from (1.10, 2.92, 3.27) m, with gentle X tracking. At full extension the body can overlap a corner of the table. The ball renders over the player during the near approach so it stays visible. Mouse and touch rays intersect the same mathematical swing plane at any aspect ratio.

## Tuning

Select the root node in `main.tscn` to change **Aim Assist**. The initial value of 0.32 blends the elevation toward a deep landing with a smaller correction toward the center. Zero disables that correction. Paddle pitch, yaw, the four-frame velocity sample and the slope of the swing plane live in `scripts/paddle.gd`.

One unit is one meter. The near end is positive Z. Dimensions live in `scripts/dimensions.gd`. The 240 Hz ball simulation in `scripts/ball.gd` uses meters per second and radians per second. It sweeps a sphere against the table, net, cord, posts and moving blade, then advances through the remaining time after impact. The blade is modeled as a finite cylinder. Drag, Magnus lift, contact friction and shot parameters are tuned for play.

The Compatibility renderer uses V-Sync, one directional light, ambient fill and generated contact shadows. Actual presentation rate depends on hardware and display refresh. Use Stats to check during play.

## Verification

From this directory, with Godot on the command path, run

```sh
godot --headless --quit-after 120
godot --headless --script res://tests/verify.gd
godot --headless --script res://tests/athletes.gd
godot --headless --script res://tests/match.gd
godot --headless --script res://tests/feedback.gd
godot --headless --fixed-fps 60 --script res://tests/live.gd
```

The tests cover ball physics, controls, both IK rigs, camera projection, AI paddle contact and movement limits, serving, scoring, pause and restart. The live test runs the main scene using Godot's scheduler and sends mouse, touch and keyboard input through the viewport. A failed check returns a nonzero exit status. Headless tests do not measure rendering performance.

## Impact feedback

The trail is white for flat shots, orange-red for topspin, cyan for backspin and violet for sidespin. Hard strokes can pause the simulation for 6–9 ticks (25–37.5 ms). Camera offsets decay independently. Ripples and sparks use fixed pools, and the six PCM sounds are synthesized at startup.

The Windows Desktop preset embeds the PCK into a single 64-bit Windows executable. It requires the matching Godot Windows export templates.
