-- Зомби: приоритет — модели в ReplicatedStorage.RunnerAssets.Zombies (клон, без сети).
-- Резерв — InsertService:LoadAsset по ASSET_IDS (нужен доступ к ассету в Creator Store).

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunnerAssetPaths = require(script.Parent:WaitForChild("RunnerAssetPaths"))

local ZombieAssetSpawner = {}

local warnedLoadFail: { [number]: boolean } = {}
local warnedAllAssetsMissing = false

export type ZombieState = "idle" | "walk" | "attack"

-- Числовые id Roblox для InsertService (если локальных моделей нет)
local ASSET_IDS: { number } = {
	5651664582,
	5518243627,
	6195754162,
	5523426791,
	8279160985,
}

-- Кэш шаблонов по числовому id (InsertService или локальная модель с именем = id)
local templateCache: { [number]: Model } = {}

local function extractInnerModel(inserted: Instance): Model?
	if inserted:IsA("Model") then
		local ch = inserted:GetChildren()
		if #ch == 1 and ch[1]:IsA("Model") then
			return ch[1]
		end
		return inserted
	end
	return nil
end

local function stripScripts(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
end

local function listLocalZombieModels(): { Model }
	local zf = RunnerAssetPaths.getZombiesFolder()
	if not zf then
		return {}
	end
	local out: { Model } = {}
	for _, c in zf:GetChildren() do
		if c:IsA("Model") then
			table.insert(out, c)
		end
	end
	return out
end

local function tryGetLocalSourceModel(assetId: number): Model?
	local zf = RunnerAssetPaths.getZombiesFolder()
	if not zf then
		return nil
	end
	local t = zf:FindFirstChild(tostring(assetId))
	if t and t:IsA("Model") then
		return t
	end
	return nil
end

local function tryGetLocalSourceByName(name: string): Model?
	local zf = RunnerAssetPaths.getZombiesFolder()
	if not zf then
		return nil
	end
	local t = zf:FindFirstChild(name)
	if t and t:IsA("Model") then
		return t
	end
	return nil
end

local function prepareRig(model: Model)
	stripScripts(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.Massless = true
			local isHrp = d.Name == "HumanoidRootPart"
			d.CanCollide = isHrp
			d.CanTouch = isHrp
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.AutoRotate = false
		hum.PlatformStand = true
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		model.PrimaryPart = hrp
	end
end

local function wrapInner(inner: Model, variantKey: string): Model
	prepareRig(inner)
	local wrapper = Instance.new("Model")
	wrapper.Name = "ZombieModel"
	wrapper:SetAttribute("VariantId", variantKey)
	inner.Name = "ZombieVisual"
	inner.Parent = wrapper
	local root = ZombieAssetSpawner.getRoot(wrapper)
	if root then
		wrapper.PrimaryPart = root
	end
	return wrapper
end

-- Клон по числовому id: кэш → локальная модель с именем id → InsertService
local function cloneTemplate(assetId: number): Model?
	if templateCache[assetId] then
		return templateCache[assetId]:Clone()
	end
	local src = tryGetLocalSourceModel(assetId)
	if src then
		local template = src:Clone()
		template.Parent = nil
		templateCache[assetId] = template
		return template:Clone()
	end
	local ok, inserted = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok or not inserted then
		if not warnedLoadFail[assetId] then
			warnedLoadFail[assetId] = true
			warn("[ZombieAssetSpawner] LoadAsset не удался (дальше по этому id молчим):", assetId, inserted)
		end
		return nil
	end
	local inner = extractInnerModel(inserted)
	if not inner then
		inserted:Destroy()
		warn("[ZombieAssetSpawner] Не удалось извлечь Model из ассета", assetId)
		return nil
	end
	local template = inner:Clone()
	inserted:Destroy()
	template.Parent = nil
	templateCache[assetId] = template
	return template:Clone()
end

-- Клон по имени модели в RunnerAssets.Zombies (без кэша по id)
local function cloneTemplateByName(name: string): Model?
	local src = tryGetLocalSourceByName(name)
	if not src then
		return nil
	end
	return src:Clone()
end

local function cloneTemplateForKey(key: string): Model?
	local id = tonumber(key)
	if id then
		return cloneTemplate(id)
	end
	local inner = cloneTemplateByName(key)
	if not inner then
		return nil
	end
	-- Отдельный клон — prepare в applyVariant/create
	return inner
end

function ZombieAssetSpawner.pickVariantId(rng: Random): string
	local locals = listLocalZombieModels()
	if #locals > 0 then
		return locals[rng:NextInteger(1, #locals)].Name
	end
	return tostring(ASSET_IDS[rng:NextInteger(1, #ASSET_IDS)])
end

function ZombieAssetSpawner.getRoot(wrapper: Model): BasePart?
	local vis = wrapper:FindFirstChild("ZombieVisual") :: Model?
	local rig = if vis then vis else wrapper
	local pp = rig.PrimaryPart
	if pp and pp:IsA("BasePart") then
		return pp
	end
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return rig:FindFirstChildWhichIsA("BasePart", true)
end

function ZombieAssetSpawner.applyVariant(wrapper: Model, variantId: string?)
	local key = variantId
	if not key or key == "" then
		key = ZombieAssetSpawner.pickVariantId(Random.new())
	end
	local inner = cloneTemplateForKey(key)
	if not inner then
		return
	end
	prepareRig(inner)
	local old = wrapper:FindFirstChild("ZombieVisual")
	if old then
		old:Destroy()
	end
	inner.Name = "ZombieVisual"
	inner.Parent = wrapper
	wrapper:SetAttribute("VariantId", key)
	local root = ZombieAssetSpawner.getRoot(wrapper)
	if root then
		wrapper.PrimaryPart = root
	end
end

function ZombieAssetSpawner.create(rng: Random): Model?
	local locals = listLocalZombieModels()
	if #locals > 0 then
		local pick = locals[rng:NextInteger(1, #locals)]
		local inner = pick:Clone()
		return wrapInner(inner, pick.Name)
	end

	for _ = 1, 8 do
		local id = ASSET_IDS[rng:NextInteger(1, #ASSET_IDS)]
		local inner = cloneTemplate(id)
		if inner then
			return wrapInner(inner, tostring(id))
		end
	end
	if not warnedAllAssetsMissing then
		warnedAllAssetsMissing = true
		warn(
			"[ZombieAssetSpawner] Нет моделей в "
				.. RunnerAssetPaths.ROOT_NAME
				.. "."
				.. RunnerAssetPaths.ZOMBIES_FOLDER
				.. " и InsertService недоступен. Добавьте Model в папку или подключите ассеты к опыту."
		)
	end
	return nil
end

function ZombieAssetSpawner.updatePose(_wrapper: Model, _state: ZombieState, _now: number)
	-- Внешние модели: движение через PivotTo в RunnerEntry.
end

-- Подсказка для Studio (один раз при старте сервера)
if not ReplicatedStorage:GetAttribute("_RunnerZombieAssetsHintShown") then
	ReplicatedStorage:SetAttribute("_RunnerZombieAssetsHintShown", true)
	if #listLocalZombieModels() == 0 then
		print(
			"[ZombieAssetSpawner] Папка пуста: ReplicatedStorage."
				.. RunnerAssetPaths.ROOT_NAME
				.. "."
				.. RunnerAssetPaths.ZOMBIES_FOLDER
				.. " — положите туда Model зомби (без LoadAsset)."
		)
	end
end

return ZombieAssetSpawner
