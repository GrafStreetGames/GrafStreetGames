--!strict
-- The city's light and weather in play, by the camera's height (Config/CityLight). Cosmetic and client only.
-- Only where the game's city is: the example scene keeps its own light.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))
local Profile = require("./Profile")

Workspace:WaitForChild("City", math.huge)

Lighting.ClockTime = Config.sun.clock
Lighting.GeographicLatitude = Config.sun.latitude

local rule = Config.blend
local w, written = -1, -1
local last = Vector3.zero

RunService.PreRender:Connect(function(step: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	debug.profilebegin("CityLight")
	local eye = camera.CFrame.Position
	local target = Profile.blend(eye.Y)
	w = if w < 0
		then target
		else CityLightMath.ease(w, target, step, rule.seconds, (eye - last).Magnitude, rule.jump)
	last = eye
	-- The ends are written exactly: the ease only comes close to them.
	if math.abs(w - written) > rule.least or (written ~= w and math.abs(w - target) < rule.least) then
		written = w
		Profile.write(w)
	end
	debug.profileend()
end)
