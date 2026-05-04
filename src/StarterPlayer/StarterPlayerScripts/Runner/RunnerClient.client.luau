local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ContentProvider = game:GetService("ContentProvider")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local FPSConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FPSConfig"))
local RunnerAssetPaths = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RunnerAssetPaths"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
-- Все события создаёт RunnerEntry на сервере — ждём, пока сервер поднимется
local strafeEvent = remotes:WaitForChild("StrafeInput") :: RemoteEvent
local restartEvent = remotes:WaitForChild("RequestRestart") :: RemoteEvent
local fireEvent = remotes:WaitForChild("FireWeapon") :: RemoteEvent
local switchEvent = remotes:WaitForChild("SwitchWeapon") :: RemoteEvent
local reloadEvent = remotes:WaitForChild("ReloadWeapon") :: RemoteEvent
local grenadeEvent = remotes:WaitForChild("ThrowGrenade") :: RemoteEvent
local getLeaderboardFn = remotes:WaitForChild("GetLeaderboard") :: RemoteFunction

local CAMERA_BIND = "RunnerFPSCamera"
local MOVEMENT_BIND = "RunnerFPSMovement"
local EYE_Y = 1.58
-- Правая рука — оружие, левая — фонарик (смещения в пространстве камеры)
-- Нижний правый / левый угол, ближе к камере — меньше перекрывают экран (масштаб см. VIEWMODEL_*_SCALE)
local VIEWMODEL_GUN_OFFSET = CFrame.new(0.78, -0.62, -0.88)
local VIEWMODEL_FLASH_OFFSET = CFrame.new(-0.76, -0.60, -0.86) * CFrame.Angles(math.rad(6), math.rad(-16), math.rad(-5))
-- Масштаб клонированных моделей из Studio (оригинал часто завышен)
local VIEWMODEL_GUN_SCALE = 0.26
local VIEWMODEL_FLASH_SCALE = 0.3
-- Смещение источника света: у левой «руки», чуть вперёд по взгляду
local FORWARD_LIGHT_LOCAL = CFrame.new(-0.5, -0.38, -0.12)

local gui = Instance.new("ScreenGui")
gui.Name = "RunnerFPS_UI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

-- Стик Roblox для стрейфа (MoveDirection); прыжок и лишний UI отключаем (SetCore + скрытие TouchGui)
local function hideJumpButtonRecursive(root: Instance)
	for _, d in root:GetDescendants() do
		if (d.Name == "JumpButton" or d.Name == "Jump") and d:IsA("GuiObject") then
			(d :: GuiObject).Visible = false
			(d :: GuiObject).Active = false
		end
	end
end

local function configureRobloxTouchUi()
	pcall(function()
		GuiService.TouchControlsEnabled = true
	end)
	pcall(function()
		StarterGui:SetCore("JumpButtonEnabled", false)
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
	end)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg then
		hideJumpButtonRecursive(pg)
	end
end
configureRobloxTouchUi()
task.defer(configureRobloxTouchUi)
player.CharacterAdded:Connect(function()
	task.defer(configureRobloxTouchUi)
end)
player:WaitForChild("PlayerGui").DescendantAdded:Connect(function(inst)
	if inst.Name == "JumpButton" or inst.Name == "Jump" then
		if inst:IsA("GuiObject") then
			(inst :: GuiObject).Visible = false
			(inst :: GuiObject).Active = false
		end
	end
end)
task.spawn(function()
	for _ = 1, 90 do
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if pg then
			hideJumpButtonRecursive(pg)
		end
		task.wait(0.2)
	end
end)

if RunService:IsStudio() then
	task.delay(2.5, function()
		if not player.Parent then
			return
		end
		if player:GetAttribute("WeaponName") == nil and player.Character then
			warn(
				"[RunnerClient] Сервер не выставил оружие/раннера. Проверьте: 1) Rojo синхронизировал проект в Studio 2) в ServerScriptService есть RunnerEntry.server.luau 3) в Output при старте есть [RunnerEntry] сервер раннера запущен и Забег и зомби активны"
			)
		end
	end)
end

-- Поворот экрана: только альбомная ориентация
local rotateOverlay = Instance.new("Frame")
rotateOverlay.Name = "RotateDevice"
rotateOverlay.Size = UDim2.new(1, 0, 1, 0)
rotateOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 12)
rotateOverlay.BackgroundTransparency = 0.05
rotateOverlay.ZIndex = 100
rotateOverlay.Visible = false
rotateOverlay.Parent = gui

local rotateText = Instance.new("TextLabel")
rotateText.Size = UDim2.new(0.86, 0, 0, 56)
rotateText.Position = UDim2.new(0.07, 0, 0.42, 0)
rotateText.BackgroundTransparency = 1
rotateText.Text = "Поверните устройство"
rotateText.TextColor3 = Color3.fromRGB(220, 225, 235)
rotateText.Font = Enum.Font.GothamBold
rotateText.TextSize = 26
rotateText.TextWrapped = true
rotateText.Parent = rotateOverlay

