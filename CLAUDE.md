# CLAUDE.md — Saltmarrow

Guidance for AI agents working in this repository. The game is called **Saltmarrow**: an original co-op zombies shooter. Keep it original — no names, layouts, perks or weapons from existing games.

## Repository & Workflow

Scripts are authored locally in `src/` (source of truth) and pushed to Roblox Studio via `tools/sync.mjs`. There is no Rojo.

| Local | Studio Destination |
| --- | --- |
| `src/shared/` | `ReplicatedStorage.Shared` |
| `src/server/` | `ServerScriptService.Server` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts.Client` |
| `*.server.luau` / `*.client.luau` / `*.luau` | Script / LocalScript / ModuleScript |

### Core Commands

```bash
node tools/sync.mjs               # Push all scripts in src/ to Studio
node tools/sync.mjs Systems       # Push only paths containing "Systems"
node tools/harbor/build.mjs       # Rebuild entire map & verify: base, lighting, zone1-6, backdrop, lobby, supplies, daylight, boundary
node tools/harbor/build.mjs zone3 # Rebuild a single zone, rerun daylight & verify
node tools/harbor/build.mjs lighting   # Re-apply lighting only
node tools/run-luau.mjs <file.luau>    # Run any Luau file in Studio (edit context)
```

> **Rule:** Always edit `src/` and run `tools/sync.mjs`. Never edit scripts directly in Studio.

---

## Game Architecture

Round-based co-op zombie survival shooter set in **Port Saltmarrow** (an original storm-struck fishing harbor at dusk).

### Architecture Principles
- **Server Authority:** All stateful logic (credits, health, damage, waves, doors, keys, inventory) is validated and owned by the server. Clients send intents only (`FireWeapon`, `Interact`).
- **Entry Points:** Single server entry (`src/server/Main.server.luau`) and single client entry (`src/client/Main.client.luau`). Two-phase bootstrap: call `init()` on all modules before `start()`.
- **Communication:** Server creates all Remotes up-front from `Shared/Remotes.luau`. Remote payload types live in `Shared/Types.luau`. No ad-hoc remotes.
- **State Replication:** Replicated match state lives as attributes on `ReplicatedStorage.GameState` (Round, Phase, PowerOn, UnlockedZones, ClearedZoneWaves, CurrentZoneWaveCleared, FoundKeys, ObjectiveChecklist, HintTargetPos, HintTargetLabel, StageDirectorText, MissionText, NextZoneGoal, TeamCredits, ExfilAvailable, ExfilBellPos, ExfilBossHP, ExfilBossMaxHP).
- **Tag-Driven Map (CollectionService):** Map objects are data models with attributes, not scripts. Managers bind via `CollectionService` handling both added and removed instances.
- **Economy:** Team-pooled costs for doors and exfil (`Economy.teamCost`, `trySpendPooled`). Payouts and multipliers managed strictly through `EconomyManager`.

### System Structure
- **Server (`src/server/Systems/`):** `LobbyManager`, `SupplyManager`, `WaveManager`, `ZombieAI`, `EconomyManager`, `WeaponSystem`, `InteractionManager`, `MissionManager`, `EscapeManager`, `PlayerStateManager`, `DropManager`, `BarricadeManager`, `MapService`, `StudioBridge`, `DevCommands`.
- **Client (`src/client/Controllers/`):** `WeaponController`, `HudController`, `MinimapController`, `MovementController`, `SoundController`, `DevController`.
- **Shared (`src/shared/`):** `Net`, `Remotes`, `Signal`, `Tags`, `Types`, `WeaponVisual` (builds the held gun and first-person viewmodel from `ReplicatedStorage.WeaponModels`), `UiTheme` (the one palette and font set every HUD/minimap/billboard uses: tarred-plank panels, sailcloth text, signal-yellow / flag-red / sea-glass accents; Merriweather for big numbers and titles, Source Sans for the rest; sentence case, no ALL-CAPS labels).
- **Shared Config (`src/shared/Config/`):** `Weapons`, `Zombies`, `Waves`, `Economy`, `Perks`, `PowerUps`, `Missions`, `Exfil`, `Sounds`, `PlayerConfig`.

---

## Map & Progression: Port Saltmarrow (`workspace.SaltmarrowMap`)

Built procedurally via `tools/harbor/*.luau` (`lib.luau` is prefixed to every step; later definitions in it override earlier ones). To change the map, edit those files and rebuild — never hand-edit `SaltmarrowMap` in Studio, a rebuild overwrites it. Layout climbs from sea level (+Z is South/sea, -Z is North/inland):
- **Y=4 (`L.QUAY_Y`):** Ferry Pier (spawn), The Quay, Fish Pier, Cannery wharf, Boatyard.
- **Y=14 (`L.ROW_Y`):** Lantern Row terrace.
- **Y=34 (`L.HEAD_Y`):** Beacon Head & Lighthouse.

### Lobby, team play, healing
- **Lobby (`LobbyManager`, map `SaltmarrowMap.Lobby`, Gull Rock at x≈180 z≈386):** every match starts with `Phase = "Lobby"`. Max 4 players (extras are kicked with a message). Everyone stands on the ferry Kittiwake (`LobbyBoarding` box) and the leader — the earliest joiner still in the server — rings the `LobbyBell` at the gangway head; then all land on the Ferry Pier. After Victory/GameOver the crew returns to the rock. MissionManager leaves the checklist to LobbyManager while in the lobby.
- **Downed:** a downed player lies face-down and crawls (root rig attachment tilted, body in the `Downed` collision group, camera lowered), zombies ignore them, teammates see a "needs a revive" marker and hold F to revive.
- **Zombie targeting (`ZombieAI` threat):** damage a player deals to zombies builds threat (half-life 3s); zombies chase the biggest threat within 160 studs, else the nearest player, and always swing at whoever is in reach. One player can pull the horde while another revives.
- **Damage pacing:** at most one hit per player per `PlayerConfig.HitCooldown` (0.35s).
- **Healing (`SupplyManager`):** players carry Bandages (Q, +50% over 1.2s) and First aid kits (E, full over 2.5s); start with 2 and 1, cap 4 and 2. 15 `MedSupply` crates (built by `tools/harbor/supplies.luau`) hand them out and restock after 90s.

### Linear Progression Flow (`1 → 2 → 5 → 3 → 4 → 6 → Exfil`)

Waves never stop: a 12s break (`Waves.IntermissionTime`) then the next round, whether or not the team has opened the next zone; the first time a zone is cleared the break is 30s (`Waves.ObjectiveBreak`) so players can reach its objectives. `GameState.NextWaveAt` drives the HUD "Next wave in Ns" countdown. A zone's doors, keys, switches, fuses and lance parts unlock once **one wave that started with that zone open** has been cleared (`WaveManager.isZoneWaveCleared`); after that they work mid-wave. Remaining 1–3 stragglers enrage after 15s of inactivity. Players have `[J]` to collapse/expand the compact checkmark objective UI and `[H]` for an on-demand 20s-cooldown Scout Hint arrow + bearing.

1. **Zone 1 (Ferry Pier, Spawn) → Zone 2 (Quay):**
   - Clear Wave 1 & buy door `Barrier_FerryPier_to_Quay` ($750 team-pooled).
2. **Zone 2 (Quay) → Zone 5 (Boatyard):**
   - Clear Main Lobby wave, collect `Key_Boatyard` ("BOATYARD KEY") from Harbourmaster's Office chart table.
   - Unlock `Barrier_Quay_to_Boatyard` ($0, requires `Key_Boatyard`).
3. **Zone 5 (Boatyard) → Zone 3 (Cannery):**
   - Clear Boatyard wave, collect `Key_Cannery` ("BOLT CUTTERS") from Tregarth & Son Boat Shed workbench.
   - Unlock `Barrier_Quay_to_Cannery` ($0, requires `Key_Cannery`).
4. **Zone 3 (Cannery) → Zone 4 (Lantern Row):**
   - Clear Cannery wave, turn on Cannery Dynamo (`PowerSwitch`).
   - Collect `Key_UpperLobby` ("UPPER LOBBY KEY") from Cannery Foreman's desk.
   - Unlock `Barrier_Quay_to_Row_KipperStairs` ($0, requires Power ON + `Key_UpperLobby`).
5. **Zone 4 (Lantern Row) → Zone 6 (Beacon Head):**
   - Clear Upper Lobby wave, collect `Key_Lighthouse` ("LIGHTHOUSE KEY") from Customs House counter.
   - Unlock `Barrier_Row_to_BeaconHead` ($0, requires `Key_Lighthouse`), ascending the `BeaconRoad` stone stairway.
6. **Endgame / Exfil (Fish Pier):**
   - Clear a Beacon Head wave, then forge the **Stormglass Lance** (`PlasmaRay`): 3 `QuestPart`s on the headland (Fog Signal House compressor, sheep fold, upturned dinghy) → `WeaponBench_StormForge` at the foot of the signal mast, which charges for 45s only while a player stands within 22 studs, under its own horde (walkers, hounds, 2 brutes). Each player then takes a lance from the forge. It deals 3× damage to the Dockyard Titan (`BossMultiplier`) and is not in the Mystery Box. The `LampSwitch` stays locked until the lance exists.
   - Gather 3 Lamp Fuses (`LampFuse` 1-3) → Insert into `FuseSocket`s → Flip `LampSwitch` to ignite the Saltmarrow Light (`BeaconLamp`), activating the Fish Pier signal beacon.
   - Ring Fish Pier bell (`ExfilPoint`, $5000 team-pooled) to moor the Pilot Rescue Boat with a 55-stud Extraction Zone ring, top-center timer, Dockyard Titan boss HP bar, and out-of-zone warning/return arrow. Victory upon clearing hostiles inside the Fish Pier zone (or surviving 90s with Titan defeated inside zone).

### Sealed Shortcuts & Barriers
5 permanent barricades (`CanCollide = true`, not buyable) enforce the linear sequence:
- `Sealed_Quay_to_Row_GullSteps`
- `Sealed_Tavern_to_Row`
- `Sealed_Boatyard_to_Row`
- `Sealed_Cannery_to_BeaconHead`
- `Sealed_CliffStairs_Bottom`

### Key Map Tags (`Shared/Tags.luau`)
- `ZombieSpawn` (attributes: `ZoneId`, optional `Barricade`, `Kind=Ground`)
- `BuyableDoor` (attributes: `Cost`, `FromZone`, `ToZone`, optional `RequiredKey`, `RequiresPower`, `DoorLabel`; PrimaryPart = `Blocker`)
- `ObjectiveKey` (attributes: `KeyId`, `Label`, `ZoneId`)
- `Barricade`, `WallBuy`, `PerkMachine`, `MysteryBoxSpot`, `UpgradeStation`, `PowerSwitch`, `AmmoCache`, `LootChest`, `ExfilPoint`, `PlayerBound`

---

## Testing & Verification

Roblox Studio connects via MCP server (`localhost:58741`). Since MCP playtest output is decoupled in Studio local places, use the **Studio Bridge** for runtime testing:

### Studio Bridge Workflow
1. Start bridge server: `node tools/bridge.mjs serve` (port 58790).
2. Start playtest in Studio (or MCP `start_playtest` `mode: "play"`).
3. Monitor logs: `node tools/bridge.mjs log [count] [warn]`
4. Send dev commands: `node tools/bridge.mjs send <cmd>`
5. Stop playtest: `node tools/bridge.mjs send stop`

### In-Game Dev Commands (F8 Console or Bridge)
- `start` — Sail from the lobby without boarding (solo testing)
- `use <Bandage|FirstAid>` — Use a supply (same path as Q / E)
- `cam` — Toggle a third-person camera (check poses and models)
- `god` / `bot` — Invulnerability and auto-aim combat bot
- `credits <amount>` — Grant team credits
- `round <n>` — Skip to wave `n`
- `power` — Toggle cannery power switch
- `unlock` — Unlock all zones, power, and keys
- `quest <keys|strongroom|forge|lance|light|all>` — Fast-forward objectives (`forge` collects the lance parts and starts the forge charge; stand at it with `tp forge`)
- `tp <zone>` — Teleport player to zone (1-6, exfil)
- `spawn <type>` — Spawn Walker, Sprinter, Brute, or Hellhound
- `killall` / `heal` / `down` / `revive` / `exfil`

### Looking at the map
MCP `capture_screenshot` returns nothing. Use `SHOT_DIR=<dir> bash tools/look.sh <name> camX camY camZ targetX targetY targetZ`: it aims the Studio edit camera and saves a PNG of the Studio window (`tools/shot.ps1`) that you can Read. Check visual changes this way before calling them done.

### Map build rules
- Build with `L.building` / `L.wall` / `L.shopfront` (framed openings, trims, wainscot, beams), never raw boxes; prefer Synty meshes (`L.fitMesh`; they face -Z) over part-built props; no SmoothPlastic except window panes.
- Flicker comes from two parts sharing a face plane: offset surface detail by at least 0.05.
- `L.DAYTIME = true` builds street lamps unlit, and the `daylight` step switches off every light not in `INDOOR_LIGHTS`, so the sun alone casts the outdoor shadows.
- Smooth terrain renders ~2 studs above its fill: always use `L.terrainBox`. Water only fills empty cells.
- Gun models: `node tools/run-luau.mjs tools/weapon-models.luau` builds `WeaponModels.LMG` and `.StormglassLance` (part-built, `FixedFinish` attribute); run it before weapon-colors.
- Cipher digits: once read, a `CipherDigit` billboard stays over each strongroom clue until the match resets.
- Gun textures: Roblox stopped serving four of the weapon kit textures (rifle, pistol, SMG, sniper). `node tools/run-luau.mjs tools/weapon-colors.luau` paints those guns gunmetal/walnut and restores any texture that loads again; rerun it after replacing `WeaponModels` or rebuilding wall-buys.
- If everything turns invisible or grey at once (zombies, guns) and the output shows `HTTP 403` on assets, Studio's Roblox login is broken (it happened once when the account was locked): fix the login, not the code.
- Sign lettering: `L.label` maps painted boards (`Enum.Font.Antique` callers) to Merriweather and machine/gate plates (`GothamBlack`) to Oswald, with a margin; keep new signs on those two.
- Not settable over MCP (user runs it in the command bar): `game.Lighting.Technology = Enum.Technology.Future; game.MaterialService.Use2022Materials = true`.

### Studio connection
- MCP server `npx -y robloxstudio-mcp@latest` on `localhost:58741`; `curl http://localhost:58741/health` shows `pluginConnected`. After every Studio restart the user must click the MCP plugin's **Connect**.
- `execute_luau` does not return tables (print instead). Game Settings is unavailable for this local-file place (`Place1.rbxl`); remind the user to save with Ctrl+S.

### Static Verification
- Compile check: `get_script_analysis` over `ServerScriptService`, `StarterPlayerScripts`, and `ReplicatedStorage`.
- Map integrity: `node tools/harbor/build.mjs verify` checks tag counts, door links, key placements, and player bounds.

---

## Current Status (2026-11-17)

- **Cleanup:** the retired first map and everything tied to it (its generator, reference image and video, backups, plan file, legacy `workspace.Map` code path, `ServerStorage.MapBackups`) were deleted on 2026-11-17.

- **Codebase:** All 38 Luau scripts across Shared, Server, and Client are synced and pass compile & live Studio playtest checks with 0 script errors (wave-clear gating, `[H]`/`[J]` checklist UI, top-center Exfil HUD, and Victory flow verified).
- **Map:** Port Saltmarrow is built (`SaltmarrowMap`) with `VERIFY OK`, including the cleared `BeaconRoad` stairway corridor (`Y=14..34`) and `TowerEntranceStairs` into `SaltmarrowLight`.
- **Next Steps:**
  1. Save place file in Studio (`Ctrl+S` on `Place1.rbxl`).
  2. Full co-op playtest walkthrough (Ferry Pier spawn → key collection → Cannery power → Beacon Head ignition → Fish Pier exfil).
  3. Final visual polish on weapon viewmodels and hold animations if desired.
