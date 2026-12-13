# VS-0 Look Development: Report

*13 December 2026 · Milestone VS-0 of [VISUAL_PRODUCTION_PLAN.md](VISUAL_PRODUCTION_PLAN.md) (decisions V-1 to V-11 approved).*

**Gate (plan §7):** beauty corner ≥ 30 FPS on Low on the target laptop **and** your approval of the look and the silhouette.
- **Performance: passed.** 55–68 FPS on Low.
- **Look and silhouettes: waiting for your review** (images below).

---

## 1. What was built

| Area | Deliverable | Where |
|---|---|---|
| Textures | 8 tileable PBR sets (brick, clapboard, weathered wood, board-formed concrete, asphalt, paving, painted metal, shingles, plaster), weed atlas, fog noise, glass grime, calibration emblem. All generated procedurally, so nothing was downloaded | [`tools/generate_vs0_textures.py`](../../tools/generate_vs0_textures.py) → `game/assets/textures/vs0/` |
| Master shaders | `vesper_surface` (tint mask, macro variation against tiling, splash grime, **wetness + puddles**), `vesper_glass`, `vesper_foliage` (wind sway), `fog_card` (soft, lit mist cards), `rain` | `game/shaders/` |
| Weather globals | `vesper_wetness`, `vesper_wind`, `vesper_time` (project shader globals) | `project.godot`, `shaders/weather.gdshaderinc` |
| Materials | 26 material instances mapped 1:1 from Blender material names | [`tools/make_vs0_materials.py`](../../tools/make_vs0_materials.py) → `game/materials/vs0/` |
| Blender pipeline | Headless build + export script (no add-ons, no MCP); post-import script swaps in master materials; Static Lightmaps UV2 on import | [`blender/scripts/vs0_beauty_corner.py`](../../blender/scripts/vs0_beauty_corner.py), `game/scripts/editor/vesper_import.gd` |
| Beauty corner | Brick civic corner building with hardware shopfront and dressed interior, boarded neighbour, two-storey clapboard house with front gable and lit window, T-junction with kerbs and road paint, sodium streetlamps, **PA horn pole**, utility poles, **overhead wires**, weeds, mist cards, drizzle, the radio-mast beacon blinking "HEAR" in Morse | `game/scenes/lookdev/beauty_corner.tscn` |
| The Silence | `VesperWeather.set_silence()` freezes rain mid-air and stops wind, mist drift and the beacon. Presentation-only, so it adds no network traffic | `game/scripts/visual/weather.gd` |
| Quality presets | Low / Medium / High plus Auto (Low on integrated GPUs); in the pause menu | `game/scripts/visual/environment_profile.gd`, `settings.gd`, `hud.gd` |
| Brightness calibration | Shown on first launch and from the main menu; renders through the game's own tonemapper so the setting matches gameplay; also a slider in the pause menu | `game/scenes/ui/brightness_calibration.tscn` |
| Listener studies | S1–S5 silhouettes (3/4 front + profile) and a 30 m fog readability test | [`blender/scripts/vs0_listener_silhouettes.py`](../../blender/scripts/vs0_listener_silhouettes.py) → [`listener/`](listener/) |
| Backup | Copies the project, including `.blend` sources and Git history, to the USB stick; never deletes from the backup | [`tools/backup_sources.ps1`](../../tools/backup_sources.ps1) |

**How to see it:** run the game → main menu → **"Look-dev: Main Street corner (VS-0)"**.

| Key | Action |
|---|---|
| click | Mouse look |
| WASD / Q E | Move / down, up |
| Tab | Next viewpoint |
| 1 / 2 / 3 | Low / Medium / High |
| **F9** | The Silence |
| F10 | Dry / wet |
| F11 | Screenshot |

## 2. Images (rendered on your laptop)

| | |
|---|---|
| ![Hero, Low](vs0/hero_low.jpg) **Hero view, Low** | ![Hero, Medium](vs0/hero_medium.jpg) **Hero view, Medium** (volumetric fog) |
| ![Shopfront, Low](vs0/shopfront_low.jpg) **Shopfront, Low** | ![Shopfront, Medium](vs0/shopfront_medium.jpg) **Shopfront, Medium** |
| ![Side street](vs0/side_street_low.jpg) **Side street, Low** (lit window) | ![Shop window](vs0/shop_window_low.jpg) **Into the shop, Low** |

