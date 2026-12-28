--!strict
-- Colour of the light lines of the centre: every state of the projector has its own light, and waves run up the column
-- and round the rings. Cosmetic and client only. It writes Color alone, so it
-- never fights CityMotion, which moves and fades the same parts.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CityMotion = require(Shared:WaitForChild("CityMotion"))
local Config = require(Shared:WaitForChild("CityHologram"))
local Rules = require("../CityMotion/Rules")

type Item = { part: BasePart, base: Color3, role: string, at: number, level: number }

local items: { Item } = {}
local index: { [Instance]: number } = {}
local nextItem, waited = 1, 0
local centre = Vector3.new(0, 100, 0)

local function add(instance: Instance)
	local role = instance:GetAttribute("Glow")
	if
		not instance:IsA("BasePart")
		or typeof(role) ~= "string"
		or not Config.roles[role]
		or index[instance]
	then
		return
	end
	-- A part that streamed out and back may still wear a colour of ours, so what it was at first is kept on it.
	local base = instance:GetAttribute("GlowBase")
	if typeof(base) ~= "Color3" then
		base = instance.Color
		instance:SetAttribute("GlowBase", base)
	end
	local at = instance:GetAttribute("At")
	table.insert(items, {
		part = instance,
		base = base :: Color3,
		role = role,
		at = if typeof(at) == "number" then at else 0,
		level = 1,
	})
	index[instance] = #items
end

local function remove(instance: Instance)
	local at = index[instance]
	if not at then
		return
	end
	local last = table.remove(items) :: Item
	index[instance] = nil
	if last.part ~= instance then
		items[at] = last
		index[last.part] = at
	end
end

CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(remove)
for _, instance in CollectionService:GetTagged(Config.tag) do
	add(instance)
end

local function levelOf(item: Item, now: number, state: number, into: number, calm: boolean): number
	local levels = Config.roles[item.role]
	local level = levels[state]
	if into < Config.fade then
		local before = levels[(state - 2) % #levels + 1]
		level = before + (level - before) * (into / Config.fade)
	end
	local wave = Config.waves[item.role]
	if wave and not calm then
		local away = (item.at - now * wave.laps) % 1
		away = math.min(away, 1 - away)
		if away < wave.width then
			level *= 1 + wave.gain * (1 - away / wave.width)
		end
	end
	return level
end

RunService.PreRender:Connect(function(step: number)
	local camera = Workspace.CurrentCamera
	if not camera or #items == 0 then
		return
	end
	waited += step
	local near = (camera.CFrame.Position - centre).Magnitude < Config.near
	if waited < 1 / (if near then Config.rate else Config.farRate) then
		return
	end
	waited = 0
	local now = Workspace:GetServerTimeNow() % 86400
	local state, into = Rules.state(now, CityMotion.cycles[Config.cycle])
	local calm = GuiService.ReducedMotionEnabled
	local written, count = 0, #items
	local start = if nextItem <= count then nextItem else 1
	nextItem = 1
	for offset = 0, count - 1 do
		local at = (start + offset - 1) % count + 1
		if written >= Config.partsPerUpdate then
			nextItem = at
			break
		end
		local item = items[at]
		local level = levelOf(item, now, state, into, calm)
		local lap = Workspace:GetServerTimeNow() % Config.flare.period
		if item.role == "emitter" and not calm and lap >= Config.flare.from and lap < Config.flare.to then
			level *= Config.flare.gain
		end
		if math.abs(level - item.level) > Config.step then
			item.level = level
			item.part.Color = if level <= 1
				then Color3.new(item.base.R * level, item.base.G * level, item.base.B * level)
				else item.base:Lerp(Color3.new(1, 1, 1), math.min(1, (level - 1) * 0.6))
			written += 1
		end
	end
end)
