--!strict
local Viewmodel = require(script.Parent.Viewmodel)
local weaponAttribute = require(script.Parent.WeaponAttributes)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Accuracy = require(ReplicatedStorage.Shared.Config.Accuracy)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
type Weapon = Combat.Weapon

local Hud = {}
local ink = Color3.fromRGB(11, 19, 29)
local white = Color3.fromRGB(247, 252, 255)
local muted = Color3.fromRGB(177, 197, 209)
local mint = Color3.fromRGB(84, 242, 206)
local amber = Color3.fromRGB(255, 196, 84)
local red = Color3.fromRGB(255, 86, 83)
local center = Vector2.new(0.5, 0.5)

local function box(parent: Instance, name: string, width: number, height: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = UDim2.fromOffset(width, height)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Parent = parent
	return frame
end

local function label(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	width: number,
	size: number
): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.AnchorPoint = center
	text.Position = UDim2.fromOffset(x, y)
	text.Size = UDim2.fromOffset(width, size + 4)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = size
	text.TextColor3 = white
	text.TextStrokeColor3 = ink
	text.TextStrokeTransparency = 0.45
	text.Text = ""
	text.Parent = parent
	return text
end

local function mark(parent: Instance, name: string, w: number, h: number, angle: number): Frame
	local frame = box(parent, name, w, h, white)
	frame.AnchorPoint = center
	frame.Rotation = angle
	local outline = Instance.new("UIStroke")
	outline.Color = ink
	outline.Transparency = 0.4
	outline.Parent = frame
	return frame
end

local ember = Color3.fromRGB(255, 80, 37)
local filament = Color3.fromRGB(255, 156, 93)
local ice = Color3.fromRGB(145, 235, 245)

local function round(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function hologram(pivot: Frame)
	local arcs: { { side: number, arc: Frame, lines: { Frame }, scale: UIScale } } = {}
	for _, side in { -1, 1 } do
		local arc = box(pivot, "Projection", 0, 0, ember)
		local scale = Instance.new("UIScale")
		scale.Parent = arc
		local lines: { Frame } = {}
		for _, edge in { -1, 1 } do
			local segment = box(arc, "Arc", 2, 11, ember)
			segment.AnchorPoint = center
			segment.Position = UDim2.fromOffset(-side, edge * 7)
			segment.Rotation = side * edge * 14
			table.insert(lines, segment)
			local tick = box(arc, "Etching", 3, 1, filament)
			tick.AnchorPoint = center
			tick.Position = UDim2.fromOffset(-side * 5, edge * 7)
			table.insert(lines, tick)
		end
		local index = box(arc, "Index", 6, 1, filament)
		index.AnchorPoint = center
		index.Position = UDim2.fromOffset(-side * 3, 0)
		table.insert(lines, index)
		table.insert(arcs, { side = side, arc = arc, lines = lines, scale = scale })
	end
	return arcs
end

local function build(playerGui: PlayerGui, root: BasePart)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatHud"
	-- Match Camera.ViewportSize even when the Roblox top bar is present.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false

	local strip = box(gui, "Status", 340, 56, ink)
	strip.BackgroundTransparency = 0.18
	strip.AnchorPoint = Vector2.new(0.5, 1)
	strip.Position = UDim2.new(0.5, 0, 1, -16)
	local scale = Instance.new("UIScale")
	scale.Parent = strip
	local hp = label(strip, "Health", 53, 25, 64, 31)
	local unit = label(strip, "Unit", 96, 29, 26, 13)
	unit.Text = "HP"
	local weapon = label(strip, "Weapon", 170, 17, 110, 17)
	local hint = label(strip, "Slots", 170, 38, 110, 13)
	hint.TextColor3 = muted
	local gadget = label(strip, "Gadget", 170, -18, 110, 14)
	gadget.TextStrokeTransparency = 0.4
	local ammo = label(strip, "Magazine", 254, 25, 56, 31)
	local reserve = label(strip, "Reserve", 303, 29, 50, 15)
	reserve.TextColor3 = muted
	local healthBar = box(strip, "HealthBar", 94, 4, mint)
	healthBar.Position = UDim2.fromOffset(16, 46)
	local ammoBar = box(strip, "AmmoBar", 94, 4, white)
	ammoBar.Position = UDim2.fromOffset(230, 46)
	local status = label(strip, "Reload", 170, -16, 200, 16)
	status.TextColor3 = amber

	local pivot = box(gui, "Aim", 0, 0, ink)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	local halo = box(pivot, "Halo", 9, 9, ember)
	halo.AnchorPoint = center
	round(halo)
	local dot = mark(pivot, "Dot", 3, 3, 0)
	round(dot)
	local arcs = hologram(pivot)
	local etched: { Frame } = {}
	local optic = box(pivot, "Scope", 0, 0, ink)
	local opticalScale = Instance.new("UIScale")
	opticalScale.Parent = optic
	local reticle: { { side: number, bracket: Frame, tips: { Frame } } } = {}
	for _, side in { -1, 1 } do
		local hair = mark(optic, "Hair", 56, 1, 0)
		hair.Position = UDim2.fromOffset(side * 40, 0)
		hair.BackgroundColor3 = ice
		table.insert(etched, hair)
		for tick = 1, 3 do
			local index = mark(optic, "Windage", 1, if tick == 2 then 7 else 4, 0)
			index.Position = UDim2.fromOffset(side * 16 * tick, 0)
			index.BackgroundColor3 = ice
			table.insert(etched, index)
		end

		local bracket = mark(pivot, "Spread", 2, 12, 0)
		bracket.BackgroundColor3 = mint
		local tips: { Frame } = {}
		for _, edge in { -1, 1 } do
			local tip = mark(bracket, "Tip", 4, 2, 0)
			tip.Position = UDim2.fromOffset(1 - side * 3, 6 + edge * 5)
			tip.BackgroundColor3 = mint
			table.insert(tips, tip)
		end
		table.insert(reticle, { side = side, bracket = bracket, tips = tips })
	end
	local elevation = box(optic, "Holdover", 0, 0, ink)
	for tick = 1, 3 do
		local bar = mark(elevation, "Elevation", 12 - tick * 2, 1, 0)
		bar.Position = UDim2.fromOffset(0, tick * 16)
		bar.BackgroundColor3 = ice
		table.insert(etched, bar)
	end
	local hits: { Frame } = {}
	for i = 1, 4 do
		hits[i] = mark(pivot, "Hit", 10, 3, i * 90 + 45)
	end
	local result = label(pivot, "Result", 0, 41, 210, 15)
	-- Why the gadget key did nothing, where the eyes already are.
	local refused = label(pivot, "Refused", 0, 66, 300, 18)
	refused.TextColor3 = amber
	refused.TextStrokeTransparency = 0.25
	local warning = mark(pivot, "Incoming", 42, 5, 0)
	warning.BackgroundColor3 = red
	gui.Parent = playerGui

	return {
		gui = gui,
		root = root,
		scale = scale,
		hp = hp,
		unit = unit,
		healthBar = healthBar,
		weapon = weapon,
		hint = hint,
		gadget = gadget,
		ammo = ammo,
		reserve = reserve,
		ammoBar = ammoBar,
		status = status,
		dot = dot,

		halo = halo,
		arcs = arcs,
		etched = etched,
		reticle = reticle,
		optic = optic,
		elevation = elevation,
		opticalScale = opticalScale,
		hits = hits,
		result = result,
		refused = refused,
		warning = warning,
		shot = (weaponAttribute(root, "CombatShot") :: number?) or 0,
		kick = 0,
		hit = (weaponAttribute(root, "CombatHitCount") :: number?) or 0,
		hitUntil = 0,
		hitDuration = 0,
		headshot = false,
		kill = false,
		reticleFade = 0,
		hurt = (weaponAttribute(root, "CombatHurtCount") :: number?) or 0,
		hurtUntil = 0,
	}
end

type View = typeof(build(nil :: any, nil :: any))
local view: View? = nil

function Hud.clear()
	if view then
		view.gui:Destroy()
		view = nil
	end
end

local function updateStatus(ui: View, weapon: Weapon, now: number)
	local root = ui.root
	local input = UserInputService.PreferredInput
	local slot = (weaponAttribute(root, "CombatWeapon") :: number?) or 1
	local health = (root:GetAttribute("CombatHealth") :: number?) or Combat.MaxHealth
	local ammo = (weaponAttribute(root, "CombatAmmo") :: number?) or weapon.magazine
	local reserve = (weaponAttribute(root, "CombatReserve") :: number?) or weapon.reserve
	local remaining = ((weaponAttribute(root, "CombatReloadUntil") :: number?) or 0) - now
	local fraction = math.clamp(health / Combat.MaxHealth, 0, 1)
	local healthColor = if fraction <= 0.25 then red else mint
	ui.hp.Text = tostring(math.ceil(health))
	ui.unit.TextColor3 = healthColor
	ui.healthBar.BackgroundColor3 = healthColor
	ui.healthBar.Size = UDim2.fromOffset(94 * fraction, 4)
	ui.weapon.Text = string.upper(weapon.name)
	-- With a loadout the hint names the other weapon and how to take it out.
	local character = root.Parent
	local primary = character and character:GetAttribute("LoadoutPrimary")
	local sidearm = character and character:GetAttribute("LoadoutSidearm")
	local keyboard = input == Enum.PreferredInput.KeyboardAndMouse
	local gamepad = input == Enum.PreferredInput.Gamepad
	if not Loadout.AllWeapons and type(primary) == "number" and type(sidearm) == "number" then
		local stowed = if slot == sidearm then primary else sidearm
		local name = string.upper(Combat.Weapons[stowed].name)
		local key = if keyboard
			then `[{if stowed == primary then 1 else 2}]  `
			elseif gamepad then "Y  "
			else ""
		ui.hint.Text = key .. name
		local gadget = character and character:GetAttribute("LoadoutGadget")
		ui.gadget.Text = ""
		local refusedAt = character and character:GetAttribute("GadgetRefusedAt")
		local refused = type(refusedAt) == "number" and now - refusedAt >= 0 and now - refusedAt < 1.5
		ui.refused.Text = if refused and character
			then tostring(character:GetAttribute("GadgetRefused"))
			else ""
		-- Touch has no gadget button yet, so it shows no gadget.
		if input == Enum.PreferredInput.Touch then
			ui.gadget.Text = ""
		elseif type(gadget) == "string" and gadget ~= "" then
			local readyAt = character and character:GetAttribute("GadgetReadyAt")
			local wait = if type(readyAt) == "number" then math.ceil(readyAt - now) else 0
			local press = if keyboard then "[C] " elseif gamepad then "UP " else ""
			ui.gadget.Text = `{press}{string.upper(gadget)}{if wait > 0 then ` {wait}` else ""}`
		end
	else
		local count = #Combat.Weapons
		ui.hint.Text = if keyboard
			then `[{slot}]   1-{count}`
			elseif gamepad then `{slot}/{count}   Y  NEXT`
			else `{slot}/{count}`
	end
	ui.ammo.Text = tostring(ammo)
	ui.reserve.Text = if Loadout.InfiniteReserve then "/ ∞" else `/ {reserve}`
	ui.ammo.TextColor3 = if ammo <= weapon.magazine * 0.2 then amber else white
	if remaining > 0 then
		ui.status.Text = "RELOADING"
		ui.ammoBar.BackgroundColor3 = amber
		ui.ammoBar.Size = UDim2.fromOffset(94 * math.clamp(1 - remaining / weapon.reloadTime, 0, 1), 4)
	else
		ui.ammoBar.BackgroundColor3 = ui.ammo.TextColor3
		ui.ammoBar.Size = UDim2.fromOffset(94 * math.clamp(ammo / weapon.magazine, 0, 1), 4)
		ui.status.Text = if ammo > 0
			then ""
			elseif reserve <= 0 and not Loadout.InfiniteReserve then "OUT OF AMMO"
			elseif input == Enum.PreferredInput.KeyboardAndMouse then "[R]  RELOAD"
			elseif input == Enum.PreferredInput.Gamepad then "[X]  RELOAD"
			else "RELOAD"
	end
end

local function fadeMark(arm: Frame, amount: number)
	arm.BackgroundTransparency = amount
	local outline = arm:FindFirstChildOfClass("UIStroke")
	if outline then
		outline.Transparency = 0.4 + 0.6 * amount
	end
end

local function updateAim(ui: View, camera: Camera, weapon: Weapon, dt: number)
	local shot = (weaponAttribute(ui.root, "CombatShot") :: number?) or 0
	ui.kick *= math.exp(-Combat.Viewmodel.recovery * dt)
	if shot > ui.shot then
		ui.kick = math.min(ui.kick + weapon.kick, 3)
	elseif shot < ui.shot then
		ui.kick = 0
	end
	ui.shot = shot
	local ads = weaponAttribute(ui.root, "CombatADS")
	local bloom = (weaponAttribute(ui.root, "CombatBloom") :: number?) or 0
	local spread = (if ads then weapon.adsSpread else weapon.spread)
		+ Accuracy.movement(ui.root.AssemblyLinearVelocity, ads == true)
	local focal = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)))
	-- Add bloom outside the minimum gap so even a tight sight shows recovery.
	-- Ease the extra emphasis out with simulated bloom, without a second timer.
	local growth = focal * math.tan(math.rad(bloom))
	local pulse = math.min(20, focal * math.tan(math.rad(ui.kick)))
	if weapon.automatic or weapon.burst > 1 then
		pulse = math.min(pulse, growth)
	end
	local base = math.max(if ads then 6 else 10, focal * math.tan(math.rad(spread)))
	local radius = math.min(65, base + growth + growth * bloom / Combat.Bloom.limit) + pulse
	local busy = ((weaponAttribute(ui.root, "CombatReloadUntil") :: number?) or 0) > 0
		or ((weaponAttribute(ui.root, "CombatEquipUntil") :: number?) or 0) > 0
	-- Use the same interpolation as the camera, including when lowering or reversing aim.
	local aim = Viewmodel.aimFraction()
	local sniper = weapon.name == "Vesper"
	local start = if sniper then 0.93 else 0.78
	local t = math.clamp((aim - start) / (1 - start), 0, 1)
	local light = t * t * (3 - 2 * t)
	local scope = if sniper then light else 0
	local projection = if sniper then 0 else light
	ui.dot.BackgroundColor3 = white:Lerp(filament, light)
	ui.halo.BackgroundTransparency = 1 - 0.27 * light
	-- Only the aiming marks are collimated. The display moves with the sight.

	ui.optic.Visible = scope > 0
	if scope > 0 then
		ui.opticalScale.Scale = focal / 1750
		for _, line in ui.etched do
			fadeMark(line, 1 - 0.91 * scope)
		end
	end

	-- Expand with bloom and kick, but keep the projections inside the window.
	local scale = math.clamp(focal / 670, 0.65, 2.4)
	local offset = math.round(
		(if weapon.name == "Beacon" then 0.72 else 1) * scale * (14 + 20 * radius / (radius + 24 * scale))
	)
	for _, arm in ui.arcs do
		arm.arc.Visible = projection > 0
		if projection > 0 then
			arm.arc.Position = UDim2.fromOffset(arm.side * offset, 0)
			arm.scale.Scale = scale
			for _, line in arm.lines do
				line.BackgroundTransparency = 1 - 0.94 * projection
			end
		end
	end
	local target = if busy then 1 else 0.32 + 0.68 * aim
	ui.reticleFade += (target - ui.reticleFade) * (1 - math.exp(-Combat.Viewmodel.aimSpeed * dt))
	local fade = math.max(ui.reticleFade, light)
	for _, arm in ui.reticle do
		arm.bracket.Position = UDim2.fromOffset(arm.side * math.round(radius), 0)
		fadeMark(arm.bracket, fade)
		for _, tip in arm.tips do
			fadeMark(tip, fade)
		end
	end
