# ADR-003: Downloadable Windows build first; no browser version

- **Status:** Accepted by the brief; browser version evaluated and rejected for now
- **Date:** 2026-12-13

## Browser (web export) evaluation
| Factor | Finding for this game |
|---|---|
| Renderer | Web export uses the **Compatibility (WebGL 2)** renderer: no Forward+ features (volumetric fog, SDFGI, clustered lighting at our scale). The horror look depends on these. |
| Multiplayer | Browsers can't open raw UDP: ENet is unavailable. We'd need WebSocket or WebRTC, which means a signalling server: external infrastructure. |
| Memory/loading | Realistic assets mean hundreds of MB downloaded before play, within browser memory limits. |
| Threads/audio | Needs cross-origin isolation headers for threads; audio latency is higher. |
| Vercel | Hosting the files is possible, but Vercel doesn't make a game server, and Hobby is non-commercial only. |

**Verdict:** a browser build would be a worse, partly different game and would need server infrastructure. Revisit only for a small free *teaser* (e.g. a single-player Echo audio experience).

## Decision
- Windows x86_64 export (`.exe` + embedded `.pck`).
- Distribute via **GitHub Releases** (each file < 2 GiB) and optionally **itch.io** (free; delta patches with `butler`; can sell later).
- Website: static site on Vercel Hobby while the game is free (see D-8 if commercial).
- Settings and saves live in `%APPDATA%\TheHollowSignal\` (`user://`).
- Unsigned executables will show SmartScreen warnings; documented for players until/unless code signing is approved.
