# Cost register

Rule: **no paid dependency is ever introduced silently.** Anything marked "optional" is not required to build, play or distribute the game.

Legend: OSS = open source · Card = payment method required · Future cost = could become a mandatory expense later.

| Technology | Role | OSS | Free for this project | Free-tier limits | Card | Future cost risk | Fully local alternative |
|---|---|---|---|---|---|---|---|
| **Godot 4.8** | Engine | Yes (MIT) | Yes, no royalties | None | No | None | It *is* local |
| **GDScript** | Language | Yes | Yes | None | No | None | – |
| **ENet** (in Godot) | Multiplayer transport | Yes (MIT) | Yes | None | No | None | LAN play |
| **Godot UPNP** | Auto port forwarding | Yes (miniupnpc, BSD) | Yes | Router must support it | No | None | Manual port forward |
| **Blender 5.3** | 3D creation | Yes (GPL) | Yes | None | No | None | – |
| **Python + numpy** | Tools (audio gen, test runner) | Yes | Yes | None | No | None | – |
| **Git** | Version control | Yes (GPL) | Yes | None | No | None | Local repo + USB backup |
| **GitHub** (private repo) | Remote backup, collaboration | No (service) | Yes | Git LFS storage/bandwidth quotas are small (check current figures); repo size soft limits | No | Only if you buy LFS packs (avoidable) | Local + USB + free cloud drive |
| **GitHub Releases** | Game downloads | No (service) | Yes | Each file < 2 GiB | No | Low | itch.io |
| **itch.io** | Game distribution (recommended alongside) | No (service) | Yes | Revenue share only on sales (you choose %) | No for free games | None for free games | GitHub Releases |
| **Vercel Hobby** | Website | No (service) | **Only for non-commercial use** | Usage limits; account paused (not billed) if exceeded | No | **Pro plan needed if the game/site becomes commercial** | Cloudflare Pages / GitHub Pages (check their terms) or itch.io page |
| **Tailscale / ZeroTier / Radmin VPN** | Player-side connection fallback | Partly / partly / no | Yes (free plans) | User/device limits | No | Players' choice, never required | IPv6 / port forward |
| **Epic Online Services** (optional, later) | NAT traversal + relay + invites | SDK no; Godot plugin MIT | Free per Epic terms (verify) | Terms-defined | No (verify) | Low; terms could change | Direct ENet remains |
| **Steam** (optional, later) | Store + relay + invites | No | **No: US$100 per app** | – | Yes | Only if you choose Steam | itch.io |
| **Code signing** (optional) | Avoid SmartScreen warnings | – | **No** (paid certificates); SignPath Foundation is free **only for open-source** projects | – | Yes | Optional | Unsigned builds + instructions |
| **Poly Haven / ambientCG** | Textures, HDRIs | CC0 content | Yes | None | No | None | Own photos/scans |
| **MakeHuman / MPFB2** | Human base meshes | Yes | Yes (CC0 output) | None | No | None | Sculpt |
| **Freesound** | Sound effects | Per-file licences | Yes (avoid NC) | Account to download | No | None | Record your own / synthesise |
| **Mixamo** | Human animation | No | Yes (Adobe account) | Terms | No | Low | Hand animation |
| **Blender MCP / skill tools** | AI-assisted modelling | MIT | Yes | None | No | None | Manual modelling |
| **Claude Code** | AI development assistant | – | Your existing access | Your plan's limits | – | Your existing subscription; nothing new added by this project | Manual development |

**Total mandatory spend to develop, play and distribute a free game: $0.**
The only things that could ever cost money are optional: Steam, code signing, a commercial-use website plan, LFS packs, or a relay server. Each needs your explicit approval.
