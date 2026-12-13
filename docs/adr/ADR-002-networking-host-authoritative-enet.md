# ADR-002: Host-authoritative direct ENet, one code path for 1–6 players

- **Status:** Accepted by the brief ("FINAL ARCHITECTURE DECISION — APPROVED"); implemented and tested
- **Date:** 2026-12-13

## Context
No recurring server bill; 1–6 players; solo must be fully local; must be able to migrate to dedicated servers later.

## Options considered
| Option | Cost | Complexity | Reliability of connecting | Security |
|---|---|---|---|---|
| **Host-authoritative peer hosting (chosen)** | $0 | Low–medium | Depends on host's network (CGNAT/UPnP issues) | Host sees clients' IPs; host could cheat (irrelevant in private co-op) |
| Dedicated authoritative servers | Monthly hosting | High (ops, updates, scaling) | High | Best |
| Managed services (Steam/EOS relays, commercial relays) | $0–$$ (Steam $100/app; EOS free; commercial relays metered) | Medium (SDK integration) | Highest for P2P | Hides IPs via relay |
| Vercel/WebSockets as game server | Free tier not designed for persistent real-time state; non-commercial terms | High | Medium | – |

## Decision
- `Net` creates an `ENetMultiplayerPeer` (host/client) or an `OfflineMultiplayerPeer` (solo). Everything else uses Godot's `MultiplayerAPI`.
- Admission happens inside `SceneMultiplayer`'s **auth phase**: version, password, capacity, name, reconnect token. The client loads the level *before* completing auth, so replication never targets a scene the client doesn't have.
- **Authority:** the host owns world state, spawning and horror decisions. Each client owns only its own body's movement (interpolated at ~30 Hz).
- Host leaving ends the session (v1).

## Consequences
- ✅ Tested: solo, 2, 6 players, IPv6, room codes, refusals, reconnect with seat restore.
- ⚠️ Some ISPs (CGNAT) can't host: documented, with free fallbacks; optional EOS transport later (D-4).
- ↗️ Migration: dedicated server = a headless build of the same project; relays = a new peer factory in `net.gd`.
