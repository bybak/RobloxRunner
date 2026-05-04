-- Полный сервер раннера в ОДНОМ Script. Не нужен RunnerServerModule в ReplicatedStorage.
-- Положите только этот файл в ServerScriptService (RunnerEntry) и нажмите Play.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")

warn("[RunnerEntry] сервер раннера запущен")

-- Один источник правды с клиентом (иначе старт/спавн расходятся)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FPSConfig = require(Shared:WaitForChild("FPSConfig"))

local ZombieAssetSpawner = require(Shared:WaitForChild("ZombieAssetSpawner"))
warn("[RunnerEntry] модули Shared загружены (GameConfig, FPSConfig, ZombieAssetSpawner)")
-- Видно в клиенте: если атрибут не появляется — в Studio не выполняется этот скрипт (другой place / Rojo не подключён).
ReplicatedStorage:SetAttribute("RunnerEntryBuild", 6)

local WeaponConfig = {
	List = {
		{ Id = "pistol", Name = "Пистолет", Damage = 1, FireInterval = 0.28, Magazine = 15, Reserve = 45, ReloadTime = 1.7, PickupAmmo = 30 },
		{ Id = "rifle", Name = "Винтовка", Damage = 2, FireInterval = 0.1, Magazine = 30, Reserve = 90, ReloadTime = 2.1, PickupAmmo = 45 },
		{ Id = "magnum", Name = "Магнум", Damage = 3, FireInterval = 0.55, Magazine = 6, Reserve = 18, ReloadTime = 2.4, PickupAmmo = 12 },
	},
	DefaultWeaponIndex = 1,
	ZombieMaxHp = 3,
}

local function ensureLightingChild(className: string): Instance
	local c = Lighting:FindFirstChildOfClass(className)
	if not c then
		c = Instance.new(className)
		c.Parent = Lighting
	end
	return c
end

