# Networking foundation: test report

*13 December 2026 · Godot 4.8.stable.official.6b1d9928d · Windows 11 · i7-10610U · Intel UHD Graphics*

## What the brief asked for, and status

| # | Task | Status |
|---|---|---|
| 1 | Verify the proposed Godot networking architecture | ✅ Implemented: ENet host-authoritative, `SceneMultiplayer` auth handshake, `MultiplayerSpawner/Synchronizer`, `OfflineMultiplayerPeer` for solo |
| 2 | Create a small LAN multiplayer prototype | ✅ `game/` — greybox Main Street + Field Office, menu, HUD, journal |
| 3 | Test two-player movement & synchronisation | ✅ Automated (loopback); see results |
| 4 | Test a direct internet connection | ⚠️ **Not possible from one machine.** It needs a second network. The procedure is ready ([CONNECTIONS.md](CONNECTIONS.md#how-to-run-the-real-internet-test-needs-a-second-person-or-device)). Local IPv6 path verified. This machine's network checked (likely CGNAT, no UPnP, IPv6 present). |
| 5 | Document connection limitations | ✅ [CONNECTIONS.md](CONNECTIONS.md) |
| 6 | Test the same gameplay in solo | ✅ Automated |
| 7 | Establish the six-player architecture | ✅ 6 players tested + 7th refused |

## How to run the tests

```powershell
python tools\run_net_tests.py            # everything (~4 min)
python tools\run_net_tests.py --only 6   # one scenario: solo | 2 | ipv6 | 6
```

Each instance is a separate headless Godot process talking over real UDP sockets on this PC. Logs go to `builds/test_logs/`.

## Results (final run)

```
SUMMARY
  PASS  solo
  PASS  2 players
  PASS  2 players over IPv6 + room code
  PASS  6 players          (host log: 10 lines of known engine noise, see below)
```

### What each multiplayer run verifies

1. Host starts an ENet server on a UDP port; its own player spawns.
2. N−1 clients connect, pass **admission** (protocol version, capacity, password), load the level *during* admission, then spawn.
3. **Movement sync:** each client moves itself; the host sees every client within 0.6 m of its reported position (measured Δ ≈ 0.2 m after landing from the 0.2 m spawn height).
4. **Host interaction:** the host opens the Field Office door → `WorldState` → all peers.
5. **Client interaction:** a client takes the letter → request → host validates distance → evidence appears for **everyone**.
6. **Shared horror beat:** a client walks to the east end → the Director fires `streetlights_wake` → every peer presents it; the host applies persistent consequences (streetlights off, door slammed, office lamp on).
7. **Targeted event:** a client alone in the office → `peripheral_figure` reaches **only that client** (verified absent on the host and other clients).
8. **Reports:** every client confirms door state, evidence, persistent change, events seen, and player count = N.
9. **Disconnect/reconnect:** one client leaves; the host removes the body and keeps the seat; the client rejoins with the same token → **same slot, restored at its last position** (exact), and **snapshot** restores world state.
10. *(6-player run only)* A **7th player** is refused: "The session is full (6/6 investigators)." A **wrong-protocol client** is refused: "Version mismatch…".

### Solo run verifies

No socket opened (`OfflineMultiplayerPeer`); the local player is the authority (same code path as host); door, evidence, the shared beat with persistent consequences, and the **targeted** event all work for a lone player.

## Bugs found and fixed during testing

| Bug | Cause | Fix |
|---|---|---|
| Reconnected player spawned at (0,0,0) instead of their seat | A `MultiplayerSynchronizer` ignores incoming state for nodes the local peer owns, so the host's spawn position never reached the owner | Placement handshake: the owner asks the host for its spawn transform (`_rpc_request_placement`); everyone ignores the body's sync until `sync_placed` |
| Host logged errors kicking refused peers | The refused client had already hung up before the host's delayed disconnect | Track refused peers; only kick if still present |
| Host logged send errors when several players left together | Player-list broadcast sent mid-poll to peers ENet had already dropped | Coalesce broadcasts to end of frame |
| Test-only race on body removal | `queue_free` completes at end of frame | Test waits for removal |

## Known engine noise (not a game bug)

`ERROR: Unable to send packet on channel 0, max channels: 0` appears in the host log **only when several clients disconnect in the same instant** (the test ends with all 5 clients leaving at once). It comes from Godot's internal replication sending to peers ENet has already reset, within the same network poll. Remaining state is unaffected.

Verified: with departures **0.5 s apart** (`--quit-stagger 0.5`), the same 6-player run produces **zero** errors. The test runner reports these lines separately as "known engine noise" rather than hiding them. Re-check after Godot 4.8.x patch releases.

## Rendering check on the development laptop

Windowed, 1280×720, Forward+ (Vulkan 1.3), Intel UHD, V-Sync on, greybox content:

| View | Avg FPS |
|---|---|
| Street (fog, moon shadows, flashlight shadows) | 58.7 |
| Office door / street | 55.7 |
| Office interior (shadowed omni + flashlight + radio audio) | 47.2 |

Screenshots: `builds/screens/`. This is **greybox**; real assets will cost more. The Low tier plan (FSR, baked lighting) exists for that reason.

## Not yet tested (next steps)

- Real internet connection across two networks (needs a second person/device).
- Latency and packet loss (use *clumsy* on Windows to inject 100–200 ms, 2–5% loss).
- Long sessions (2 h soak), save/load, host quitting mid-beat.
- Two instances *windowed* on one PC for a manual feel test (works: run the game twice, Host in one, Join `127.0.0.1` in the other).
