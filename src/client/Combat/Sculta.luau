--!strict
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")

local Sculta = {}
type Group = {
	motion: "Static" | "Action" | "Magazine",
	vertices: { number },
	normals: { number },
	colors: { number },
	faces: { number },
}

local cache: { [Model]: { MeshPart } } = {}
local pending: { [Model]: boolean } = {}

local function vector(data: { number }, i: number): Vector3
	return Vector3.new(data[i], data[i + 1], data[i + 2])
end

local function build(group: Group, mesh: EditableMesh): MeshPart
	-- Keep each moving piece centered on its own bounds, with its offset relative to Grip.
	local positions = group.vertices
	local low = vector(positions, 1)
	local high = low
	for i = 4, #positions, 3 do
		local point = vector(positions, i)
		low = low:Min(point)
		high = high:Max(point)
	end
	local center = (low + high) * 0.5
	local vertices, normals, colors = {}, {}, {}
	for i = 1, #positions, 3 do
		table.insert(vertices, mesh:AddVertex(vector(positions, i) - center))
	end
	for i = 1, #group.normals, 3 do
		table.insert(normals, mesh:AddNormal(vector(group.normals, i)))
	end
	local rgb = group.colors
	for i = 1, #rgb, 3 do
		table.insert(colors, mesh:AddColor(Color3.new(rgb[i], rgb[i + 1], rgb[i + 2]), 1))
	end
	local f = group.faces
	for i = 1, #f, 7 do
		local face = mesh:AddTriangle(vertices[f[i]], vertices[f[i + 2]], vertices[f[i + 4]])
		mesh:SetFaceNormals(face, { normals[f[i + 1]], normals[f[i + 3]], normals[f[i + 5]] })
		local color = colors[f[i + 6]]
		mesh:SetFaceColors(face, { color, color, color })
	end
	mesh:RemoveUnused()
	-- Freeze each group before allocating the next one. All copies share immutable geometry.
	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	assert(result == Enum.CreateContentResult.Success, tostring(result))
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	part.Name = "Sculta" .. group.motion
	part.CFrame = CFrame.new(center)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	if group.motion ~= "Static" then
		part:SetAttribute("Motion", group.motion)
	end
	return part
end

local function prepare(template: Model)
	local surface = template:FindFirstChild("Surface")
	if not surface or not surface:IsA("StringValue") then
		return
	end

	local parts: { MeshPart } = {}
	local meshes: { EditableMesh } = {}
	local ok, reason = pcall(function()
		local chunks = { surface.Value }
		while true do
			local chunk = template:FindFirstChild("Surface" .. tostring(#chunks + 1))
			if not chunk or not chunk:IsA("StringValue") then
				break
			end
			table.insert(chunks, chunk.Value)
		end
		local groups: { Group } = HttpService:JSONDecode(table.concat(chunks))
		assert(#groups > 0, "Empty surface")
		for _, group in groups do
			local mesh = assert(AssetService:CreateEditableMesh(), "Mesh memory budget exhausted")
			table.insert(meshes, mesh)
			table.insert(parts, build(group, mesh))
			mesh:Destroy()
			table.clear(meshes)
		end
	end)

	if not ok then
		for _, part in parts do
			part:Destroy()
		end
		for _, mesh in meshes do
			mesh:Destroy()
		end
		warn("Keeping weapon proxy", template.Name, reason)
		return
	end

	cache[template] = parts
	template:SetAttribute("Sculpted", true)
end

local queue: { Model } = {}
function Sculta.prepare(template: Model)
	if cache[template] or pending[template] then
		return
	end
	pending[template] = true
	table.insert(queue, template)
	if #queue > 1 then
		return
	end
	task.defer(function()
		while #queue > 0 do
			local nextTemplate = queue[1]
			prepare(nextTemplate)
			pending[nextTemplate] = nil
			task.wait()
			table.remove(queue, 1)
		end
	end)
end

function Sculta.apply(template: Model, clone: Model)
	local parts = cache[template]
	local grip = clone.PrimaryPart
	if not parts or not grip then
		return
	end
	for _, child in clone:GetChildren() do
		if child:GetAttribute("Proxy") == true then
			child:Destroy()
		end
	end
	for _, part in parts do
		local copy = part:Clone()
		copy.CFrame = grip.CFrame * part.CFrame
		copy.Parent = clone
	end
end

function Sculta.attach(template: Model, clone: Model, onReady: (() -> ())?)
	for _, child in clone:GetChildren() do
		if child:IsA("StringValue") and child.Name:match("^Surface%d*$") then
			child:Destroy()
		end
	end
	if cache[template] then
		Sculta.apply(template, clone)
		return
	end
	if not pending[template] then
		return
	end
	local connection = template:GetAttributeChangedSignal("Sculpted"):Once(function()
		Sculta.apply(template, clone)
		if onReady then
			onReady()
		end
	end)
	clone.Destroying:Once(function()
		connection:Disconnect()
	end)
end

return Sculta
