# Sideways Drifter

A free 3D drift game with a new course every day, a shared leaderboard, leader ghosts and a garage.
Plain HTML and JavaScript, no build step. Everything that gets served is in `docs/`.

## Launch checklist (about 20 minutes)

### 1. Database (Supabase, free tier)
1. Create a project at supabase.com.
2. **SQL Editor → New query**, paste all of `supabase/schema.sql`, press **Run**.
3. **Authentication → Sign In / Providers**: turn on **Allow anonymous sign-ins**.
4. **Project Settings → API**: copy the **Project URL** and the **anon public** key.
5. Put both into `docs/config.js`. The anon key is meant to be public. Never use the `service_role` key there.

### 2. Hosting (pick one, all free)
- **GitHub Pages:** repo **Settings → Pages → Deploy from a branch → main / docs**.
- **Cloudflare Pages / Netlify / Vercel:** import the repo and set the output directory to `docs` (no build command).

The public scoreboard is `docs/board.html` (sidewaysdrifter.com/board.html): today's and yesterday's top 100, read straight from the `scores` table with the publishable key.

Then set `shareUrl` in `docs/config.js` to the live address (it is `https://sidewaysdrifter.com/`; `docs/CNAME` holds the custom domain for GitHub Pages), so share cards link to it.

### 3. Before you post anywhere
- Put your contact address in `docs/privacy.html` (replace `CONTACT_EMAIL_HERE`).
- Optional: buy a short domain and point it at the host. A name people can type from a video helps a lot.
- Open the site on your phone and on a laptop, play one ranked run, and check that it appears on the board.

## How the leaderboard is protected
- Players sign in anonymously; nobody can write to the tables directly.
- `start_run` counts the three ranked tries per player per day on the server.
- `submit_score` accepts one submission per run, only between 20 seconds and 5 minutes after it started, and rejects scores that are impossible for the time taken. It also validates names and colours.
- This stops casual cheating, not a determined hacker: the game still runs in the browser. If the board gets abused, the next step is replaying the submitted ghost on the server and checking the score from it.

## Housekeeping
Once a week, run the two `delete` lines at the bottom of `schema.sql`, or schedule them with Supabase's cron extension.
To remove a bad name: **Table Editor → scores**, find the row and delete it.

## Files
- `docs/index.html`: the whole game
- `docs/config.js`: your Supabase settings
- `docs/og.png`: link-preview image for TikTok bios, Discord, iMessage and so on
- `docs/privacy.html`: privacy page
- `supabase/schema.sql`: tables, security rules and the two server functions

## Graphics
- **High** (default on desktop): ray-marched clouds refreshed live, 2048 shadows, up to 2x resolution, and the full post-processing chain.
- **Fast** (default on phones): the sky is rendered once, 1024 shadows, up to 1.5x resolution (drops to 1x by itself if the frame rate falls), less smoke.
- If a run drops under about 40 fps on High, the game switches to Fast by itself once.
- For recording videos, add `?gfx=high` to the address to lock High graphics.

