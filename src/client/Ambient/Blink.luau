--!strict
-- Red beacons that blink, a few signs that flicker, and steam that rises.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Ambient"))

type Sign = { gui: SurfaceGui, bright: number, dark: boolean, left: number, next: number }

local BEACON_DIM = 0.85
-- Seconds between two changes of a flickering sign. Long enough to stay below three flashes a second.
local FLASH = { 0.18, 0.4 }

local rule = Config.blink
local random = Random.new()
local beacons: { [BasePart]: number } = {}
local signs: { [Instance]: Sign } = {}

local Blink = {}

-- The same part always gets the same number from 0 to 1, on every client.
local function hash(part: BasePart): number
	local p = part.Position
	return math.abs(math.sin(p.X * 12.9898 + p.Y * 37.719 + p.Z * 78.233) * 43758.5453) % 1
end

local function watch(root: Instance, added: (Instance) -> (), removed: (Instance) -> ())
	root.DescendantAdded:Connect(added)
	root.DescendantRemoving:Connect(removed)
	for _, item in root:GetDescendants() do
		added(item)
	end
end

function Blink.startAir(air: Instance)
	watch(air, function(item)
		local group = item.Parent
		if item:IsA("BasePart") and group and group.Name == "Beacons" then
			beacons[item] = hash(item) * rule.beaconSeconds
		elseif item:IsA("ParticleEmitter") and group and group.Parent and group.Parent.Name == "Steam" then
			item.Acceleration = Vector3.new(Config.steam.sway, Config.steam.rise, 0)
		end
	end, function(item)
		beacons[item :: BasePart] = nil
	end)
end

function Blink.startSigns(root: Instance)
	watch(root, function(item)
		local part = item.Parent
		if not item:IsA("SurfaceGui") or not part or not part:IsA("BasePart") then
			return
		end
		if part.Parent and part.Parent.Name ~= "Mirror" and hash(part) < rule.signShare then
			signs[item] = {
				gui = item,
				bright = item.Brightness,
				dark = false,
				left = 0,
				next = os.clock() + random:NextNumber(rule.signQuiet[1], rule.signQuiet[2]),
			}
		end
	end, function(item)
		local sign = signs[item]
		if sign then
			sign.gui.Brightness = sign.bright
			signs[item] = nil
		end
	end)
end

function Blink.step(now: number)
	for part, phase in beacons do
		local on = (now + phase) % rule.beaconSeconds < rule.beaconSeconds * rule.beaconOn
		part.Transparency = if on then 0 else BEACON_DIM
	end
	local calm = GuiService.ReducedMotionEnabled
	for _, sign in signs do
		if now < sign.next then
			continue
		end
		if calm or sign.left <= 0 then
			sign.gui.Brightness = sign.bright
			sign.dark = false
			sign.left = random:NextInteger(rule.signFlashes[1], rule.signFlashes[2])
			sign.next = now + random:NextNumber(rule.signQuiet[1], rule.signQuiet[2])
			continue
		end
		sign.dark = not sign.dark
		sign.gui.Brightness = if sign.dark then sign.bright * rule.signDim else sign.bright
		if not sign.dark then
			sign.left -= 1
		end
		sign.next = now + random:NextNumber(FLASH[1], FLASH[2])
	end
end

return Blink
