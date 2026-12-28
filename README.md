# Rally · Table Tennis 3D

Open this folder's `project.godot` in Godot 4.2 or newer and press **F5**. The scene tree is assembled at runtime. The empty 3D editor view is expected. The project uses Godot primitives, procedurally generated textures and impact sounds, and the built-in font.

## First rally

Press and hold on the center line just above the near edge of the blue surface. At 1280 × 720 the opening block is near pixel (536, 365). The launcher feeds a ball that a stationary centered paddle can block. Keep dragging to move the face of the paddle. The projected ring shows where the ball sits above the table.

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

**Rally** counts shots that land on the far half after a paddle hit. **Best** lasts for this session. The red opponent tracks the incoming shot, meets it at the practice return plane and feeds another ball after a miss. In single-feed mode, start each ball yourself.

## Athlete animation

Both sides use `scripts/AthleteCharacter.gd` and the procedural meshes in `scripts/athlete_kit.gd`. One local right-handed rig faces down negative Z. The opponent rotates that rig by 180°. The dominant hand follows the handle 121 mm below the blade center. The shoulder and elbow solve a fixed-length triangle with a bend direction pointing out, down and back. The feet take alternating steps as the hips shift. During very fast drags the trailing foot can slide to stay within leg reach.

The player paddle remains the physical collision source. The red paddle in `scripts/returner.gd` anticipates each stroke with an isolated copy of the ball simulation, then follows through on the live return event. The practice launcher still determines the rebound. The visual athletes do not participate in collisions or input picking.

The camera looks over the player's right shoulder from (1.10, 2.92, 3.27) m, with gentle X tracking. At full extension the body can overlap a corner of the table. The ball renders over the player during the near approach so it stays visible. Mouse and touch rays intersect the same mathematical swing plane at any aspect ratio.

## Tuning

Select the root node in `main.tscn` to change **Aim Assist**. The initial value of 0.32 blends the elevation toward a deep landing with a smaller correction toward the center. Zero disables that correction. Paddle pitch, yaw, the four-frame velocity sample and the slope of the swing plane live in `scripts/paddle.gd`.

One unit is one meter. The near end is positive Z. Dimensions live in `scripts/dimensions.gd`. The 240 Hz ball simulation in `scripts/ball.gd` uses meters per second and radians per second. It sweeps a sphere against the table, net, cord, posts and moving blade, then advances through the remaining time after impact. The blade is modeled as a finite cylinder. Drag, Magnus lift, contact friction and the launcher's feed are tuned for practice.

The Compatibility renderer uses V-Sync, one directional light, ambient fill and generated contact shadows. Actual presentation rate depends on hardware and display refresh. Use Stats to check during play.

## Verification

From this directory, with Godot on the command path, run

```sh
godot --headless --quit-after 120
godot --headless --script res://tests/verify.gd
godot --headless --script res://tests/athletes.gd
```

The second command exercises the simulation, fast collisions, practice loop, input projection and HUD. The third checks the two rigs, grip and limb alignment, foot planting, camera framing, ray projection and synchronized returns. Both test scripts exit with a nonzero status on a failed check. A headless run does not measure rendered frame rate.
