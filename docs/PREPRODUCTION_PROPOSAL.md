# THE HOLLOW SIGNAL — Pre-Production Proposal

*Version 0.1 · 13 December 2026 · Status: **for your review**. Nothing beyond the networking prototype gets built until you approve the decisions in [§15](#15-decisions-that-need-your-approval).*

Companion documents:
- [Networking & connection guide](networking/CONNECTIONS.md): what works on which internet connection, and why.
- [Networking test report](networking/NETWORKING_TEST_REPORT.md): what was actually built and verified on your machine.
- [Cost register](COST_REGISTER.md): every technology, what it costs, and what could ever cost money.
- [Architecture decision records](adr/): the reasoning behind each locked-in decision.

---

## 0. Executive summary

- **Engine: Godot 4.8 (released 10 Dec 2026), GDScript, Forward+ renderer.** It is the only one of the three serious options that runs well on an Intel UHD laptop, and it is MIT-licensed with no royalties. It also ships the networking we need (ENet, UPnP, high-level multiplayer) built in. Measured on your EliteBook: the greybox street runs at **47–59 FPS at 720p** with real-time shadows.
- **Multiplayer: host-authoritative ENet, direct connection, 1–6 players.** One code path for every player count; solo runs the identical "host" logic with no socket open. It is **built and passing automated tests** for solo, 2 players, IPv6 + room code, and 6 players, including the 7th player being refused, version-mismatch refusal, disconnect and seat-restoring reconnect.
- **Your own network probably cannot host over IPv4.** It has a private `10.x` address and no UPnP, which looks like CGNAT or a phone hotspot. It does have global IPv6. The guide documents the free fallbacks: IPv6 direct, a free VPN-LAN tool, LAN, and later an optional free relay (Epic Online Services). Nothing paid is mandatory.
- **Creative core:** the radio is your best tool and your biggest danger. The Signal "counts" the players, which is how the story adapts to 1–6 players without weakening anything. The entity, **the Listener**, hunts what is *broadcast*, and its arrival is announced by **silence**, not noise.
- **Biggest risk is scope, not tech.** The brief describes 7 environments of realistic 3D. For one developer with no budget, that is a 2–3 year project. I recommend shipping **Act I (Town, Residential, Hospital)** as the first complete release and building the rest on top of it.
- **Storage (resolved 13 Dec 2026):** the project started on `D:`, a 14.6 GB SanDisk USB 2.0 stick formatted FAT32 (slow, fragile, 4 GB file limit, and Git refuses to run there). It now lives at **`C:\Dev\TheHollowSignal`** on the internal NVMe SSD (decision D-1 approved), and the USB stick is free for backups.

---

## 1. Refined vision

> *An abandoned place that was never truly empty.*

**The one-line pitch.** You came to Vesper because a radio transmission told you things nobody outside the 1987 incident could know. Then you realise the transmission was recorded *after* you arrived.

**Three pillars** (every feature must serve at least one; anything that serves none is cut):

| Pillar | Meaning | Test question for any feature |
|---|---|---|
| **1. Dread first** | Horror is primary. The player should always feel *something is wrong*, even in quiet moments. | Does this make the player less sure they should keep going? |
| **2. The radio is the risk** | Information and danger come from the same source. Investigating *is* exposing yourself. | Does learning something cost the player safety? |
| **3. One nightmare, any party size** | 1 or 6 players get the same encounters, quality and story. Only phrasing and puzzle distribution adapt. | Would a solo player or a 6-player team feel short-changed? |

**Tone references (feel, not copying):** analogue broadcast horror, 1980s civil-defence infrastructure, small-town domesticity gone wrong, the uncanny feeling of a recording that responds to you. There is no gore spectacle; the fear comes from uncertainty, sound and violated familiarity.

**What the game is NOT:** not a detective sim, not a chase-loop monster game, not a procedural "ghost-hunting checklist" game, and not neon/stylised. Encounters are authored and directed, not random.

---

## 2. Recommended engine: Godot 4.8

### 2.1 Comparison for *this* project on *your* hardware

| Criterion | **Godot 4.8** | Unity 6 (URP) | Unreal Engine 5 |
|---|---|---|---|
| Runs the **editor** well on Intel UHD + 16 GB | **Yes** (measured: game at 47–59 FPS on greybox; editor is light) | Usable but heavy; URP fine, HDRP impractical | **No** in practice. Lumen/Nanite target discrete DX12 SM6 GPUs, and editor recommendations assume a dedicated GPU with 8 GB VRAM. |
| Licence / cost | **MIT, free, no royalties, no account** | Free under a revenue threshold; proprietary; account required | Free; 5% royalty above US$1M gross; proprietary source access |
| Built-in multiplayer suited to 1–6 co-op | **Yes:** ENet, `MultiplayerSpawner/Synchronizer`, RPCs, auth hook, UPnP class | Netcode for GameObjects; relay normally via paid-tier services | Excellent replication, but dedicated-server oriented and heavy |
| Realism ceiling | Good (Forward+, volumetric fog, SDFGI/VoxelGI, lightmaps); below UE5 | Good | Best |
| Download / project footprint | ~160 MB editor, tiny projects | Several GB | Tens of GB (bad on a 256 GB SSD) |
| Export to Windows | One `.exe` + `.pck` (can embed) | Standard | Standard, large builds |
| Risk | Smaller asset ecosystem; console ports need third parties | Licensing-policy history | Hardware makes daily work impractical |

**Verdict: Godot 4.8.** Unreal would look best, but it is ruled out by hardware: you cannot iterate in an editor that barely runs. Unity offers nothing decisive over Godot here and adds licensing and account dependencies. Godot's limits on realism are real but manageable for horror, where fog, darkness, controlled sightlines and strong lighting do most of the visual work. Horror is the genre that suits a modest renderer best.

### 2.2 Language: GDScript (statically typed)

- No .NET SDK to install, faster iteration, smaller exports, first-class editor support.
- C# would only pay off for heavy CPU systems, which this game does not have.
- The code uses typed GDScript (`var x: int`, `-> void`) for safety. Hot paths (e.g. audio occlusion raycasts) can move to a GDExtension later if profiling demands it.

### 2.3 Engine version policy

- Develop on **4.8 stable** (installed via winget at `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_…\`).
- Move to 4.8.x patch releases as they arrive. Do **not** jump minor versions (4.9) mid-production without a branch and a full test run.
- The `.godot/` cache is never committed. `project.godot` pins `config/features = 4.8`.

### 2.4 Rendering & performance plan (honest)

| Tier | Target hardware | Settings | Target |
|---|---|---|---|
| **Low (minimum spec)** | Intel UHD 620-class (your laptop) | Forward+, FSR 1.0 at ~0.67–0.77 render scale, baked lightmaps, depth fog only, flashlight-only dynamic shadows, 1024 shadow atlas | 30–45 FPS at 720p–900p output |
| **Medium** | GTX 1050 Ti / RX 560 class | Native 1080p, volumetric fog low, SSAO | 60 FPS 1080p |
| **High** | RTX 2060+ | Volumetric fog high, SDFGI or VoxelGI where useful, SSR, 4096 shadows | 60 FPS 1080p–1440p |

- Measured so far: greybox only. **I will not promise final-content performance until the vertical slice is profiled.**
- Rules that keep this realistic: static lighting is **baked** (LightmapGI) per area. Remote players' flashlights cast **no shadows** (already implemented: six shadowed spotlights would sink integrated GPUs). There is one shadowed "hero" light per space. Mesh LODs are automatic (Godot generates LODs on import), and visibility ranges plus occlusion culling handle interiors. Textures default to 1K, with 2K only for hero props.
- I can't test the High tier on your hardware. Before release, someone with a dedicated GPU must test it (free option: a friend's PC).

---

## 3. Technical architecture

### 3.1 Layers (implemented in the prototype)

```
┌───────────────────────────────────────────────────────────────────────┐
│ PRESENTATION   HUD · menus · captions · audio playback · VFX          │  local only
├───────────────────────────────────────────────────────────────────────┤
│ GAMEPLAY       Player · Interactables (Door, Radio, Switch, Evidence) │  one implementation
│                Puzzles · Evidence journal · Inventory (planned)       │  for 1–6 players
├───────────────────────────────────────────────────────────────────────┤
│ DIRECTION      HorrorDirector: decides on host, presents on peers     │
├───────────────────────────────────────────────────────────────────────┤
│ WORLD STATE    WorldState: authoritative key/value store, snapshots,  │  host-authoritative
│                interaction validation, locks, save data               │
├───────────────────────────────────────────────────────────────────────┤
│ SESSION        Session: players, admission, seats, reconnection       │
├───────────────────────────────────────────────────────────────────────┤
│ TRANSPORT      Net: ENet today · Offline peer in solo · swappable     │  the only ENet-aware code
└───────────────────────────────────────────────────────────────────────┘
```

| Script | Autoload | Responsibility |
|---|---|---|
| `scripts/net/net.gd` | `Net` | Create/close peers (Offline/ENet), admission handshake wiring, join/host/solo, RTT |
| `scripts/net/room_code.gd` | – | Address ⇄ room code, no server needed |
| `scripts/net/net_diagnostics.gd` | – | LAN/IPv6 listing, UPnP discovery & port mapping, CGNAT detection |
| `scripts/session/session.gd` | `Session` | Player registry, admission rules, seat reservations, reconnection |
| `scripts/world/world_state.gd` | `WorldState` | Shared state, validated interactions, snapshot for late join, locks |
| `scripts/horror/horror_director.gd` | (level node) | Event selection, scopes, pacing, presentation |
| `scripts/player/player.gd` | – | First-person controller, client-auth movement + interpolation |
| `scripts/tests/autotest.gd` | `AutoTest` | Command-line end-to-end tests (inactive in normal play) |

### 3.2 Authority rules (who decides what)

| Thing | Authority | Replication | Why |
|---|---|---|---|
| Player movement, look, crouch, flashlight on/off | **Owning player** | `MultiplayerSynchronizer`, ~30 Hz, interpolated | Instant controls; co-op needs no anti-cheat. Host does a plausibility check (hook in place). |
| Doors, switches, lights, radios, pickups, puzzles, evidence, story flags | **Host** (`WorldState`) | Reliable RPC deltas + snapshot on join | One truth; no double-pickups; disconnects can't corrupt it |
| Spawning/despawning player bodies | **Host** | `MultiplayerSpawner` | Consistent set of bodies |
| Horror event *choice* | **Host** (`HorrorDirector`) | RPC: event id + seed (+ target) | Same scare for everyone, or deliberately only for one |
| Horror event *presentation* (flicker, sounds, captions, figures) | **Each peer locally** | – | Smooth, no bandwidth; seeded for consistency |
| Persistent horror consequences (light stays on, door slammed) | **Host** via `WorldState` | as above | Late joiners see the changed world |
| Settings, captions, accessibility | **Local** | never | Personal |

Clients never write state. They send *requests* (`request_interact(id)`), and the host validates distance, cooldown, locks and object rules. A spoofed or lagging request simply does nothing.

### 3.3 Solo is the same game

Solo uses Godot's `OfflineMultiplayerPeer`: the local machine *is* the host (`multiplayer.is_server() == true`, id 1). Every `rpc()` call becomes a local call or a no-op. There is **no socket, no firewall prompt, no internet requirement**. This is tested: `solo: no network socket (OfflineMultiplayerPeer)`.

### 3.4 Save data

- Saves are the **host's** `WorldState` + chapter progress + inventory, written to `user://saves/slot_N.json`. On Windows that is `%APPDATA%\TheHollowSignal\saves\`.
- Saving is **checkpoint-based** (entering a chapter section or finishing a puzzle), never free-save. Horror needs commitment.
- In co-op, the campaign belongs to the host (the common co-op convention). Clients keep a local *journal copy* (evidence read), so story knowledge is not lost if they play with a different host later.

### 3.5 Migration path (no rewrite)

The game can later run as a **headless dedicated server** from the same project: `godot --headless -- --server`, with `Net.host()` and no local player spawned. Swapping ENet for Steam, Epic (EOS) or WebRTC means writing a new peer factory in `net.gd`. Nothing above the transport layer changes, because it all talks to Godot's `MultiplayerAPI`.

---

## 4. Multiplayer design for all six player counts

### 4.1 The equality contract

| Must stay identical for 1–6 players | May adapt |
|---|---|
| Every scripted encounter and jumpscare | How the Signal *addresses* you ("you" / "the two of you" / "all six of you") |
| Creature design, behaviour rules, lethality | Who receives *targeted* events (rotated fairly) |
| Locations, lighting, sound, art | How clue fragments are *distributed* across a location (same total information) |
| Story beats and revelations | Recordings that name investigators (per present character) |
| Director's event **cadence** (per session timeline, not per player) | Puzzle *parallelism* (groups can split up; solo does it in sequence) |

### 4.2 Why groups usually kill horror, and the countermeasures

| Problem in co-op horror | Countermeasure in THE HOLLOW SIGNAL |
|---|---|
| Safety in numbers | Targeted events go preferentially to **isolated** players (implemented: `_is_alone()`). Scripted **separations** (one-way drops, a lift that holds 2, a door that seals) are authored so solo simply experiences them as being alone. |
| Constant chatter | **The Silence:** major presences drain all ambient sound. Groups learn to go quiet themselves. In-game voice (if added) gets radio-filtered and proximity-limited. |
| "I saw it too" deflates scares | Many events are **TARGETED**, and teammates *cannot* confirm them (implemented and tested: the targeted event is shown only to its target). |
| 6 players = 6× events = noise | The Director's budget is **per session timeline**, not per player (implemented: global gap + event cooldowns). |
| Puzzles become trivial | No puzzle *requires* multiple bodies. Puzzles are information puzzles (sequence, frequency, contradiction), and the information cannot be brute-forced by headcount. |
| Being caught = spectator boredom | "**Taken**" (below): you become a voice *in the Signal*. That is a role, not a spectator cam. |

### 4.3 Being caught: "Taken" (proposal, decision D-6)

- **Solo:** caught → fade to static → you wake at the last checkpoint, and *the world has changed* (a door now open, an object moved, a new voice on the radio). The loss is time plus certainty.
- **Multiplayer:** caught → you are *Taken*. Your body is gone, but you can still be heard **on your teammates' radios** (limited preset lines/pings, distorted). Teammates can retrieve you at the nearest active relay point by tuning to "your" frequency. If everyone is Taken → checkpoint, as in solo.
- The Listener can **mimic** a Taken player's voice on the radio, so the rescue itself becomes a horror beat. Stakes stay equal: in solo the cost is a checkpoint; in co-op it is separation, uncertainty and a risky rescue.

### 4.4 Sessions

Implemented: private session, configurable capacity 2–6, optional password, room code (address in disguise) or direct address, admission with protocol-version check, capacity check (7th player refused politely), unique names, seat reservation for 5 minutes with position restored on reconnect, host leaving ends the session (approved scope).

Not yet: friend invites. These need a platform (Steam: US$100 per app; Epic: free). Until then, sharing a room code privately is the invite.

---

## 5. Story and chapter structure

### 5.1 The truth (designer's bible — never shown all at once)

- **1960s:** Vesper is built around the **Vesper Atmospheric Research Station (VARS)**, which studies how the ionosphere reflects radio. The town hall's civil-defence siren tower doubles as a VARS antenna mast.
- **1979:** VARS detects a carrier wave coming **from the bedrock under the town**, with nothing modulated on it. Engineers call it *the hollow signal*.
- **1983–87, Project RETURN (off the books):** a deep borehole antenna, "**the Well**", is sunk beneath the town hall. Researchers find the carrier is not empty. It is full of **every sound ever made in Vesper**, slightly delayed: arguments, kettles, a child counting. They realise it is *listening*. Later they find sounds **not yet made**. The Signal carries the town's future too, faintly.
- **14 Nov 1987, THE SILENCE:** RETURN transmits *into* the Well to test whether the Signal will answer. It does. Every sound in Vesper stops at once. People who were speaking or broadcasting at that moment are **Taken**, filed into the Signal as recordings. The rest flee. The "infrastructure failure evacuation" is the cover story. VARS staff kept working for months afterwards (hence post-evacuation records).
- **The survey team (1988):** a county survey team (the same size as *your* party, always) went in and never came out.
- **Now:** a transmission reaches you, describing your own arrival. **The twist:** the Signal does not predict the future; it *records it early*. The transmission that summoned you is the broadcast **you will make** in the final chapter. The question of the ending is whether you make it.

### 5.2 Why this story serves the design

- It explains *why the transmission knows you* (the brief's central mystery) with a rule players can learn.
- It justifies **adaptive narration**: the Signal literally counts the people it hears, so recordings that say "three of you" are diegetic, not a UI trick. That is pillar 3 made into lore.
- It makes **sound the core mechanic**: radios reveal *Echoes* (past) and *Pre-echoes* (future), and the Listener hunts whatever is broadcasting.
- Optional clues deepen it, but the spine is understandable from mandatory beats alone (the brief's requirement).

### 5.3 Chapters (target 5–7 hours for the full game)

| # | Chapter | Location | Mandatory story beat | Signature horror |
|---|---|---|---|---|
| 0 | **Mile 41** | Old Mill Road, van | The radio predicts the collapsed bridge before you see it | The transmission counts you |
| 1 | **Town Limits** | Vesper Town (Main St, diner, post office, Field Office) | Letters addressed to *you*, postmarked 1987 | The streetlights wake; first Silence; first glimpse |
| 2 | **Ordinary Houses** | Larkspur Row (residential) | The Hale family's last evening, reconstructed from Echoes | The house that rearranges between visits; the children's room |
| 3 | **Visiting Hours** | Vesper Cottage Hospital | Patients who "heard the Signal" went deaf to everything else; evacuation record falsified | First full hunt; the lift that arrives empty, then doesn't |
| 4 | **The Treeline** | Forest + listening posts | The 1988 survey team's last camp, with *your* team's gear | A landmark that shouldn't be there (the Hale house, in the woods) |
| 5 | **Carrier Wave** | Kestrel Ridge Radio Station | The summoning transmission was recorded *here*, by voices that match yours | Recordings that answer you; the soundproof room |
| 6 | **Containment** | VARS research facility | Project RETURN; the Silence explained in the researchers' own words | Power-routing under pursuit |
| 7 | **Below Vesper** | Tunnels → the Well | The town as the Signal remembers it: rooms from earlier chapters, wrongly joined | The Listener's lair; the final broadcast |

**Endings (decided as a team; in co-op every present player must be in the chamber):**
1. **Close the loop:** make the broadcast. You get out; the next team is summoned. Bleak, coherent.
2. **Silence it:** destroy the Well's receiver. The Signal stops, and so does every recording of everyone it took. The Taken are erased.
3. **Answer** (hidden): reconstruct the correct reply from the full evidence. The Taken are *released*. This rewards the mystery layer without locking the horror behind it.

**Release recommendation: Act I = chapters 0–3** (Town, Residential, Hospital) as the first complete, polished release (~1.5–2.5 h), ending on the Hospital's revelation. Acts II–III follow as updates. This turns a 2–3 year all-or-nothing project into a shippable first year.

---

## 6. Environment layout of Vesper

```
                                N
                 ┌─────────── QUARRY RIM ───────────┐
                 │   [F] VARS RESEARCH FACILITY      │
                 │     (cut into old quarry face)    │
          FOREST │            ║ service road         │ FOREST
       ┌─────────┴────────────╫──────────────────────┴────────┐
       │  [E] KESTREL RIDGE   ║          [B] LARKSPUR ROW      │
       │  RADIO STATION ══════╬═ ridge  (residential, on the  │
       │  (antenna mast)      ║  path    hill above town)     │
       │        ║  listening  ║             ║  steps          │
       │  [D] FOREST  posts   ║             ║                 │
       │        ║        ┌────╨─────────────╨──────┐          │
       │        ╚════════╡ [A] MAIN STREET         ├══ east ══╡ [C] COTTAGE
       │                 │ diner · post office ·   │   road   │     HOSPITAL
       │                 │ Field Office · TOWN HALL│          │
       │                 └───────────╥─────────────┘          │
       │                       church║lane                     │
       │                 river ~~~~~~╫~~~~~ (bridge out)       │
       └─────────────────────────────╨─────────────────────────┘
                              OLD MILL ROAD → Mile 41 (van)
                                      S
      [G] BELOW VESPER: Town Hall basement ─ tunnels ─ Hospital basement
                        └──── deep shaft ────► THE WELL (under the Town Hall)
                        └──── service tunnel ────► VARS sub-levels
```

**Design rules for the map**
- **Main Street is the hub.** Every chapter returns through it, which is what makes "the same street, but different" scares possible (changed state persists in `WorldState`).
- **Sightline anchors:** the Town Hall siren tower is visible from everywhere above ground and below (as a shaft). Players orient by it, and the Director can light it.
- **Compression:** the playable town is **~350 × 250 m**, not a real settlement. Fog and terrain hide the edges. Each district is a separate streamed scene (load zones at the church lane, the east road and the hill steps), which keeps memory under control on 16 GB machines.
- **Intact vs ruined:** about 70% of buildings are structurally intact and dusty (people left in a hurry), about 20% are weathered, and about 10% are damaged. Destruction is used as a signpost, not wallpaper.
- **Every district gets its own lighting identity:**

| District | Key light | Palette | Audio bed |
|---|---|---|---|
| Main Street | sodium streetlamps (2000 K) | amber pools on blue-grey | wind, sign creak, distant dog that never barks twice |
| Larkspur Row | window light, TVs | warm interiors vs cold exterior | wind chimes, fridge hum, clocks |
| Hospital | emergency lighting, green exit signs | sickly fluorescent, red emergency | HVAC drone, ballast buzz, lift motor |
| Forest | moonlight, distant lights | desaturated green-black | layered wind, branch cracks, *no birds* |
| Radio Station | VU meters, CRTs, on-air lamp | orange/green indicators | 50 Hz hum, relays, tape hiss |
| VARS | sodium + cold work lights | industrial yellow/grey | ventilation, compressors |
| Below Vesper | none (flashlight + what you carry) | near-black, then wrong colours | the Signal itself, pressure |

---

## 7. Opening sequence, scene by scene (Chapters 0–1)

| # | Scene | What the player does | What happens | Horror type | Solo vs co-op |
|---|---|---|---|---|---|
| 0.1 | **Main menu** | Tune the van radio's dial to choose options | Static; at certain dial positions a voice murmurs fragments of *this session's* investigator count | Audio unease | The voice counts the players in the lobby |
| 0.2 | **Mile 41** (dusk) | Wake in the parked survey van | The engine has died. The radio plays the transmission: *"…the bridge at the mill is out. You'll walk. [N] of you. Bring the radio."* | Psychological | "[N] of you" adapts; same line otherwise |
| 0.3 | **The bridge** | Walk 60 m to the river | The bridge **is** out, exactly as described. No scare. Let it land. | Dread through confirmation | Same |
| 0.4 | **Old Mill Road** | Movement/flashlight tutorial, diegetic | Fog. A road sign: *VESPER POP. 1,204*. Someone has scratched the number. | Environmental | Same |
| 1.1 | **Main Street arrival** | Explore freely | Streetlights dark. One at the **far end** is lit (the prototype already builds this) | Draw the eye | Same |
| 1.2 | **Post office** | Search the sorting room | Letters addressed to the investigators **by name**, postmarked 14 Nov 1987. One line each. | Mystery hook | One letter per player; solo gets one letter holding all the lines |
| 1.3 | **Field Office** | Find the field radio and the evidence board | Tutorial: tune to the frequency on a sticky note → an **Echo** of the 1988 survey team arriving in this room. Their team is your size. | Audio horror | Echo voices = party size |
| 1.4 | **The window** | Return to the street | Across the road, an upstairs window lights up. A curtain closes. If someone goes up: dust, a broken bulb. *Nothing happens.* | False alarm (sets up later payoff) | Director targets one player to notice it first |
| 1.5 | **The diner** | Explore the kitchen | The radio picks up a child counting (hide and seek). On "ready or not", the **walk-in freezer slams open** and a frozen resident's body slumps out toward you. | **Jumpscare #1 (environmental)** | Fires for whoever opens the kitchen door; others hear it |
| 1.6 | **The street wakes** *(prototyped)* | Walk to the east end after reading the letter | Streetlights flicker out, **all sound dies** (the first Silence), a door slams behind you, and the lamp outside the Field Office comes on, buzzing. | Major shared beat | Identical (tested in solo, 2 and 6 players) |
| 1.7 | **Siren** | Approach the Town Hall | The siren winds up; the PA reads Vesper residents' names, then **yours**. Silence again. Under the one lit lamp at the end of the street, a hunched figure with its head cocked, *listening*. The lamp flickers; it's gone. The lamp **nearest you** turns on. | First Listener glimpse | Same; names adapt |

Time to first real jumpscare: about 12–15 minutes. Before it, there are three false alarms and one confirmation-dread beat. That ratio is deliberate (see §8).

---

## 8. Horror & jumpscare design philosophy

### 8.1 Principles

1. **Silence is the threat, not noise.** The Listener's presence *removes* sound. Players learn to fear quiet, which stays frightening even in a 6-player group.
2. **Every scare changes something.** After a scare, the world is different: a door, a light, a recording, a missing object. Scares are story, not interruptions. (Implemented: the beat leaves persistent `WorldState` changes.)
3. **Three false alarms per payoff, on average, then break the pattern.** Unpredictability matters more than frequency.
4. **Scares escalate in *meaning*, not volume.** Late-game scares are often quieter and worse: a recording of *your* footsteps from a room you haven't entered.
5. **Never cheat the controls.** No input inversion, no forced camera during puzzles, and no scare can kill you inside a puzzle UI (implemented: `sync_busy` makes the Director hold targeted events).
6. **Darkness must be readable.** Every space has a navigable silhouette. A brightness calibration screen is mandatory (the greybox is currently too dark — noted).

### 8.2 The eight scare types

| # | Type | Example | Scope | Frequency |
|---|---|---|---|---|
| 1 | Environmental appearance | Freezer body, chair now facing you | shared or targeted | 1–2 per chapter |
| 2 | Peripheral movement *(prototyped)* | The Listener in the window, visible only at 30–70° off-centre, for 0.35 s | **targeted** | ~1 per 20 min |
| 3 | Familiar space changed | The Hale kitchen re-laid for dinner on return | shared, persistent | 1 per revisit |
| 4 | Supernatural appearance | The 1988 survey team standing where you stood | shared | rare, scripted |
| 5 | Audio-led *(prototyped: whisper, knocks)* | Your name whispered; three knocks from the closed room | targeted / shared | ambient, budgeted |
| 6 | Creature encounter | The Listener stalks a corridor; you must kill your radio | shared | 1–2 per chapter |
| 7 | Teammate-related | A teammate's voice on the radio while they stand next to you; a **seventh silhouette** in the group (solo: a second one) | targeted | sparing |
| 8 | Major chapter set-piece *(prototyped: streetlights)* | The hospital lift; the radio-station soundproof room | shared, scripted | 1 per chapter |

### 8.3 Horror Event Director: specification

**Inputs:** location tag, chapter/story flags, tension (rises with calm, drops after events), recent-event history, per-player isolation, per-player busy state, scripted-sequence lock, active puzzle lock, player count (for *phrasing only*).

**Rules (implemented ones marked ✔):**
- ✔ Decide on host, present per peer; seed-based for consistent variation.
- ✔ Scopes: SHARED / TARGETED (planned: PROXIMITY — everyone within radius R).
- ✔ Per-event cooldowns, `once` events, global gap (18 s) between any events, major beats exempt but exclusive.
- ✔ Story gates (the streetlight beat requires the letter to have been read).
- ✔ Target preference: isolated players; never busy players.
- ✔ Budget per session timeline, not per player.
- Planned: fair-share rotation (`_last_targeted` is already tracked); "no repeat of the same category within N minutes"; location no-fly zones (save rooms); pacing phases *Calm → Unease → Dread → Peak → Release* with minimum Release time after Peaks; a data-driven event library (`Resource` files instead of a const dictionary).

**Late joiners:** never see past *presentations*, but always see their *consequences* (`WorldState`).

### 8.4 Accessibility for a horror game

Captions for all diegetic audio, including *targeted* audio (implemented); a "reduce flashing lights" option (implemented); a separate jumpscare-audio volume slider; a brightness calibration screen; motion/head-bob toggle; FOV slider (implemented); an optional "safe mode" that disables the Listener's chases but keeps every scripted scare. That last one is common in the genre and **requires your approval** (D-7).

---

## 9. Original creature concept: THE LISTENER

*(In VARS documents: "Subject RETURN". Vesper children called it "Mr Hush".)*

**Concept.** The Listener is what the Signal uses to collect. It is made of what was *heard*. It has no voice of its own: it plays back sounds it has taken.

**Silhouette (the thing players must recognise in 0.3 s):** about 2.6 m tall when upright, but almost always **hunched forward** with its **head cocked hard to one side, ear-first**, and one hand **cupped** near where an ear should be. The overall shape is a person leaning in to hear a whisper, enlarged and wrong. Arms reach the knees. Legs are digitigrade-thin and move little. *(Greybox version already in the prototype's peripheral event: a tilted capsule with the head offset sideways.)*

**Proportions and materials:**
- Body: wax-grey skin stretched over a too-long ribcage. Its surface has the **sheen and fine banding of magnetic tape**, catching flashlight light in stripes.
- No eyes. The face is mostly an **oversized, smooth outer ear-like fold** and a narrow lower jaw that unhinges when it *plays back*.
- Along the spine and arms: **taut strands like antenna wire / tape**, which hum when the Listener is near a working radio.
- Silhouette studies to produce (Phase 1, 2D): S1 listening crouch (signature), S2 upright full height (rare), S3 crawling through a doorway, S4 "hanging" from a ceiling with the head turned 180°.

**Movement identity: "dropped frames".** The Listener moves in short smooth bursts, then **skips**, like a corrupted broadcast. It animates at a reduced frame rate (about 12 fps stepped) inside a 60 fps world. When unobserved for a moment, it can relocate (never in direct view). This is cheap to animate, distinctive, and on-theme.

**Audio identity (the core of it):**
- **Arrival = the Silence:** within about 15 m, ambient audio low-passes and drains to nothing (implemented as an Ambience bus fade in the prototype beat).
- **Voice = playback:** it emits collected sounds — a kettle, a child counting, a teammate's earlier line, *your own footsteps from 2 minutes ago* — through a tape-warble filter.
- **Tell:** a faint, steady carrier tone (about 1.1 kHz, the same one in the radio static asset) that only grows louder.

**Behaviour rules (unpredictable but learnable):**
1. It perceives **broadcasts and loud noise**, not sight: radios that are on, TVs, sprinting, slammed doors, dropped objects. Turn your radio off, walk, and you are hard to find.
2. It cannot cross **running water** or **live electrical silence** (rooms with the mains cut off). This gives puzzle-relevant safe spaces with rules.
3. It never chases for more than about 25 s. It **loses interest when the world is quiet** and replays something it heard to lure you back.
4. **Escalation tiers**, each with authored uses: *Trace* (evidence: dust disturbed in cupped-hand prints, radios found switched on) → *Glimpse* → *Stalk* (shares a space; players must manage noise) → *Hunt* (rare, scripted or Director-granted) → *Manifest* (chapter set-pieces).
5. The appearance budget is **per chapter**, not per player: 1–2 Hunts, 2–4 Glimpses, Traces anywhere.

**Animation requirements (minimum set):** idle-listen (head micro-tilts), stepped walk, fast crawl, doorway squeeze, "playback" (jaw unhinge, chest resonance), grab/take, recoil from water/silence, three ceiling/wall poses. A procedural layer (head tracks the loudest sound source) does a lot of the work cheaply.

**Production note:** the creature is the one asset where a **high-quality sculpt matters**. On this hardware, sculpt a moderate-res version in Blender (Multires, ~500k), bake normals to a ~15k-triangle game mesh, and rig with Rigify. Mixamo won't fit this anatomy.

---

## 10. Blender & 3D asset production workflow

### 10.1 The pipeline

```
Blender source (.blend, outside the Godot project)          Godot project
  blender/_library/materials.blend  ─ material library
  blender/environments/<district>/<kit>.blend ─ modular kits
  blender/props/<category>/<prop>.blend
      │   export script: blender/scripts/export_glb.py (planned)
      │   · applies transforms, triangulates, names LODs
      │   · Godot import hints by suffix: -col  -colonly  -convcolonly  -navmesh  -noimp
      ▼
  game/assets/environments/<district>/*.glb   →  Godot imports  →  scenes assemble kits
```

- **Export `.glb`, do not import `.blend` directly.** Godot can import `.blend` files, but it re-runs Blender on every reimport. On this laptop that is slow, and it ties the build to a Blender install.
- **Modular metric grid:** 1 m snapping; walls 4 m × 3.2 m (one storey) with 0.2 m thickness; door openings 1.2 × 2.2 m; window modules 1.2 m. Every kit piece has its origin at the bottom-left corner on the grid.
- **Naming:** `SM_<District>_<Kit>_<Piece>_<Variant>` (e.g. `SM_Hosp_Wall_Door_A`), materials `M_<Surface>_<Variant>`, textures `T_<Surface>_<Map>` (`_BC _N _ORM`).
- **Material library:** about 20 master materials (concrete, painted plaster, painted metal, rust, wood ×3, tile ×2, linoleum, glass, fabric, asphalt, soil, bark, leaves, dust overlay). Variation comes from **vertex-colour grime masks and decals**, not unique textures. This keeps VRAM low.
- **Budgets:** hero props ≤ 5k tris, kit pieces ≤ 1.5k, furniture ≤ 3k, the creature ~15k. Texture sets are 1K by default and 2K for hero props. Trim sheets go on architecture.
- **Checkpoints:** every automated Blender edit is preceded by a saved incremental copy (`file_v012.blend`). The `blender/` folder is backed up separately (see §11).

### 10.2 Blender AI integrations evaluated (Blender 5.3.1 installed)

| Option | What it is | State (checked 13 Dec 2026) | Verdict |
|---|---|---|---|
| **calebrisc/blender-modeler** | A Claude Code *skill*: spec → one editable model script → **measured geometry checks** (floating parts, gaps, sizes) → fixed **8-view review sheet** → staged refinement. Runs Blender in the background. | MIT; created Oct 2026; 2 stars; tested on Blender 5.2; 3 open issues | **Recommended (primary).** Its process is exactly the brief's "inspect from multiple viewpoints, check intersections/floating objects". Headless rendering suits a laptop. It is just readable Python, so the security surface is small. Caveat: tuned for render-quality props (bevels), so it needs game-asset rules added (tri budgets, LODs, collision, glb export). |
| **Blender Lab official MCP server** (referenced by blender-modeler's "live mode") | Blender project's own MCP server + add-on | Requires Blender 5.1+; 5.3 compatibility **not yet confirmed** in sources I found | **Recommended (secondary, optional):** for watching edits live in your open Blender. Verify 5.3 support at install. |
| **shefq/blendrelay-mcp** | Blender add-on + MCP server that **launches the AI agent from inside Blender** (HUD prompt, sketches, reference images, checkpoints) | MIT; created Sep 2026; 84 stars; very active; Blender 4.5+ | **Optional / later.** Good UX if you want to prompt from inside Blender. It overlaps the above and spawns agent processes with its own permission config, which is more moving parts. |
| **scottorogers/blender-mcp** | A **re-upload of the popular community project** (ahujasid/blender-mcp, now `mcp-for-blender`) | 2 stars, created Sep 2026; its README is upstream's | **Not recommended.** If you want that tool, install the **upstream** package, not an unvetted copy. Upstream also includes arbitrary Python execution, telemetry (opt-out) and third-party asset/AI-generation APIs. Those are useful but each needs a security decision. |

**Nothing has been installed yet.** Installation is decision D-5.

**Honest limit:** code-driven modelling is strong for hard-surface and architecture (buildings, rooms, kits, furniture, props, pipes). It is weak for organic forms (the creature, faces, realistic vegetation). For those I'll recommend sculpting, CC0 bases (MakeHuman/MPFB2), or vetted CC0/CC-BY assets.

### 10.3 Legal free asset sources (all tracked in `licenses/ASSET_REGISTER.csv`)

| Source | Licence | Use for | Caution |
|---|---|---|---|
| Poly Haven | CC0 | HDRIs, PBR textures, some models | none |
| ambientCG | CC0 | PBR materials | none |
| MakeHuman / MPFB2 | CC0 output | base meshes for townspeople, corpses, figures | check the add-on licence vs output licence |
| Sonniss GDC audio bundles | royalty-free, commercial OK | SFX base layers | keep the licence PDF |
| Freesound | **per-file** (CC0 / CC-BY / CC-BY-NC) | specific sounds | **never use NC**; record attribution |
| Mixamo | free with Adobe account; usable in games | human animations | can't redistribute raw files; not for the creature |
| Sketchfab | per-model (filter CC0/CC-BY) | occasional props | verify each licence + attribution |
| Google Fonts | OFL / Apache | UI type | keep licence files |

---

## 11. Project folder structure (created)

```
C:\Dev\TheHollowSignal\         (internal NVMe SSD; moved from the USB stick — D-1 approved)
├─ README.md
├─ docs\                         this proposal, ADRs, networking docs, cost register
│  ├─ adr\                       architecture decision records
│  └─ networking\                connection guide, test report
├─ game\                         ◄ the Godot project (open game\project.godot)
│  ├─ project.godot
│  ├─ scenes\  boot\ levels\ player\
│  ├─ scripts\ core\ net\ session\ world\ player\ horror\ ui\ tests\
│  └─ assets\  audio\{ambience,sfx,voice,music,ui}  environments\{shared,town,…,underground}
│               characters\ creature\ props\ materials\ textures\ ui\ fonts\
├─ blender\                      .blend SOURCES (not imported by Godot)
│  ├─ _library\  environments\  props\  characters\  creature\  scripts\
├─ website\                      static site for Vercel (Phase 5)
├─ tools\                        generate_proto_audio.py, run_net_tests.py, build scripts
├─ licenses\                     ASSET_REGISTER.csv + third-party licence texts
└─ builds\                       exports, test logs, screenshots (git-ignored)
```

**Git:** the repository is initialised with a first commit (local only, no remote yet). Code, scenes, docs and small assets go in Git. **Large binaries** (`.blend`, raw audio, 4K source textures) should *not* go into normal Git history. GitHub's free Git LFS quota is small (verify the current figure). Keep `blender/` sources out of Git and back them up separately (USB stick + a free cloud drive), committing only exported `.glb`/compressed textures. Decision D-3.

**Strike Horizon** is not touched, referenced or reused anywhere. (I did not find it on `D:` and did not search further.)

---

## 12. Realistic development roadmap

Assumption: **one developer, ~15–20 hours/week**, with me doing code, docs and Blender automation and you directing, testing and doing the hand-crafted art. These are ranges, not promises.

| Phase | Content | Estimate | Exit gate (must be true to continue) |
|---|---|---|---|
| **1. Pre-production** | This document + approvals; 2D creature silhouettes; greybox map of Act I; audio mood board | 1–2 weeks | You approve D-2…D-10 (D-1 done) |
| **2. Technical prototype** ✔ *mostly done* | Movement, camera, flashlight, interaction, doors, radio, evidence, one horror beat, solo + multiplayer, automated tests | **done** (left: real internet test, brightness calibration) | Internet test passes on at least one path (IPv6 / VPN-LAN / forwarded IPv4) |
| **3. Multiplayer foundation** ✔ *largely done* | Admission, reconnection, shared evidence, 6 players | **done**; add: save/load, host-side movement validation, latency/packet-loss soak test (Godot has no built-in network simulator; use clumsy on Windows) | 2-hour 4-player session with induced packet loss and zero desyncs |
| **4. Vertical slice** | Chapter 1 (Main Street + Field Office + diner + post office) with real Blender kit, lighting, audio, the Director's library, one puzzle, the freezer jumpscare, the streetlight beat, the siren + Listener glimpse | **3–5 months** | Plays 20–30 min, scary in solo **and** 4–6 players (playtest with 5+ people), ≥30 FPS on your laptop at Low |
| **5a. Act I production** | Chapters 0–3, creature v1, Taken mechanic, saves, settings, menus, website | 8–12 months | Feature-complete Act I, playtested at all 6 counts |
| **6a. Act I release** | Testing (all counts, disconnects, saves, accessibility), Windows export, itch.io + GitHub Releases | 1–2 months | **First public release** |
| 5b/6b. Acts II–III | Chapters 4–7, endings | 12–18 months more | Full game |

**First release realistically lands 13–20 months from now. The full game is 2.5–3.5 years out.** Delivering the brief exactly as written in one piece would mean several years of a single developer's spare time before anyone plays it. That is the strongest argument for the Act I release plan.

---

## 13. Major technical risks

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | **Players can't connect** (CGNAT, no UPnP, strict NAT). Your own network appears to be in this group. | **High** | High | IPv6 direct (tested locally); free VPN-LAN tools documented; in-game diagnostics (built); optional free relay later via EOS (decision D-4). Never promise "works everywhere". |
| R2 | **Scope** exceeds one person's capacity | **High** | Critical | Act I release; modular kits; strict cuts; the vertical slice gate |
| R3 | ~~Project on a FAT32 USB 2.0 stick~~ **Resolved:** moved to the internal SSD. Remaining risk: a single copy on one laptop | Medium | Critical | Back up to the USB stick; push code to a private GitHub repo |
| R4 | Integrated GPU can't preview final lighting/volumetrics | Medium | Medium | Bake lighting; tiered settings; outside testing for High tier; never promise untested performance |
| R5 | **Windows SmartScreen / antivirus** warnings on an unsigned `.exe` | High | Medium | Document "More info → Run anyway"; build reputation via consistent releases; code signing costs money (SignPath Foundation is free *only* for open-source projects) |
| R6 | **Vercel Hobby forbids commercial use** | Certain *if you sell the game* | Medium | Free game: fine. If commercial: host the static site on a free host that allows it, e.g. Cloudflare Pages (verify terms), or itch.io's page (D-8) |
| R7 | Voice acting costs | Medium | Medium | Radio-filtered voices hide imperfect recordings; friends as voice cast; minimal lines; text-based Echo transcripts |
| R8 | 256 GB SSD fills (58 GB free) | Medium | Medium | Small textures, no raw 8K scans, regular cleanup of `.godot/` caches and exports |
| R9 | Godot 4.8 is 3 days old: early bugs | Low–Med | Low | Track 4.8.x patches; automated tests catch regressions |
| R10 | Simultaneous mass-disconnect produces ENet log noise | Observed | Low | Verified benign (state unaffected, disappears when departures are 0.5 s apart). Documented, monitored by the test runner |

---

## 14. My improvements to the concept (summary)

1. **The radio as risk/reward:** information and danger share one source (Echoes, Pre-echoes, and the Listener perceiving broadcasts).
2. **The Silence:** fear of quiet, not of noise. It is robust against group chatter and works identically at any player count.
3. **The Signal counts you:** a diegetic reason for party-size-adaptive narration that strengthens the story.
4. **Pre-echoes:** hearing your team's future sounds (and, late game, the Listener faking them).
5. **The loop twist:** a concrete answer to "how does the transmission know?".
6. **Taken instead of death:** in co-op a caught player becomes a voice in the Signal and a rescue objective; solo stays tense with checkpoint + world change.
7. **Seventh silhouette:** a teammate-related scare with a solo equivalent (a second silhouette).
8. **Main Street as a persistent hub** where every return can be "the same, but different".
9. **Act-based release:** a shippable first year instead of an all-or-nothing three years.
10. **Room codes without servers:** shareable codes that disguise the host IP, plus an optional session password.
11. **Investigator slots are cosmetic + dialogue only:** no class abilities, so solo never misses gameplay.
12. **Rejected from the brief, with reasons:** separate "Vesper Town" and "Residential" levels merged into one contiguous hub (cheaper, better for revisits); no puzzle requiring simultaneous players (would break solo); no browser version (performance and asset size make it a worse game; see ADR-003).

---

## 15. Decisions that need your approval

| ID | Decision | My recommendation |
|---|---|---|
| **D-1** | Project location | ✅ **Approved and done:** moved to `C:\Dev\TheHollowSignal`; USB stick for backups only |
| **D-2** | Engine/language | **Godot 4.8 + GDScript** (prototype already built on it) |
| **D-3** | Git hosting & large files | **Private GitHub repo** for code/scenes/docs/exported assets; Blender sources backed up outside Git |
| **D-4** | Connectivity beyond direct ENet | Ship direct ENet (IPv4/IPv6 + UPnP) + documented VPN-LAN fallback now; **evaluate EOS P2P (free relay) after the vertical slice** as an *optional* second transport |
| **D-5** | Blender AI tooling | Install **calebrisc/blender-modeler** (skill) first; Blender Lab MCP for live mode only after verifying 5.3 support; skip the scottorogers fork |
| **D-6** | Being caught | **"Taken"** (voice in the Signal + rescue) in co-op; checkpoint + changed world in solo |
| **D-7** | Accessibility "safe mode" (no chases, all scripted scares kept) | Yes, off by default |
| **D-8** | Will the game ever be sold? | Decides website host (Vercel Hobby is non-commercial only) and distribution (itch.io supports paid/PWYW) |
| **D-9** | Release plan | **Act I first** (chapters 0–3), Acts II–III as updates |
| **D-10** | Voice chat | **None in v1** (players use Discord etc.); revisit proximity voice after Act I |

---

*Sources consulted for the technical claims: [Godot 4.8 release (Phoronix)](https://phoronix.com/news/Godot-4.8-Released), [Godot UPNP class docs](https://docs.godotengine.org/en/4.2/classes/class_upnp.html), [Vercel Hobby plan](https://vercel.com/docs/plans/hobby) & [fair use guidelines](https://vercel.com/docs/limits/fair-use-guidelines), [netfox / noray](https://foxssake.github.io/netfox/netfox.noray/guides/noray), [EOSG – Epic Online Services for Godot](https://3ddelano.github.io/epic-online-services-godot), [Blender Lab MCP server](https://www.blender.org/lab/mcp-server/), and the three repositories' READMEs and GitHub metadata ([blendrelay-mcp](https://github.com/shefq/blendrelay-mcp), [blender-modeler](https://github.com/calebrisc/blender-modeler), [scottorogers/blender-mcp](https://github.com/scottorogers/blender-mcp)).*