local distanceLabel = Instance.new("TextLabel")
distanceLabel.Size = UDim2.fromOffset(320, 36)
distanceLabel.Position = UDim2.new(0.5, -160, 0, 10)
distanceLabel.BackgroundTransparency = 1
distanceLabel.Text = "0 м"
distanceLabel.TextColor3 = Color3.fromRGB(220, 235, 245)
distanceLabel.Font = Enum.Font.GothamBold
distanceLabel.TextSize = 24
distanceLabel.Parent = gui

local weaponPanel = Instance.new("Frame")
weaponPanel.Name = "WeaponHud"
weaponPanel.Size = UDim2.fromOffset(200, 72)
weaponPanel.Position = UDim2.new(1, -216, 0, 12)
weaponPanel.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
weaponPanel.BackgroundTransparency = 0.45
weaponPanel.ZIndex = 5
weaponPanel.Parent = gui
local wpCorner = Instance.new("UICorner")
wpCorner.CornerRadius = UDim.new(0, 14)
wpCorner.Parent = weaponPanel

local weaponIcon = Instance.new("TextLabel")
weaponIcon.Size = UDim2.fromOffset(44, 44)
weaponIcon.Position = UDim2.new(0, 10, 0.5, -22)
weaponIcon.BackgroundTransparency = 1
weaponIcon.Text = "🔫"
weaponIcon.TextSize = 30
weaponIcon.Parent = weaponPanel

local ammoLabel = Instance.new("TextLabel")
ammoLabel.Size = UDim2.new(1, -64, 1, -12)
ammoLabel.Position = UDim2.new(0, 58, 0, 6)
ammoLabel.BackgroundTransparency = 1
ammoLabel.Font = Enum.Font.Code
ammoLabel.TextSize = 22
ammoLabel.TextXAlignment = Enum.TextXAlignment.Left
ammoLabel.TextColor3 = Color3.fromRGB(230, 240, 255)
ammoLabel.Text = "— / —"
ammoLabel.Parent = weaponPanel

local function makeCircleButton(name: string, text: string, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.fromOffset(88, 88)
	b.Position = pos
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.48
	b.Text = text
	b.TextColor3 = Color3.fromRGB(245, 248, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.AutoButtonColor = false
	b.ZIndex = 6
	b.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 210, 230)),
	})
	g.Transparency = NumberSequence.new(0.75)
	g.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.7
	stroke.Parent = b
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = b

	local function press(on: boolean)
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = if on then 0.9 else 1 }):Play()
		TweenService:Create(b, TweenInfo.new(0.08), {
			BackgroundTransparency = if on then 0.32 else 0.48,
		}):Play()
	end
	b.MouseButton1Down:Connect(function()
		press(true)
	end)
	b.MouseButton1Up:Connect(function()
		press(false)
	end)
	b.MouseLeave:Connect(function()
		press(false)
	end)
	return b
end

-- Y: верх кнопки = 1·высота + offset; при offset −20 низ 88px кнопки уезжал за экран. Нужно −(отступ снизу + 88) = −108; ряд «СМЕНА» выше.
local shootBtn = makeCircleButton("Shoot", "ОГОНЬ", UDim2.new(1, -108, 1, -108), Color3.fromRGB(160, 55, 48))
local reloadBtn = makeCircleButton("Reload", "ПЕРЕЗ", UDim2.new(1, -210, 1, -108), Color3.fromRGB(55, 90, 140))
local grenadeBtn = makeCircleButton("Grenade", "ГРАН", UDim2.new(1, -312, 1, -108), Color3.fromRGB(90, 120, 60))
local switchBtn = makeCircleButton("Switch", "СМЕНА", UDim2.new(1, -108, 1, -220), Color3.fromRGB(60, 58, 78))

local infoBtn = Instance.new("TextButton")
infoBtn.Size = UDim2.fromOffset(130, 36)
infoBtn.Position = UDim2.new(1, -142, 0, 92)
infoBtn.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
infoBtn.BackgroundTransparency = 0.35
infoBtn.Text = "Топ-10 / инфо"
infoBtn.TextColor3 = Color3.fromRGB(210, 215, 230)
infoBtn.Font = Enum.Font.Gotham
infoBtn.TextSize = 13
infoBtn.ZIndex = 8
infoBtn.Parent = gui
local infoCorner = Instance.new("UICorner")
infoCorner.CornerRadius = UDim.new(0, 8)
infoCorner.Parent = infoBtn

local infoFrame = Instance.new("Frame")
infoFrame.Size = UDim2.new(0.92, 0, 0.72, 0)
infoFrame.Position = UDim2.new(0.04, 0, 0.14, 0)
infoFrame.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
infoFrame.BackgroundTransparency = 0.06
infoFrame.Visible = false
infoFrame.ZIndex = 20
infoFrame.Parent = gui
local infoFrameCorner = Instance.new("UICorner")
infoFrameCorner.CornerRadius = UDim.new(0, 12)
infoFrameCorner.Parent = infoFrame

