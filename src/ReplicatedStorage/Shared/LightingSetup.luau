-- Применение атмосферы: Future, туман, Atmosphere, пост-эффекты
local Lighting = game:GetService("Lighting")

local function ensureChild(className: string): Instance
	local c = Lighting:FindFirstChildOfClass(className)
	if not c then
		c = Instance.new(className)
		c.Parent = Lighting
	end
	return c
end

local M = {}

function M.Apply()
	Lighting.Technology = Enum.Technology.Future
	Lighting.GlobalShadows = true
	Lighting.ClockTime = 3.2
	Lighting.Brightness = 0.55
	Lighting.Ambient = Color3.fromRGB(28, 34, 32)
	Lighting.OutdoorAmbient = Color3.fromRGB(22, 28, 26)
	Lighting.FogColor = Color3.fromRGB(72, 82, 74)
	Lighting.FogStart = 14
	Lighting.FogEnd = 100
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.35
	Lighting.ColorShift_Top = Color3.fromRGB(45, 52, 48)
	Lighting.ColorShift_Bottom = Color3.fromRGB(12, 14, 16)

	local atm = ensureChild("Atmosphere") :: Atmosphere
	atm.Density = 0.52
	atm.Offset = 0.12
	atm.Color = Color3.fromRGB(110, 125, 115)
	atm.Decay = Color3.fromRGB(55, 65, 85)
	atm.Haze = 1.2
	atm.Glare = 0.08

	local cc = ensureChild("ColorCorrectionEffect") :: ColorCorrectionEffect
	cc.TintColor = Color3.fromRGB(235, 248, 238)
	cc.Saturation = -0.18
	cc.Contrast = 0.12
	cc.Brightness = -0.03

	local dof = ensureChild("DepthOfFieldEffect") :: DepthOfFieldEffect
	dof.FarIntensity = 0.35
	dof.NearIntensity = 0
	dof.FocusDistance = 28
	dof.InFocusRadius = 18

	local bloom = ensureChild("BloomEffect") :: BloomEffect
	bloom.Intensity = 0.35
	bloom.Size = 12
	bloom.Threshold = 1.8

	local sun = ensureChild("SunRaysEffect") :: SunRaysEffect
	sun.Intensity = 0.04
	sun.Spread = 0.9
end

return M