![Listener silhouettes](listener/listener_silhouette_sheet.png)

![30 m readability](listener/readability_30m.png)

## 3. Measured performance

Setup: Intel UHD, 1280×720 window, V-Sync off. Five viewpoints per preset; full CSV in `builds/lookdev/r3/`.

| Preset | GPU ms (range) | FPS | Draw calls | Triangles | VRAM | Budget (TECH_REQ §4) |
|---|---|---|---|---|---|---|
| **Low** | **13.8–17.2** | **55–68** | 54–76 | 13–19 k | **201 MB** | ✅ typical ≤ 22 ms, worst ≤ 33 ms, VRAM ≤ 1 GB |
| Medium | 25.9–35.2 | 28–38 | 115–145 | 29–37 k | 241 MB | Intended for dedicated GPUs; volumetric fog is the main cost |
| High | 45.7–59.1 | 17–21 | 146–226 | 36–55 k | 275 MB | Dedicated GPUs only |

**Cost breakdown** (hero view, Low; each feature switched off on its own; ±1.5 ms noise from heat):

| Feature | Saves when off |
|---|---|
| Glow (lamp halos) | ~1.9 ms |
| The corner lamp's shadow | ~0.7 ms |
| Reflection probe, depth fog, rain, mist cards, weeds, wires | below the noise (< 0.5 ms each) |

**Two fixes made during VS-0:**
1. **Texture imports.** Generated textures were imported uncompressed and without mipmaps. Fixing this cut Low from 21–27 ms to 14–17 ms. [`tools/set_texture_imports.py`](../../tools/set_texture_imports.py) now enforces the right settings.
2. **Reflection atlas.** The atlas was reserving 64 probe slots. Reducing it to 8 cut video memory from 676 MB to 201 MB.

## 4. Review notes and open issues

**Working well:**
- Sodium pools against moonlit blue.
- The horn pole and wires give the town its silhouette; the wires read clearly against the sky.
- The lit upstairs window on the dark house.
- The distant lamp up the side street works as a wayfinding pool.
- Rain glints only inside the lamplight.

**To improve in later milestones:**
1. **Wet roads.** On Low (no SSR) they only reflect the probe, so unlit roads read as black voids. Options: a subtle moon-sheen term, or a second probe per street segment (VS-2).
2. **Silhouette staging rule (from the 30 m test).** The Listener reads instantly against fog or sky and almost vanishes against dark ground. Encounters should silhouette it against fog, windows or sky for reveals, and use the ground for hiding.
3. **Ear horn.** The horn-shaped ear fold carries the identity; seen exactly side-on (S2 profile) the disc can look cartoonish. Sculpting in VS-4 should give it folds and an asymmetric rim.
4. **Lightmap bake not done yet.** Godot can only bake lightmaps from the editor's *Bake Lightmaps* button, not from a script. The scene already contains a `LightmapGI` node, and all meshes import with lightmap UVs. **Next step:** open `beauty_corner.tscn` in the editor, select `LightmapGI`, click **Bake Lightmaps**, then re-run the capture.
5. **Shop sign** uses Godot's default font. It'll switch to an OFL font (Barlow Condensed) when fonts are added.
6. **Generated textures** total 34 MB. Committing them is simplest; the alternative is to ignore them in Git and regenerate them with the script (deterministic) after cloning.
7. **Photo-scanned CC0 textures** (ambientCG / Poly Haven) would raise material quality further. They use the same channel layout, so no shader changes would be needed. Downloading them needs your approval of the specific files.

## 5. Unchanged

- The networking, session and admission code is untouched.
- All four network suites pass: solo, 2 players, IPv6 + room code, 6 players with refusals.
- The prototype level still runs at the 60 FPS V-Sync cap. It now uses the same presets and brightness setting.
- No new tools or services were installed; everything uses Godot 4.8, Blender 5.3.1, Python, numpy and Pillow.
