# Rally · Table Tennis 3D

Open this folder's `project.godot` in Godot 4.2 or newer and press **F5**. The scene tree is assembled at runtime. The empty 3D editor view is expected. The project uses Godot primitives, procedurally generated textures and impact sounds, and the built-in font.

## First rally

Press and hold near the lower center of the blue surface, about 70% down the window. The launcher feeds a ball that a stationary centered paddle can block. Keep dragging to move the face of the paddle. The projected ring shows where the ball sits above the table.

| Input | Action |
| --- | --- |
| Left drag or one-finger drag | Position the paddle and swing. Starting a drag also starts a waiting feed. |
| Upward stroke | Advance the paddle and brush for topspin. Faster strokes add power. |
| Short downward stroke | Open the blade for backspin. |
| Sideways stroke | Change yaw and impart sidespin. |
| Space or Serve | Start or restart the feed. |
| A or Auto return | Switch between continuous practice and a single feed. |
| C or Ball | Switch between white and orange. |
| H, F3 or Stats | Show FPS, speed in km/h and dominant spin in RPM. |
| Esc | Return to the waiting screen. |

**Rally** counts shots that land on the far half after a paddle hit. **Best** lasts for this session. The invisible launcher at the far end returns shots within its reach and sends a new ball after a miss. In single-feed mode, start each ball yourself.

## Tuning

Select the root node in `main.tscn` to change **Aim Assist**. The initial value of 0.32 blends the elevation toward a deep landing with a smaller correction toward the center. Zero disables that correction. Paddle pitch, yaw, the four-frame velocity sample and the slope of the swing plane live in `scripts/paddle.gd`.

One unit is one meter. The near end is positive Z. Dimensions live in `scripts/dimensions.gd`. The 240 Hz ball simulation in `scripts/ball.gd` uses meters per second and radians per second. It sweeps a sphere against the table, net, cord, posts and moving blade, then advances through the remaining time after impact. The blade is modeled as a finite cylinder. Drag, Magnus lift, contact friction and the launcher's feed are tuned for practice.

The Compatibility renderer uses V-Sync, one directional light, ambient fill and generated contact shadows. Actual presentation rate depends on hardware and display refresh. Use Stats to check during play.

## Verification

From this directory, with Godot on the command path, run

```sh
godot --headless --quit-after 120
godot --headless --script res://tests/verify.gd
```

The second command exercises the simulation, fast collisions, practice loop, input projection and HUD. It exits with a nonzero status on a failed check. A headless run does not measure rendered frame rate.
