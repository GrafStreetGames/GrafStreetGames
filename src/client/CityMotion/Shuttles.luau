--!strict
-- The looks of the shuttles: glow, engines, windows. They follow the parts that the simulation flies, every frame.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Shuttles"))

type Shuttle = {
	lead: BasePart?, -- a flown part: everything else keeps its place from it
	parts: { BasePart },
	offsets: { CFrame },
}

local shuttles: { [Instance]: Shuttle } = {}
local partList: { BasePart } = {}
local cframeList: { CFrame } = {}

local Shuttles = {}

local function take(shuttle: Shuttle, item: Instance)
	if not item:IsA("BasePart") or typeof(item:GetAttribute("Offset")) ~= "CFrame" then
		return
	end
	if item.CanCollide or item.CanQuery then
		if item:GetAttribute("Lead") then
			shuttle.lead = item
		end
	else
		table.insert(shuttle.parts, item)
		table.insert(shuttle.offsets, item:GetAttribute("Offset") :: CFrame)
	end
end

local function add(model: Instance)
	if shuttles[model] then
		return
	end
	local shuttle: Shuttle = { parts = {}, offsets = {} }
	shuttles[model] = shuttle
	model.DescendantAdded:Connect(function(item)
		take(shuttle, item)
	end)
	for _, item in model:GetDescendants() do
		take(shuttle, item)
	end
end

function Shuttles.start()
	CollectionService:GetInstanceAddedSignal(Config.tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Config.tag):Connect(function(model)
		shuttles[model] = nil
	end)
	for _, model in CollectionService:GetTagged(Config.tag) do
		add(model)
	end
end

function Shuttles.step()
	table.clear(partList)
	table.clear(cframeList)
	for _, shuttle in shuttles do
		local lead = shuttle.lead
		if not lead or not lead.Parent then
			continue
		end
		local whole = lead.CFrame * (lead:GetAttribute("Offset") :: CFrame):Inverse()
		for index, part in shuttle.parts do
			table.insert(partList, part)
			table.insert(cframeList, whole * shuttle.offsets[index])
		end
	end
	if #partList > 0 then
		Workspace:BulkMoveTo(partList, cframeList, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Shuttles