local infoTitle = Instance.new("TextLabel")
infoTitle.Size = UDim2.new(1, -24, 0, 36)
infoTitle.Position = UDim2.new(0, 12, 0, 8)
infoTitle.BackgroundTransparency = 1
infoTitle.Text = "Игра и таблица лидеров"
infoTitle.TextColor3 = Color3.fromRGB(240, 242, 255)
infoTitle.Font = Enum.Font.GothamBold
infoTitle.TextSize = 20
infoTitle.Parent = infoFrame

local infoClose = Instance.new("TextButton")
infoClose.Size = UDim2.fromOffset(40, 36)
infoClose.Position = UDim2.new(1, -48, 0, 6)
infoClose.BackgroundTransparency = 1
infoClose.Text = "✕"
infoClose.TextColor3 = Color3.fromRGB(200, 200, 210)
infoClose.TextSize = 22
infoClose.Parent = infoFrame

local sensMinus = Instance.new("TextButton")
sensMinus.Size = UDim2.fromOffset(36, 28)
sensMinus.Position = UDim2.new(0, 12, 0, 48)
sensMinus.Text = "−"
sensMinus.Parent = infoFrame
local sensPlus = Instance.new("TextButton")
sensPlus.Size = UDim2.fromOffset(36, 28)
sensPlus.Position = UDim2.new(0, 52, 0, 48)
sensPlus.Text = "+"
sensPlus.Parent = infoFrame

local sensLabelHud = Instance.new("TextLabel")
sensLabelHud.Size = UDim2.new(1, -108, 0, 28)
sensLabelHud.Position = UDim2.new(0, 92, 0, 46)
sensLabelHud.BackgroundTransparency = 1
sensLabelHud.Font = Enum.Font.Gotham
sensLabelHud.TextSize = 13
sensLabelHud.TextColor3 = Color3.fromRGB(180, 190, 210)
sensLabelHud.TextXAlignment = Enum.TextXAlignment.Left
sensLabelHud.Text = ""
sensLabelHud.Parent = infoFrame

local infoScroll = Instance.new("ScrollingFrame")
infoScroll.Size = UDim2.new(1, -24, 1, -96)
infoScroll.Position = UDim2.new(0, 12, 0, 84)
infoScroll.BackgroundTransparency = 1
infoScroll.ScrollBarThickness = 6
infoScroll.CanvasSize = UDim2.new(0, 0, 0, 420)
infoScroll.Parent = infoFrame

local infoText = Instance.new("TextLabel")
infoText.Size = UDim2.new(1, -8, 0, 120)
infoText.BackgroundTransparency = 1
infoText.TextWrapped = true
infoText.TextXAlignment = Enum.TextXAlignment.Left
infoText.TextYAlignment = Enum.TextYAlignment.Top
infoText.TextColor3 = Color3.fromRGB(190, 195, 215)
infoText.Font = Enum.Font.Gotham
infoText.TextSize = 15
infoText.Text = ""
infoText.Parent = infoScroll

local lbTitle = Instance.new("TextLabel")
lbTitle.Size = UDim2.new(1, -8, 0, 28)
lbTitle.Position = UDim2.new(0, 0, 0, 130)
lbTitle.BackgroundTransparency = 1
lbTitle.Text = "Топ-10 по дистанции:"
lbTitle.TextColor3 = Color3.fromRGB(230, 235, 255)
lbTitle.Font = Enum.Font.GothamBold
lbTitle.TextSize = 16
lbTitle.TextXAlignment = Enum.TextXAlignment.Left
lbTitle.Parent = infoScroll

local lbList = Instance.new("TextLabel")
lbList.Size = UDim2.new(1, -8, 0, 260)
lbList.Position = UDim2.new(0, 0, 0, 162)
lbList.BackgroundTransparency = 1
lbList.TextWrapped = true
lbList.TextXAlignment = Enum.TextXAlignment.Left
lbList.TextYAlignment = Enum.TextYAlignment.Top
lbList.TextColor3 = Color3.fromRGB(180, 200, 255)
lbList.Font = Enum.Font.Code
lbList.TextSize = 14
lbList.Text = "Загрузка…"
lbList.Parent = infoScroll

local gameOverFrame = Instance.new("Frame")
gameOverFrame.Size = UDim2.new(1, 0, 1, 0)
gameOverFrame.BackgroundColor3 = Color3.new(0, 0, 0)
gameOverFrame.BackgroundTransparency = 0.45
gameOverFrame.Visible = false
gameOverFrame.ZIndex = 10
gameOverFrame.Parent = gui

local goText = Instance.new("TextLabel")
goText.Size = UDim2.fromOffset(420, 64)
goText.Position = UDim2.new(0.5, -210, 0.28, 0)
goText.BackgroundTransparency = 1
goText.Text = "ВЫ ПОГИБЛИ"
goText.TextColor3 = Color3.fromRGB(255, 80, 80)
goText.Font = Enum.Font.GothamBlack
goText.TextSize = 40
goText.Parent = gameOverFrame

