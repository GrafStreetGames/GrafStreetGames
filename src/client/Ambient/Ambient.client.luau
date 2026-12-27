--!strict
-- The moving city in play: vehicles, train, rain, ripples, beacons, signs, steam.
-- Cosmetic and client only. The editor shows the same things standing still, from the baked CityLook model.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Blink = require("./Blink")
local Movers = require("./Movers")
local Rain = require("./Rain")
local Water = require("./Water")

-- The example scene is not in every place (the game map has its own), so wait without a warning.
local city = Workspace:WaitForChild("CityLook", math.huge) :: Instance

local folder = Instance.new("Folder")
folder.Name = "AmbientLocal"
folder.Parent = Workspace

local function begin(unit: Instance)
	if unit.Name == "Air" then
		Movers.start(unit)
		Rain.start(folder, unit)
		Blink.startAir(unit)
	elseif unit.Name == "Street" then
		Water.fill()
	elseif unit.Name == "Signs" then
		Blink.startSigns(unit)
	end
end

city.ChildAdded:Connect(begin)
for _, unit in city:GetChildren() do
	begin(unit)
end

local ready = false
RunService.PreRender:Connect(function()
	local camera = Workspace.CurrentCamera
	ready = ready or folder:FindFirstChild("Rain") ~= nil
	if not camera or not ready then
		return
	end
	local eye = camera.CFrame.Position
	-- Server time, so that every player sees the same vehicles in the same places.
	Movers.step(Workspace:GetServerTimeNow() % 86400, eye)
	Rain.step(os.clock(), eye)
	Blink.step(os.clock())
end)