local function applyLighting()
	-- Часть свойств Lighting в Studio/ограниченном контексте недоступна (RobloxScript) — применяем по одному через pcall.
	local function safe(fn: () -> ())
		pcall(fn)
	end
	safe(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	safe(function()
		Lighting.GlobalShadows = true
	end)
	safe(function()
		Lighting.ClockTime = 3.2
	end)
	safe(function()
		Lighting.Brightness = 0.55
	end)
	safe(function()
		Lighting.Ambient = Color3.fromRGB(28, 34, 32)
	end)
	safe(function()
		Lighting.OutdoorAmbient = Color3.fromRGB(22, 28, 26)
	end)
	safe(function()
		Lighting.FogColor = Color3.fromRGB(72, 82, 74)
	end)
	safe(function()
		Lighting.FogStart = 8000
	end)
	safe(function()
		-- Очень дальний туман — «карта» визуально бесконечна (раньше казалось, что мир обрывается)
		Lighting.FogEnd = 200000
	end)
	safe(function()
		Lighting.EnvironmentDiffuseScale = 0.45
	end)
	safe(function()
		Lighting.EnvironmentSpecularScale = 0.35
	end)
	safe(function()
		Lighting.ColorShift_Top = Color3.fromRGB(45, 52, 48)
	end)
	safe(function()
		Lighting.ColorShift_Bottom = Color3.fromRGB(12, 14, 16)
	end)
	local okAtm, atmAny = pcall(function()
		return ensureLightingChild("Atmosphere") :: Atmosphere
	end)
	if okAtm and atmAny then
		local atm = atmAny :: Atmosphere
		safe(function()
			atm.Density = 0.28
		end)
		safe(function()
			atm.Offset = 0.12
		end)
		safe(function()
			atm.Color = Color3.fromRGB(110, 125, 115)
		end)
		safe(function()
			atm.Decay = Color3.fromRGB(55, 65, 85)
		end)
		safe(function()
			atm.Haze = 0.45
		end)
		safe(function()
			atm.Glare = 0.08
		end)
	end
	local okCc, ccAny = pcall(function()
		return ensureLightingChild("ColorCorrectionEffect") :: ColorCorrectionEffect
	end)
	if okCc and ccAny then
		local cc = ccAny :: ColorCorrectionEffect
		safe(function()
			cc.TintColor = Color3.fromRGB(235, 248, 238)
		end)
		safe(function()
			cc.Saturation = -0.18
		end)
		safe(function()
			cc.Contrast = 0.12
		end)
		safe(function()
			cc.Brightness = -0.03
		end)
	end
	local okDof, dofAny = pcall(function()
		return ensureLightingChild("DepthOfFieldEffect") :: DepthOfFieldEffect
	end)
	if okDof and dofAny then
		local dof = dofAny :: DepthOfFieldEffect
		safe(function()
			-- Выключено по сути — иначе дальние зомби «растворяются» в размытии
			dof.Enabled = false
		end)
		safe(function()
			dof.FarIntensity = 0
		end)
		safe(function()
			dof.NearIntensity = 0
		end)
	end
	local okBloom, bloomAny = pcall(function()
		return ensureLightingChild("BloomEffect") :: BloomEffect
	end)
	if okBloom and bloomAny then
		local bloom = bloomAny :: BloomEffect
		safe(function()
			bloom.Intensity = 0.35
		end)
		safe(function()
			bloom.Size = 12
		end)
		safe(function()
			bloom.Threshold = 1.8
		end)
	end
	local okSun, sunAny = pcall(function()
		return ensureLightingChild("SunRaysEffect") :: SunRaysEffect
	end)
	if okSun and sunAny then
		local sun = sunAny :: SunRaysEffect
		safe(function()
			sun.Intensity = 0.04
		end)
		safe(function()
			sun.Spread = 0.9
		end)
	end
end

local STORE_NAME = "RunnerDistance_v1"
local leaderboardStore: OrderedDataStore? = nil
-- В Studio без «Enable Studio Access to API Services» DataStore спамит в Output даже из pcall.
if not RunService:IsStudio() then
	pcall(function()
		leaderboardStore = DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
end

local LeaderboardService = {}
function LeaderboardService.Submit(player: Player, meters: number)
	if not leaderboardStore or meters <= 0 then
		return
	end
	local uid = tostring(player.UserId)
	local success, old = pcall(function()
		return leaderboardStore:GetAsync(uid)
	end)
	local prev = if typeof(old) == "number" then old else 0
	if meters > prev then
		pcall(function()
			leaderboardStore:SetAsync(uid, math.floor(meters))
		end)
	end
end

function LeaderboardService.GetTop10(): { { rank: number, userId: number, score: number, name: string } }
	local out: { { rank: number, userId: number, score: number, name: string } } = {}
	if not leaderboardStore then
		return out
	end
	local ok, res = pcall(function()
		return leaderboardStore:GetSortedAsync(false, 10)
	end)
	if not ok or not res then
		return out
	end
	local page = res:GetCurrentPage()
	local rank = 0
	for _, entry in page do
		rank = rank + 1
		local uid = tonumber(entry.key)
		local score = entry.value
		if typeof(score) == "number" and uid then
			local name = "Игрок"
			local nOk, n = pcall(function()
				return Players:GetNameFromUserIdAsync(uid)
			end)
			if nOk and typeof(n) == "string" then
				name = n
			else
				name = "#" .. tostring(uid)
			end
			table.insert(out, { rank = rank, userId = uid, score = math.floor(score), name = name })
		end
	end
	return out
end



local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(name: string, className: string)
	local r = remotesFolder:FindFirstChild(name)
	if not r then
		r = Instance.new(className)
		r.Name = name
		r.Parent = remotesFolder
	end
	return r
end

local strafeEvent = ensureRemote("StrafeInput", "RemoteEvent") :: RemoteEvent
local restartEvent = ensureRemote("RequestRestart", "RemoteEvent") :: RemoteEvent
local fireEvent = ensureRemote("FireWeapon", "RemoteEvent") :: RemoteEvent
local switchEvent = ensureRemote("SwitchWeapon", "RemoteEvent") :: RemoteEvent
local reloadEvent = ensureRemote("ReloadWeapon", "RemoteEvent") :: RemoteEvent
local grenadeEvent = ensureRemote("ThrowGrenade", "RemoteEvent") :: RemoteEvent
local getLeaderboardFn = ensureRemote("GetLeaderboard", "RemoteFunction") :: RemoteFunction

local strafeByPlayer: { [Player]: number } = {}
-- Позиция и дистанция с клиента (владелец HRP; дистанция по интегралу на сервере без клиента часто остаётся 0 если bindRunner не крутится)
local runnerWorldPosByPlayer: { [Player]: Vector3 } = {}
local aliveByPlayer: { [Player]: boolean } = {}
local distanceByPlayer: { [Player]: number } = {}
local grenadeReadyAt: { [Player]: number } = {}
local runnerConnByPlayer: { [Player]: RBXScriptConnection } = {}
local runnerTeardownByPlayer = {}
local runnerSessionByPlayer: { [Player]: number } = {}

export type WeaponState = {
	currentIndex: number,
	mag: { [number]: number },
	reserve: { [number]: number },
	lastFire: number,
	reloadingUntil: number,
}

local weaponStateByPlayer: { [Player]: WeaponState } = {}

local function syncWeaponAttrs(player: Player)
	local ws = weaponStateByPlayer[player]
	if not ws then
		return
	end
	local idx = ws.currentIndex
	local w = WeaponConfig.List[idx]
	player:SetAttribute("WeaponIndex", idx)
	player:SetAttribute("AmmoMag", ws.mag[idx] or 0)
	player:SetAttribute("AmmoReserve", ws.reserve[idx] or 0)
	player:SetAttribute("WeaponName", w.Name)
	player:SetAttribute("Reloading", os.clock() < ws.reloadingUntil)
end

local function getZombieRoot(instance: Instance?): BasePart?
	if not instance then
		return nil
	end
	if instance:IsA("Model") then
		return ZombieAssetSpawner.getRoot(instance)
	end
	if instance:IsA("BasePart") and instance.Name == "ZombieHit" then
		return instance
	end
	local model = instance:FindFirstAncestorOfClass("Model")
	if model then
		return ZombieAssetSpawner.getRoot(model)
	end
	return nil
end

local function getZombieModel(instance: Instance?): Model?
	if not instance then
		return nil
	end
	if instance:IsA("Model") and ZombieAssetSpawner.getRoot(instance) then
		return instance
	end
	local model = instance:FindFirstAncestorOfClass("Model")
	if model and ZombieAssetSpawner.getRoot(model) then
		return model
	end
	return nil
end

local function setZombieHp(model: Model, hp: number)
	local root = ZombieAssetSpawner.getRoot(model)
	if root then
		root:SetAttribute("ZombieHP", hp)
	end
	model:SetAttribute("ZombieHP", hp)
end

local function getZombieHp(model: Model): number
	local root = ZombieAssetSpawner.getRoot(model)
	local hp = root and root:GetAttribute("ZombieHP") or model:GetAttribute("ZombieHP")
	if typeof(hp) == "number" then
		return hp
	end
	return WeaponConfig.ZombieMaxHp
end

local function createZombieModel(rng: Random): Model?
	return ZombieAssetSpawner.create(rng)
end

local function spawnHitBurst(pos: Vector3, color: Color3)
	local att = Instance.new("Part")
	att.Name = "HitFX"
	att.Anchored = true
	att.CanCollide = false
	att.Transparency = 1
	att.Size = Vector3.new(0.2, 0.2, 0.2)
	att.Position = pos
	att.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	emitter.Lifetime = NumberRange.new(0.15, 0.45)
	emitter.Speed = NumberRange.new(4, 14)
	emitter.SpreadAngle = Vector2.new(55, 55)
	emitter.Rate = 0
	emitter.Parent = att
	emitter:Emit(math.min(FPSConfig.MaxHitParticlesBurst, 20))
	Debris:AddItem(att, 1.2)
end

local function setupWorld()
	applyLighting()

	local oldHills = workspace:FindFirstChild("RunnerHills")
	if oldHills then
		oldHills:Destroy()
	end

	-- Плоская огромная платформа (раньше Z заканчивался ~ за сотню стадов)
	local ground = workspace:FindFirstChild("RunnerGround") :: BasePart?
	if not ground then
		ground = Instance.new("Part")
		ground.Name = "RunnerGround"
		ground.Parent = workspace
	end
	ground.Size = Vector3.new(200000, 1, 200000)
	ground.Position = Vector3.new(0, 0, 0)
	ground.Anchored = true
	ground.Material = Enum.Material.Ground
	ground.Color = Color3.fromRGB(70, 66, 58)
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.BottomSurface = Enum.SurfaceType.Smooth

	local meta = ReplicatedStorage:FindFirstChild("GameDescription") :: StringValue?
	if not meta then
		meta = Instance.new("StringValue")
		meta.Name = "GameDescription"
		meta.Parent = ReplicatedStorage
	end
	meta.Value =
		"FPS-раннер: автобег вперёд. Стрейф стиком Roblox или A/D; кнопки справа — оружие. Обзор на ПК: ПКМ. Только альбомная ориентация. Таблица лидеров (DataStore)."

	local zombiesFolder = workspace:FindFirstChild("Zombies")
	if not zombiesFolder then
		zombiesFolder = Instance.new("Folder")
		zombiesFolder.Name = "Zombies"
		zombiesFolder.Parent = workspace
	end
end

local function createCratePart(): BasePart
	local p = Instance.new("Part")
	p.Name = "LootCrate"
	p.Size = Vector3.new(2.4, 2.2, 2.4)
	p.Anchored = true
	p.CanCollide = true
	p.Material = Enum.Material.Metal
	p.Color = Color3.fromRGB(120, 118, 112)
	local light = Instance.new("PointLight")
	light.Brightness = 1.0
	light.Range = 14
	light.Color = Color3.fromRGB(255, 210, 120)
	light.Parent = p
	return p
end

local function placePlayerAtStart(player: Player, character: Model)
	local hrp = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	-- Ненулевой WalkSpeed нужен, чтобы стандартный стик/клавиши заполняли Humanoid.MoveDirection (стрейф читается на клиенте; позицию всё равно задаёт клиент).
	humanoid.WalkSpeed = 16
	humanoid.JumpPower = 0
	humanoid.AutoRotate = false
	local pos = GameConfig.StartPosition
	-- Явный старт из GameConfig (Shared) — совпадает с логикой дистанции/зомби
	hrp.CFrame = CFrame.new(pos.X, pos.Y, pos.Z)
	hrp.AssemblyLinearVelocity = Vector3.zero
	-- Движение вперёд/стрейф на клиенте (владелец HRP); сервер ведёт дистанцию и зомби
	pcall(function()
		hrp:SetNetworkOwner(player)
	end)
	aliveByPlayer[player] = true
	distanceByPlayer[player] = 0
	grenadeReadyAt[player] = 0
	player:SetAttribute("RunMeters", 0)

	local ws: WeaponState = {
		currentIndex = WeaponConfig.DefaultWeaponIndex,
		mag = {},
		reserve = {},
		lastFire = 0,
		reloadingUntil = 0,
	}
	for i, w in ipairs(WeaponConfig.List) do
		ws.mag[i] = w.Magazine
		ws.reserve[i] = w.Reserve
	end
	weaponStateByPlayer[player] = ws
	syncWeaponAttrs(player)
end

local function onZombieTouched(zombie: BasePart, hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local player = Players:GetPlayerFromCharacter(character)
	if not humanoid or not player or not aliveByPlayer[player] then
		return
	end
	aliveByPlayer[player] = false
	humanoid.Health = 0
end

local function cleanupBehind(folder: Folder, pool: { any }, keepZGreaterThan: number)
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			local root = ZombieAssetSpawner.getRoot(child)
			if root and root.Position.Z > keepZGreaterThan then
				child.Parent = nil
				table.insert(pool, child)
			end
		elseif child:IsA("BasePart") and child.Position.Z > keepZGreaterThan then
			child.Parent = nil
			table.insert(pool, child)
		end
	end
end

local function tryPickupCrate(player: Player, crate: BasePart, ws: WeaponState)
	local idx = crate:GetAttribute("WeaponIndex")
	if typeof(idx) ~= "number" then
		return
	end
	idx = math.clamp(math.floor(idx), 1, #WeaponConfig.List)
	local def = WeaponConfig.List[idx]
	ws.reserve[idx] = (ws.reserve[idx] or 0) + def.PickupAmmo
	ws.currentIndex = idx
	crate.Parent = nil
	syncWeaponAttrs(player)
end

local function updateZombies(zombieFolder: Folder, goal: Vector3, dt: number)
	local speed = FPSConfig.ZombieWalkSpeed
	for _, child in zombieFolder:GetChildren() do
		if child:IsA("Model") then
			local root = ZombieAssetSpawner.getRoot(child)
			if not root then
				continue
			end
			-- Без радиуса LOD: иначе далёкие по X/Z зомби «замирали» и казалось, что пропадают
			local flat = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
			local m = flat.Magnitude
			local state: ZombieAssetSpawner.ZombieState = "idle"
			if m > 0.05 then
				local step = math.min(speed * dt, m)
				local dir = flat.Unit
				local nextPos = root.Position + dir * step
				child:PivotTo(CFrame.lookAt(nextPos, nextPos + dir))
				state = if m <= FPSConfig.ZombieAttackRange + 0.6 then "attack" else "walk"
			end
			ZombieAssetSpawner.updatePose(child, state, os.clock())
		end
	end
end

local function countActiveZombies(zombieFolder: Folder): number
	local n = 0
	for _, child in zombieFolder:GetChildren() do
		if child:IsA("Model") and ZombieAssetSpawner.getRoot(child) then
			n += 1
		end
	end
	return n
end

local function getGroundTopY(): number
	local ground = workspace:FindFirstChild("RunnerGround")
	if ground and ground:IsA("BasePart") then
		return ground.Position.Y + ground.Size.Y * 0.5
	end
	return 0.5
end

local function acquireZombieModel(pool: { Model }, rng: Random): Model?
	local model = table.remove(pool)
	if model then
		ZombieAssetSpawner.applyVariant(model, ZombieAssetSpawner.pickVariantId(rng))
		local root = ZombieAssetSpawner.getRoot(model)
		if root then
			root.Touched:Connect(function(hit)
				onZombieTouched(root, hit)
			end)
		end
		return model
	end
	local created = createZombieModel(rng)
	if not created then
		return nil
	end
	local root = ZombieAssetSpawner.getRoot(created)
	if root then
		root.Touched:Connect(function(hit)
			onZombieTouched(root, hit)
		end)
	end
	return created
end

local function zombieDifficultyState(dist: number): (number, number, number)
	local stepMeters = math.max(1, GameConfig.ZombieDifficultyStepMeters)
	local start = GameConfig.FirstZombieDistanceMeters or 0
	local d = math.max(0, dist - start)
	local tier = math.floor(d / stepMeters)
	local base = GameConfig.ZombieStartTargetAhead
	local per = GameConfig.ZombieTargetAheadPerTier
	local maxT = GameConfig.ZombieTargetAheadMax
	local targetAhead = math.clamp(base + tier * per, base, maxT)
	return targetAhead, GameConfig.ZombieSpawnNearSafe, GameConfig.ZombieSpawnFarSafe
end

local function randomZombieSpawnXZ(rng: Random, worldPos: Vector3, pz: number, used: { Vector2 }, nearZ: number, farZ: number): (number, number)
	local minX = -GameConfig.ZombieSpawnHalfWidthX
	local maxX = GameConfig.ZombieSpawnHalfWidthX
	for _ = 1, 12 do
		local x = worldPos.X + rng:NextNumber(minX, maxX)
		local z = pz - rng:NextNumber(nearZ, farZ)
		local ok = true
		for _, usedPos in used do
			if math.abs(usedPos.X - x) < 12 and math.abs(usedPos.Y - z) < 18 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(used, Vector2.new(x, z))
			return x, z
		end
	end
	local fallbackX = worldPos.X + rng:NextNumber(minX, maxX)
	local fallbackZ = pz - rng:NextNumber(nearZ, farZ)
	table.insert(used, Vector2.new(fallbackX, fallbackZ))
	return fallbackX, fallbackZ
end

local function clearRunnerArtifacts(player: Player, keepSessionId: number?)
	local uid = player.UserId
	local directZombieFolder = workspace:FindFirstChild("Zombies_" .. uid)
	if directZombieFolder then
		local sessionId = directZombieFolder:GetAttribute("RunSessionId")
		if keepSessionId == nil or sessionId ~= keepSessionId then
			directZombieFolder:Destroy()
		end
	end
	local directLootFolder = workspace:FindFirstChild("Loot_" .. uid)
	if directLootFolder then
		local sessionId = directLootFolder:GetAttribute("RunSessionId")
		if keepSessionId == nil or sessionId ~= keepSessionId then
			directLootFolder:Destroy()
		end
	end

	local legacyRoot = workspace:FindFirstChild("Zombies")
	if legacyRoot then
		local legacyZombieFolder = legacyRoot:FindFirstChild("Zombies_" .. uid)
		if legacyZombieFolder then
			local sessionId = legacyZombieFolder:GetAttribute("RunSessionId")
			if keepSessionId == nil or sessionId ~= keepSessionId then
				legacyZombieFolder:Destroy()
			end
		end
		local legacyLootFolder = legacyRoot:FindFirstChild("Loot_" .. uid)
		if legacyLootFolder then
			local sessionId = legacyLootFolder:GetAttribute("RunSessionId")
			if keepSessionId == nil or sessionId ~= keepSessionId then
				legacyLootFolder:Destroy()
			end
		end
	end

	for _, desc in workspace:GetDescendants() do
		if desc:IsA("Model") then
			-- Никогда не трогаем модель персонажа (на случай ложного OwnerUserId).
			if Players:GetPlayerFromCharacter(desc) then
				continue
			end
			local owner = desc:GetAttribute("OwnerUserId")
			local sessionId = desc:GetAttribute("RunSessionId")
			if owner == uid and (keepSessionId == nil or sessionId ~= keepSessionId) then
				desc:Destroy()
			end
		elseif desc:IsA("BasePart") and (desc.Name == "ZombieHit" or desc.Name == "LootCrate") then
			local owner = desc:GetAttribute("OwnerUserId")
			local sessionId = desc:GetAttribute("RunSessionId")
			if owner == uid and (keepSessionId == nil or sessionId ~= keepSessionId) then
				local model = getZombieModel(desc)
				if model then
					model:Destroy()
				else
					desc:Destroy()
				end
			elseif owner == nil and keepSessionId == nil then
				local model = getZombieModel(desc)
				if model then
					model:Destroy()
				else
					desc:Destroy()
				end
			end
		end
	end
end

local function bindRunner(player: Player, character: Model)
	local prevTeardown = runnerTeardownByPlayer[player]
	if prevTeardown then
		prevTeardown(false)
	end
	-- После teardown флаг мог остаться true; иначе второй bindRunner (два task.defer в hookPlayer) выходит сразу и не поднимает Heartbeat.
	character:SetAttribute("RunnerBound", nil)
	local runSessionId = (runnerSessionByPlayer[player] or 0) + 1
	runnerSessionByPlayer[player] = runSessionId
	clearRunnerArtifacts(player)

	character:SetAttribute("RunnerBound", true)

	local hrpInst = character:WaitForChild("HumanoidRootPart", 12)
	local humInst = character:WaitForChild("Humanoid", 12)
	if not hrpInst or not hrpInst:IsA("BasePart") or not humInst or not humInst:IsA("Humanoid") then
		character:SetAttribute("RunnerBound", nil)
		warn("[RunnerServer] bindRunner: нет HRP/Humanoid у ", player.Name)
		return
	end
	local hrp = hrpInst :: BasePart
	local humanoid = humInst :: Humanoid

	local zombieFolder = Instance.new("Folder")
	zombieFolder.Name = "Zombies_" .. player.UserId
	-- Прямой родитель workspace — надёжная репликация (вложенный Folder иногда глючит в тестах)
	zombieFolder:SetAttribute("RunSessionId", runSessionId)
	zombieFolder:SetAttribute("OwnerUserId", player.UserId)
	zombieFolder.Parent = workspace

	local lootFolder = Instance.new("Folder")
	lootFolder.Name = "Loot_" .. player.UserId
	lootFolder:SetAttribute("RunSessionId", runSessionId)
	lootFolder:SetAttribute("OwnerUserId", player.UserId)
	lootFolder.Parent = workspace

	-- Пул пустой: не создаём десятки Humanoid-моделей при старте (Studio мог «подвисать», bind не доходил до Heartbeat).
	local pool: { Model } = {}

	local cratePool: { BasePart } = {}
	for _ = 1, 14 do
		local c = createCratePart()
		c.Parent = nil
		table.insert(cratePool, c)
	end

	local okPlace, errPlace = pcall(function()
		placePlayerAtStart(player, character)
	end)
	if not okPlace then
		character:SetAttribute("RunnerBound", nil)
		warn("[RunnerServer] placePlayerAtStart: ", errPlace)
		for _, p in pool do
			p:Destroy()
		end
		for _, c in cratePool do
			c:Destroy()
		end
		zombieFolder:Destroy()
		lootFolder:Destroy()
		return
	end
	local ws = weaponStateByPlayer[player] :: WeaponState
	if not ws then
		character:SetAttribute("RunnerBound", nil)
		warn("[RunnerServer] нет weaponState для ", player.Name)
		for _, p in pool do
			p:Destroy()
		end
		for _, c in cratePool do
			c:Destroy()
		end
		zombieFolder:Destroy()
		lootFolder:Destroy()
		return
	end

	runnerWorldPosByPlayer[player] = hrp.Position

	local rng = Random.new()

	local function wireCrate(c: BasePart)
		c.Touched:Connect(function(hit)
			local char = hit:FindFirstAncestorOfClass("Model")
			local plr = Players:GetPlayerFromCharacter(char)
			if plr == player and c.Parent == lootFolder then
				tryPickupCrate(player, c, ws)
				c:SetAttribute("OwnerUserId", nil)
				c:SetAttribute("RunSessionId", nil)
				c.Parent = nil
				table.insert(cratePool, c)
			end
		end)
	end

	for _, c in cratePool do
		wireCrate(c)
	end

	local conn: RBXScriptConnection
	local tornDown = false
	local function teardown(submitScore: boolean)
		if tornDown then
			return
		end
		tornDown = true

		if submitScore then
			local meters = math.floor(distanceByPlayer[player] or 0)
			LeaderboardService.Submit(player, meters)
		end

		if conn then
			conn:Disconnect()
		end
		if runnerConnByPlayer[player] == conn then
			runnerConnByPlayer[player] = nil
		end
		if runnerTeardownByPlayer[player] == teardown then
			runnerTeardownByPlayer[player] = nil
		end

		if zombieFolder.Parent then
			zombieFolder:Destroy()
		end
		if lootFolder.Parent then
			lootFolder:Destroy()
		end
		for _, p in pool do
			p:Destroy()
		end
		for _, c in cratePool do
			c:Destroy()
		end

		aliveByPlayer[player] = false
		runnerWorldPosByPlayer[player] = nil
		distanceByPlayer[player] = 0
		grenadeReadyAt[player] = 0
		clearRunnerArtifacts(player)
		player:SetAttribute("RunMeters", 0)
		if character.Parent then
			character:SetAttribute("RunnerBound", nil)
		end
	end

	runnerTeardownByPlayer[player] = teardown
	conn = RunService.Heartbeat:Connect(function(dt)
		if runnerSessionByPlayer[player] ~= runSessionId then
			teardown(false)
			return
		end
		if not player.Parent or not character.Parent then
			teardown(false)
			return
		end
		if humanoid.Health <= 0 then
			return
		end

		local now = os.clock()
		if now >= ws.reloadingUntil and ws.reloadingUntil > 0 then
			ws.reloadingUntil = 0
			syncWeaponAttrs(player)
		end

		-- Дистанция полностью серверная: после респавна всегда стартуем с нуля.
		local dist = (distanceByPlayer[player] or 0) + FPSConfig.RunSpeed * dt
		distanceByPlayer[player] = dist
		player:SetAttribute("RunMeters", math.floor(dist))

		-- Z забега только серверная: после респавна она гарантированно начинается заново с нуля.
		-- Клиентскую позицию используем только для X, чтобы старый Z прошлой жизни не возвращал старый спавн.
		local lateralPos = runnerWorldPosByPlayer[player] or hrp.Position
		local pz = GameConfig.StartPosition.Z - dist
		local goal = Vector3.new(lateralPos.X, getGroundTopY() + GameConfig.ZombieSize.Y / 2, pz)

		updateZombies(zombieFolder, goal, dt)

		cleanupBehind(zombieFolder, pool, pz + GameConfig.DespawnDistanceBehind)
		cleanupBehind(lootFolder, cratePool, pz + GameConfig.DespawnDistanceBehind)

		-- Каждые 300 м повышаем плотность до заданного потолка.
		local targetAhead, spawnNearZ, spawnFarZ = zombieDifficultyState(dist)
		local active = countActiveZombies(zombieFolder)
		local need = math.max(0, math.min(targetAhead - active, GameConfig.MaxZombieSpawnsPerFrame))
		local usedSpawns: { Vector2 } = {}
		for _ = 1, need do
			local x, zJ = randomZombieSpawnXZ(rng, goal, pz, usedSpawns, spawnNearZ, spawnFarZ)
			local zModel = acquireZombieModel(pool, rng)
			if not zModel then
				break
			end
			local zRoot = ZombieAssetSpawner.getRoot(zModel)
			if zRoot then
				local zombieY = getGroundTopY() + zRoot.Size.Y * 0.5
				zRoot:SetAttribute("ZombieHP", WeaponConfig.ZombieMaxHp)
				zRoot:SetAttribute("OwnerUserId", player.UserId)
				zRoot:SetAttribute("RunSessionId", runSessionId)
				zModel:SetAttribute("ZombieHP", WeaponConfig.ZombieMaxHp)
				zModel:SetAttribute("OwnerUserId", player.UserId)
				zModel:SetAttribute("RunSessionId", runSessionId)
				zModel.Parent = zombieFolder
				zModel:PivotTo(CFrame.new(x, zombieY, zJ))
				ZombieAssetSpawner.updatePose(zModel, "idle", os.clock())
			end
		end
	end)
	runnerConnByPlayer[player] = conn

	-- Гарантированный первый зомби прямо при старте забега.
	task.defer(function()
		task.wait()
		if tornDown or not zombieFolder.Parent then
			return
		end
		if countActiveZombies(zombieFolder) > 0 then
			return
		end
		local startZ = GameConfig.StartPosition.Z
		local startX = rng:NextNumber(-GameConfig.ZombieSpawnHalfWidthX * 0.35, GameConfig.ZombieSpawnHalfWidthX * 0.35)
		local zModel = acquireZombieModel(pool, rng)
		if not zModel then
			return
		end
		local zRoot = ZombieAssetSpawner.getRoot(zModel)
		if zRoot then
			local zombieY = getGroundTopY() + zRoot.Size.Y * 0.5
			zRoot:SetAttribute("ZombieHP", WeaponConfig.ZombieMaxHp)
			zRoot:SetAttribute("OwnerUserId", player.UserId)
			zRoot:SetAttribute("RunSessionId", runSessionId)
			zModel:SetAttribute("ZombieHP", WeaponConfig.ZombieMaxHp)
			zModel:SetAttribute("OwnerUserId", player.UserId)
			zModel:SetAttribute("RunSessionId", runSessionId)
			zModel.Parent = zombieFolder
			zModel:PivotTo(CFrame.new(startX, zombieY, startZ - rng:NextNumber(GameConfig.ZombieSpawnNearSafe, GameConfig.ZombieSpawnFarSafe)))
			ZombieAssetSpawner.updatePose(zModel, "idle", os.clock())
		end
	end)

	print("[RunnerEntry] Забег и зомби активны для", player.Name)

	humanoid.Died:Once(function()
		teardown(true)
	end)
end

strafeEvent.OnServerEvent:Connect(function(player: Player, strafe: any, worldPos: any?, _runDist: any?)
	if typeof(strafe) == "number" then
		strafeByPlayer[player] = math.clamp(strafe, -1, 1)
	end
	if typeof(worldPos) == "Vector3" then
		runnerWorldPosByPlayer[player] = worldPos
	end
end)

restartEvent.OnServerEvent:Connect(function(player: Player)
	local teardown = runnerTeardownByPlayer[player]
	if teardown then
		teardown(false)
	end
	local char = player.Character
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = hum.MaxHealth
		end
	end
	player:LoadCharacter()
end)

switchEvent.OnServerEvent:Connect(function(player: Player, delta: any)
	local ws = weaponStateByPlayer[player]
	if not ws or typeof(delta) ~= "number" then
		return
	end
	local n = #WeaponConfig.List
	ws.currentIndex = ((ws.currentIndex - 1 + math.floor(delta)) % n) + 1
	ws.reloadingUntil = 0
	syncWeaponAttrs(player)
end)

reloadEvent.OnServerEvent:Connect(function(player: Player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local ws = weaponStateByPlayer[player]
	if not hrp or not hum or hum.Health <= 0 or not ws then
		return
	end
	local now = os.clock()
	if now < ws.reloadingUntil then
		return
	end
	local idx = ws.currentIndex
	local def = WeaponConfig.List[idx]
	local mag = ws.mag[idx] or 0
	local res = ws.reserve[idx] or 0
	if mag >= def.Magazine or res <= 0 then
		return
	end
	ws.reloadingUntil = now + def.ReloadTime
	syncWeaponAttrs(player)
	task.delay(def.ReloadTime, function()
		local w2 = weaponStateByPlayer[player]
		if not w2 or not player.Parent then
			return
		end
		local d = WeaponConfig.List[idx]
		local m = w2.mag[idx] or 0
		local r = w2.reserve[idx] or 0
		local need2 = d.Magazine - m
		local take2 = math.min(need2, r)
		w2.mag[idx] = m + take2
		w2.reserve[idx] = r - take2
		w2.reloadingUntil = 0
		syncWeaponAttrs(player)
	end)
end)

grenadeEvent.OnServerEvent:Connect(function(player: Player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return
	end
	local now = os.clock()
	local ready = grenadeReadyAt[player] or 0
	if now < ready then
		return
	end
	grenadeReadyAt[player] = now + FPSConfig.GrenadeCooldown

	local origin = hrp.Position + Vector3.new(0, 1.2, 0)
	local uid = player.UserId
	local zFolder = workspace:FindFirstChild("Zombies_" .. uid)
	if not zFolder then
		local zRoot = workspace:FindFirstChild("Zombies")
		zFolder = zRoot and zRoot:FindFirstChild("Zombies_" .. uid)
	end
	if not zFolder then
		return
	end
	local r = FPSConfig.GrenadeRadius
	local dmg = FPSConfig.GrenadeDamage
	for _, child in zFolder:GetChildren() do
		if child:IsA("Model") then
			local root = ZombieAssetSpawner.getRoot(child)
			if root and (root.Position - origin).Magnitude <= r then
				local hp = getZombieHp(child) - dmg
				spawnHitBurst(root.Position + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 200, 80))
				if hp <= 0 then
					child:Destroy()
				else
					setZombieHp(child, hp)
				end
			end
		end
	end
end)

fireEvent.OnServerEvent:Connect(function(player: Player, origin: any, dir: any)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return
	end
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return
	end
	local eye = hrp.Position + Vector3.new(0, 1.55, 0)
	if (origin - eye).Magnitude > 12 then
		origin = eye
	end
	local look = dir.Magnitude > 0.05 and dir.Unit or hrp.CFrame.LookVector

	local ws = weaponStateByPlayer[player]
	if not ws then
		return
	end
	local w = WeaponConfig.List[ws.currentIndex]
	local now = os.clock()
	if now < ws.reloadingUntil then
		return
	end
	if now - ws.lastFire < w.FireInterval then
		return
	end
	local mag = ws.mag[ws.currentIndex] or 0
	if mag <= 0 then
		return
	end
	ws.lastFire = now
	ws.mag[ws.currentIndex] = mag - 1
	syncWeaponAttrs(player)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }

	local result = workspace:Raycast(origin, look * 520, params)
	if not result then
		return
	end
	local hit = result.Instance
	local zombieModel = getZombieModel(hit)
	if not zombieModel then
		return
	end
	local root = ZombieAssetSpawner.getRoot(zombieModel)
	if not root then
		return
	end
	local hp = getZombieHp(zombieModel)
	spawnHitBurst(result.Position, Color3.fromRGB(180, 40, 40))
	hp = hp - w.Damage
	if hp <= 0 then
		zombieModel:Destroy()
	else
		setZombieHp(zombieModel, hp)
	end
end)

getLeaderboardFn.OnServerInvoke = function(_player: Player)
	return LeaderboardService.GetTop10()
end

Players.PlayerRemoving:Connect(function(player)
	local teardown = runnerTeardownByPlayer[player]
	if teardown then
		teardown(false)
	end
	strafeByPlayer[player] = nil
	runnerWorldPosByPlayer[player] = nil
	runnerSessionByPlayer[player] = nil
	aliveByPlayer[player] = nil
	distanceByPlayer[player] = nil
	weaponStateByPlayer[player] = nil
	grenadeReadyAt[player] = nil
	runnerConnByPlayer[player] = nil
	player:SetAttribute("RunMeters", nil)
	player:SetAttribute("AmmoMag", nil)
	player:SetAttribute("AmmoReserve", nil)
	player:SetAttribute("Reloading", nil)
end)

local function hookPlayer(player: Player)
	local lastScheduled: Model? = nil
	local function scheduleBind(character: Model?)
		if not character or not character.Parent then
			return
		end
		if lastScheduled == character then
			return
		end
		lastScheduled = character
		task.defer(function()
			local ok, err = pcall(function()
				bindRunner(player, character)
			end)
			if not ok then
				warn("[RunnerServer] bindRunner ошибка: ", err)
			end
		end)
	end
	player.CharacterAdded:Connect(scheduleBind)
	player:GetPropertyChangedSignal("Character"):Connect(function()
		if player.Character == nil then
			lastScheduled = nil
		end
		scheduleBind(player.Character)
	end)
	local ch = player.Character
	if ch then
		scheduleBind(ch)
	end
	task.defer(function()
		scheduleBind(player.Character)
	end)
end

local okWorld, errWorld = pcall(setupWorld)
if not okWorld then
	warn("[RunnerServer] setupWorld: ", errWorld)
else
	warn("[RunnerServer] мир инициализирован, игроков: ", #Players:GetPlayers())
end

Players.PlayerAdded:Connect(hookPlayer)
for _, p in Players:GetPlayers() do
	hookPlayer(p)
end