local lbDeath = Instance.new("TextLabel")
lbDeath.Size = UDim2.new(0.9, 0, 0, 220)
lbDeath.Position = UDim2.new(0.05, 0, 0.4, 0)
lbDeath.BackgroundTransparency = 1
lbDeath.Text = ""
lbDeath.TextColor3 = Color3.fromRGB(200, 215, 255)
lbDeath.Font = Enum.Font.Code
lbDeath.TextSize = 15
lbDeath.TextWrapped = true
lbDeath.TextYAlignment = Enum.TextYAlignment.Top
lbDeath.Parent = gameOverFrame

local restartHint = Instance.new("TextLabel")
restartHint.Size = UDim2.fromOffset(400, 36)
restartHint.Position = UDim2.new(0.5, -200, 0.82, 0)
restartHint.BackgroundTransparency = 1
restartHint.Text = "Тап — заново"
restartHint.TextColor3 = Color3.fromRGB(210, 215, 230)
restartHint.Font = Enum.Font.Gotham
restartHint.TextSize = 18
restartHint.Parent = gameOverFrame

local yaw = 0
local pitch = 0
local lookSensX = FPSConfig.DefaultLookSensitivityX
local lookSensY = FPSConfig.DefaultLookSensitivityY

local function updateSensLabel()
	sensLabelHud.Text = string.format("Чувств. обзора: %.4f / %.4f", lookSensX, lookSensY)
end
updateSensLabel()

sensMinus.MouseButton1Click:Connect(function()
	lookSensX = math.max(0.0005, lookSensX * 0.85)
	lookSensY = math.max(0.0005, lookSensY * 0.85)
	updateSensLabel()
end)
sensPlus.MouseButton1Click:Connect(function()
	lookSensX = math.min(0.02, lookSensX * 1.15)
	lookSensY = math.min(0.02, lookSensY * 1.15)
	updateSensLabel()
end)

local targetStrafe = 0
local smoothStrafe = 0
local shakeTime = 0
local swayT = 0
local runTrack: AnimationTrack? = nil


local function hideLocalInstance(inst: Instance)
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = 1
	end
end

local function hideLocalBody(character: Model)
	for _, d in character:GetDescendants() do
		hideLocalInstance(d)
	end
	character.DescendantAdded:Connect(hideLocalInstance)
	task.spawn(function()
		for _ = 1, 40 do
			for _, d in character:GetDescendants() do
				hideLocalInstance(d)
			end
			task.wait(0.08)
		end
	end)
end

local viewModel: Model? = nil
local flashlightViewModel: Model? = nil
local muzzleFlash: ParticleEmitter? = nil
-- Свет в Workspace (на камере/вьюмодели часто не освещает сцену)
local forwardLightPart: BasePart? = nil
local forwardLightFolder: Folder? = nil
-- Доп. поворот для «Pistol» (было −90° — смотрело влево; +90° и лёгкий pitch — вперёд/вниз)
local viewmodelGunExtraRotation: CFrame = CFrame.new()

local function destroyViewModel()
	viewmodelGunExtraRotation = CFrame.new()
	if viewModel then
		viewModel:Destroy()
		viewModel = nil
		muzzleFlash = nil
	end
	if flashlightViewModel then
		flashlightViewModel:Destroy()
		flashlightViewModel = nil
	end
end

local function stripScriptsDeep(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
end

-- Вьюмодели в ReplicatedStorage.RunnerAssets.Viewmodels — клон, без InsertService. Свет с модели убираем (луч — отдельный PathSpot).
local function prepareViewmodelClone(m: Model): BasePart?
	stripScriptsDeep(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CastShadow = false
		end
		if d:IsA("Light") then
			d:Destroy()
		end
	end
	local pp = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if pp and pp:IsA("BasePart") then
		m.PrimaryPart = pp
		return pp
	end
	return nil
end

local function tryScaleViewmodel(m: Model, factor: number)
	if factor >= 0.999 and factor <= 1.001 then
		return
	end
	local ok = pcall(function()
		(m :: any):ScaleTo(factor)
	end)
	if not ok then
		warn("[RunnerClient] ScaleTo не применился — уменьшите вьюмодель в Studio")
	end
end

local function tryCloneViewmodel(name: string): Model?
	local vf = RunnerAssetPaths.getViewmodelsFolder()
	if not vf then
		return nil
	end
	local src = vf:FindFirstChild(name)
	if not src or not src:IsA("Model") then
		return nil
	end
	local c = src:Clone()
	prepareViewmodelClone(c)
	return c
end

local function ensureMuzzleFlashAttachment(gun: Model, primary: BasePart): ParticleEmitter
	local att = gun:FindFirstChild("Muzzle", true)
	if not att or not att:IsA("Attachment") then
		att = Instance.new("Attachment")
		att.Name = "Muzzle"
		att.Position = Vector3.new(0, 0.07, -primary.Size.Z * 0.45)
		att.Parent = primary
	end
	local pe = att:FindFirstChildOfClass("ParticleEmitter")
	if not pe then
		pe = Instance.new("ParticleEmitter")
		pe.Enabled = false
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(0.03, 0.07)
		pe.Speed = NumberRange.new(10, 24)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 230, 170))
		pe.LightEmission = 1
		pe.Parent = att
	end
	return pe
