--!strict
-- Living signs on this client. Cosmetic: the server owns the power (src/server/SignPower.luau).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Board = require("./Board")
local Sparks = require("./Sparks")
local deathSound = require("./DeathSound_placeholder")

local Names = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Signs"):WaitForChild("Names"))

local watched: { [Instance]: RBXScriptConnection } = {}
-- Circuits whose power changed. Read at the next frame, when all attributes of the change have arrived.
local changed: { [Instance]: boolean } = {}

local function watch(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
	for _, item in CollectionService:GetTagged(tag) do
		added(item)
	end
end

local function addCircuit(circuit: Instance)
	if watched[circuit] then
		return
	end
	watched[circuit] = circuit:GetAttributeChangedSignal(Names.deadSince):Connect(function()
		changed[circuit] = true
	end)
	Board.addCircuit(circuit, Workspace:GetServerTimeNow(), os.clock())
end

local function removeCircuit(circuit: Instance)
	local connection = watched[circuit]
	if connection then
		connection:Disconnect()
		watched[circuit] = nil
	end
	changed[circuit] = nil
	Board.removeCircuit(circuit)
end

Sparks.start()
watch(Names.circuitTag, addCircuit, removeCircuit)
watch(Names.glowTag, Board.addGlow, Board.removeGlow)

RunService.PreRender:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local now, clock, calm = Workspace:GetServerTimeNow(), os.clock(), GuiService.ReducedMotionEnabled
	for circuit in changed do
		local hit = Board.refresh(circuit, now, clock, calm, true)
		if hit then
			Sparks.burst(hit, clock)
			deathSound(hit)
		end
	end
	table.clear(changed)
	Board.step(now, clock, camera.CFrame.Position, calm)
	Sparks.step(clock)
end)
