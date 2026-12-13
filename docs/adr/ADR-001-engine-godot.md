# ADR-001: Godot 4.8 + GDScript as the engine

- **Status:** Proposed (prototype built on it; awaiting approval D-2)
- **Date:** 2026-12-13

## Context
Zero budget; development on an Intel UHD laptop (i7-10610U, 16 GB, 256 GB SSD); realistic first-person horror; 1–6 player co-op without paid servers.

## Decision
Godot 4.8 stable, Forward+ renderer with scalable quality tiers, statically typed GDScript.

## Consequences
- ✅ Free, MIT, no royalties or accounts; tiny install; the editor runs on this hardware (greybox measured 47–59 FPS at 720p).
- ✅ Built-in ENet, high-level multiplayer, UPnP: no paid networking SDK needed.
- ⚠️ Lower realism ceiling than UE5; mitigated by horror art direction (fog, controlled light, sound).
- ⚠️ 4.8 is days old: stay on 4.8.x, no mid-production minor upgrades without a test pass.
- Rejected: **Unreal 5** (hardware can't run the editor practically), **Unity 6** (no decisive advantage, proprietary terms and account dependency).