end

-- Запасной вьюмодельный фонарик из Part (если нет модели в RunnerAssets).
local function buildFlashlightHandModel(camera: Camera)
	local m = Instance.new("Model")
	m.Name = "FlashlightLeftHand"
	local body = Instance.new("Part")
	body.Name = "Handle"
	body.Size = Vector3.new(0.2, 0.16, 0.52) * VIEWMODEL_FLASH_SCALE
	body.Material = Enum.Material.Metal
	body.Color = Color3.fromRGB(58, 60, 66)
	body.CanCollide = false
	body.Massless = true
	body.Anchored = true
	body.CastShadow = false
	body.CanQuery = false
	m.PrimaryPart = body
	body.Parent = m
	m.Parent = camera
	flashlightViewModel = m
end

local function buildViewModel(camera: Camera)
	destroyViewModel()
	local pistol = tryCloneViewmodel("Pistol")
	local gun = pistol or tryCloneViewmodel("Gun") or tryCloneViewmodel("ViewmodelGun")
	if pistol then
		local pr = FPSConfig.ViewmodelPistolRotationDegrees
		-- Без сильного −90° X (из‑за него ствол уходил «в пол»). Разворот 180° Y + лёгкий наклон + правка из FPSConfig.
		viewmodelGunExtraRotation = CFrame.Angles(0, math.rad(180), 0)
			* CFrame.Angles(math.rad(-12), math.rad(6), 0)
			* CFrame.Angles(math.rad(pr.X), math.rad(pr.Y), math.rad(pr.Z))
	end
	if gun then
		gun.Name = "ViewmodelGun"
		gun.Parent = camera
		tryScaleViewmodel(gun, VIEWMODEL_GUN_SCALE)
		local primary = gun.PrimaryPart
		if primary then
			muzzleFlash = ensureMuzzleFlashAttachment(gun, primary)
		end
		viewModel = gun
	else
		local model = Instance.new("Model")
		model.Name = "ViewmodelGun"
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Size = Vector3.new(0.14, 0.2, 0.78)
		body.Material = Enum.Material.Metal
		body.Color = Color3.fromRGB(52, 55, 60)
		body.CanCollide = false
		body.Massless = true
		body.Anchored = true
		local att = Instance.new("Attachment")
		att.Name = "Muzzle"
		att.Position = Vector3.new(0, 0.07, -0.4)
		att.Parent = body
		local pe = Instance.new("ParticleEmitter")
		pe.Enabled = false
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(0.03, 0.07)
		pe.Speed = NumberRange.new(10, 24)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 230, 170))
		pe.LightEmission = 1
		pe.Parent = att
		muzzleFlash = pe
		body.Parent = model
		model.PrimaryPart = body
		model.Parent = camera
		viewModel = model
	end

	local flash = tryCloneViewmodel("Flashlight")
	if flash then
		flash.Name = "FlashlightLeftHand"
		flash.Parent = camera
		tryScaleViewmodel(flash, VIEWMODEL_FLASH_SCALE)
		flashlightViewModel = flash
	else
		buildFlashlightHandModel(camera)
	end
end

local function destroyForwardLight()
	if forwardLightPart then
		forwardLightPart:Destroy()
		forwardLightPart = nil
	end
	if forwardLightFolder then
		forwardLightFolder:Destroy()
		forwardLightFolder = nil
	end
	-- Дубликаты папки после респауна / потери ссылки
	local suffix = "RunnerClientLights_" .. tostring(player.UserId)
	for _, ch in workspace:GetChildren() do
		if ch:IsA("Folder") and ch.Name == suffix then
			ch:Destroy()
		end
	end
end

local function ensureForwardLight(): BasePart
	if forwardLightPart and forwardLightPart.Parent then
		return forwardLightPart
	end
	if forwardLightPart then
		forwardLightPart:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "RunnerClientLights_" .. tostring(player.UserId)
	folder.Parent = workspace
	forwardLightFolder = folder
	local p = Instance.new("Part")
	p.Name = "ForwardSpotAnchor"
	p.Size = Vector3.new(0.15, 0.15, 0.15)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Anchored = true
	p.Parent = folder
	local spot = Instance.new("SpotLight")
	spot.Name = "PathSpot"
	spot.Brightness = 48
	spot.Range = 340
	spot.Angle = 30
	-- Back светит назад от игрока; нужен Front (+Z части = вперёд по LookVector)
	spot.Face = Enum.NormalId.Front
	spot.Color = Color3.fromRGB(255, 252, 245)
	spot.Shadows = true
	spot.Enabled = true
	spot.Parent = p
	local nearFill = Instance.new("PointLight")
	nearFill.Name = "PathNearFill"
	nearFill.Brightness = 1.4
	nearFill.Range = 22
	nearFill.Color = Color3.fromRGB(255, 240, 215)
	nearFill.Parent = p
	forwardLightPart = p
	return p
end

local function refreshDistanceLabel()
	local m = player:GetAttribute("RunMeters")
	if typeof(m) == "number" then
		distanceLabel.Text = tostring(m) .. " м"
	end