end

local function updateMarker(ui: View, age: number, active: boolean)
	local duration = if ui.kill then 0.32 elseif ui.headshot then 0.23 else 0.16
	local punch = math.exp(-age * 38)
	for i, arm in ui.hits do
		arm.Visible = active and age < duration
		if not arm.Visible then
			continue
		end
		-- Reuse four strokes for a closing diamond, rising chevrons or a split X.
		local x = if i % 2 == 0 then 1 else -1
		local y = if i > 2 then 1 else -1
		if ui.kill then
			local gap = math.round(6 + 6 * punch)
			arm.Position = UDim2.fromOffset(x * gap, y * gap)
			arm.Rotation = -45 * x * y
			arm.Size = UDim2.fromOffset(16, 3)
		elseif ui.headshot then
			arm.Position = UDim2.fromOffset(x * 5, -18 + y * 4 + math.round(4 * punch))
			arm.Rotation = 32 * x
			arm.Size = UDim2.fromOffset(12, 3)
		else
			local gap = math.round(8 + 5 * punch)
			arm.Position = UDim2.fromOffset(x * gap, y * gap)
			arm.Rotation = 45 * x * y
			arm.Size = UDim2.fromOffset(9, 2)
		end
		arm.BackgroundColor3 = ui.result.TextColor3
		fadeMark(arm, math.clamp(2 * age / duration - 1, 0, 1))
	end
