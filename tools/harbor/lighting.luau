-- Port Saltmarrow lighting: low golden sun after the storm. Safe to rerun on its own:
--   node tools/harbor/build.mjs lighting
-- (Technology + Use2022Materials need the command bar; see CLAUDE.md)
local Lighting = game:GetService("Lighting")
local Terrain = workspace.Terrain

Lighting.ClockTime = 16.6 -- late afternoon: sun high enough for crisp, readable shadows
Lighting.GeographicLatitude = 38
Lighting.Brightness = 3
Lighting.GlobalShadows = true
Lighting.Ambient = Color3.fromRGB(46, 46, 54) -- low fill so sun shadows read
Lighting.OutdoorAmbient = Color3.fromRGB(88, 86, 96)
Lighting.ColorShift_Top = Color3.fromRGB(255, 190, 140)
Lighting.EnvironmentDiffuseScale = 0.45
Lighting.ShadowSoftness = 0.12
Lighting.EnvironmentSpecularScale = 0.7
Lighting.ExposureCompensation = 0.3
Lighting.FogEnd = 100000

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmosphere.Density = 0.28
atmosphere.Offset = 0.2
atmosphere.Color = Color3.fromRGB(190, 180, 172)
atmosphere.Decay = Color3.fromRGB(120, 104, 110)
atmosphere.Glare = 0.2
atmosphere.Haze = 1.4
atmosphere.Parent = Lighting

local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
cc.Saturation = -0.05
cc.Contrast = 0.1
cc.Brightness = 0.02
cc.TintColor = Color3.fromRGB(255, 246, 236)
cc.Parent = Lighting

local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
bloom.Intensity = 0.45
bloom.Size = 22
bloom.Threshold = 1.8
bloom.Parent = Lighting
local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
if sunRays then
	sunRays.Intensity = 0.08
end
local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if dof then
	dof.Enabled = false
end

local clouds = Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
clouds.Cover = 0.55
clouds.Density = 0.6
clouds.Color = Color3.fromRGB(190, 176, 170)
clouds.Parent = Terrain
print("lighting set")
