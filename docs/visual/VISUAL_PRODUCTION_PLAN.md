# THE HOLLOW SIGNAL — Visual Development & Horror Foundation Plan

*Version 0.1 · 13 December 2026 · Status: **approved** (V-1 to V-11, 13 Dec 2026). VS-0 results: [VS0_LOOKDEV_REPORT.md](VS0_LOOKDEV_REPORT.md).*

Companion documents:
- [TECHNICAL_REQUIREMENTS.md](TECHNICAL_REQUIREMENTS.md): engine settings, measured performance, budgets, pipeline, tools.
- [ASSET_LIST_SLICE.md](ASSET_LIST_SLICE.md): every asset the first playable section needs, with budgets, sources and priorities.

---

## 0. The idea in one paragraph

**Vesper is a town that was built to be heard.** In the 1960s the research station wired the whole settlement for sound: civil-defence loudspeaker horns on every street corner, PA grilles in every corridor, intercoms in homes, aerials on every roof, and wires strung between buildings. That gives the place a visual identity no other abandoned town has: **everything is listening.** The creature, **the Listener**, echoes the same shape: a cupped hand, a horn, an ear turned toward you. When the Signal takes hold, **sound stops and the world freezes mid-motion**: rain hangs in the air, steam stops rising, a falling cup stays falling. That frozen moment, *the Silence*, is the game's visual signature. It is cheap to render, readable at any player count, and unlike anything in typical horror.

---

## 1. Vesper: the environment

### 1.1 Setting & period (proposal, decision V-1)

| | Proposal | Why |
|---|---|---|
| **Present day of the game** | **November 1999**, 12 years after the Silence (14 Nov 1987) | Analogue tools (radio, cassette, flashlight) feel natural; no smartphones to break isolation; millennium unease suits the theme. Twelve years means moderate, believable overgrowth, not jungle. |
| Region | A fictional cold, wet mountain valley; no real-world country identified | Avoids impersonating real places; English signage with metric/neutral details |
| Season & weather | Late November: drizzle, mist, bare deciduous trees + dark conifers, wet everything | Wet surfaces make lighting look expensive cheaply (reflections, specular highlights); bare branches give strong silhouettes |
| Time of day | Dusk → night across the slice | Controlled visibility; streetlights and windows become composition tools |

### 1.2 Architectural identity: "Vesper Vernacular"

A **1960s research-company town** built quickly by one institution. That explains why it is coherent, repetitive in a believable way, and modular (good for production).

| Layer | Style | Key features | Used for |
|---|---|---|---|
| **Domestic** | Mid-century timber houses | Clapboard siding (cream, faded teal, oxblood, grey), steep gables, deep eaves, **tall narrow windows**, enclosed porches, chimney + **roof aerial on every house** | Larkspur Row |
| **Civic core** | 1920s–50s brick | Red-brown brick, stone lintels, painted signage on brick, flat roofs with parapets | Main Street: post office, diner, field office, town hall |
| **Institutional** | 1960s concrete modernism (restrained brutalism) | Board-formed concrete, ribbon windows, cantilevered entrance canopies, terrazzo, green tile | Hospital, VARS |
| **Technical** | Prefab block + steel lattice | Concrete-block sheds, steel lattice masts, guy wires, cable trays, warning paint | Radio station, utility buildings |

