-- Server-authoritative guns. The client predicts shots for feel; the server owns inventory, ammo,
-- fire rate and damage. Every FireWeapon is checked for: living shooter, owned weapon, not
-- reloading, ammo, fire interval, origin near the head, pellet count, unit directions inside the
-- weapon's spread cone. Hits are re-raycast on the server; the client never reports what it hit.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Signal)
local Tags = require(Shared.Tags)
local Types = require(Shared.Types)
local Weapons = require(Shared.Config.Weapons)
local WeaponVisual = require(Shared.WeaponVisual)
local Perks = require(Shared.Config.Perks)
local PlayerConfig = require(Shared.Config.PlayerConfig)
local GameState = require(script.Parent.GameState)
local MapService = require(script.Parent.MapService)
local EconomyManager = require(script.Parent.EconomyManager)
local PlayerStateManager = require(script.Parent.PlayerStateManager)
local ZombieAI = require(script.Parent.ZombieAI)
local WaveManager = require(script.Parent.WaveManager)

local MAX_ORIGIN_OFFSET = 8 -- studs between the client's shot origin and the server-side head
local FIRE_TOLERANCE = 0.75 -- accept shots at 75% of the nominal interval (network jitter)
local INSTA_KILL_TYPES = { Walker = true, Hellhound = true }

-- Visual length of each gun (held model + client viewmodel).
local LENGTHS: { [string]: number } =
	{ Pistol = 1.2, Shotgun = 3, SMG = 2, Rifle = 3, LMG = 3.5, Sniper = 4, PlasmaRay = 2.2 }

local WeaponSystem = {}

WeaponSystem.ZombieKilled = Signal.new() -- (player, zombie, headshot)

type Slot = { id: string, mag: number, reserve: number, upgraded: boolean }
type Inventory = {
	slots: { Slot },
	current: number,
	lastFire: number,
	reloadToken: number,
	reloadingUntil: number,
}

local inventories: { [Player]: Inventory } = {}
local downedBackup: { [Player]: { slots: { Slot }, current: number } } = {}

local function hasPerk(player: Player, id: string): boolean
	return player:GetAttribute("Perk_" .. id) == true
end

local function statsOf(slot: Slot)
	return Weapons[slot.id]
end

local function magSize(slot: Slot): number
	local s = statsOf(slot)
	return if slot.upgraded then math.floor(s.MagSize * s.Upgrade.MagMultiplier) else s.MagSize
end

local function maxReserve(slot: Slot): number
	local s = statsOf(slot)
	return if slot.upgraded then math.floor(s.ReserveAmmo * s.Upgrade.ReserveMultiplier) else s.ReserveAmmo
end

local function maxSlots(player: Player): number
	local extra = if hasPerk(player, "PackMule") then (Perks.PackMule.ExtraWeaponSlots or 1) else 0
	return PlayerConfig.BaseWeaponSlots + extra
end

local function fireInterval(player: Player, slot: Slot): number
	local rate = statsOf(slot).FireRate
	if hasPerk(player, "RapidFire") then
		rate *= Perks.RapidFire.FireRateMultiplier or 1
	end
	return 1 / rate
end

local function reloadTime(player: Player, slot: Slot): number
	local t = statsOf(slot).ReloadTime
	if hasPerk(player, "QuickHands") then
		t *= Perks.QuickHands.ReloadMultiplier or 1
	end
	return t
end

local function newSlot(id: string, upgraded: boolean?): Slot
	local slot: Slot = { id = id, mag = 0, reserve = 0, upgraded = upgraded == true }
	slot.mag = magSize(slot)
	slot.reserve = maxReserve(slot)
	return slot
end

local function currentSlot(player: Player): Slot?
	local inv = inventories[player]
	return inv and inv.slots[inv.current]
end

