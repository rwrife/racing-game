# Slipstream 96

**[Play in your browser](https://rwrife.github.io/racing-game/?play)** · [Watch the widescreen gameplay clip](https://rwrife.github.io/racing-game/media/onboard.mp4?v=2bd47d80) · [Original prompt](#original-prompt)

The game opens on the same live, grainy wide-angle view from above the driver's helmet that you race with. Choose **Start** or, outside the browser, **Exit** (arrow keys or W/S plus Enter, mouse, touch or a controller). You start last on a ten-car standing grid. The nine rivals get a quicker launch at green. You have three laps of a 4.43 km circuit to pass them and weave through slower traffic. Cross the line to finish and the car drives itself while the results show, until you restart. The challenge behind the game was to make a live, steerable race look like a grainy onboard recording.

Built in **Godot 4.8** with GitHub Copilot using **Astra 6.3** (GPT-6.3 Astra).

## Source video vs. game

Each clip shows the **supplied recording** on the left, an **earlier playable build** in the middle and the **current build** on the right. The game normally runs in widescreen. For comparison, both game captures are center-cropped to the recording's portrait framing. The clips line up similar landmarks, not identical laps or traffic. The audio comes from the current game.

### The straight

[![Three moving views of the approach to the overhead signs: source video, early build and current build](media/straight.webp)](https://rwrife.github.io/racing-game/media/straight.mp4?v=ab974ba9)

[Watch the 5-second comparison with sound](https://rwrife.github.io/racing-game/media/straight.mp4?v=ab974ba9). About two seconds in, watch the markings on the gold helmet as the driver glances toward the right mirror. The sky reflection brightens as the car leaves the trees, but the low cloth strap stays matte. The first bridge carries a fictional **Bramwick Lager** sign with a hop crest, faded paint and rain streaks.

### The Ferris wheel chicane

[![Source, early build and current build braking and turning through the Ferris wheel chicane](media/chicane.webp)](https://rwrife.github.io/racing-game/media/chicane.mp4?v=7ef8a481)

[Watch the 8-second comparison with sound](https://rwrife.github.io/racing-game/media/chicane.mp4?v=7ef8a481). The driver glances down at the gauges before braking. Watch the red gloves roll over the wheel as the car changes direction, then follow the highlights on the front suspension as each wheel moves.

An independent AI critic compared 14 track locations and additional surface samples against the reference. Its subjective overall rating rose from 72% to 85% over six rounds. A later review of the 3D helmet and skyline changes rated those frames 86%. These are visual judgments, not pixel-similarity scores. The source still has richer gold reflections and less repetitive trackside scenery.

## Driving

Use a browser with WebGL 2 and WebAssembly. The timing display is hidden by default so the view stays clear. **Pause** to see the first eight characters of the running GitHub Pages commit. Reload the page after a deployment to start the new build.

**Phone:** Hold **GAS** with your right thumb once the lights go out and steer with the arrows under your left thumb. Slide from **GAS** to **BRAKE** or between arrows without lifting. Tap **TIME** for position, lap, speed and elapsed time. The pause menu lets you resume or restart. Both orientations work; landscape gives you a wider view of the circuit.

**Desktop:** Click the game to give it keyboard focus and enable sound. The cars are held on the grid through the countdown, then hold **W** or the right trigger as the lights go green.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Throttle | W / Up | Right trigger |
| Brake | S / Down / Space | Left trigger |
| Steer | A, D / Left, Right | Left stick |
| Toggle timing, position and speed | Tab | Back |
| Pause / resume | Esc / P | Start |
| Restart | R | Y |
| Fullscreen | F / F11 | — |

The car follows the general direction of the circuit and limits speed through corners. Steer into bends to counter drift and brake to tighten your line. Listen for the tires starting to squeal under heavy braking or cornering. A collision pushes the car back immediately, but the camera absorbs the hit more gradually.

Once you're 350 m past the start line, slower cars appear ahead even if you're still chasing the pack. They travel alone or in groups of two or three. Their pace, spacing and liveries vary each race. These backmarkers can make contact and cost you time, but only the original nine rivals count toward your position.

Try putting just one wheel over the white line. A raised kerb kicks that wheel up; loose ground slows the car, rattles under the tire and sprays grit from that side. Fresh specks pile up on the lens while airflow pushes older marks outward and carries them away. They clear faster at speed and stay put when stopped. Restarting cleans the lens. [See and hear it in the 13-second onboard clip](https://rwrife.github.io/racing-game/media/onboard.mp4?v=2bd47d80).

## How the onboard view works

The game renders the race in real time. It does **not** play video behind the cockpit or need the recording to run.

| System | Implementation |
| --- | --- |
| Circuit and rivals | [circuit.gd](circuit.gd) builds a closed 3D course from a curve, with barriers, grandstands, trees and a Ferris wheel. [geometry.gd](geometry.gd) batches mesh surfaces by material. [formula.gd](formula.gd) builds the rival cars. |
| Handling and sound | [race.gd](race.gd) tracks distance along the circuit, lateral drift, AI passing, impacts and per-wheel surface contact. Speed, braking and slip drive the synthesized engine, wind, squeal and gravel sounds. |
| Steering | [cockpit.gd](cockpit.gd) anchors the gloves to the turning wheel. As a wrist rolls over the rim, the fingers come into view without a crossfade. The sleeves pivot from the cuffs toward fixed elbows. |
| Suspension and road | Each front wheel moves six links between its hub and fixed chassis mounts. [suspension.gdshader](suspension.gdshader) shades their rounded steel surfaces and smooths the edges and highlights. [road.gdshader](road.gdshader) adds wear, patches and rubber buildup. [speed.gdshader](speed.gdshader) places shadows under the moving tires, and [rubber.gdshader](rubber.gdshader) handles flex and dirt pickup. |
| Helmet | [helmet.gd](helmet.gd) renders a shaped 3D shell through a second camera with the same perspective. The helmet turns into bends and tips forward under braking. During steady driving, the driver occasionally checks either mirror or the gauges without turning the player's view. [crown.gdshader](crown.gdshader) uses the reflected sky direction, surface wear and track shadows to light the paint. [near_focus.gdshader](near_focus.gdshader) softens the close silhouette. |
| Camera | [lens.gdshader](lens.gdshader) combines wide-angle distortion, exposure, bloom, chromatic aberration, backlit foliage and film grain. It layers grit on each side of the lens and moves the oldest flecks outward as air flows over the camera. |

## Run from source

Install the standard [Godot 4.8 editor](https://godotengine.org/download/archive/4.8-stable/) and open `project.godot`, then press **F5**. Alternatively, with `godot` on your path:

```sh
git clone https://github.com/rwrife/racing-game.git
cd racing-game
godot --headless --import
godot
```

Run the regression checks from the project root:

```sh
godot --headless --script tests/race_test.gd
godot --headless --script tests/start_test.gd
```

These exercise steering and hand movement, suspension travel over kerbs, braking, multi-touch input, collisions, backmarker traffic and scoring across laps, camera motion, one-sided lens buildup and clearing at speed, tire audio, pause, finish and restart.

## Build and publish

Install the **matching 4.8 stable export templates** in Godot's **Editor → Manage Export Templates**. Both targets are defined in [export_presets.cfg](export_presets.cfg). Generated builds stay under `build/` and are not committed.

### Web / GitHub Pages

```sh
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python3 -m http.server 8000 --directory build/web
```

Open [localhost:8000](http://localhost:8000/). Serve the files over HTTP rather than opening `index.html` directly. The web export uses Godot's Compatibility renderer and a single-threaded WebAssembly runtime, so it doesn't need cross-origin isolation headers.

[The Pages workflow](.github/workflows/pages.yml) verifies the pinned editor and templates, runs the regression checks and deploys the game and videos on pushes to `main`. The [launcher](.github/launch.html) requests a fresh `play.html` on each visit. Godot exports the game package, engine and audio files under commit-specific names so a browser can't mix builds.

To publish a fork, choose **Settings → Pages → Source → GitHub Actions**, run **Publish Slipstream 96**, and update the play and video links for your fork.

### macOS

```sh
mkdir -p build
godot --headless --export-release macOS "build/Slipstream 96.app"
open "build/Slipstream 96.app"
```

The macOS preset produces a universal, ad-hoc signed app for local play. It is not notarized.

## Original prompt

<details>
<summary>Show the original request, supplied with the onboard recording</summary>

> create an indy car like racing game that looks just like this video using godot, it should be a near first person perspective (above the head) and look like the video is coming from an action camera attached to the driver, the video should look graining, somewhat over exposed, have head movements and have the camera light bloom effect to make it look as real as possible, including wide angle camera lens distortion on the sides (which you can't see in the video because of the crop), use blender or any other tools to build 3D models, but remember with the poor camera quality small details on distant objects aren't needed since they'll get washed out anyway, the physics should be closer to arcade-style controls so it's easy to play, crashes, special effects (dust dirt, etc) can also be more arcade style as long as it looks realistic in the camera view, once it's ready to be played create a critic  agent to review each check point to ensure the game looks just like the video and continue iterating until the critic thinks the game is 85% or more matching the quality of the video, do not iteratate more than 6 times without my input any given frame of the game should look like a frame from the video clip

</details>

The reference excerpts are from the supplied recording. The comparison media is separate from the game export. Built with the [Godot Engine](https://godotengine.org/license/).