end

-- HUD по фактической позиции HRP (не ждём реплику атрибута с сервера)
local function refreshWeaponHud()
	local mag = player:GetAttribute("AmmoMag")
	local res = player:GetAttribute("AmmoReserve")
	local n = player:GetAttribute("WeaponName")
	local idx = player:GetAttribute("WeaponIndex")
	local rel = player:GetAttribute("Reloading")
	if typeof(n) == "string" then
		local line1 = string.format(
			"%s\n%d / %s",
			n,
			typeof(mag) == "number" and mag or 0,
			typeof(res) == "number" and tostring(res) or "—"
		)
		if typeof(rel) == "boolean" and rel then
			ammoLabel.Text = line1 .. "\nПЕРЕЗАРЯДКА…"
		else
			ammoLabel.Text = line1
		end
	end
	if typeof(idx) == "number" then
		local icons = { "🔫", "🔫", "🎯" }
		weaponIcon.Text = icons[math.clamp(idx, 1, 3)] or "🔫"
	end
end

player:GetAttributeChangedSignal("RunMeters"):Connect(refreshDistanceLabel)
player:GetAttributeChangedSignal("AmmoMag"):Connect(refreshWeaponHud)
player:GetAttributeChangedSignal("AmmoReserve"):Connect(refreshWeaponHud)
player:GetAttributeChangedSignal("WeaponName"):Connect(refreshWeaponHud)
player:GetAttributeChangedSignal("WeaponIndex"):Connect(refreshWeaponHud)
player:GetAttributeChangedSignal("Reloading"):Connect(refreshWeaponHud)

local function stopRunAnim()
	if runTrack then
		runTrack:Stop(0.15)
		runTrack = nil
	end
end

local function startRunAnim(character: Model)
	stopRunAnim()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local id = GameConfig.AnimRunR15
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		id = GameConfig.AnimRunR6
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not ok or not track then
		return
	end
	track.Priority = Enum.AnimationPriority.Movement
	track.Looped = true
	track:Play(0.2, 1, 1.05)
	runTrack = track
end

local function isLandscape(cam: Camera): boolean
	local s = cam.ViewportSize
	if s.Y < 1 then
		return true
	end
	-- Истинный альбом: ширина не меньше высоты (иначе узкое окно Studio ошибочно блокировало геймплей)
	return s.X >= s.Y
end

local function isOverGui(pos: Vector2): boolean
	local at = GuiService:GetGuiObjectsAtPosition(pos.X, pos.Y)
	for _, o in at do
		if o:IsDescendantOf(gui) then
			if o:IsA("GuiButton") then
				return true
			end
			if o == weaponPanel or o:IsDescendantOf(weaponPanel) then
				return true
			end
			if o == distanceLabel then
				return true
			end
			if o:IsDescendantOf(infoFrame) then
				return true
			end
		end
	end
	return false
end

local function raycastGroundY(x: number, z: number, hintY: number, hrp: BasePart, char: Model): number
	local origin = Vector3.new(x, hintY + 18, z)
	local dir = Vector3.new(0, -600, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local r = workspace:Raycast(origin, dir, params)
	if not r then
		origin = Vector3.new(x, 420, z)
		r = workspace:Raycast(origin, dir, params)
	end
	if r then
		return r.Position.Y + hrp.Size.Y * 0.5 + 0.12
	end
	return hintY
end

local function runnerGroundY(hrp: BasePart): number?
	local ground = workspace:FindFirstChild("RunnerGround")
	if ground and ground:IsA("BasePart") then
		return ground.Position.Y + ground.Size.Y * 0.5 + hrp.Size.Y * 0.5 + 0.12
	end
	return nil
end

local function canFire(): boolean
	local rel = player:GetAttribute("Reloading")
	if typeof(rel) == "boolean" and rel then
		return false
	end
	local mag = player:GetAttribute("AmmoMag")
	return typeof(mag) == "number" and mag > 0
end

local function playFireSound()
	local id = FPSConfig.FireSoundId
	if typeof(id) ~= "string" or id == "" then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "RunnerGunshotLocal"
	s.SoundId = id
	s.Volume = 0.72
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMaxDistance = 180
	s.Parent = cam
	pcall(function()
		ContentProvider:PreloadAsync({ s })
	end)
	local deadline = os.clock() + 5
	while not s.IsLoaded and os.clock() < deadline do
		task.wait(0.04)
	end
	if s.IsLoaded then
		s:Play()
	else
		s.SoundId = "rbxassetid://5809254598"
		local d2 = os.clock() + 4
		while not s.IsLoaded and os.clock() < d2 do
			task.wait(0.04)
		end
		if s.IsLoaded then
			s:Play()
		end
	end
	Debris:AddItem(s, 4)
end

local function tryFire(origin: Vector3, dir: Vector3)
	if not canFire() then
		return
	end
	fireEvent:FireServer(origin, dir)
	shakeTime = FPSConfig.CameraShakeShoot
	playFireSound()
	if muzzleFlash then
		muzzleFlash:Emit(10)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	-- Касания экрана для стрейфа обрабатываем в TouchStarted (иначе processed часто true и стрейф не включается)
	if processed and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		return
	end
	if input.KeyCode == Enum.KeyCode.R then
		reloadEvent:FireServer()
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		grenadeEvent:FireServer()
		return
	end
	if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.E then
		switchEvent:FireServer(1)
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local pos = UserInputService:GetMouseLocation()
		if not isOverGui(pos) and isLandscape(workspace.CurrentCamera :: Camera) then
			local cam = workspace.CurrentCamera
			if cam then
				tryFire(cam.CFrame.Position, cam.CFrame.LookVector)
			end
		end
	end
end)