end

local function updateFeedback(ui: View, camera: Camera, now: number)
	local root = ui.root
	local hit = (weaponAttribute(root, "CombatHitCount") :: number?) or 0
	if hit > ui.hit then
		local head = weaponAttribute(root, "CombatHeadshot")
		local kill = weaponAttribute(root, "CombatKill")
		ui.headshot = head == true
		ui.kill = kill == true
		local damage = math.round((weaponAttribute(root, "CombatHitDamage") :: number?) or 0)
		ui.hitDuration = if kill then 0.85 else 0.4
		ui.hitUntil = now + ui.hitDuration
		ui.result.TextColor3 = if kill then mint elseif head then amber else white
		ui.result.Text = (if kill then "ELIMINATED  " else "")
			.. (if head then "HEADSHOT  " else "")
			.. tostring(damage)
	elseif hit < ui.hit then
		ui.hitUntil = 0
	end
	ui.hit = hit
	local left = ui.hitUntil - now
	ui.result.Visible = left > 0
	ui.elevation.Visible = left <= 0
	ui.result.TextTransparency = math.clamp(1 - left / 0.14, 0, 1)
	ui.result.TextStrokeTransparency = math.max(0.45, ui.result.TextTransparency)
	local age = ui.hitDuration - left
	ui.result.Position = UDim2.fromOffset(0, 38 + 6 * math.exp(-age * 22))
	updateMarker(ui, age, left > 0)

	local hurt = (weaponAttribute(root, "CombatHurtCount") :: number?) or 0
	if hurt ~= ui.hurt then
		ui.hurtUntil = if hurt > ui.hurt then now + 0.75 else 0
		ui.hurt = hurt
	end
	if now >= ui.hurtUntil then
		ui.warning.Visible = false
		return
	end
	local direction: Vector3 = (weaponAttribute(root, "CombatHurtDirection") :: Vector3?) or Vector3.zero
	local right = camera.CFrame.RightVector
	local sideways = direction:Dot(right)
	local forward = direction:Dot(Vector3.new(right.Z, 0, -right.X))
	ui.warning.Visible = sideways * sideways + forward * forward > 0.0001
	if ui.warning.Visible then
		local angle = math.atan2(sideways, forward)
		local radius = math.min(106, camera.ViewportSize.Y * 0.19)
		ui.warning.Rotation = math.deg(angle)
		ui.warning.Position = UDim2.fromOffset(radius * math.sin(angle), -radius * math.cos(angle))
		ui.warning.BackgroundTransparency = math.clamp(1 - (ui.hurtUntil - now) / 0.35, 0, 1)
	end
end

function Hud.update(dt: number, camera: Camera, root: BasePart, weapon: Weapon, now: number)
	local ui = view
	if not ui or ui.root ~= root or not ui.gui.Parent then
		Hud.clear()
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return
		end
		ui = build(playerGui, root)
		view = ui
	end
	if not ui then
		return
	end
	local size = camera.ViewportSize
	ui.scale.Scale = math.min(size.X / 370, math.clamp(size.Y / 850, 0.82, 1.35))
	updateStatus(ui, weapon, now)
	updateAim(ui, camera, weapon, dt)
	updateFeedback(ui, camera, now)
end

return Hud