### Post-processing
Written by hand in `docs/index.html` (three.js r128's UMD build has no EffectComposer). The HUD is HTML, so it is never affected.
- **High:** ambient occlusion from depth (half resolution), bloom on the sun, lamps and lights, speed motion blur and a little chromatic aberration, ACES filmic tone mapping with exposure set per time of day (`EXPO`), a colour grade, vignette, FXAA.
- **Fast:** tone mapping, grade, vignette and FXAA only.
- Phones that cannot render to half-float targets (some older iPhones) fall back to 8-bit automatically.
- `?post=0` turns the whole chain off (for debugging).

### Real assets
- **Car:** an original late-80s/90s style rear-drive drift coupe, built in code (`driftBody` in `docs/index.html`). The body is one lofted surface: cross-sections along the car, each a spline from the underside round to the roof, with the wheel arches pulled into clean curves. Glass, trim, stripes, roof and bonnet are regions of that surface; the lights, grille and diffuser are thin panels that follow the nose and tail. About 25k triangles; the see-through ghosts use a lighter build. Options: body kit (stock, street with lip and skirts, widebody with wider flares and track), wings, stripes, roof colour.
- **Wheels:** from "Car Concept" by Eric Chadwick / Darmstadt Graphics Group, based on a CC0 model by Unity Fan, from the Khronos glTF Sample Assets, CC BY 4.0. Cut down with glTF Transform to one wheel (`docs/assets/car/wheels.glb`, 0.7 MB), mirrored and scaled for all four. Simple wheels are drawn in code until it loads (`?car=0` keeps them).
- **Textures:** CC0 from Poly Haven, at 1k: asphalt_02 (road and lot, with paint lines and rubber drawn in the shader), cliff_side (triplanar on the mesas), gravelly_sand (desert floor, at two scales so it doesn't tile) and brushed_concrete (walls and stands). Each photo is divided by its own average colour, so it adds detail without changing the palette. `?tex=0` turns them off.
- Credits page: `docs/credits.html`.

### Phones and laptops
- Below 900 px wide, or under 500 px tall, the top bar folds into a ☰ menu.
- Phones held sideways get their own layout: speed and drift angle sit bottom-centre between the thumb controls.
- The controls keep clear of the iPhone notch and home bar.
- Sound unlocks on the first tap (iPhone Safari needs this) and stops when the tab is in the background. Note: on an iPhone with the silent switch on, Safari plays no game sound.
- If the phone drops the graphics context (it can after switching apps), the page reloads when you come back.

## Cameras, replays, photos and clips
- **Cameras (C):** chase, far chase, bumper, hood and top-down, with a small camera shake at speed. The choice is remembered.
- **Replay (V, or *Watch replay* on the results):** the last 25 s are recorded at 30 Hz and played back with no physics. A TV director cuts every 3–4 s between trackside cameras (zoomed to keep the car framed), chase, low, orbit and helicopter shots.
- **Photo mode (P):** freezes time. Drag to orbit, pinch or scroll to zoom, change the lens, then save a PNG. On phones it opens the share sheet.
- **9:16 clip (*Save 9:16 clip*):** plays the last 15 s and records it at 720×1280 with MediaRecorder: a centre crop with the game title, the run's score and the site address, plus the game audio. It saves as MP4 where the browser supports it (Safari, recent Chrome), otherwise as WebM.

## Vinyls
Garage → Vinyl, coloured by the accent swatch. They're drawn in the paint shader from the body's own coordinates, so the body needs no UV map:
- **Race number** (Lv 2): a number board on each door. The number comes from your driver name.
- **Fade** (Lv 3): paint fades to the accent colour toward the tail.
- **Two-tone lower** (Lv 4), **Slash** (Lv 6) and **Camo shards** (Lv 8).

## Gravel traps
The outsides of the tighter corners get gravel run-off, kept clear of other parts of the road, the outer scoring zones and the start. On gravel each tyre has about 60% grip and the car is dragged down; it throws dust, rumbles and shakes the camera.

## Tuning
The garage has a Tuning section with six settings: steering lock, rear grip balance, diff lock, brake bias, gearing and the drift-angle target. Each one trades something away and none adds power, so tuned runs still count on the daily board. The setup is saved in `sl_tune`.

## Performance
- **Dynamic resolution:** every 1.5 s of driving the game checks the frame rate. Below 50 fps it renders fewer pixels (down to about half), and it climbs back when there is headroom. A size that was just too slow isn't retried for 20 s, so it doesn't flicker. Below 34 fps on High it switches to Fast once.
- **No slow motion:** physics runs at a fixed 120 Hz and catches up on slow frames (up to 0.1 s each), so a phone at 15 fps still drives in real time.
- Static scenery is merged by material when the page loads (`mergeStatic`), as is each wheel. The chase view went from about 480 to about 250 draw calls per frame.
- The car body is about 25k triangles (the old model was 76k), and the see-through ghosts use a lighter build of the same body.
- Press **`** (backtick) or add `?perf=1` to the URL to show fps, resolution, draw calls, triangles and texture count.
- Quality fallback levels: High; Fast (dpr up to 1.5); `?tex=0` (procedural textures); `?car=0` (code-drawn wheels); `?post=0` (no post-processing).

## Shadows, reflections and detail levels
- **Reflection probe (High):** a 128 px cube map rendered from the car's position with the car hidden, one face per frame, so the paint and glass reflect the real ground, walls and stands. `?probe=0` turns it off; Fast uses the sky reflection only.
- **Steady shadows:** the 90 m sun shadow box follows the car in whole shadow-map texels, so shadow edges don't crawl as you drive.
- **Ghost detail:** ghosts use a lighter build of the body, and their wheels are hidden beyond 45 m.
- Not done: true multi-cascade shadows (r128 has no built-in cascades) and KTX2 textures (the textures are 1k photos, so the gain would be small next to the transcoder download).

## Sound, kerbs and lights
- **Engine:** synthesised from the rpm, with no samples:
  - three detuned oscillators at the 4-cylinder firing frequency, plus a sub layer, through a waveshaper that drives harder under throttle;
  - a low-pass filter that opens with revs, and a firing-pulse throb;
  - intake noise, and a turbo whistle that spools with load;
  - exhaust crackles when you lift off above 4,200 rpm, and an ignition cut with a blow-off hiss on upshifts.
- **Kerbs:** riding a kerb gives a low rumble, a little camera shake and a body bounce.
- **Headlights:** a spotlight on the car lights the road, brightest at Pink dusk and off at High noon.

## Driving physics

The car uses a four-wheel tyre model: each tyre has a simplified Pacejka "magic formula" curve on combined slip, with weight transfer, an engine torque curve, a six-speed gearbox (automatic, or manual with Q / E), a limited-slip rear differential and a handbrake that locks the rear wheels. It runs at 120 Hz with four sub-steps.

Every tunable number is in the `PHYS` object near the top of the physics section in `docs/index.html` (grip, power curve, gear ratios, brakes, steering, assists).

Players pick an assist level in the menu:

- **Full:** the drift assist holds the slide angle. Steer into the slide for more angle, centre the wheel to hold it, counter-steer or lift to straighten. Counter-steer assist and speed-sensitive steering are on.
- **Low:** half as much help.
- **Off:** raw tyre physics.

Handling changes in this version:
- Counter-steering now straightens the car without snapping it into a slide the other way. You can still flick into a transition by holding the opposite lock with the throttle on.
- More steering at speed, and a little more push to hold speed through a long drift.
- The gearbox shifts up during a wheelspinning drift instead of bouncing off the rev limiter in first.
- The chase camera follows the car's heading smoothly, at any frame rate.
- Wheelbase and track match the new body (2.6 m, 1.58 m).
- **Traction control** (Full assists; half-strength on Low, off on Off): while the car is gripping, rear wheelspin is held a little past the tyre's limit (`tcSlip` in `PHYS`), leaving room for cornering grip. Gentle steering on full gas grips. Full lock above about 30 km/h switches it off, so the rear steps out into a power-over drift; centre the wheel to hold it and lift to straighten. It's also off for 1.4 s after the handbrake and whenever the car is already sliding. Rear grip is 1.0 (was 1.06).
- The tyre is a smooth 64-sided tyre drawn in code. The model's own tyre was low-poly, so it rolled like an octagon and looked like it was wobbling. The model's rim stays, narrowed to a 27 cm drift tyre (31 cm on Widebody).

Traction control only works below about 40 km/h, so the car can't spin from a standing start, but you can still start a slide on purpose.
