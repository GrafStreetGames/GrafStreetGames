-- A small stand-in for the city kit (tools/city/kit.luau, other branch): only the calls that tools/city/parts use.
local r = require("@lune/roblox")

local Palette = require("../../tools/look/palette")

return function(unitName: string, root: any)
	local unit = r.Instance.new("Folder")
	unit.Name = unitName
	unit.Parent = root
	local k: any = { r = r, V = r.Vector3, C = r.Color3, I = r.Instance, CF = r.CFrame, unit = unit }
	k.count = { parts = 0, lights = 0 }
	local folders: { [string]: any } = {}

	function k.part(where: string, name: string, size: any, cf: any, rgb: any, o: any)
		local folder = folders[where]
		if not folder then
			folder = r.Instance.new("Folder")
			folder.Name = where
			folder.Parent = unit
			folders[where] = folder
		end
		local p = r.Instance.new("Part")
		p.Name = name
		p.Anchored, p.Locked = true, true
		p.Size = r.Vector3.new(size[1], size[2], size[3])
		p.CFrame = cf
		p.Color = r.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.Material = r.Enum.Material[o.material or "Concrete"]
		p.TopSurface, p.BottomSurface = r.Enum.SurfaceType.Smooth, r.Enum.SurfaceType.Smooth
		local solid = o.solid ~= false
		p.CanCollide = solid
		if not solid then
			p.CanQuery, p.CanTouch = false, false
		end
		p.CastShadow = o.shadow ~= false
		p.Transparency = o.clear or 0
		p.Parent = folder
		k.count.parts += 1
		return p
	end
	function k.light(parent: any, rgb: any, range: number, bright: number)
		local l = r.Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows =
			r.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), range, bright, false
		l.Parent = parent
		k.count.lights += 1
		return l
	end
	-- Same adapter as the city kit's look().
	function k.look(where: string)
		return {
			box = function(_, x, y, z, sx, sy, sz, colour, options: any)
				local o = options or {}
				local cf = r.CFrame.new(x + sx / 2, y + sy / 2, z + sz / 2)
				if o.turn then
					cf *= r.CFrame.Angles(0, o.turn.yaw, 0) * r.CFrame.Angles(o.turn.pitch, 0, 0)
				end
				local rgb = if type(colour) == "string"
					then assert((Palette.solid :: any)[colour])
					else colour
				local made = k.part(where, o.name or "Solid", { sx, sy, sz }, cf, rgb, {
					material = "SmoothPlastic",
					solid = not o.detail,
					shadow = o.shadow ~= false,
					clear = o.transparency,
				})
				if o.query == false then
					made.CanQuery = false
				end
			end,
		}
	end
	return k
end
