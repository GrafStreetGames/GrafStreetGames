--!strict
-- The city's light and weather in play, by the camera's height (Config/CityLight). Cosmetic and client only.
-- Only where the game's city is: the example scene keeps its own light.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Air = require("./Air")
local CityLightMath = require(Shared:WaitForChild("CityLightMath"))
local Config = require(Shared:WaitForChild("Config"):WaitForChild("CityLight"))
local LampShadows = require("./LampShadows")
local Lamps = require("./Lamps")
local Profile = require("./Profile")
local Rain = require("./Rain")
local Spill = require("./Spill")

local city = Workspace:WaitForChild("City", math.huge) :: Instance
local Settings = UserSettings():GetService("UserGameSettings")

local folder = Instance.new("Folder")
folder.Name = "CityLightLocal"
folder.Parent = Workspace

-- Before CityMotion remembers the lamps' strength, where it can be.
Lamps.start(city)
LampShadows.start(city)
Rain.start(folder)
Air.start(folder)
Spill.start(city, folder)

Lighting.ClockTime = Config.sun.clock
Lighting.GeographicLatitude = Config.sun.latitude

local rule = Config.blend
local w, written = -1, -1
local last = Vector3.zero

-- Average script time of a frame in milliseconds, written on the script once a second, to be read while testing.
local spent, frames, since = 0, 0, os.clock()

-- After the portals (Camera + 3), which may draw this frame from the other side of an opening. PreRender comes before
-- all bound steps, so from there the first frames past a portal had the light of the side just left.
RunService:BindToRenderStep("CityLight", Enum.RenderPriority.Camera.Value + 4, function(step: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	debug.profilebegin("CityLight")
	local before = os.clock()
	local eye = camera.CFrame.Position
	local target = Profile.blend(eye.Y)
	local moved = (eye - last).Magnitude
	local jumped = moved > rule.jump
	w = if w < 0 then target else CityLightMath.ease(w, target, step, rule.seconds, moved, rule.jump)
	last = eye
	-- The ends are written exactly: the ease only comes close to them.
	if math.abs(w - written) > rule.least or (written ~= w and math.abs(w - target) < rule.least) then
		written = w
		Profile.write(w)
	end
	local tier = CityLightMath.tier(Settings.SavedQualityLevel.Value)
	local calm = GuiService.ReducedMotionEnabled
	LampShadows.step(step, camera, jumped)
	Rain.step(os.clock(), eye, w, tier, calm)
	Air.step(step, camera, w, tier, calm)
	Spill.step(step, camera, tier, jumped)
	debug.profileend()
	spent += os.clock() - before
	frames += 1
	if os.clock() - since >= 1 then
		script:SetAttribute("Milliseconds", spent / frames * 1000)
		spent, frames, since = 0, 0, os.clock()
	end
end)
