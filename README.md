# Port Saltmarrow

An original round-based co-op zombie survival shooter for **Roblox** by **Tapasvi Madhak**, set in a storm-struck fishing harbor at dusk.

> *"No light, no boat."*

## Story

After a storm passes over Port Saltmarrow, the ferry leaves Mara on the pier at dusk—and the dead begin walking back up from the sea. With the Saltmarrow Light dark above the town and its fuses missing, Mara and Ilan must fight from the pier through the boatyard, cannery, and Lantern Row to relight the beacon and summon the last pilot boat.

- Read the narrative sample: [Port Saltmarrow The Last Boat.md](./Port%20Saltmarrow%20The%20Last%20Boat.md)

## Gameplay

- **Co-op Squads (1–4 Players):** Form squads in the Gull Rock lobby using 5-character party codes, board the ferry *Kittiwake*, and ring the bell to deploy.
- **Linear Harbor Progression:** Fight through relentless waves across six interconnected zones—**Ferry Pier**, **The Quay**, **Boatyard**, **Cannery**, **Lantern Row**, and **Beacon Head**—using team-pooled credits, keys, and the Cannery Dynamo power switch.
- **Endgame & Exfil:** Collect three headland parts to forge the **Stormglass Lance**, gather three **Lamp Fuses** to ignite the **Saltmarrow Light**, ring the Fish Pier bell, and defeat the **Dockyard Titan** to board the pilot boat.
- **Downed, Bleed-Out & Supplies:** Downed players can crawl and be revived by teammates (`F`) within 45 seconds. Carry **Bandages** (`Q`) and **First Aid Kits** (`E`) restocked from supply crates, and spend rationed **Hints** (`H`, 2 per stage) when you need direction.
- **Desktop & Mobile:** Supports keyboard/mouse (including sprint and slide) and a dedicated landscape touch HUD with a custom thumbstick.

## Arsenal & Perks

### Weapons
| Weapon | Role | Upgrade |
| --- | --- | --- |
| **M9 Pistol** | Sidearm | Twin Inferno |
| **Pump Shotgun** | Close-quarters | Gravedigger |
| **Viper SMG** | High-rate SMG | Venom Swarm |
| **AR-7 Rifle** | Assault rifle | Warlord AR |
| **Hammer LMG** | Heavy automatic | Juggernaut's Fist |
| **Longbow Sniper** | Long-range precision | Eclipse |
| **Stormglass Lance** | Forgeable wonder weapon (3× boss damage) | Tempest Sovereign |

### Perks
- **Ironhide** — Doubles max health (100 → 200)
- **Quick Hands** — 50% faster reload
- **Rapid Fire** — +33% fire rate and +50% bullet damage
- **Marathon** — Faster walking and sprinting
- **Second Wind** — Revive teammates twice as fast
- **Pack Mule** — Carry a third weapon

### Enemies
- **Walker**, **Hellhound**, **Brute**, **HVT**, and the **Dockyard Titan** (`ExfilBoss`).

## Repository Structure

```text
├── Place1.rbxl                      # Roblox Studio place file
├── Port Saltmarrow The Last Boat.md # Narrative sample
├── CLAUDE.md                        # Architecture & agent development notes
├── src/
│   ├── shared/                      # ReplicatedStorage.Shared (Net, Remotes, Configs, UiTheme, WeaponVisual)
│   ├── server/                      # ServerScriptService.Server (Main + Systems)
│   └── client/                      # StarterPlayerScripts.Client (Main + Controllers)
└── tools/
    ├── sync.mjs                     # Push src/ scripts to Roblox Studio
    ├── compile-check.mjs            # Compile-check all .luau files in Studio
    ├── stage.mjs                    # Fast-forward Play to a stage in Studio
    ├── bridge.mjs                   # Studio Bridge for playtest logs & dev commands
    └── harbor/                      # Procedural map builder (build.mjs, zone1-6, lobby, supplies, verify)
```

## Development

Scripts are authored in `src/` (Luau, `--!strict`) and synced into Roblox Studio via `tools/sync.mjs` (no Rojo):

```bash
node tools/sync.mjs               # Push all scripts in src/ to Studio
node tools/harbor/build.mjs       # Rebuild the Port Saltmarrow map and verify
node tools/compile-check.mjs      # Compile-check all .luau scripts in Studio
```
