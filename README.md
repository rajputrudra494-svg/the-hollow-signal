# THE HOLLOW SIGNAL

First-person psychological/supernatural horror for **1–6 players** (solo or co-op), set in the abandoned settlement of Vesper.
Built with **Godot 4.8** and **Blender**, on a zero budget.

> Status: **pre-production + networking prototype.** Read [docs/PREPRODUCTION_PROPOSAL.md](docs/PREPRODUCTION_PROPOSAL.md) first; it ends with the decisions that need approval.

## Run the prototype

1. Install Godot 4.8 (done on the dev machine via `winget install GodotEngine.GodotEngine`).
2. Open `game/project.godot` in Godot and press **F5**, or run from a terminal:
   ```powershell
   & "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe" --path game
   ```
3. **Investigate alone**, **Host session**, or **Join** (room code or address).
   To try multiplayer on one PC, start the game twice: Host in one, Join `127.0.0.1` in the other.

**Controls:** WASD move · Shift sprint · Ctrl/C crouch · Mouse look · **E** use · **F** flashlight · **Tab** journal (team, shared evidence, room codes) · **Esc** menu.

**What to try:** open the Field Office door, switch the light and radio on, take the letter on the desk, then walk to the far (east) end of the street.

## Automated tests

```powershell
python tools\run_net_tests.py           # solo, 2 players, IPv6 + room code, 6 players (+ refusals)
```

## Repository layout

| Path | Contents |
|---|---|
| `docs/` | Proposal, ADRs, networking guide & test report, cost register |
| `game/` | The Godot project (scenes, scripts, imported assets) |
| `blender/` | Blender source files (not imported by Godot directly; export `.glb`) |
| `tools/` | Helper scripts (test runner, placeholder audio generator) |
| `licenses/` | Asset licence register + third-party licence texts |
| `website/` | Static website (later) |
| `builds/` | Exports, logs, screenshots (git-ignored) |

## Architecture in one paragraph

`Net` (transport: ENet or offline) → `Session` (players, admission, reconnection) → `WorldState` (host-authoritative shared state) → `HorrorDirector` (decides on host, presents on each peer) → gameplay (player, interactables). Solo uses the same code with an offline peer. See [ADR-002](docs/adr/ADR-002-networking-host-authoritative-enet.md).

## Conventions

- GDScript, statically typed; one responsibility per script; no giant files.
- World-state keys: `domain/id` (e.g. `door/field_office`, `evidence/letter_field_office`).
- Assets: `SM_` meshes, `M_` materials, `T_` textures; every external asset goes in `licenses/ASSET_REGISTER.csv`.
- Bump `GameConfig.PROTOCOL_VERSION` whenever networked data changes.

This project is independent of any other project on this machine.
