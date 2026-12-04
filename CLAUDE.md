# CLAUDE.md — Saltmarrow

Guidance for AI agents working in this repository. The game is called **Saltmarrow**: an original co-op zombies shooter. Keep it original — no names, layouts, perks or weapons from existing games.

## Rule #1: NEVER write comments in code

The owner does not read code; debugging is the agent's job. A comment lets an agent skim past a block on its description while the bug is still inside it. So:
- No `--` comments or `--[[ ]]` blocks in any `.luau`/`.lua` file (`src/` and `tools/`). The only allowed `--` line is the `--!strict` directive on line 1.
- Convey intent through clear names and small functions instead.
- Never trust a description of code; read the code itself.
- If you see a comment, delete it. Explanations belong in `CLAUDE.md` or the reply, not in code.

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
node tools/stage.mjs <1-6|boat|off>    # Make the next Play start at that stage (Studio only; "off" = normal lobby)
node tools/compile-check.mjs           # Compile every .luau in src/ and tools/ inside Studio
```

> **Rule:** Always edit `src/` and run `tools/sync.mjs`. Never edit scripts directly in Studio.

---

## Game Architecture

Round-based co-op zombie survival shooter set in **Port Saltmarrow** (an original storm-struck fishing harbor at dusk).

### Architecture Principles
- **Server Authority:** All stateful logic (credits, health, damage, waves, doors, keys, inventory) is validated and owned by the server. Clients send intents only (`FireWeapon`, `Interact`).
- **Entry Points:** Single server entry (`src/server/Main.server.luau`) and single client entry (`src/client/Main.client.luau`). Two-phase bootstrap: call `init()` on all modules before `start()`.
- **Communication:** Server creates all Remotes up-front from `Shared/Remotes.luau`. Remote payload types live in `Shared/Types.luau`. No ad-hoc remotes.
- **State Replication:** Replicated match state lives as attributes on `ReplicatedStorage.GameState` (Round, Phase, PowerOn, UnlockedZones, ClearedZoneWaves, CurrentZoneWaveCleared, FoundKeys, ObjectiveChecklist, GuideAction, GuidePlace, GuideKind, GuideStage, GuideStepId, HintTargetPos, NextZoneGoal, TeamCredits, ExfilAvailable, ExfilBoarding, ExfilBossHP, ExfilBossMaxHP, PartyCode) plus the `GuideTarget` ObjectValue inside it.
- **Tag-Driven Map (CollectionService):** Map objects are data models with attributes, not scripts. Managers bind via `CollectionService` handling both added and removed instances.
- **Economy:** Team-pooled costs for doors and exfil (`Economy.teamCost`, `trySpendPooled`). Payouts and multipliers managed strictly through `EconomyManager`.

### System Structure
- **Server (`src/server/Systems/`):** `LobbyManager`, `SupplyManager`, `WaveManager`, `ZombieAI`, `EconomyManager`, `WeaponSystem`, `InteractionManager`, `MissionManager`, `EscapeManager`, `PlayerStateManager`, `DropManager`, `BarricadeManager`, `MapService`, `GuideManager`, `HintManager`, `SpawnPicker`, `StageSetup`, `PartyManager` (party codes), `StudioBridge`, `DevCommands`.
- **Client (`src/client/Controllers/`):** `WeaponController`, `HudController`, `MinimapController`, `MovementController` (sprint, slide, FOV), `GuideController` (path, marker, highlight), `SoundBank` (playback engine), `SoundController`, `ZombieAudioController`, `LanceShowcase`, `MobileController` (touch buttons and phone HUD layout), `PartyController` (party dialog, `P` or the Party button in the lobby), `SpectateController`, `TouchStick` (our own thumbstick), `DevController`.
- **Shared (`src/shared/`):** `Net`, `Remotes`, `Signal`, `Tags`, `Types`, `Platform` (touch or desktop, `Platform.Changed`), `WeaponVisual` (builds the held gun and first-person viewmodel from `ReplicatedStorage.WeaponModels`), `UiTheme` (the one palette and font set every HUD/minimap/billboard uses: tarred-plank panels, sailcloth text, signal-yellow / flag-red / sea-glass accents; Merriweather for big numbers and titles, Source Sans for the rest; sentence case, no ALL-CAPS labels).
- **Shared Config (`src/shared/Config/`):** `Weapons`, `Zombies`, `Waves`, `Economy`, `Perks`, `PowerUps`, `Missions`, `Exfil`, `Hints`, `Sounds`, `Mobile`, `PlayerConfig`.

---

## Map & Progression: Port Saltmarrow (`workspace.SaltmarrowMap`)

Built procedurally via `tools/harbor/*.luau` (`lib.luau` is prefixed to every step; later definitions in it override earlier ones). To change the map, edit those files and rebuild — never hand-edit `SaltmarrowMap` in Studio, a rebuild overwrites it. Layout climbs from sea level (+Z is South/sea, -Z is North/inland):
- **Y=4 (`L.QUAY_Y`):** Ferry Pier (spawn), The Quay, Fish Pier, Cannery wharf, Boatyard.
- **Y=14 (`L.ROW_Y`):** Lantern Row terrace.
- **Y=34 (`L.HEAD_Y`):** Beacon Head & Lighthouse.

### Movement
- Walk 18, sprint 28 (`PlayerConfig`). `MovementController` applies speed on the client at once; the server mirrors it in `PlayerStateManager`.
- **Slide:** C or Left Ctrl while sprinting on the ground (`PlayerConfig.Slide`). The client drives a planar `LinearVelocity`, camera drop and FOV; the `Slide` remote only makes the server pose the body lean for other players. Jump cancels it.

### Difficulty and zombie budget
- All wave scaling is table-driven in `Config/Waves` and stops growing at `DifficultyCapRound` (8). Do not add open-ended growth: the owner found late rounds unplayable.
- Never more than `Zombies.MaxAlive` (20) zombies alive; `ZombieAI.spawn` enforces it for waves, forge, escape and dev spawns. The owner saw heavy lag around 30.
- `SpawnPicker` spawns at one of the 3 spawn points closest to a player (height difference weighted x4, none within 18 studs). Walkers and hounds more than 110 studs from everyone for 5s despawn and come back near the crew.
- Keep path searches budgeted (`MaxConcurrentPaths`, `PathRetryDelay`, longer repath delay when far).

### Zombies up close
- Zombies must not collide with players or each other (`MapService` groups). Every standing player part stays in `Players` and every downed one in `Downed`; neither collides with `Zombies`. A part left in `Default` lets zombies climb up the player (the cause of the "zombies stacking" report). `Climbing` is disabled on zombie humanoids.
- Spacing is done by steering, not physics (`Zombies.Crowd`): near a target a zombie holds a spot `AttackRange * StandOffFraction` away, pushed apart from neighbours, facing the target through an `AlignOrientation`. A spot counts only if its floor is within `MaxStep` of the target's feet and nothing blocks the line to it, so nobody is steered onto rails, bollards or into water. With no valid spot the zombie walks up and stops at stand-off distance.
- A player can still push through zombies while moving, so a crowd cannot body-trap them.

### Recoil
- The owner asked once for a little more (values raised about 1.5x). `Weapons[id].Recoil = { Kick, Limit }` in degrees: each shot tilts the camera up by `Kick`, never past `Limit` in total, and the view returns after `PlayerConfig.Recoil.RecoverDelay`. The owner wants it only for feel: keep it small (LMG smallest). `WeaponController` applies only the per-frame change, after the camera step, so mouse look is untouched.
- Hit marker (`WeaponController`): four diagonal ticks around the crosshair that pop outward and fade, from `HIT_STYLES`: white hit, gold headshot, red kill, orange headshot kill (bigger and slower each step). The server sends `HitMarker(headshot, killed)`.
- Any screen the player must click needs a visible button with `Modal = true` (first person locks the mouse) and `UserInputService.MouseIconEnabled = true` while it shows, as the end screen does.

### Fire rate
- The client keeps an automatic gun's average rate by carrying up to `CADENCE_CARRY` of a late frame into the next shot. The server must tolerate the same drift: `WeaponSystem` accepts a shot `FIRE_SLACK` early and keeps its schedule while a shot is less than `FIRE_CARRY` late. A stricter check silently drops damage on shots the player saw and heard.
- A semi-automatic click that lands up to 0.2s early is queued, not discarded. Pistol is 6 shots a second.
- Every `*Fire` sound cue has `Steal = true`, so a full voice limit ends the oldest copy instead of muting the new shot (the cause of the rifle sound cutting out).

### Guidance
- `GuideManager` (server) works out the one current step every 0.25s and finds the real map instance through tags; never hardcode target positions. `GuideController` (client) draws a walkable chevron path, an edge-of-screen marker with distance, and a Highlight.
- **Hints are rationed (owner's rule: constant guidance is boring).** Nothing may point at the objective until the player spends a hint with `H`: no path, marker, Highlight or minimap goal emphasis (all gated on `GuideController.isHintActive()`). Each player gets `Hints.PerStage` (2) per stage, tracked by `HintManager` per `GuideStage`. A hint lasts `Hints.Duration` (15s) and ends early when that step completes, so it never reveals the next target. A press with nothing to point at, or while one is showing, costs nothing; zombie hunting works at `Hints.HuntBelow` (5) or fewer. No hints in the lobby; a match restart resets the count.
- There is no top card (the owner had it removed). `HudController` shows the current step as outlined text that fades after 5s. It reappears only when `GuideStepId` or `GuideKind` changes (not when counts or amounts change), when a hint starts, or on `J`. The left-hand checklist is **open by default** (owner's request); `J` hides and shows it. At the final stage on a 576px-high view it leaves 46px below a solo crew panel, so extra crew rows can overlap the money panel on small screens. The Titan health bar stays up during the escape fight. Add new objectives as steps in `GuideManager`.

### Mobile controls (touch)
- `Platform.isTouch()` is true on a device with touch and no keyboard or mouse, flips on the first `Touch` or `Keyboard` input, or when `ForceTouchUI` is set. `MobileController` reacts to `Platform.Changed`; nothing changes on desktop.
- **Movement is our own stick** (`TouchStick`): Roblox's default stick cannot be read (`PlayerModule` is not in `PlayerScripts` at runtime), so `StarterPlayer.DevTouchMovementMode` is `Scriptable` and `MobileController` calls `Humanoid:Move` itself. Dragging the stick to its ring edge (`Stick.SprintOn`, 90% of the radius) sprints in any direction, including backwards and sideways; easing off below `SprintOff` walks. The stick starts in the lower left `Stick.ZoneFraction` x `1 - ZoneTop` of the screen: that frame is `Active` so the Roblox camera ignores the stick finger, but it also swallows taps, so keep it away from where ProximityPrompts appear (mid screen).
- Buttons (landscape, `Config/Mobile`): Fire (large, bottom right; dragging on it also aims, because a button swallows the touch that would turn the camera), a second Fire left of the bottom bar (pistol: tap it with the left thumb while the right thumb aims), Reload, Hint, Bandage and First aid (column left of the minimap, with counts). **One Jump/Slide button**: it says Slide while sprinting and starts a slide; while sliding (or standing) it says Jump, and a jump cancels the slide, so slide-jump is one button. Lobby shows Jump only; the end screen hides all buttons.
- **Jump** uses `Humanoid:ChangeState(Jumping)` on the ground. Setting `Humanoid.Jump` alone did not work on a real phone, most likely because Roblox's control script rewrites it every frame.
- Keys map to the same controller functions (`WeaponController.setTrigger/reload/cycleWeapon`, `MovementController.setTouchSprint/jump/slide`, `MinimapController.toggleZoom`). Tap the minimap to zoom it. HUD text drops the Q/E/H/J/M/slot-number hints on touch. The objectives list is always open on touch (no collapse).
- HUD layout on touch: the status and weapon panels are merged into one bottom bar (`TouchBottomBar`) with a Swap button (current slot / slot count) at its right end; the crew panel sits left of the Hint column next to the minimap and is semi-transparent (`SquadTransparency`); the minimap is in the top right corner. Each panel gets a `TouchScale` `UIScale` (`HudScale`, minimap times `RadarFactor`). All of it is undone when touch turns off (`MobileController` saves and restores parents, positions, sizes, transparency and strokes).
- Facts that cost time: `UIScale` scales a panel's size but not its `Position` offsets; `AbsolutePosition` is offset by the top bar inset (subtract the ScreenGui's own `AbsolutePosition`, same for `InputObject.Position`); `tools/sync.mjs` turns a backslash-n escape inside a string into a real line break and breaks the script, so build line breaks with `string.char(10)`.
- To check phone sizes without a phone, shrink the Studio window to about 1000x720 (viewport about 780x320), run `mobile` and take a screenshot; restore with maximize. `cam` (third person) frees the cursor so a real mouse drag (PowerShell `mouse_event`) can drive the stick; the stick, sprint and walk-back-to-idle were checked that way. `simulate_mouse_input` lacks the capability to click in a playtest. Real finger input, drag-to-aim feel, and the Jump button press on a phone are not verified.

### Sound (the owner calls it central to making the game fun)
- Every sound is a named cue in `Config/Sounds.Cues` (asset ids, group, target `Level`, pitch, jitter, length, cooldown, voice limit, 3D range, delayed `Layers`). Gameplay code only names a cue: client `SoundBank.play`, or server `PlayCue(name, position?)`. `SoundController` derives most cues from replicated state; `ZombieAudioController` voices zombies in 3D (server bumps an `AttackCount` attribute per swing). `Notify` is silent except `Error`, which buzzes.
- **Never play a freshly created `Sound`:** it starts about 0.47s late even after the asset is preloaded. `SoundBank` keeps one loaded template per id and clones it (0.02s).
- `Sounds.Clips` holds each asset's measured lead-in and loudness peak; playback skips the silence and sets volume to `Level / Peak`. A new asset needs an entry, measured from a playtest client by sampling `PlaybackLoudness` against `TimePosition` (a muted `SoundGroup` still measures; edit mode does not play).
- New audio comes from the verified ProSoundEffects library (creator 7462895450): `AssetService:SearchAudio` with `AudioSubType = SoundEffect`, `Artist = "Pro Sound Effects"`, single or two-word keywords. Do not use user uploads ripped from other games. The gun fire and reload ids predate this rule.
- F8 console → **Soundboard** plays any cue by name, so the owner can audition them.
- The owner said the first Lance shot sounded like a camera click: its clip had 0.3s of sound. Judge a weapon clip by its loudness over time, not its title. `LanceOptionB` and `LanceOptionC` are spare Lance shots on the soundboard.

### Lobby, team play, healing
- **Party codes (`PartyManager`, `PartyController`):** "Create a party" reserves a private server (`TeleportService:ReserveServer`), stores a 5-character code (alphabet without 0/O/1/I) in a `MemoryStoreService` hash map for 6 hours, and teleports the creator there; friends press the Party button (or `P`) in the lobby, type the code and are teleported to the same reserved server. Arrivals carry the code in `TeleportData`, so everyone in that server sees it (`GameState.PartyCode`, kept across match resets). Both actions work only in the lobby phase, are rate limited, and the code is validated on the server. In Studio nothing teleports and the code lives in a local table; Studio only shows the dialog and the status messages. Not yet verified live: the teleports and the memory store (needs a published place).
- **Lobby (`LobbyManager`, map `SaltmarrowMap.Lobby`, Gull Rock at x≈180 z≈386):** every match starts with `Phase = "Lobby"`. Max 4 players per server, and the lobby and the match are the same server. Nobody may join while `Phase` is Intermission, Round or Exfil (`MATCH_PHASES`), and a fifth player is refused too: `turnAway` teleports them to a fresh reserved server of the same place (later turned-away players share it, up to 4) and they get a "fresh lobby" notice there; in Studio, or if the teleport fails, they are kicked with a message. Joining during Victory or GameOver is allowed (the crew returns to the rock). A player who disconnects mid-match cannot rejoin that match. The place's own "Maximum players" setting (Creator Hub, default 50) should be 4 so the game page shows the right server size; it cannot be set from code. Everyone stands on the ferry Kittiwake (`LobbyBoarding` box) and the leader — the earliest joiner still in the server — rings the `LobbyBell` at the gangway head; then all land on the Ferry Pier. After Victory/GameOver the crew returns to the rock. `GuideManager` skips the Lobby phase; `LobbyManager` publishes the checklist and guide fields there.
- **Bleeding out and the fallen:** a downed player bleeds out after `PlayerConfig.BleedOutTime` (45s, the HUD counts it down) unless a teammate revives them; there is no automatic revive when a wave ends. A bled-out player stays dead (`Players.RespawnTime` is `RespawnTime.Match`, 600s, outside the lobby) until a new stage unlocks: `WaveManager`'s `MapService.ZoneUnlocked` handler calls `PlayerStateManager.respawnFallen`, which `LoadCharacter`s them at the default spawn (Ferry Pier). Once the final zone (`Missions.FinalZone`, "6") is unlocked nobody respawns ("lost to the sea") for the rest of the match. The whole crew down is still the only loss. `SpectateController` gives a dead player a third-person camera that follows one living teammate (arrow buttons, Left/Right or A/D, drag to orbit; no first person, no free roam), hides the crosshair and mobile buttons, and restores the normal camera on respawn.
- **Downed:** a downed player lies face-down and crawls (root rig attachment tilted, body in the `Downed` collision group, camera lowered), zombies ignore them, teammates see a "needs a revive" marker and hold F to revive.
- **Zombie targeting (`ZombieAI` threat):** damage a player deals to zombies builds threat (half-life 3s); zombies chase the biggest threat within 160 studs, else the nearest player, and always swing at whoever is in reach. One player can pull the horde while another revives.
- **Damage pacing:** at most one hit per player per `PlayerConfig.HitCooldown` (0.35s).
- **Healing (`SupplyManager`):** players carry Bandages (Q, +50% over 1.2s) and First aid kits (E, full over 2.5s); start with 2 and 1, cap 4 and 2. 15 `MedSupply` crates (built by `tools/harbor/supplies.luau`) hand them out and restock after 90s.

### Linear Progression Flow (`1 → 2 → 5 → 3 → 4 → 6 → Exfil`)

Waves never stop: a 6s break (`Waves.IntermissionTime`) then the next round, whether or not the team has opened the next zone; the first time a zone is cleared the break is 18s (`Waves.ObjectiveBreak`) so players can reach its objectives. `GameState.NextWaveAt` drives the HUD "Next wave in Ns" countdown. A zone's doors, keys, switches, fuses and lance parts unlock once **one wave that started with that zone open** has been cleared (`WaveManager.isZoneWaveCleared`); after that they work mid-wave. A zone opened mid-wave also counts if at least half that wave is still left (`Waves.MidWaveCreditFraction`). Remaining 1–3 stragglers enrage after 7s of inactivity (`Waves.StragglerEnrageDelay`). Leaving Zone 3 needs lighthouse fuse 1 and leaving Zone 4 needs fuse 2 (`Missions.GateFuses`), so nobody has to walk back across the map for them.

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
   - Strongroom digit 2 is on the freestanding Shift Board facing the Cannery's front door (the owner did not want it next to the shotgun wall buy).
   - Collect `Key_UpperLobby` ("UPPER LOBBY KEY") from Cannery Foreman's desk.
   - Unlock `Barrier_Quay_to_Row_KipperStairs` ($0, requires Power ON + `Key_UpperLobby`).
5. **Zone 4 (Lantern Row) → Zone 6 (Beacon Head):**
   - Clear Upper Lobby wave, collect `Key_Lighthouse` ("LIGHTHOUSE KEY") from Customs House counter.
   - Unlock `Barrier_Row_to_BeaconHead` ($0, requires `Key_Lighthouse`), ascending the `BeaconRoad` stone stairway.
6. **Endgame / Exfil (Fish Pier):**
   - When the forge finishes, `MissionManager` publishes `GameState.LancePedestal` and the client `LanceShowcase` shows a spinning Lance, beam, outline and label there for every player who is not carrying one. This is a deliberate exception to hint rationing: the owner said players could not tell what had happened.
   - Clear a Beacon Head wave, then forge the **Stormglass Lance** (`PlasmaRay`): 3 `QuestPart`s on the headland (Fog Signal House compressor, sheep fold, upturned dinghy) → `WeaponBench_StormForge` at the foot of the signal mast, which charges for 25s only while a player stands within 22 studs, under its own horde (walkers, hounds, 2 brutes). Each player then takes a lance from the forge. It deals 3× damage to the Dockyard Titan (`BossMultiplier`) and is not in the Mystery Box. The `LampSwitch` stays locked until the lance exists.
   - Gather 3 Lamp Fuses (`LampFuse` 1-3) → one interaction with any `FuseSocket` inserts every carried fuse → Flip `LampSwitch` to ignite the Saltmarrow Light (`BeaconLamp`), activating the Fish Pier signal beacon.
   - Ring the Fish Pier bell (`ExfilPoint`, $3500 team-pooled). `EscapeManager` docks a pilot boat past the pier end with a Dockyard Titan and a small escort. There is no timer. Killing the Titan opens the `ExfilGate`; Victory when every standing player is on the boat. The only loss is the whole crew going down. The boat's railings carry 16-stud invisible walls, so nobody can fall in. Water rescue returns a player to their last dry footing, never to another part of the map.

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
- `ExfilGate` (pier-end railing and barrier that open for boarding; `boundary.luau` leaves a matching gap), `ExfilBoard` (made at runtime on the boat deck)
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

### Scripted playtests
MCP cannot run code in, or send keys to, a running playtest. To test, add a temporary `Script` / `LocalScript` named `Temp*` with `tools/run-luau.mjs`, start the playtest, then **delete them from the edit place straight away** (the running test keeps its copy). If Studio closes or autosaves while they are still there, they ship in the saved place and hijack the next Play. Check for leftover `Temp*` scripts after any interrupted session. Client prints reach the bridge log only when prefixed `[Client]` and are cut at 500 characters. `execute_luau` stops collecting output once a script yields, so run waiting code in `task.spawn` and read the result from a second call. Signals are deferred: `task.wait()` before reading what a `DescendantAdded` handler recorded. The bridge log keeps earlier runs, so wait for a new line, not just any match. A probe that teleports the player must first confirm the spot is open floor at deck height (one "edge" test put the player inside a pillar and gave a false result; a water edge needs a downward ray that hits `Water`). A `ProximityPrompt` can be pressed from a client script with `InputHoldBegin` only while it is shown, so aim the camera at it first.

### In-Game Dev Commands (F8 Console or Bridge)
- `start` — Sail from the lobby without boarding (solo testing)
- `stage <1|2|3|4|5|6|boat>` — Restart the match fast-forwarded to that stage (`StageSetup`); also buttons at the top of the F8 console
- `mobile` — Toggle the touch controls on desktop (sets the `ForceTouchUI` player attribute); the buttons accept mouse presses but first person locks the mouse, so only the layout can be checked this way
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
- Gun models: `node tools/run-luau.mjs tools/weapon-models.luau` builds all seven in `ReplicatedStorage.WeaponModels`, part by part (+Z forward, `HandleAttachment` at the real grip, `TipAttachment` at the muzzle). **This is the look the owner asked for on every gun** (separate gunmetal, steel, walnut and brass parts plus one signature detail each); never go back to single-mesh or flat-painted guns. Pistol grips lean **back**: the bottom sits toward the stock, which with +Z forward is a positive pitch (the owner caught them all leaning forward). The first run backed the old mesh kit up to `ServerStorage.OriginalWeaponKit`. After changing a gun, rebuild the zones that have wall buys (`build.mjs zone1` ... `zone6`): `L.mountGun` fits each copy inside its chalk outline.
- Upgraded guns (`WeaponVisual.applyTint`) blend metal toward the upgrade colour by brightness and keep wood, glass and cloth. First-person distance is set once in `WeaponController` (`viewGrip`); do not move grip attachments for it, or teammates see guns floating off the hand.
- The owner found the sun too bright: keep `lighting.luau`'s low sun rays, zero atmosphere glare, soft bloom and small `SunAngularSize`.
- Cipher digits: once read, a `CipherDigit` billboard stays over each strongroom clue until the match resets.
- `tools/weapon-colors.luau` is obsolete (it only painted the old mesh kit and skips part-built guns). It is still in the repo; nothing needs to run it.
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

## Current Status (2026-12-04)

- **Verified in solo scripted playtests:** every `stage` jump; each guide step resolving to a real instance; a lobby-to-Victory run that pressed the real prompts (waves cleared with `killall`, player teleported between targets); gate stays shut without its fuse; 20-zombie cap; stragglers returning to the crew; water rescue; boat gate, railings and boarding; hint limit (hidden by default, 2 per stage, refusals, expiry, reset), with the `UseHint` request sent by a test script; all 99 sound cues audible and starting within 0.25s (measured, not listened to); combat, zombie, round, purchase, power-up, downed, door and escape cues firing in live play.
- **Owner verdict:** likes the sound effects ("good so far").
- **Added since 2026-12-01 (in code, not yet played by the owner):** mobile touch controls (own thumbstick, merged bottom bar, one Jump/Slide button; reworked once after phone feedback, checked with screenshots and a real mouse drag); party codes; join rules (max 4, no joining mid-match, turned-away players go to a fresh lobby); 45s bleed-out with the fallen respawning when a stage unlocks and spectating until then; hit markers.
- **Also verified:** zombie spacing standing, after a revive, walking, on the Beacon Road steps and at a ferry pier water edge (no climbing, none fell); recoil stopping at each gun's limit and returning to aim; end screen button `Modal` with the cursor shown (not clicked with a real mouse); rifle, SMG, LMG and pistol shots each making a sound and being counted by the server, including with uneven shot timing; rifle, SMG and LMG recoil reaching their limits; step messages fading and returning on a hint (the `J` key was not pressed); the forge charging for real, the Lance highlight appearing, the real prompt giving the Lance and hiding it, it returning after a weapon swap and clearing on restart; new Lance cues starting within 0.02s and all 8 test shots counted; all guns, wall displays and the Shift Board checked in screenshots (not every gun in first person).
- **Not yet verified:** recoil and zombie crowding as felt by a human player, difficulty and lag as felt by a human player, real key presses, F8 stage and soundboard buttons, two or more players; party teleports, the memory store and turn-away teleports (need a published place); mobile finger feel and the Jump button on a real phone.
- **Next Steps:** owner judges the new guns, Lance sound and highlight, and Shift Board spot; playtest of the step messages, recoil, rifle sound, pistol and sun; co-op test (also covers party codes, spectating and bleed-out); phone test of the reworked touch controls; set the place's Maximum players to 4 in Creator Hub; weapon viewmodel polish.