-- Тап по экрану при «Game Over» — рестарт (стрейф через стик → Humanoid.MoveDirection)
UserInputService.TouchStarted:Connect(function(_touch: InputObject, _gameProcessed: boolean)
	local cam = workspace.CurrentCamera
	if not cam or not isLandscape(cam) then
		return
	end
	if gameOverFrame.Visible then
		restartEvent:FireServer()
		gameOverFrame.Visible = false
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local cam = workspace.CurrentCamera
		if cam and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			yaw -= input.Delta.X * lookSensX * 0.6
			pitch = math.clamp(pitch - input.Delta.Y * lookSensY * 0.6, FPSConfig.MinPitch, FPSConfig.MaxPitch)
		end
	end
end)

shootBtn.MouseButton1Click:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam or not isLandscape(cam) then
		return
	end
	tryFire(cam.CFrame.Position, cam.CFrame.LookVector)
end)

reloadBtn.MouseButton1Click:Connect(function()
	reloadEvent:FireServer()
end)

grenadeBtn.MouseButton1Click:Connect(function()
	grenadeEvent:FireServer()
end)

switchBtn.MouseButton1Click:Connect(function()
	switchEvent:FireServer(1)
end)

local function refreshInfoPanel()
	local desc = ReplicatedStorage:FindFirstChild("GameDescription")
	if desc and desc:IsA("StringValue") then
		infoText.Text = desc.Value
	end
	local ok, rows = pcall(function()
		return getLeaderboardFn:InvokeServer()
	end)
	if ok and typeof(rows) == "table" then
		local lines = {}
		for _, row in rows do
			if typeof(row) == "table" then
				local name = (row :: any).name or "?"
				local score = (row :: any).score or 0
				local rank = (row :: any).rank or 0
				table.insert(lines, string.format("%d. %s — %d м", rank, name, score))
			end
		end
		lbList.Text = if #lines > 0 then table.concat(lines, "\n") else "Пока нет записей."
	else
		lbList.Text = "Не удалось загрузить таблицу."
	end
end

infoBtn.MouseButton1Click:Connect(function()
	infoFrame.Visible = not infoFrame.Visible
	if infoFrame.Visible then
		refreshInfoPanel()
	end
end)

infoClose.MouseButton1Click:Connect(function()
	infoFrame.Visible = false
end)

local function fillDeathLeaderboard()
	local ok, rows = pcall(function()
		return getLeaderboardFn:InvokeServer()
	end)
	if ok and typeof(rows) == "table" then
		local lines = {}
		for _, row in rows do
			if typeof(row) == "table" then
				local name = (row :: any).name or "?"
				local score = (row :: any).score or 0
				local rank = (row :: any).rank or 0
				table.insert(lines, string.format("%d. %s — %d м", rank, name, score))
			end
		end
		lbDeath.Text = "Топ-10:\n" .. (if #lines > 0 then table.concat(lines, "\n") else "Нет данных.")
	else
		lbDeath.Text = "Топ-10: не удалось загрузить."
	end
end

local function hookCharacter(character: Model)
	-- Чистый слой вьюмоделей и луча (иначе после респауна остаются дубликаты света)
	destroyForwardLight()
	destroyViewModel()
	hideLocalBody(character)
	targetStrafe = 0
	smoothStrafe = 0
	local hrp0 = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp0 then
		strafeEvent:FireServer(0, hrp0.Position)
	end
	distanceLabel.Text = "0 м"
	yaw = 0
	pitch = 0
	startRunAnim(character)
	refreshDistanceLabel()
	refreshWeaponHud()
	local hum = character:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		stopRunAnim()
		destroyForwardLight()
		destroyViewModel()
	end)
	-- Догоняем вьюмодели без ожидания «альбома» — иначе viewport в первые секунды даёт портрет и оружие не собирается.
	task.defer(function()
		for _ = 1, 120 do
			if not character.Parent then
				break
			end
			local cam = workspace.CurrentCamera
			local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum2 = character:FindFirstChildOfClass("Humanoid")
			if cam and hrp and hum2 and hum2.Health > 0 then
				if viewModel == nil then
					buildViewModel(cam)
				elseif not flashlightViewModel then
					buildFlashlightHandModel(cam)
				end
				break
			end
			task.wait()
		end
	end)
end

player.CharacterRemoving:Connect(function()
	destroyForwardLight()
	destroyViewModel()
end)

player.CharacterAdded:Connect(function(character)
	task.defer(function()
		hookCharacter(character)
	end)
end)

