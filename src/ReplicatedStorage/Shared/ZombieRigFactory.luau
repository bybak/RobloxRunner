local ZombieRigFactory = {}

export type ZombieState = "idle" | "walk" | "attack"

type ZombieVariant = {
	id: string,
	rootColor: Color3,
	rootMaterial: Enum.Material,
	skinColor: Color3,
	headScale: number,
	bodyScale: number,
	armScale: number,
	legScale: number,
	neckTilt: number,
	shoulderSpread: number,
	gaitSpeed: number,
	humpColor: Color3?,
	maskColor: Color3?,
	helmetColor: Color3?,
}

local VARIANTS: { ZombieVariant } = {
	{
		id = "walker",
		rootColor = Color3.fromRGB(92, 84, 78),
		rootMaterial = Enum.Material.Fabric,
		skinColor = Color3.fromRGB(118, 138, 96),
		headScale = 1.0,
		bodyScale = 1.0,
		armScale = 1.0,
		legScale = 1.0,
		neckTilt = 0.08,
		shoulderSpread = 1.0,
		gaitSpeed = 1.0,
	},
	{
		id = "bruiser",
		rootColor = Color3.fromRGB(76, 68, 62),
		rootMaterial = Enum.Material.Fabric,
		skinColor = Color3.fromRGB(102, 124, 90),
		headScale = 0.95,
		bodyScale = 1.25,
		armScale = 1.18,
		legScale = 1.06,
		neckTilt = 0.14,
		shoulderSpread = 1.18,
		gaitSpeed = 0.8,
		humpColor = Color3.fromRGB(86, 52, 46),
	},
	{
		id = "runner",
		rootColor = Color3.fromRGB(62, 58, 56),
		rootMaterial = Enum.Material.Fabric,
		skinColor = Color3.fromRGB(132, 148, 104),
		headScale = 0.92,
		bodyScale = 0.88,
		armScale = 0.95,
		legScale = 1.12,
		neckTilt = -0.02,
		shoulderSpread = 0.92,
		gaitSpeed = 1.35,
		maskColor = Color3.fromRGB(188, 186, 176),
	},
	{
		id = "hazmat",
		rootColor = Color3.fromRGB(138, 128, 62),
		rootMaterial = Enum.Material.SmoothPlastic,
		skinColor = Color3.fromRGB(108, 124, 96),
		headScale = 1.0,
		bodyScale = 1.04,
		armScale = 1.0,
		legScale = 1.0,
		neckTilt = 0.05,
		shoulderSpread = 1.05,
		gaitSpeed = 0.92,
		maskColor = Color3.fromRGB(62, 66, 74),
		helmetColor = Color3.fromRGB(210, 194, 120),
	},
	{
		id = "corpse",
		rootColor = Color3.fromRGB(70, 52, 56),
		rootMaterial = Enum.Material.Fabric,
		skinColor = Color3.fromRGB(142, 128, 108),
		headScale = 1.08,
		bodyScale = 0.96,
		armScale = 1.04,
		legScale = 0.98,
		neckTilt = 0.22,
		shoulderSpread = 1.0,
		gaitSpeed = 0.9,
		humpColor = Color3.fromRGB(72, 34, 44),
	},
}

local VARIANT_IDS: { string } = {}
for _, variant in VARIANTS do
	table.insert(VARIANT_IDS, variant.id)
end

local function findVariant(variantId: string?): ZombieVariant
	if variantId then
		for _, variant in VARIANTS do
			if variant.id == variantId then
				return variant
			end
		end
	end
	return VARIANTS[1]
end