**The wiring motif (Vesper's signature):** loudspeaker horns on poles at every junction, wires sagging between buildings, PA grilles, intercom panels by front doors, junction boxes, aerials. **Rule:** in any frame of the town, at least one "listening" object should be visible.

**The subtle uncanny rule:** doors and windows are about **8% taller than normal**, and ceilings in civic buildings a little too high. It's never obvious, but over time everything feels faintly *made for something taller*.

**Municipal livery:** faded teal and cream on signs, benches, lamp posts and van doors, with stencilled lettering (free fonts: *Barlow Condensed*, *IBM Plex Mono*, OFL). The hospital uses green tile and cream; the radio station, safety orange and grey. These colours are the only saturated accents in a desaturated world.

### 1.3 The four zones requested

| Zone | Composition idea | Hero elements | Storytelling |
|---|---|---|---|
| **Residential streets** (Larkspur Row) | A narrow street climbing a hill; houses step up the slope, so you always see the next one's windows above you | Porches, picket fences, a child's bike in a hedge, laundry still on lines (rotted), a car with its door open | Every house has its intercom handset **off the hook** (they were listening that night) |
| **Abandoned buildings** (Main Street) | One straight street with the **Town Hall siren tower** closing the vista | Diner with neon (dead), post office, hardware store, field office, phone box, bus shelter | Shop calendars all at *November 1987*; clocks at **9:14** (the moment of the Silence) |
| **Hospital exterior** (Vesper Cottage Hospital) | Seen first from Main Street's east end through fog: a long low concrete block with one lit window | Entrance canopy, ambulance bay with ambulance, green emergency sign, chain-link, a car park of abandoned cars facing the same way | A hand-painted banner over the entrance: *"WE CAN STILL HEAR YOU"* |
| **Radio facility** (Kestrel Ridge) | Skyline anchor: the lattice mast with a blinking red aircraft light, visible from the whole town | Block building, guy-wire anchors, satellite dish, generator shed, "ON AIR" lamp over the door | The aircraft warning light blinks in **Morse**; decoding it is optional lore |

Only **Main Street** is built for the first playable section. The others get **silhouettes on the horizon** (cheap low-poly backdrops), so the world feels whole and future chapters are foreshadowed.

### 1.4 Materials

About 20 master materials (full list in the asset list). Approach:
- **Tileable PBR textures from CC0 libraries** (ambientCG, Poly Haven), resized to 1K (2K for hero surfaces), compressed by Godot (VRAM compression).
- **Trim sheets** for architecture (mouldings, window frames, lintels, kerbs): one 1K–2K sheet per architectural style.
- **Variation without new textures:** vertex-colour masks for grime, moss and rust blending; a **world-space dirt gradient** near the ground (water splash line); **decals** for stains, posters, water damage, moss patches.
- **Global weather uniforms** (`wetness`, `wind`) read by every master shader. Rain darkens albedo, lowers roughness and adds puddles from a mask. The Silence sets `wind = 0`.

### 1.5 Weather & atmosphere

| Element | Low preset (Intel UHD) | Medium/High |
|---|---|---|
| Mist | Depth fog + hand-placed **fog cards** (soft alpha quads that fade near the camera) | Volumetric fog + `FogVolume`s in hollows and alleys |
| Drizzle | GPU particles only in a box around the camera (~600 particles) + splash decals | ~2000 particles, light-lit streaks |
| Wet surfaces | Roughness/albedo via `wetness`; reflection probes per street segment | + SSR on High |
| Wind | Vertex sway on foliage, wires, cloth, signs (shader, ~free) | same |
| **The Silence** | Particles' speed scale → 0 (rain freezes in the air), wind → 0, steam/smoke frozen, ambient audio drained | same |

### 1.6 Vegetation (12 years of neglect)

- Grass and weeds through pavement cracks, moss on north faces, ivy on brick, **saplings** in gutters and gardens, hedges grown into shapes, bare deciduous trees, dark conifers on the slopes.
- **Tech:** grass/weeds as `MultiMeshInstance3D` clusters with visibility-range fade; trees as card-based meshes (trunk geometry + alpha-card branches). Distant forest as **impostor billboards**. Godot 4.8's mipmap *alpha coverage preservation* keeps foliage from thinning at distance.
- **Source:** Blender's free Sapling Tree Gen add-on, plus CC0 plant models/atlases (Poly Haven). Leaf atlases go through the same import presets.

### 1.7 Lighting identity

**Rule: light shows the player where to go and hides what they should fear.** In every space: one *motivated key* (streetlamp, window, emergency light), one *readable fill* (moonlight / bounce in the lightmap), and darkness the flashlight must answer.

| Space | Key | Colour | Notes |
|---|---|---|---|
| Main Street | Sodium streetlamps (only some work) | 2000 K amber pools | Lamps double as Director instruments |
| Building interiors | Window moonlight + one practical lamp | cool blue + warm practical | Baked lightmaps; practical lamps toggleable |
| Diner (hero room) | Neon + pendant lamps during the Echo | pink/teal neon, warm interior | The one "too bright" room: brightness itself becomes wrong |
| Hospital exterior | One lit window + green emergency sign | sickly green | |
| Radio mast | Red aircraft beacon | blinking red | Visible from everywhere |

Brightness is also an accessibility topic: a **calibration screen is mandatory** (see §4.6). The greybox is currently too dark.

### 1.8 Environmental storytelling principles

1. **Tell it in three seconds.** A dinner table set for four with one chair knocked over beats a diary page.
2. **Every room has a "what happened here" answer.** Designers write it down, even if players never read it.
3. **Repetition with variation:** clocks at 9:14 and off-hook intercoms recur across buildings until players *notice the pattern*, and the noticing is the scare.
4. **Documents are short:** a maximum of ~60 words, readable in 10 s. Longer material goes in audio Echoes.
5. **Contradictions are visual:** official evacuation notices pasted *over* newer posters dated after the evacuation.

---

## 2. Visual horror language

### 2.1 The vocabulary of the Signal

| Effect | What players see | Tech | Accessibility |
|---|---|---|---|
| **The Silence** (signature) | Sound dies; rain, steam, smoke, swinging signs and dust **freeze mid-motion**; the world holds its breath | Particle `speed_scale = 0`, wind uniform 0, animation pause, audio bus fade | none needed |
| **Dropped frames** | The Listener (and sometimes objects) moves in skipped steps, like a corrupted broadcast | Stepped animation playback (~12 fps) in a 60 fps world | – |
| **The room remembers** (Echoes) | While an Echo plays, **objects move into their 1987 positions**: chairs slide, a door opens, a lamp turns on. When it ends, they snap back. *No ghost figures.* | Short authored animations on props; presentation-only | captions describe the movement |
| **Continuity errors** | A photo that now has one more person; a clock that moved; a population sign with a new number | World-state swaps when nobody is looking (frustum + distance test) | – |
| **Carrier pulse** | Lights pulse faintly in rhythm with the radio's carrier tone when the Signal is near | Light energy modulation | "reduce flashing" clamps it |
| **Absence silhouettes** | Human-shaped areas of **pure black** (unlit, no detail) standing in windows and doorways: the Taken | Unshaded near-black mesh with soft edges | – |
| **Interference** (sparing) | A brief horizontal tearing band on screen at major Signal moments | Very subtle screen shader, at most ~1 s | toggle off; never during movement-heavy moments |

**What we avoid:** gore; constant screen distortion; ghosts with glowing eyes; full-screen face jumpscares with no world logic behind them; fog thick enough to hide bad art.

### 2.2 Unpredictability without constant jumpscares

**The horror grammar:** each encounter is built from *Setup → Tease → (False alarm | Payoff) → Consequence*. The Director picks *which* grammar and *when*. Authored content provides *what*.

- **Ratio:** about three teases or false alarms per payoff, but the ratio itself varies (sometimes two payoffs in a row) so players can't learn the rhythm.
- **Quiet windows:** after a major payoff, at least 3–5 minutes of exploration with only ambient events. Fear needs recovery to work again.
- **Escalate meaning, not volume:** the late slice's scariest moment is *silent*.
- **Never the same scare twice for the same player:** the Director tracks presentations per player (persisted per save).
- **Big scares per 30 minutes: 2–3 maximum.** Everything else is unease.
- **Shared vs individual:** major beats are shared; peripheral and teammate-related ones are targeted (already implemented in the prototype).

---

## 3. THE LISTENER

### 3.1 Silhouette & proportions

| Property | Spec |
|---|---|
| Height | 2.6 m upright; **1.9–2.1 m in its signature hunched "listening" pose** (used 90% of the time) |
| Signature pose | Torso pitched forward ~35°, **head cocked 50–60° to one side** (ear toward the sound), **one hand cupped** near the side of the head, the other arm hanging to the knee |
| Head | Small for the body (1:9 head-to-height, vs 1:7.5 human). No eyes. One side of the head is a smooth, oversized **ear-like fold** that reads like a gramophone horn at distance |
| Arms | Reach the knees; very long fingers (1.5× human), the cupping hand's fingers slightly webbed |
| Legs | Thin, long shins, small feet; stands with knees slightly bent; weight shifted onto one leg |
| Readability test | Recognisable as a black silhouette at 30 m in fog in under 0.5 s; distinct from any human pose |

**Silhouette studies (Phase VS-0 deliverable, drawn in Blender Grease Pencil):** S1 listening hunch (signature), S2 full height (rare), S3 squeezing through a doorway, S4 ceiling crouch with the head turned up-side-down, S5 sitting in the diner booth (slice hero moment).

### 3.2 Visual identity (disturbing, not graphic)

- **Skin:** grey, wax-like, slightly translucent at the edges, with fine **horizontal banding and a dull sheen like magnetic tape** that catches the flashlight in stripes.
- **Strands:** taut, dark wire-like filaments run along the spine and arms. They vibrate (vertex shader) when a radio is on nearby.
- **No wounds, blood or exposed anatomy.** The disturbance comes from proportion, the cocked head, stillness, dropped-frame motion, and **sound** (it speaks only in playback of collected sounds).
- **Glimpse mode:** at distance or in peripheral events it is rendered as an *absence* (pure black, soft edges), matching the Taken silhouettes. Full detail is saved for close encounters.

### 3.3 Movement & behaviour presentation

- **Dropped-frame locomotion:** animations are authored smoothly in Blender. In Godot, a small script advances the `AnimationPlayer` in **stepped increments (1/12 s)** and occasionally skips a step. One set of animations, a distinctive look, and adjustable at runtime: it goes smoother when "tuned in", more broken when far.
- **Stillness:** most of the time it does not move at all. The procedural head-aim layer turns its head toward the loudest sound source.
- **Relocation** happens only off-screen (frustum + occlusion check), never in direct view.

### 3.4 Animation list

| Priority | Animation | Notes |
|---|---|---|
| P0 | `idle_listen` | micro head tilts, finger flexing |
| P0 | `walk_stepped` | slow, deliberate; stepping done in Godot |
| P0 | `head_aim` (procedural) | `LookAtModifier3D`/`SkeletonModifier3D` toward a sound source |
| P0 | `sit_booth_listen` | slice hero moment |
| P0 | `playback` | jaw unhinges slightly, chest pulses with the sound |
| P1 | `crawl_fast`, `doorway_squeeze`, `turn_180` | chase and transitions |
| P1 | `grab_take` | the camera cuts to static; nothing graphic shown |
| P2 | `ceiling_crouch`, `recoil_silence` | later chapters |

### 3.5 Blender → Godot plan

1. **Blockout** (Blender, 1 day): proportions with simple shapes, checked against the S1–S5 silhouettes from the 30 m camera.
2. **Base mesh:** start from a **CC0 MakeHuman/MPFB2 base** (saves days) and push proportions with lattice/proportional edit; or box-model if MPFB fights the anatomy.
3. **Sculpt** at moderate resolution (Multires, ~1M faces works on 16 GB / CPU) for folds and banding.
4. **Game mesh:** ~**15k triangles** (LOD0); Godot auto-generates LOD1/LOD2 on import. Bake normal + AO at 2K from the sculpt (Cycles CPU bake is fine at this size).
5. **Rig:** Rigify basic human metarig with lengthened bones, plus extra bones for the ear fold, jaw and strands. Export the deform rig only.
6. **Animation:** actions in the NLA, exported as one `.glb`; Godot imports them into an `AnimationLibrary`.
7. **Materials:** recreated as Godot shaders (`listener_skin.gdshader` with tape banding and sheen; `absence.gdshader` for glimpses). Blender materials are only for previews.
8. **Import preset** in Godot: skeleton retarget off, root motion off (movement is AI-driven), compression on.

---

## 4. Player experience

### 4.1 Camera
- First-person, default FOV 75 (slider 60–100, implemented). Subtle head bob, off by default and toggleable. Landing and crouch transitions are eased.
- **Lean (Q/E) proposal:** peeking around corners is a natural horror verb, and it also helps the Director's peripheral-vision events. (Decision V-4.)
- Camera never taken away during puzzles. Cutaways only at chapter beats, always skippable on replay.

### 4.2 Movement & interaction
- Walk 2.4 m/s, sprint 4.4 (makes noise), crouch 1.3 (quiet): already in the prototype. Stamina: none (fair across counts, less HUD).
- **Interaction:** look + E (implemented), with a soft outline/brightening on the focused object (subtle, accessibility-scalable). **Hold-E** for actions with consequences (pull a breaker, open the freezer).
- **Inspection:** documents and objects open in a 3D inspect view (rotate with the mouse, text overlay for readability). In multiplayer the world keeps moving; the Director treats the player as busy (implemented).

### 4.3 Flashlight
- Always available, **no battery management** (proposal V-5). Batteries add busywork and are unfair across player counts.
- Horror uses: it **flickers near the Listener** and **dims while the radio is tuned to an Echo** (you must choose between seeing and hearing).
- Teammates' beams are visible but unshadowed (performance; the benchmark confirms the policy).

### 4.4 The radio (the core interaction)
- A diegetic handheld in the left hand: frequency dial, needle signal meter, small speaker grille.
- **Mouse wheel tunes** while the radio is raised (R toggles raise/lower). The needle and static clarity guide you to Echo frequencies. No minigame UI.
- **Risk:** while the radio is on, the Listener can perceive the player (the core rule). The handheld shows a small red "carrier" lamp when you are broadcasting audibly.
- **Multiplayer:** everyone hears other players' radios spatially. One player tuning can endanger the group, which creates tension without needing griefing.

### 4.5 Audio positioning & environment
- `AudioStreamPlayer3D` everywhere, with per-zone **reverb buses** (street, small room, tiled room, hall) switched by `Area3D` overrides.
- **Occlusion:** a cheap custom solution. Each active important source raycasts to the listener ~10 times per second, and if blocked, low-pass filters and attenuates it. Steam Audio GDExtensions exist (MIT wrappers), but the Steam Audio SDK carries Valve's own licence terms and costs CPU. Evaluate it after the slice, not before.
- **Layering per zone:** a bed (wind, hum) + detail emitters (sign creak, dripping gutter) + Director one-shots + **silence** (the most important sound).
- **Footsteps by surface** (asphalt, wood, tile, gravel, wet) via collision metadata.

### 4.6 Accessibility (built in the slice, not later)

| Feature | Notes |
|---|---|
| **Brightness calibration** | First launch + settings: "adjust until the left symbol is barely visible and the right is clearly visible" over a dark Vesper image; drives tonemap exposure, plus a separate gamma slider |
| Captions | All diegetic audio, speaker names, direction arrow for off-screen sounds; already partly implemented |
| Reduce flashing | Implemented; extend to the carrier pulse and the interference band |
| Motion options | Head bob, camera shake, interference band, each toggleable |
| Separate volumes | Master, Music, Effects, Voice, **Jumpscare stingers**, Ambience |
| Input | Full rebinding, hold/toggle for crouch, sprint and lean; controller support |
| Mono audio | For single-sided hearing |
| Safe mode (proposal) | No chases; all scripted scares kept |
| Readability | UI scale; document text size; high-contrast prompts |

---

## 5. Technical approach (summary; full detail in TECHNICAL_REQUIREMENTS.md)

- **Measured on your laptop (greybox, 720p):** baseline 17–19 ms GPU. **Volumetric fog +6–7.5 ms**, SSIL +6–7 ms, SSR ~+6 ms, **SDFGI +19 ms and +370 MB VRAM**. **FSR 1.0 at 0.67 render scale saves 4.5–7 ms**, while **FSR 2.2 costs more than native** on this GPU. A 1080p-equivalent render costs 34–39 ms.
- **Therefore the Low preset is:** FSR 1.0 @ 0.67–0.77, baked lightmaps, depth fog + fog cards, no SSAO/SSIL/SSR/SDFGI, flashlight-only dynamic shadows. It runs at **~9.5 ms (~95 FPS uncapped) on the greybox**, leaving headroom for real assets at a 30 FPS floor / 60 FPS goal.
- Godot 4.8 **texture streaming** (new) keeps VRAM in check on shared-memory integrated GPUs.
- **Blender work runs headless** (`blender --background --python`) from scripts in `blender/scripts/`. This needs no add-ons and no MCP servers. No Blender MCP tool is installed for this phase.
- **Multiplayer/solo architecture untouched:** every visual system is presentation-only or goes through `WorldState`/Director. A checklist in the requirements doc enforces this.

---

## 6. First playable section: "Town Limits: Last Orders"

**Length:** 20–30 minutes. **Space:** one block of Main Street (≈ 120 × 40 m) + the Field Office + **the Diner** (hero interior) + a back alley + the Town Hall square. **Goal:** prove the full loop of exploration → storytelling → radio → encounter → unforgettable moment → hook.

### 6.1 Beat sheet

| Time | Beat | Player activity | What it proves |
|---|---|---|---|
| 0:00 | **Walk-in** | The town limits sign (*POP. 1,204*), bridge-out confirmation from the radio, the first streetlamp lit at the far end | Atmosphere, wayfinding by light |
| 0:03 | **Main Street** | Free exploration: storefronts, bus shelter, phone box, off-hook intercoms, clocks at 9:14, evacuation notices pasted over later posters | Environmental storytelling |
| 0:07 | **Field Office** | Find the handheld radio + evidence board; tune the sticky-note frequency → **Echo**: the 1988 survey team (your party size) arriving; *the room remembers*: chairs slide into place, the lamp turns on | Radio interaction, Echo visual language, adaptive narration |
| 0:12 | **Three horns** | The PA horns on three poles each carry a fragment of the 1987 evacuation broadcast on different frequencies; tune each, order them on the evidence board → the true message: *"Do not speak. Do not broadcast. It is listening."* | Puzzle that works solo (sequential) or split up (parallel) |
| 0:18 | **The window** (false alarm) | An upstairs window lights up across the street; a curtain closes. Investigating finds dust and a broken bulb | Tease, director-targeted |
| 0:21 | **LAST ORDERS** (the memorable event) | See §6.2 | Supernatural encounter + unforgettable moment |
| 0:26 | **The alley** (jumpscare) | Escaping through the back: the Listener **plays back the sound of the falling cup right behind you**; the alley floodlight bursts on, and its silhouette is at the end of the alley before the light dies | One earned jumpscare, the Listener's audio identity |
| 0:28 | **The siren** (ending) | Reach the Town Hall square; the siren winds up; the PA reads residents' names, then **yours**. The Town Hall doors unlock themselves. The radio, unprompted: *"[N] of you. For now. The houses on Larkspur remember you."* Looking back down Main Street, the town sign now reads ***POP. 1,204 + N*** | Satisfying ending + hook + count mechanic |

### 6.2 LAST ORDERS (the centrepiece)

1. The diner, dark and dusty in previous passes, is now **lit from inside**: neon on, jukebox glowing, tables set, coffee steaming, rain on the windows. It is the evening of 14 November 1987, the town's last normal moment, replaying.
2. Players enter. The radio, if on, plays the diner's 1987 soundscape (chatter, cutlery, a song on the jukebox: an original composition). **The room remembers:** cups lift, a door to the kitchen swings, a stool spins. There are no visible people, only the motion of their absence.
3. **9:14 on the diner clock: the Silence.** Every sound stops at once. Steam freezes in columns. Rain outside hangs in the air, lit by the neon. A cup knocked off a table **hangs mid-fall**.
4. In the corner booth, where a moment ago there was nobody, **the Listener sits**, head cocked toward the room, one hand cupped. Listening.
5. The players must **cross the room to the back door without making noise**: walk or crouch, radio off. Sprinting, a slammed door or an active radio draws it. The frozen cup is the trap: brushing it makes it fall *and the crash is the only sound in the world*.
6. If noticed, it rises in dropped frames, and the players flee into the alley (→ jumpscare beat). If they escape unnoticed, the alley beat still plays: it heard *something*.

**Why it works in solo and co-op alike:** the rules (noise and broadcast) are identical; more players means more ways to make a sound, but also more eyes. In co-op the Director may play the frozen-cup trap for whoever is nearest. In solo the tension of being alone in the frozen room carries it. The scene is fully shared: everyone sees the Silence; the booth reveal can be staged so the first person to look sees it first.

### 6.3 Multiplayer variants (same nightmare)

| Beat | Solo | 2–6 players |
|---|---|---|
| Field Office Echo | 1 survey member + leader voice | Survey team of N, one line per present investigator |
| Three horns | Done sequentially (~5 min) | Can split up (parallel, ~2 min), but each horn tuning attracts attention, so splitting carries risk |
| Window tease | Targeted at the solo player | Targeted at whoever is furthest from the group |
| Last Orders | Identical | Identical; the cup trap targets the nearest player |
| Ending line | "One of you. For now." | "[N] of you. For now." |

### 6.4 What the slice deliberately excludes

The full Taken mechanic (being caught returns you to a checkpoint just before the diner, with a changed world), the other districts beyond horizon silhouettes, the inventory beyond the radio and documents, and the map.

---

## 7. Development milestones

Assumes ~15–20 h/week. Each milestone ends with a **gate**: measurable, checked before the next starts.

| Milestone | Content | Estimate | Gate |
|---|---|---|---|
| **VS-0 Look development** | Master materials (6 first), weather uniforms, a **"beauty corner"** (one street corner + one shopfront at final quality), lighting test with baked lightmap, Listener silhouette studies S1–S5, brightness calibration screen | 2–3 weeks | Beauty corner ≥ 30 FPS Low on your laptop; you approve the look and the silhouette |
| **VS-1 Modular kits** | Brick civic kit, shopfront kit, street kit (kerbs, poles, horns, wires), interior kit (walls/doors/windows), ~25 props; export script; import presets | 3–4 weeks | Main Street block assembled from kits; no unique one-off architecture |
| **VS-2 Light & sound** | Lightmaps for the block, reflection probes, fog cards, rain, reverb zones, occlusion, footstep surfaces, ambience beds | 2–3 weeks | 10-minute walk with no audio pops, consistent lighting; perf gate holds |
| **VS-3 Radio & Echoes** | Handheld radio model and interaction, frequency/Echo system, *room remembers* animation system, three-horns puzzle | 3 weeks | Puzzle solvable solo and by 2–4 players (multiplayer tests extended) |
| **VS-4 The Listener v1** | Mesh, rig, P0 animations, shaders, stepped playback, perception rules (noise/broadcast), the booth and alley behaviour | 4–5 weeks | Readable silhouette at 30 m; sneak sequence fair in 5 of 5 internal runs |
| **VS-5 Beats & polish** | Last Orders sequence, alley jumpscare, siren ending, captions, settings, performance pass | 3–4 weeks | **Playtest**: 3 solo + 2 group sessions (2 and 4+ players). ≥ 30 FPS Low. Players can describe the story hook unprompted |

**Total: about 4–5 months to a polished, playable first section.** That's consistent with the earlier roadmap's vertical-slice estimate.

---

## 8. Decisions (all approved 13 Dec 2026)

| ID | Decision | Recommendation |
|---|---|---|
| **V-1** | Present-day setting | **November 1999** (12 years after the Silence) |
| **V-2** | Visual identity | **"Vesper Vernacular" + the wiring/listening motif** (PA horns, wires, aerials) |
| **V-3** | Signature effect | **The Silence freezes motion** (rain, steam, objects) along with sound |
| **V-4** | Lean (Q/E) | Yes |
| **V-5** | Flashlight batteries | **No batteries**; flashlight reacts to the Signal instead |
| **V-6** | Listener design | As §3 (hunched listening pose, ear fold, tape-banded skin, dropped-frame motion, no gore) |
| **V-7** | First playable section | **"Town Limits: Last Orders"** beat sheet as §6 |
| **V-8** | Quality presets | Low/Medium/High as defined from the benchmark (TECHNICAL_REQUIREMENTS §2) |
| **V-9** | Blender tooling for this phase | **Headless Blender scripts only; no MCP install** (revisit D-5 later) |
| **V-10** | Audio occlusion | Custom raycast occlusion now; Steam Audio evaluated after the slice |
| **V-11** | Music on the diner jukebox | An **original** track (made with free tools, or a CC0 composition), never licensed music |