local function sendState(player: Player)
	local inv = inventories[player]
	if not inv then
		return
	end
	local slots: { Types.WeaponSlotState } = {}
	for i, slot in inv.slots do
		local s = statsOf(slot)
		slots[i] = {
			Id = slot.id,
			Name = if slot.upgraded then s.Upgrade.DisplayName else s.DisplayName,
			Mag = slot.mag,
			MagSize = magSize(slot),
			Reserve = slot.reserve,
			Upgraded = slot.upgraded,
			Automatic = s.Automatic,
			FireInterval = fireInterval(player, slot),
			Spread = s.Spread,
			Pellets = s.Pellets,
			Range = s.Range,
			Length = LENGTHS[slot.id] or 2,
			Color = if slot.upgraded then s.Upgrade.Color else nil,
		}
	end
	local snapshot: Types.WeaponStateSnapshot = {
		Slots = slots,
		Current = inv.current,
		MaxSlots = maxSlots(player),
		ReloadingUntil = inv.reloadingUntil,
	}
	Net.fire(player, "WeaponState", snapshot)
end
WeaponSystem.sendState = sendState

local function updateHeldModel(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("HeldWeapon")
	if old then
		old:Destroy()
	end
	local slot = currentSlot(player)
	local hand = character:FindFirstChild("RightHand")
	if not slot or not hand or not hand:IsA("BasePart") then
		return
	end
	local s = statsOf(slot)
	local visual = WeaponVisual.build(s.Model, if slot.upgraded then s.Upgrade.Color else nil)
	if not visual then
		return
	end
	visual.model.Name = "HeldWeapon"
	-- held at the hip, barrel along the hand's forward axis
	visual.place(hand.CFrame * CFrame.new(0, -0.2, -0.1))
	for _, d in visual.model:GetDescendants() do
		if d:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = d
			weld.Parent = d
			d.Anchored = false
		end
	end
	visual.model.Parent = character
end

local function cancelReload(inv: Inventory)
	inv.reloadToken += 1
	inv.reloadingUntil = 0
end

local function startReload(player: Player)
	local inv = inventories[player]
	local slot = currentSlot(player)
	if not inv or not slot then
		return
	end
	if slot.mag >= magSize(slot) or slot.reserve <= 0 then
		return
	end
	if workspace:GetServerTimeNow() < inv.reloadingUntil then
		return
	end
	local duration = reloadTime(player, slot)
	inv.reloadToken += 1
	local token = inv.reloadToken
	inv.reloadingUntil = workspace:GetServerTimeNow() + duration
	sendState(player)
	task.delay(duration, function()
		if inventories[player] ~= inv or inv.reloadToken ~= token then
			return
		end
		local take = math.min(magSize(slot) - slot.mag, slot.reserve)
		slot.mag += take
		slot.reserve -= take
		inv.reloadingUntil = 0
		sendState(player)
	end)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function shotExclusions(): { Instance }
	local list: { Instance } = {}
	local barricades = MapService.getFolder("Barricades")
	if barricades then
		table.insert(list, barricades)
	end
	local invisibleWalls = MapService.getFolder("InvisibleWalls")
	if invisibleWalls then
		table.insert(list, invisibleWalls)
	end
	for _, b in CollectionService:GetTagged(Tags.Barricade) do
		table.insert(list, b)
	end
	for _, bound in CollectionService:GetTagged(Tags.PlayerBound) do
		table.insert(list, bound)
	end
	local drops = workspace:FindFirstChild("Drops")
	if drops then
		table.insert(list, drops)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

local function damageFor(player: Player, slot: Slot, zombie: Model, headshot: boolean): number
	local s = statsOf(slot)
	local typeName, config = ZombieAI.getType(zombie)
	if
		typeName
		and INSTA_KILL_TYPES[typeName]
		and workspace:GetServerTimeNow() < (GameState.get("InstaKillEndsAt") or 0)
	then
		return math.huge
	end
	local damage = s.Damage
	if slot.upgraded then
		damage *= s.Upgrade.DamageMultiplier
	end
	if hasPerk(player, "RapidFire") then
		damage *= Perks.RapidFire.DamageMultiplier or 1
	end
	if typeName == "ExfilBoss" and s.BossMultiplier then
		damage *= s.BossMultiplier
	end
	if headshot then
		damage *= s.HeadshotMultiplier
	elseif config then
		damage *= config.BodyDamageMultiplier
	end
	return damage
end

local function onFire(player: Player, origin: any, directions: any)
	if typeof(origin) ~= "Vector3" or typeof(directions) ~= "table" then
		return
	end
	local inv = inventories[player]
	local slot = currentSlot(player)
	if not inv or not slot or not PlayerStateManager.canShoot(player) then
		return
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or (origin - head.Position).Magnitude > MAX_ORIGIN_OFFSET then
		return
	end
	if workspace:GetServerTimeNow() < inv.reloadingUntil or slot.mag <= 0 then
		return
	end
	local now = os.clock()
	if now - inv.lastFire < fireInterval(player, slot) * FIRE_TOLERANCE then
		return
	end
	local s = statsOf(slot)
	if #directions ~= s.Pellets then
		return
	end
	local first: Vector3? = nil
	for i = 1, s.Pellets do
		local d = directions[i]
		if typeof(d) ~= "Vector3" or math.abs(d.Magnitude - 1) > 0.01 then
			return
		end
		first = first or d
		local angle = math.deg(math.acos(math.clamp((first :: Vector3):Dot(d), -1, 1)))
		if angle > s.Spread * 2 + 1 then
			return
		end
	end

	inv.lastFire = now
	slot.mag -= 1

	rayParams.FilterDescendantsInstances = shotExclusions()
	local hits: { [Model]: { damage: number, headshot: boolean } } = {}
	for i = 1, s.Pellets do
		local result = workspace:Raycast(origin, directions[i] * s.Range, rayParams)
		if result then
			local zombie = ZombieAI.fromPart(result.Instance)
			if zombie then
				local headshot = result.Instance.Name == "Head"
				local entry = hits[zombie] or { damage = 0, headshot = false }
				entry.damage += damageFor(player, slot, zombie, headshot)
				entry.headshot = entry.headshot or headshot
				hits[zombie] = entry
			end
		end
	end

	for zombie, hit in hits do
		local killed = ZombieAI.damage(zombie, hit.damage, player, hit.headshot)
		if killed ~= nil then
			if killed then
				EconomyManager.awardKill(player, hit.headshot)
				WeaponSystem.ZombieKilled:Fire(player, zombie, hit.headshot)
			else
				EconomyManager.awardHit(player)
			end
			Net.fire(player, "HitMarker", hit.headshot, killed)
		end
	end

	if slot.mag <= 0 and slot.reserve > 0 then
		startReload(player)
	else
		sendState(player)
	end
end

-- ===== Public API (wall-buys, box, the upgrade station, power-ups, downed state) =====

function WeaponSystem.getSlot(player: Player, weaponId: string): Slot?
	local inv = inventories[player]
	if inv then
		for _, slot in inv.slots do
			if slot.id == weaponId then
				return slot
			end
		end
	end
	return nil
end

function WeaponSystem.getCurrent(player: Player): (string?, boolean)
	local slot = currentSlot(player)
	if not slot then
		return nil, false
	end
	return slot.id, slot.upgraded
end

function WeaponSystem.getCarriedIds(player: Player): { [string]: boolean }
	local carried: { [string]: boolean } = {}
	local inv = inventories[player]
	if inv then
		for _, slot in inv.slots do
			carried[slot.id] = true
		end
	end
	return carried
end

function WeaponSystem.isWeaponFull(player: Player, weaponId: string): boolean
	local slot = WeaponSystem.getSlot(player, weaponId)
	if not slot then
		return false
	end
	return slot.mag >= magSize(slot) and slot.reserve >= maxReserve(slot)
end

-- Gives a weapon (or refills it if already owned). Replaces the held gun when slots are full.
function WeaponSystem.giveWeapon(player: Player, weaponId: string, upgraded: boolean?): boolean
	local inv = inventories[player]
	if not inv or not Weapons[weaponId] then
		return false
	end
	local owned = WeaponSystem.getSlot(player, weaponId)
	if owned then
		owned.mag = magSize(owned)
		owned.reserve = maxReserve(owned)
		inv.current = table.find(inv.slots, owned) or inv.current
	elseif #inv.slots < maxSlots(player) then
		table.insert(inv.slots, newSlot(weaponId, upgraded))
		inv.current = #inv.slots
	else
		inv.slots[inv.current] = newSlot(weaponId, upgraded)
	end
	cancelReload(inv)
	updateHeldModel(player)
	sendState(player)
	return true
end

function WeaponSystem.refillWeapon(player: Player, weaponId: string): boolean
	local slot = WeaponSystem.getSlot(player, weaponId)
	if not slot then
		return false
	end
	slot.mag = magSize(slot)
	slot.reserve = maxReserve(slot)
	sendState(player)
	return true
end

-- Max Ammo power-up: refills reserves (and magazines) for everyone.
function WeaponSystem.refillAll()
	for player, inv in inventories do
		for _, slot in inv.slots do
			slot.reserve = maxReserve(slot)
			slot.mag = magSize(slot)
		end
		local backup = downedBackup[player]
		if backup then
			for _, slot in backup.slots do
				slot.reserve = maxReserve(slot)
				slot.mag = magSize(slot)
			end
		end
		sendState(player)
	end
end

-- Upgrade the held gun. Returns false if nothing is held or it is already upgraded.
function WeaponSystem.upgradeCurrent(player: Player): boolean
	local inv = inventories[player]
	local slot = currentSlot(player)
	if not inv or not slot or slot.upgraded then
		return false
	end
	slot.upgraded = true
	slot.mag = magSize(slot)
	slot.reserve = maxReserve(slot)
	cancelReload(inv)
	updateHeldModel(player)
	sendState(player)
	return true
end

-- Drops slots beyond the player's capacity (e.g. after losing Pack Mule).
function WeaponSystem.enforceSlotLimit(player: Player)
	local inv = inventories[player]
	if not inv then
		return
	end
	while #inv.slots > maxSlots(player) do
		table.remove(inv.slots)
	end
	inv.current = math.clamp(inv.current, 1, math.max(1, #inv.slots))
	updateHeldModel(player)
	sendState(player)
end

function WeaponSystem.equip(player: Player, index: number)
	local inv = inventories[player]
	if not inv or not inv.slots[index] or inv.current == index then
		return
	end
	cancelReload(inv)
	inv.current = index
	updateHeldModel(player)
	sendState(player)
end

function WeaponSystem.resetPlayer(player: Player)
	downedBackup[player] = nil
	inventories[player] = {
		slots = { newSlot(PlayerConfig.StartingWeapon) },
		current = 1,
		lastFire = 0,
		reloadToken = 0,
		reloadingUntil = 0,
	}
	updateHeldModel(player)
	sendState(player)
end

local function onPlayer(player: Player)
	WeaponSystem.resetPlayer(player)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("RightHand", 5)
		updateHeldModel(player)
		sendState(player)
	end)
	if player.Character then
		updateHeldModel(player)
	end
end

function WeaponSystem.init()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		inventories[player] = nil
		downedBackup[player] = nil
	end)

	PlayerStateManager.Downed:Connect(function(player)
		local inv = inventories[player]
		if not inv then
			return
		end
		downedBackup[player] = { slots = inv.slots, current = inv.current }
		inv.slots = { newSlot(PlayerConfig.DownedWeapon, false) }
		inv.current = 1
		cancelReload(inv)
		updateHeldModel(player)
		sendState(player)
	end)

	PlayerStateManager.Revived:Connect(function(player)
		local inv = inventories[player]
		local backup = downedBackup[player]
		downedBackup[player] = nil
		if inv and backup then
			inv.slots = backup.slots
			inv.current = backup.current
			cancelReload(inv)
			WeaponSystem.enforceSlotLimit(player)
		end
	end)

	Net.on("FireWeapon", onFire, { rate = 20, burst = 20 })
	Net.on("ReloadWeapon", function(player)
		startReload(player)
	end, { rate = 4, burst = 4 })
	Net.on("EquipSlot", function(player, index)
		if typeof(index) ~= "number" or index % 1 ~= 0 then
			return
		end
		WeaponSystem.equip(player, index)
	end, { rate = 8, burst = 8 })
	Net.on("RequestWeaponState", function(player)
		sendState(player)
	end, { rate = 2, burst = 3 })

	WaveManager.MatchReset:Connect(function()
		for _, player in Players:GetPlayers() do
			WeaponSystem.resetPlayer(player)
		end
	end)
end

return WeaponSystem
