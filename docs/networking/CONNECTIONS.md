# Connecting players: what works, what doesn't, and why

THE HOLLOW SIGNAL uses **direct host-to-client networking (Godot ENet over UDP)**. One player hosts; up to five others connect straight to the host's PC. There is no game server, no relay and no account. That keeps the game free to run forever, but it means **some internet connections cannot host.** This page is honest about which.

Default port: **UDP 24650** (configurable in the Host panel).

## Quick answer

| Your situation | Can you host? | What to do |
|---|---|---|
| Everyone on the same Wi-Fi/LAN | **Yes** | Host → share the LAN room code from the journal (Tab). Allow the game through Windows Firewall when asked (Private network). |
| Home broadband, router has a public IPv4, UPnP on | **Usually** | Host → Tab → *Try automatic port opening (UPnP)* → share the "Internet" room code |
| Home broadband, public IPv4, UPnP off | **Yes, with setup** | Forward **UDP 24650** on your router to your PC's LAN address, then share your public IP (or a room code made from it) |
| Both host and friends have **IPv6** | **Often** | Share the IPv6 room code. Works if neither side's router firewall blocks inbound UDP. Many routers allow opening it; some ISPs block it. |
| ISP uses **carrier-grade NAT (CGNAT)** — common on mobile data, phone hotspots and many fibre/wireless ISPs | **Not over IPv4** | Use IPv6 if available, a free **VPN-LAN tool** (below), or let a friend with a public IP host |
| Double NAT (ISP modem-router + your own router) | **With setup** | Forward the port on **both** routers, or put the ISP box in bridge mode, or use IPv6 / VPN-LAN |
| School/office/public Wi-Fi | **Rarely** | Usually blocks inbound and often outbound UDP; use mobile data or VPN-LAN |

**The in-game "Check my network" button** (main menu) asks your router about itself, changing nothing, and tells you which row you are in. It detects UPnP, double NAT and CGNAT (`100.64.0.0/10`), and lists IPv6 addresses.

## The concepts (short)

- **Public IPv4:** an address the whole internet can reach. Hosting needs one on the host side (or IPv6 / a relay).
- **NAT:** your router shares one public address among your devices. Inbound connections are dropped unless a **port forward** tells the router which PC gets them.
- **UPnP:** lets the game ask the router to create that port forward automatically. Many routers support it; some ship with it off; ISP-managed routers often disable it.
- **CGNAT:** your ISP puts *many customers* behind one public IPv4. You can't forward ports on equipment you don't control, so **nobody can connect in over IPv4. No setting on your side fixes this.** Signs: your router's WAN address starts with `100.64`–`100.127`, or is a private address (`10.x`, `172.16–31.x`, `192.168.x`).
- **IPv6:** enough addresses for every device to be globally reachable, so there is no NAT. The remaining obstacle is the router's IPv6 firewall, which usually blocks unsolicited inbound traffic by default.
- **Firewall:** Windows asks once whether the game may accept connections. Choose *Private networks*. Third-party antivirus firewalls may need a manual rule for UDP 24650.

## Free fallbacks that need no game server

| Tool | Free? | Account | Open source | How it helps | Limits to check |
|---|---|---|---|---|---|
| **Tailscale** | Free personal plan | Yes | Clients yes; coordination server no | Puts players on a private virtual LAN. Falls back to Tailscale's relays (DERP) when direct fails, so it **works through CGNAT**. Join with the host's Tailscale IP. | User/device limits on the free plan (check current terms); relayed traffic adds latency |
| **ZeroTier** | Free tier | Yes | Client source-available | Same idea: virtual LAN network ID shared with friends | Free-tier device limits (check current terms) |
| **Radmin VPN** | Free | No | No (closed source) | Popular for LAN games on Windows | Windows only; closed source; trust decision |

These are **player-side, optional** tools. The game doesn't depend on them, and THE HOLLOW SIGNAL never installs them.

## Options that need external infrastructure (not used now)

| Option | What it would add | Cost | Status |
|---|---|---|---|
| **NAT punch-through server** (e.g. open-source *noray*, MIT) | Connects many NAT'd players without port forwarding; relay fallback | Software free, but needs **a server with a public IP running 24/7**. Free cloud tiers that could host it usually require a **payment card**. | Not planned. It would add a mandatory server you must maintain. |
| **Epic Online Services P2P** (via community GDExtension, e.g. EOSG, MIT) | NAT traversal **plus Epic-run relays**, lobbies, friend invites | Free per Epic's developer terms; needs an Epic developer account and agreement acceptance. **Verify current terms before adopting.** | **Candidate for after the vertical slice** (decision D-4), as an optional second transport. Only `net.gd` changes. |
| **Steam Networking Sockets** | Excellent NAT traversal + Valve relay, Steam friend invites | **US$100 per app** (Steam Direct fee) | Only if you decide to publish on Steam |
| **Dedicated server** | Host-independent sessions, host migration | Monthly hosting fees | Not needed; the architecture allows it later |

## Privacy

- Joining a direct-connection game **reveals the host's IP address to the joining players.** That is unavoidable with direct networking: only play with people you trust.
- Room codes **disguise** the address (it isn't readable in the code) but do **not** protect it: a technical person can decode it. Share codes privately (DMs), not in public channels or on stream.
- The journal hides codes until you click *Show*, so they don't appear on screen by accident while streaming.
- Use the **session password** if a code might leak.
- The game never sends your address to any service. The network check only talks to your own router.

## The developer machine (measured 13 Dec 2026)

- Private IPv4 (`10.x`), **no UPnP response**, gateway reached over IPv6, and **4 global IPv6 addresses**. This pattern is typical of a phone hotspot or a CGNAT ISP.
- **Conclusion:** this PC very likely cannot host over IPv4. Hosting over **IPv6** may work, depending on the ISP/router firewall. A VPN-LAN tool, or a friend with public IPv4 hosting, will work.

## How to run the real internet test (needs a second person or device)

You need **two different networks**: e.g. your laptop on home Wi-Fi and a friend at their home. A laptop on your phone's mobile data also works as the second network.

1. Both run the same build (same version: the menu shows `protocol N`).
2. Host: **Host session**. Tab → *Show room codes*.
3. Try in this order and note which works:
   a. the **IPv6** room code (if both sides list a global IPv6 address under *Check my network*);
   b. *Try automatic port opening (UPnP)* → the **Internet** code;
   c. manual router port forward of UDP 24650 → public IPv4;
   d. both install Tailscale → host the session → friend joins the host's Tailscale IP (100.x.y.z).
4. Record results in [NETWORKING_TEST_REPORT.md](NETWORKING_TEST_REPORT.md): connection type, ISP type (home fibre / mobile / etc. — no addresses), ping shown in the HUD, any drops.

Failure to connect shows *"Could not reach the host…"* after ENet's connection timeout (about 5–30 s by default).