local function makePart(name: string, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = material
	part.Color = color
	part.Massless = true
	return part
end

local function makeMotor(name: string, part0: BasePart, part1: BasePart, parent: Instance): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.Parent = parent
	return motor
end

local function ensureWeld(model: Model, name: string, part0: BasePart, part1: BasePart)
	local existing = model:FindFirstChild(name)
	if existing and existing:IsA("WeldConstraint") then
		existing.Part0 = part0
		existing.Part1 = part1
		return existing
	end
	local weld = Instance.new("WeldConstraint")
	weld.Name = name
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = model
	return weld
end

local function ensurePart(model: Model, name: string, color: Color3, material: Enum.Material): Part
	local existing = model:FindFirstChild(name)
	if existing and existing:IsA("Part") then
		existing.Color = color
		existing.Material = material
		return existing
	end
	local part = makePart(name, color, material)
	part.Parent = model
	return part
end

local function ensureMotor(model: Model, name: string, part0: BasePart, part1: BasePart): Motor6D
	local existing = model:FindFirstChild(name)
	if existing and existing:IsA("Motor6D") then
		existing.Part0 = part0
		existing.Part1 = part1
		return existing
	end
	return makeMotor(name, part0, part1, model)
end

local function setAccessoryVisible(part: BasePart, color: Color3?, size: Vector3, cf: CFrame)
	if color then
		part.Transparency = 0
		part.Size = size
		part.Color = color
		part.CFrame = cf
	else
		part.Transparency = 1
	end
end

function ZombieRigFactory.getVariantIds(): { string }
	return table.clone(VARIANT_IDS)
end

function ZombieRigFactory.pickVariantId(rng: Random): string
	return VARIANT_IDS[rng:NextInteger(1, #VARIANT_IDS)]
end

function ZombieRigFactory.getRoot(model: Model): BasePart?
	local root = model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	local hitbox = model:FindFirstChild("ZombieHit")
	if hitbox and hitbox:IsA("BasePart") then
		return hitbox
	end
	return nil
end

function ZombieRigFactory.create(variantId: string?): Model
	local variant = findVariant(variantId)

	local model = Instance.new("Model")
	model.Name = "ZombieModel"
	model:SetAttribute("VariantId", variant.id)
	model:SetAttribute("AnimPhaseOffset", math.random())
	model:SetAttribute("ZombieState", "idle")

	local humanoid = Instance.new("Humanoid")
	humanoid.Name = "Humanoid"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	local root = makePart("ZombieHit", variant.rootColor, variant.rootMaterial)
	root.Anchored = true
	root.CanCollide = true
	root.CanTouch = true
	root.CanQuery = true
	root.Parent = model
	model.PrimaryPart = root

	local head = ensurePart(model, "HeadVisual", variant.skinColor, Enum.Material.SmoothPlastic)
	head.Shape = Enum.PartType.Ball
	local leftArm = ensurePart(model, "LeftArm", variant.skinColor, Enum.Material.SmoothPlastic)
	local rightArm = ensurePart(model, "RightArm", variant.skinColor, Enum.Material.SmoothPlastic)
	local leftLeg = ensurePart(model, "LeftLeg", variant.rootColor, Enum.Material.Fabric)
	local rightLeg = ensurePart(model, "RightLeg", variant.rootColor, Enum.Material.Fabric)
	local hump = ensurePart(model, "BackHump", variant.humpColor or Color3.fromRGB(70, 50, 42), Enum.Material.SmoothPlastic)
	local mask = ensurePart(model, "FaceMask", variant.maskColor or Color3.fromRGB(60, 60, 60), Enum.Material.SmoothPlastic)
	local helmet = ensurePart(model, "Helmet", variant.helmetColor or Color3.fromRGB(92, 92, 92), Enum.Material.Metal)

	local neck = ensureMotor(model, "Neck", root, head)
	local leftShoulder = ensureMotor(model, "LeftShoulder", root, leftArm)
	local rightShoulder = ensureMotor(model, "RightShoulder", root, rightArm)
	local leftHip = ensureMotor(model, "LeftHip", root, leftLeg)
	local rightHip = ensureMotor(model, "RightHip", root, rightLeg)
	ensureWeld(model, "BackHumpWeld", root, hump)
	ensureWeld(model, "FaceMaskWeld", head, mask)
	ensureWeld(model, "HelmetWeld", head, helmet)

	ZombieRigFactory.applyVariant(model, variant.id)

	neck.Transform = CFrame.identity
	leftShoulder.Transform = CFrame.identity
	rightShoulder.Transform = CFrame.identity
	leftHip.Transform = CFrame.identity
	rightHip.Transform = CFrame.identity

	local rootCf = root.CFrame
	setAccessoryVisible(
		hump,
		variant.humpColor,
		Vector3.new(root.Size.X * 0.85, root.Size.Y * 0.65, root.Size.Z * 0.35),
		rootCf * CFrame.new(0, root.Size.Y * 0.08, root.Size.Z * 0.58)
	)
	setAccessoryVisible(
		mask,
		variant.maskColor,
		Vector3.new(head.Size.X * 0.78, head.Size.Y * 0.46, head.Size.Z * 0.24),
		head.CFrame * CFrame.new(0, 0, -head.Size.Z * 0.46)
	)
	setAccessoryVisible(
		helmet,
		variant.helmetColor,
		Vector3.new(head.Size.X * 1.08, head.Size.Y * 0.42, head.Size.Z * 1.08),
		head.CFrame * CFrame.new(0, head.Size.Y * 0.42, 0)
	)

	return model
end

function ZombieRigFactory.applyVariant(model: Model, variantId: string)
	local variant = findVariant(variantId)
	model:SetAttribute("VariantId", variant.id)

	local root = ZombieRigFactory.getRoot(model)
	if not root then
		return
	end

	local head = model:FindFirstChild("HeadVisual") :: BasePart
	local leftArm = model:FindFirstChild("LeftArm") :: BasePart
	local rightArm = model:FindFirstChild("RightArm") :: BasePart
	local leftLeg = model:FindFirstChild("LeftLeg") :: BasePart
	local rightLeg = model:FindFirstChild("RightLeg") :: BasePart
	local hump = model:FindFirstChild("BackHump") :: BasePart
	local mask = model:FindFirstChild("FaceMask") :: BasePart
	local helmet = model:FindFirstChild("Helmet") :: BasePart

	root.Size = Vector3.new(1.5 * variant.bodyScale, 2.25 * variant.bodyScale, 0.9 * variant.bodyScale)
	root.Color = variant.rootColor
	root.Material = variant.rootMaterial

	head.Size = Vector3.new(1.05, 1.05, 1.05) * variant.headScale
	head.Color = variant.skinColor

	local armSize = Vector3.new(0.48, 1.52, 0.48) * variant.armScale
	leftArm.Size = armSize
	rightArm.Size = armSize
	leftArm.Color = variant.skinColor
	rightArm.Color = variant.skinColor

	local legSize = Vector3.new(0.58, 1.62, 0.58) * variant.legScale
	leftLeg.Size = legSize
	rightLeg.Size = legSize
	leftLeg.Color = variant.rootColor
	rightLeg.Color = variant.rootColor

	local neck = model:FindFirstChild("Neck") :: Motor6D
	local leftShoulder = model:FindFirstChild("LeftShoulder") :: Motor6D
	local rightShoulder = model:FindFirstChild("RightShoulder") :: Motor6D
	local leftHip = model:FindFirstChild("LeftHip") :: Motor6D
	local rightHip = model:FindFirstChild("RightHip") :: Motor6D

	neck.C0 = CFrame.new(0, root.Size.Y * 0.5 + head.Size.Y * 0.28, 0)
	leftShoulder.C0 = CFrame.new(-(root.Size.X * 0.56 + leftArm.Size.X * 0.5) * variant.shoulderSpread, root.Size.Y * 0.22, 0)
	rightShoulder.C0 = CFrame.new((root.Size.X * 0.56 + rightArm.Size.X * 0.5) * variant.shoulderSpread, root.Size.Y * 0.22, 0)
	leftHip.C0 = CFrame.new(-root.Size.X * 0.2, -(root.Size.Y * 0.5 + leftLeg.Size.Y * 0.48), 0)
	rightHip.C0 = CFrame.new(root.Size.X * 0.2, -(root.Size.Y * 0.5 + rightLeg.Size.Y * 0.48), 0)

	local rootCf = root.CFrame
	setAccessoryVisible(
		hump,
		variant.humpColor,
		Vector3.new(root.Size.X * 0.85, root.Size.Y * 0.65, root.Size.Z * 0.35),
		rootCf * CFrame.new(0, root.Size.Y * 0.08, root.Size.Z * 0.58)
	)
	setAccessoryVisible(
		mask,
		variant.maskColor,
		Vector3.new(head.Size.X * 0.78, head.Size.Y * 0.46, head.Size.Z * 0.24),
		head.CFrame * CFrame.new(0, 0, -head.Size.Z * 0.46)
	)
	setAccessoryVisible(
		helmet,
		variant.helmetColor,
		Vector3.new(head.Size.X * 1.08, head.Size.Y * 0.42, head.Size.Z * 1.08),
		head.CFrame * CFrame.new(0, head.Size.Y * 0.42, 0)
	)
end

function ZombieRigFactory.updatePose(model: Model, state: ZombieState, now: number)
	local variant = findVariant(model:GetAttribute("VariantId"))
	local neck = model:FindFirstChild("Neck")
	local leftShoulder = model:FindFirstChild("LeftShoulder")
	local rightShoulder = model:FindFirstChild("RightShoulder")
	local leftHip = model:FindFirstChild("LeftHip")
	local rightHip = model:FindFirstChild("RightHip")
	if not neck or not leftShoulder or not rightShoulder or not leftHip or not rightHip then
		return
	end

	local phaseOffset = model:GetAttribute("AnimPhaseOffset") or 0
	local phase = now * (4.8 + variant.gaitSpeed * 2.2) + phaseOffset * math.pi * 2

	local armSwing = 0
	local legSwing = 0
	local bodyLean = 0
	local neckSwing = variant.neckTilt

	if state == "walk" then
		armSwing = math.sin(phase) * 0.7
		legSwing = math.sin(phase) * 0.55
		bodyLean = 0.08
		neckSwing = neckSwing + math.sin(phase * 0.5) * 0.04
	elseif state == "attack" then
		armSwing = -1.0 + math.sin(phase * 1.7) * 0.24
		legSwing = math.sin(phase * 1.3) * 0.14
		bodyLean = 0.24
		neckSwing = neckSwing + 0.12
	else
		armSwing = math.sin(phase * 0.5) * 0.08
		legSwing = math.sin(phase * 0.5) * 0.04
		bodyLean = 0.02
		neckSwing = neckSwing + math.sin(phase * 0.4) * 0.03
	end

	(neck :: Motor6D).Transform = CFrame.Angles(neckSwing, 0, 0);
	(leftShoulder :: Motor6D).Transform = CFrame.Angles(armSwing + bodyLean, 0, 0);
	(rightShoulder :: Motor6D).Transform = CFrame.Angles(-armSwing + bodyLean, 0, 0);
	(leftHip :: Motor6D).Transform = CFrame.Angles(-legSwing, 0, 0);
	(rightHip :: Motor6D).Transform = CFrame.Angles(legSwing, 0, 0);

	model:SetAttribute("ZombieState", state)
end

return ZombieRigFactory
