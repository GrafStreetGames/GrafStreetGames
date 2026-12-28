--!strict
-- Anchored hit parts arrive in bursts. Render one non-queryable rig per
-- opponent at the frame rate and share that pose with the portal views.
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Pose = require(Storage.Simulation.Combat.PracticePose)
local Rig = require(Storage.Simulation.Combat.PracticeRig)

local PracticeView = {}
type Sample = {
	stamp: number,
	pos: Vector3,
	vel: Vector3,
	aim: Vector3,
	mode: string,
	since: number,
	normal: Vector3,
	locking: boolean,
	fired: number,
	phase: number,
}
local function create(source: Model, index: number, stamp: number)
	local model = Rig.create(index)
	model:SetAttribute("CombatTarget", nil)
	model.Archivable = false
	local animate = Pose(model)
	local parts: { [BasePart]: BasePart } = {}
	local hidden: { [BasePart]: number } = {}
	local disabled: { LayerCollector } = {}
	local function pair(real: Instance, copy: Instance)
		if real:IsA("BasePart") and copy:IsA("BasePart") then
			hidden[real] = real.LocalTransparencyModifier
			real.LocalTransparencyModifier = 1
			parts[real] = copy
			copy.CanCollide = false
			copy.CanTouch = false
			copy.CanQuery = false
		elseif real:IsA("LayerCollector") and real.Enabled then
			real.Enabled = false
			table.insert(disabled, real)
		end
		for _, child in real:GetChildren() do
			local match = copy:FindFirstChild(child.Name)
			if match then
				pair(child, match)
			end
		end
	end
	pair(source, model)
	local fill = model:FindFirstChild("Fill", true) :: Frame
	local health = source:FindFirstChild("Fill", true) :: Frame?
	local function dispose()
		model:Destroy()
		for real, alpha in hidden do
			if real.Parent then
				real.LocalTransparencyModifier = alpha
			end
		end
		for _, gui in disabled do
			if gui.Parent then
				gui.Enabled = true
			end
		end
	end
	return {
		model = model,
		parts = parts,
		animate = animate,
		dispose = dispose,
		fill = fill,
		health = health,
		samples = {} :: { Sample },
		clock = stamp - 1 / 30,
		received = os.clock(),
	}
end
type View = typeof(create(Instance.new("Model"), 1, 0))
local views: { [Model]: View } = {}

function PracticeView.parts(source: Model): { [BasePart]: BasePart }?
	local view = views[source]
	return if view then view.parts else nil
end

local function receive(
	source: Model?,
	stamp: number,
	pos: Vector3,
	vel: Vector3,
	aim: Vector3,
	mode: string,
	since: number,
	normal: Vector3,
	locking: boolean,
	fired: number,
	phase: number
)
	if not source or not source.Parent then
		return
	end
	local index = source:GetAttribute("PracticeIndex")
	if typeof(index) ~= "number" then
		return
	end
	local view = views[source] or create(source, index, stamp)
	views[source] = view
	local q = view.samples
	local last = q[#q]
	if last and stamp <= last.stamp then
		return
	end
	if last and (stamp - last.stamp > 0.2 or (pos - last.pos).Magnitude > 14) then
		table.clear(q)
		view.clock = stamp - 1 / 30
	end
	table.insert(
		q,
		{
			stamp = stamp,
			pos = pos,
			vel = vel,
			aim = aim,
			mode = mode,
			since = since,
			normal = normal,
			locking = locking,
			fired = fired,
			phase = phase,
		}
	)
	if #q > 10 then
		table.remove(q, 1)
	end
	view.received = os.clock()
end

local function render(view: View, dt: number, now: number)
	local q = view.samples
	local latest = q[#q]
	-- Run a continuous clock. Nudge its rate instead of snapping to each packet.
	local errorTime = latest.stamp + now - view.received - 1 / 30 - view.clock
	view.clock = math.min(latest.stamp + 0.05, view.clock + dt * (1 + math.clamp(errorTime * 4, -0.12, 0.12)))
	local at = math.max(view.clock, q[1].stamp)
	while #q > 2 and q[2].stamp <= at do
		table.remove(q, 1)
	end
	local a = q[1]
	local b = q[2] or a
	local u = math.clamp((at - a.stamp) / math.max(0.001, b.stamp - a.stamp), 0, 1)
	local extra = math.max(0, at - b.stamp)
	local pos = a.pos:Lerp(b.pos, u) + b.vel * extra
	local vel = a.vel:Lerp(b.vel, u)
	local aim = a.aim:Lerp(b.aim, u).Unit
	local heading = Vector3.new(aim.X, 0, aim.Z).Unit
	local state = if at >= b.since then b else a
	local cycles = (b.phase - a.phase + 0.5) % 1 - 0.5
	local phase = (a.phase + cycles * (u + extra / math.max(0.001, b.stamp - a.stamp))) % 1
	view.animate(
		CFrame.lookAlong(pos, heading),
		vel,
		aim,
		dt,
		math.clamp(1 - (at - state.fired) / 0.13, 0, 1),
		state.mode,
		math.max(0, at - state.since),
		state.normal,
		state.locking,
		phase
	)
	local health = view.health
	if health then
		view.fill.Size = health.Size
	end
	if view.model.Parent ~= workspace.CurrentCamera then
		view.model.Parent = workspace.CurrentCamera
	end
end

function PracticeView.start()
	local stream = Storage:WaitForChild("PracticeMotion") :: UnreliableRemoteEvent
	stream.OnClientEvent:Connect(receive)
	RunService:BindToRenderStep("PracticeView", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local now = os.clock()
		for source, view in views do
			if not source.Parent or now - view.received > 0.35 then
				views[source] = nil
				view.dispose()
			else
				render(view, dt, now)
			end
		end
	end)
end
return PracticeView
