# Technical Requirements: Visual Development Phase

*Companion to [VISUAL_PRODUCTION_PLAN.md](VISUAL_PRODUCTION_PLAN.md). Status: **for approval**.*

---

## 1. Tools (all free; see [COST_REGISTER.md](../COST_REGISTER.md))

| Tool | Version | Licence / cost | Use | Notes |
|---|---|---|---|---|
| Godot | **4.8 stable** (10 Dec 2026) | MIT, free | Engine | New in 4.8 and useful here: **texture streaming** (lower VRAM), mipmap **alpha-coverage preservation** (foliage), multi-bounce AO approximation, `Trail3D`, visual-shader node groups ([release coverage](https://linuxiac.com/godot-4-8-game-engine-released-with-texture-streaming-native-3d-trails/), [dev 5 notes](https://godotengine.org/article/dev-snapshot-godot-4-8-dev-5/)) |
| Blender | **5.3.1** | GPL, free | Modelling, sculpt, rig, animation, bakes | Driven **headless** from `blender/scripts/*.py`; no add-on purchases |
| Blender add-ons (bundled, free) | – | GPL | Rigify (rig), Sapling Tree Gen (trees), Node Wrangler | All ship with Blender or are free extensions |
| MPFB2 (MakeHuman for Blender) | latest | GPL code; **CC0 base meshes** | Listener and investigator base mesh | Optional time-saver, checked by VS-4 |
| Krita / GIMP | current | GPL, free | Trim sheets, decals, posters | |
| Audacity | current | GPL, free | Audio editing | |
| LMMS | current | GPL, free | Original music | Avoid trial-ware DAWs |
| Python + numpy | 3.x | free | Asset generation scripts (as already used for prototype audio) | |
| Fonts | – | **SIL OFL** | Barlow Condensed, IBM Plex Mono | Logged in ASSET_REGISTER |
| Texture/HDRI/model libraries | – | **CC0** | ambientCG, Poly Haven | Every download logged in `licenses/ASSET_REGISTER.csv` |

**Not used in this phase:** Blender MCP servers (decision V-9; revisit D-5 later), paid asset stores, Substance/Quixel (licensing and cost), Steam Audio (see §6.3).

---

## 2. Measured rendering cost on the target laptop

**Setup:**
- Hardware: HP EliteBook 840 G7, i7-10610U, Intel UHD Graphics (driver 31.0.101.2140, Vulkan 1.3).
- Renderer: Godot 4.8 Forward+, V-Sync off, 1280×720 window.
- Scene: the **current greybox** prototype (street + Field Office interior).
- Method: each feature was switched on alone over the baseline and sampled for 3 s.
- Tool: [`render_bench.gd`](../../game/scripts/tests/render_bench.gd). Re-run it any time with:
  `Godot_v4.8-stable_win64_console.exe --path game res://scenes/tests/render_bench.tscn`
- Raw CSV: `builds/bench/render_bench.csv` (not in Git).

| Configuration | Street GPU ms | Interior GPU ms | Δ vs baseline | VRAM |
|---|---|---|---|---|
| **Baseline** (depth fog, glow, moon + flashlight shadows, 100% res) | 17.5 | 19.1 | – | 85–97 MB |
| + Volumetric fog (default quality) | 23.8 | 26.7 | **+6.2 / +7.6** | +13 MB |
| + SSAO | 24.2* | 22.5 | +3.4 (interior) | – |
| + SSIL | 25.0* | 25.0 | **+5.8** (interior) | +20 MB |
| + SDFGI | 37.4 | 38.5 | **+19.9 / +19.3** | **+370 MB** |
| + SSR | 23.5 | 25.1 | +6.0 | +40 MB |
| − Moon shadows | (noisy) | 16.2 | −2.9 | – |
| **FSR 1.0 @ 0.67 scale** | **13.1** | **12.2** | **−4.5 / −6.9** | −5 MB |
| FSR 2.2 @ 0.67 scale | 27.7 | 26.4 | **+10 / +7** (slower than native) | +50 MB |
| 1.5× scale (≈1080p cost) | 33.9 | 38.8 | +16 / +20 | +60 MB |
| + 5 teammate flashlights | 21.7 | 19.7 | +0.5 to +4 | – |
| **Low preset** (FSR1 0.67 + no moon shadows) | **9.5** | **9.8** | **−8 / −9** (~95 FPS) | 80 MB |

\* *Street rows after the SDFGI test were affected by its leftover buffers and by laptop thermal throttling. Treat these numbers as ±2–3 ms. Conclusions only rely on large, repeated differences.*

**Conclusions:**
1. **SDFGI is ruled out** on this hardware (+20 ms, +370 MB).
2. **FSR 2.2 is ruled out** on this GPU: its temporal pass costs more than it saves. **FSR 1.0 is the Low/Medium upscaler.**
3. **Volumetric fog, SSIL and SSR each cost about a whole 60 FPS budget's headroom.** They are Medium/High only, and the look must hold up without them (hence fog cards and baked lighting).
4. **Native 1080p is not realistic** on Intel UHD at Forward+ quality. Target 720p-class internal resolution, upscaled to the display.
5. Teammate flashlights cost a little; the "remote beams cast no shadows" policy stays.
6. The greybox is cheap. Real assets will add geometry and material cost, so budgets in §4 leave about 50% headroom.

**The look is designed for Low first, and higher presets add to it.**

---

## 3. Quality presets (decision V-8)

| Setting | **Low** (target: Intel UHD / 10th-gen laptops) | **Medium** | **High** (dedicated GPUs) |
|---|---|---|---|
| Internal resolution | FSR 1.0, 67–77% | FSR 1.0, 85% | 100% (TAA or FSR 2.2 optional) |
| GI | LightmapGI (baked) | LightmapGI | LightmapGI + SSIL |
| Ambient occlusion | Baked into lightmaps/vertex AO | SSAO (half) | SSAO |
| Fog | Depth fog + fog cards | Volumetric fog (low res) | Volumetric fog |
| Reflections | Reflection probes | Probes | Probes + SSR |
| Shadows | Flashlight + event lights only; 2048 atlas; directional off (baked) | + directional (2 splits) | + directional (4 splits), soft |
| Rain particles | 600 | 1200 | 2000 |
| Foliage density / range | 50% / 30 m | 75% / 45 m | 100% / 60 m |
| Glow | On (cheap) | On | On |
| Anti-aliasing | FXAA | FXAA/MSAA 2× | TAA or MSAA 4× |
| FPS target | **≥ 30 minimum, 45–60 typical** | 60 | 60+ |

The game auto-selects Low on integrated GPUs (adapter name/type check) and Medium otherwise. Players can change it.

---

## 4. Budgets (checked at each milestone gate on *your* laptop at Low)

| Budget | Limit | How it's checked |
|---|---|---|
| GPU frame time, typical view | ≤ 22 ms (≥ 45 FPS) | `render_bench`-style automated camera path |
| GPU frame time, worst view | ≤ 33 ms (≥ 30 FPS) | Same, plus the Last Orders sequence |
| CPU frame time | ≤ 12 ms with 6 players | Existing 6-player test plus profiler |
| Draw calls (visible) | ≤ 1,200 | `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` |
| Visible triangles | ≤ 1.5 M | `RENDER_TOTAL_PRIMITIVES_IN_FRAME` |
| VRAM (shared with system RAM on UHD) | ≤ 1.0 GB | `RENDER_VIDEO_MEM_USED` |
| Game process RAM | ≤ 3 GB | Task Manager / `MEMORY_STATIC` |
| Shadowed dynamic lights on screen | ≤ 3 | Design rule + Director |
| Load time (slice) | ≤ 20 s from SSD | Stopwatch / log timestamps |
| Download size (slice build) | ≤ 400 MB | Export size |

The editor, the game and Blender at the same time must fit in 16 GB, so Blender files are kept modest (sculpts ≤ 2–3 M faces).

---

## 5. Rendering techniques & justifications

| Technique | Why | Notes |
|---|---|---|
| **Forward+ (Vulkan)** | Already working; clustered lights suit many small lamps; benchmark shows Low is very fast | The Compatibility renderer is a possible fallback for very old GPUs, but not planned |
| **LightmapGI (baked)** | Godot's docs call it the cheapest GI at runtime and suitable for integrated graphics ([docs](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_lightmap_gi.html)) | **Risk:** bake times on UHD. Mitigations: bake per section, texel density 8–16/m, low/medium bake quality while iterating |
| Lightmap UV2 | Generated in Blender (Lightmap Pack) or via Godot's import auto-unwrap | Kit pieces get UV2 at export |
| **Directional light shadows off on Low** | −3 ms measured | Moonlight is baked, plus a shadowless directional for specular |
| **Occlusion culling** (`OccluderInstance3D`) | Street-level towns are occlusion-heavy | Baked per section; buildings' simple box occluders |
| **Visibility ranges** (HLOD) | Fade props and foliage with distance | Per kit piece |
| **Auto LOD** (mesh import) | Free with Godot import | Check LOD quality on hero assets |
| **MultiMesh** | Weeds, debris, rain splashes | |
| **Texture streaming (4.8)** | Keeps VRAM low on shared-memory GPUs | Enable and measure in VS-0 |
| VRAM compression (BPTC/S3TC) | Default import | Normal maps in BC5/RGTC |
| Ubershaders / pipeline cache | Avoids shader-compile stutter on first sight (important for scares!) | Warm-up pass on level load: spawn every scare effect off-screen once |
| Reflection probes | Wet streets without SSR | One per street segment and per interior |
| Fog cards | Volumetric-looking mist at almost no cost | Soft alpha quads; limited count for overdraw |

---

## 6. Pipelines

### 6.1 Blender → Godot (environment kits)
1. **Conventions:** 1 unit = 1 m; modular grid 0.5 m; storey height 3.4 m; wall thickness 0.2 m; pivot at the bottom corner on the grid.
2. **Naming:**
   - Prefixes: `SM_` static mesh, `SK_` skinned, `M_` material, `T_` texture, `DC_` decal.
   - Godot import hints: `-col` (mesh + collision), `-colonly` (collision only), `-occ` (occluder, if used).
3. **One `.blend` per kit** (e.g. `blender/kits/kit_civic_brick.blend`). Each kit piece is a collection with the `export` property.
4. **Export:** `blender --background kit.blend --python blender/scripts/export_kit.py` writes one `.glb` per piece into `game/assets/models/kits/<kit>/`. The script also checks scale, pivot, triangle budget, UV2 presence and naming, then prints a report. No add-on or MCP is needed.
5. **Import (Godot):** a shared import script (`EditorScenePostImport`) assigns the **Godot master materials** by material name, sets up collision and visibility ranges, and enables LOD and lightmap UV2. Blender materials are only for previews.
6. **Git:**
   - `.blend` files stay out of Git (already ignored). Back them up to the USB stick with a `tools/backup_sources.ps1` robocopy script (to be written in VS-0).
   - Exported `.glb` files go in Git. They are small at these budgets.
   - **Git LFS is not needed** at this scale. Revisit if the repo grows past ~1 GB, since free LFS quotas are small.

### 6.2 Characters (the Listener, investigators)
Blockout → MPFB2 or box-model base → Multires sculpt → retopo to 15k → bake normal/AO (Cycles, CPU) → Rigify → actions in the NLA → export one `.glb` with animations → Godot import into an `AnimationLibrary`. **Stepped playback** (dropped frames) is implemented in Godot, not baked, so it stays tunable.

### 6.3 Audio
- **Formats:**
  - Ogg Vorbis for loops and music.
  - WAV (16-bit, 48 kHz) for short one-shots.
- **Buses:** existing (Master / Ambience / SFX / Voice / Music / UI), plus **Stingers** (its own slider) and reverb sends per zone.
- **Spatialisation:**
  - `AudioStreamPlayer3D` with an inverse-square rolloff and per-source `max_distance`.
  - **Occlusion (V-10):** a small custom component.
    - Every ~0.1 s it raycasts from important sources to the listener (≤ 12 sources).
    - When blocked, it lowers the cutoff of a low-pass filter (via the `attenuation_filter_cutoff_hz` property) and reduces volume.
    - Cost: negligible.
  - Steam Audio GDExtension wrappers exist (MIT), but the **Steam Audio SDK itself is under Valve's licence terms** and adds CPU cost. We evaluate it after the slice, only if the custom version isn't convincing ([godot-steam-audio](https://github.com/stechyo/godot-steam-audio)).
- **The Silence:** the existing `Audio.fade_bus` on Ambience/SFX plus a dedicated "silence" bus effect (low-pass + compressor release) so the drop feels physical.

---

## 7. Preserving the solo + multiplayer architecture

Each new system must follow these rules, and code review checks them:

1. **Presentation vs. state:** visual-only effects (rain, steam freeze, flicker, interference, stepped animation) run locally from replicated *state*. They never sync per frame.
2. **Shared state goes through `WorldState`.** Examples: `echo/<id>` (playing + start time), `horror/silence` (start time), `diner/cup` (fallen), `listener/state`. Late joiners receive it in the snapshot, which already works.
3. **Timing:** shared events carry the host's start time (`Time.get_ticks_msec()` offset by the existing RTT), so everyone's Silence starts together, within ~RTT/2.
4. **The Director decides on the host and presents per peer** (as now). Targeted vs. shared scopes are unchanged.
5. **The Listener is host-authoritative:**
   - Position/rotation come from a `MultiplayerSynchronizer` at ~10–15 Hz with interpolation.
   - The animation *state* is synced as an enum.
   - Stepped playback runs locally.
   - Perception (noise, radio) is evaluated on the host from player sync vars: `sync_speed` and `sync_crouch` exist; `sync_radio_on` would be added.
6. **Player sync additions** are limited to `sync_radio_on`, `sync_radio_freq` and `sync_lean`, each added as a new replicated property. **The protocol version is bumped** (`PROTOCOL_VERSION` 1 → 2), so old builds are refused cleanly, as the version test already shows.
7. **Solo uses the same path** (OfflineMultiplayerPeer). No solo-only branches in gameplay logic.
8. **Tests:**
   - The existing suite (solo / 2p / IPv6 / 6p) must pass at every milestone.
   - New autotest scenarios: `echo_sync` (an Echo starts within 150 ms on all peers), `silence_sync`, `listener_perception` (sprinting is heard and crouching is not, the same in solo and 4p), `late_join_during_echo`.
9. **No edits** to `net.gd`, `session.gd` or the admission/reconnect flow are expected in this phase. If one becomes necessary, it's flagged separately.

---

## 8. Hardware & environment notes

- **Intel graphics driver:** 31.0.101.2140 (Nov 2025) is installed. Intel has moved 6th–10th-gen UHD to legacy support, so future driver fixes are unlikely. That's another reason the plan is built around Low.
- **Thermal throttling:** the i7-10610U's performance varies by 10–20% between a cold and a warm machine. Measure gates after 5 minutes of play, plugged in, using the *Best performance* power mode.
- **Storage:** 58 GB free on C:. Blender sculpts and lightmap bakes can use several GB, so keep ≥ 20 GB free.
- **RAM:** Godot editor + game + Blender ≈ 6–9 GB at these budgets, which is fine on 16 GB.

### Lessons from VS-0 (measured; full results in [VS0_LOOKDEV_REPORT.md](VS0_LOOKDEV_REPORT.md))

- **Texture imports must be VRAM-compressed with mipmaps.** Godot's 3D-usage detection didn't trigger for textures assigned through `.tres` shader materials. They were imported lossless without mipmaps, which pushed Low to 21–27 ms and 746 MB VRAM. After any new texture batch, run `python tools/set_texture_imports.py` (VRAM-compressed, mipmaps, normal-map flag on `*_normal`).
- **Reflection atlas:** keep `rendering/reflections/reflection_atlas/reflection_count = 8`. The default of 64 reserved about 475 MB of VRAM that the slice never uses.
- **glTF export:** use `export_materials="EXPORT", export_image_format="NONE"`. Material names survive and the post-import script swaps in the master materials. `"PLACEHOLDER"` drops the names.
- **Lightmaps can only be baked from the editor** (`LightmapGI` has no bake API at runtime or in headless mode). Bake from the *Bake Lightmaps* button and commit the `.lmbake` with the scene.
- **Beauty corner at Low:** 13.8–17.2 ms, 54–76 draws, 201 MB VRAM. Glow is the biggest single optional cost (~2 ms); rain, mist cards, wires and weeds are each < 0.5 ms.

---

## 9. Milestone deliverables and checks

| Milestone | Technical deliverable | Automated check |
|---|---|---|
| VS-0 | Master shaders, weather globals, preset system, calibration screen, beauty-corner scene, backup script | Benchmark scene on beauty corner: Low ≤ 22 ms |
| VS-1 | Export/import scripts, kits, Main Street block | Export script validation report: 0 errors; draw calls ≤ 1,200 |
| VS-2 | Lightmaps, probes, occluders, fog cards, rain, reverb zones, occlusion | Benchmark camera path; audio occlusion unit test |
| VS-3 | Radio + Echo system, *room remembers* animator, three-horns puzzle | `echo_sync`, `late_join_during_echo`; puzzle in solo and 4p autotests |
| VS-4 | Listener mesh/rig/anim/shaders, stepped playback, host AI + perception | `listener_perception` solo & 4p; protocol bump refuses v1 client |
| VS-5 | Last Orders, alley, siren ending, settings, accessibility, export build | Full suite + slice run-through autotest; export build size ≤ 400 MB |