if player.Character then
	task.defer(function()
		hookCharacter(player.Character)
	end)
end

local function applyCamera()
	local cam = workspace.CurrentCamera
	local char = player.Character
	if not cam or not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	local landscape = isLandscape(cam)
	rotateOverlay.Visible = not landscape
	-- Камера всегда следует за бегом (сервер двигает HRP); в портрете только блокируем ввод оверлеем
	cam.CameraType = Enum.CameraType.Scriptable
	local bob = math.sin(swayT * 12) * FPSConfig.WeaponBobAmp * math.abs(smoothStrafe)
	local sway = math.sin(swayT * 2.2) * FPSConfig.WeaponSwayAmp
	local shake = Vector3.new(
		(math.random() - 0.5) * 2 * shakeTime,
		(math.random() - 0.5) * 2 * shakeTime,
		(math.random() - 0.5) * 2 * shakeTime
	)
	local base = hrp.Position + Vector3.new(0, EYE_Y, 0)
	local cf = CFrame.new(base + shake) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	cam.CFrame = cf
	cam.FieldOfView = 78

	-- Собираем вьюмодели сразу (не ждём стабильного альбома — иначе пустой экран первые секунды)
	if viewModel == nil then
		buildViewModel(cam)
	elseif not flashlightViewModel then
		buildFlashlightHandModel(cam)
	end

	if landscape then
		local bobcf = CFrame.new(0, bob + sway * 0.5, 0) * CFrame.Angles(sway * 2, sway * 3, sway)
		if viewModel and viewModel.PrimaryPart then
			viewModel.Parent = cam
			viewModel:PivotTo(cf * VIEWMODEL_GUN_OFFSET * viewmodelGunExtraRotation * bobcf)
		end
		if flashlightViewModel and flashlightViewModel.PrimaryPart then
			flashlightViewModel.Parent = cam
			flashlightViewModel:PivotTo(cf * VIEWMODEL_FLASH_OFFSET * bobcf)
		end
		-- Свет из Workspace: та же ориентация, что у камеры, позиция у левой руки (смещение вперёд по взгляду)
		local lp = ensureForwardLight()
		lp.CFrame = cf * FORWARD_LIGHT_LOCAL
	else
		if viewModel then
			viewModel.Parent = nil
		end
		if flashlightViewModel then
			flashlightViewModel.Parent = nil
		end
		destroyForwardLight()
	end
end

RunService:BindToRenderStep(CAMERA_BIND, Enum.RenderPriority.Camera.Value + 2, applyCamera)

local function updateRunnerMovement(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or not isLandscape(cam) then
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not hum or hum.Health <= 0 or not char then
		return
	end

	local pos = hrp.Position
	local s = smoothStrafe
	local newX = pos.X + s * FPSConfig.StrafeSpeed * dt
	local newZ = pos.Z - FPSConfig.RunSpeed * dt
	local fixedY = runnerGroundY(hrp)
	local newY = fixedY or raycastGroundY(newX, newZ, pos.Y, hrp, char)
	hrp.CFrame = CFrame.new(newX, newY, newZ)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
end

RunService:BindToRenderStep(MOVEMENT_BIND, Enum.RenderPriority.Camera.Value - 1, updateRunnerMovement)

RunService.RenderStepped:Connect(function(dt)
	shakeTime = math.max(0, shakeTime - dt * 14)

	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	if not isLandscape(cam) then
		targetStrafe = 0
		smoothStrafe = 0
		local ch = player.Character
		local h = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if h then
			strafeEvent:FireServer(0, h.Position)
		end
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- Стрейф: стандартный ввод (стик / WASD) → Humanoid.MoveDirection.X; позицию всё равно задаёт updateRunnerMovement
	local mdX = 0
	if hum then
		mdX = math.clamp(hum.MoveDirection.X, -1, 1)
	end
	targetStrafe = math.clamp(mdX, -1, 1)
	local moving = targetStrafe ~= 0
	if moving then
		swayT += dt * (8 + math.abs(smoothStrafe) * 4)
	else
		swayT += dt * 2
	end

	smoothStrafe += (targetStrafe - smoothStrafe) * math.min(1, FPSConfig.StrafeSmoothing * dt)
	if hrp then
		strafeEvent:FireServer(smoothStrafe, hrp.Position)
	else
		strafeEvent:FireServer(smoothStrafe)
	end

	if runTrack and runTrack.IsPlaying and hum and hum.Health > 0 then
		local baseRun = 1.08
		runTrack:AdjustSpeed(baseRun + math.abs(smoothStrafe) * 0.06)
	end

	if hum and hum.Health <= 0 then
		if not gameOverFrame.Visible then
			fillDeathLeaderboard()
			gameOverFrame.BackgroundTransparency = 1
			gameOverFrame.Visible = true
			TweenService:Create(gameOverFrame, TweenInfo.new(0.35), { BackgroundTransparency = 0.45 }):Play()
		end
	else
		gameOverFrame.Visible = false
	end
end)

refreshDistanceLabel()
refreshWeaponHud()
